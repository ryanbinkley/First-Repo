-- The bank inbox: the bank's daily BAI2 files arrive here on their own and are filed without anyone moving them.
--
--   mail slot       bank_inbox_drop(name, content): the only thing the bank_courier login can do
--   filing cabinet  bank_inbox: every original file exactly as received (admins only: originals carry full account numbers)
--   clerk           each file is read, sorted with Radar's own rules and stored exactly like a file dropped into Radar
--   logbook         each file's status (imported / needs attention / error) for Radar's Bank import tab and the hub's alerts
--
-- Transactions get the same fingerprints the browser gives them, so the same file dropped into Radar by hand is
-- recognized and never counted twice. The inbox only adds: it never changes a transaction that's already on file.

-- ---------------------------------------------------------------------
-- The filing cabinet and logbook
-- ---------------------------------------------------------------------
create table public.bank_inbox (
  id                uuid primary key default gen_random_uuid(),
  file_name         text not null,
  content           text not null,                 -- the original file
  sha256            text not null unique,
  bytes             integer not null,
  received_at       timestamptz not null default now(),
  received_by       text not null default session_user,
  status            text not null default 'received'
                    check (status in ('received', 'imported', 'needs_attention', 'error')),
  message           text not null default '',
  first_date        date,
  last_date         date,
  transactions      integer,
  new_transactions  integer,
  already_known     integer,
  skipped_overlap   integer,
  uncategorized     integer,
  bank_file_id      uuid references public.bank_files (id) on delete set null,
  processed_at      timestamptz
);
alter table public.bank_inbox enable row level security;
create policy read on public.bank_inbox for select to authenticated using (public.is_admin());
grant select on public.bank_inbox to authenticated;
-- No insert/update/delete for anyone: files arrive through bank_inbox_drop() and only the database processes them.
-- Deliberately not audited: change_log rows are readable by every member and would copy the original file.

-- ---------------------------------------------------------------------
-- The reader: a line-for-line port of readBAI2() in radar/dashboard.html
-- ---------------------------------------------------------------------
-- JavaScript's String.trim() for the characters a bank file can contain
create function public.bank_trim(s text) returns text language sql immutable as $$
  select btrim(coalesce(s, ''), E' \t\n\r\f\013' || chr(160) || chr(65279))
$$;

-- Radar's squash(): upper case, runs of whitespace become one space
create function public.bank_squash(s text) returns text language sql immutable as $$
  select btrim(regexp_replace(upper(coalesce(s, '')), '\s+', ' ', 'g'))
$$;

create function public.bai2_label(p_code integer) returns text language sql immutable as $$
  select coalesce(
    '{"108":"CREDIT","115":"LOCKBOX DEPOSIT","142":"ACH CREDIT RECEIVED","145":"ACH CONCENTRATION CREDIT",
      "165":"PREAUTHORIZED ACH CREDIT","166":"ACH SETTLEMENT CREDIT","169":"MISCELLANEOUS ACH CREDIT",
      "175":"CHECK DEPOSIT PACKAGE","195":"INCOMING WIRE TRANSFER","201":"INCOMING INTERNAL TRANSFER",
      "206":"BOOK TRANSFER CREDIT","275":"ZBA CREDIT TRANSFER","301":"DEPOSIT","354":"INTEREST CREDIT",
      "399":"MISCELLANEOUS CREDIT","451":"ACH DEBIT RECEIVED","455":"PREAUTHORIZED ACH DEBIT","466":"ACH SETTLEMENT DEBIT",
      "469":"MISCELLANEOUS ACH DEBIT","475":"CHECK PAID","495":"OUTGOING WIRE TRANSFER","501":"OUTGOING INTERNAL TRANSFER",
      "506":"BOOK TRANSFER DEBIT","555":"DEPOSITED ITEM RETURNED","575":"ZBA DEBIT TRANSFER","698":"MISCELLANEOUS FEES",
      "699":"MISCELLANEOUS DEBIT"}'::jsonb ->> p_code::text,
    case when p_code < 400 then 'CREDIT (BAI ' || p_code || ')' else 'DEBIT (BAI ' || p_code || ')' end)
$$;

-- an amount in cents
create function public.bai2_cents(s text) returns numeric language plpgsql immutable as $$
declare t text := public.bank_trim(s);
begin
  if t = '' then return 0; end if;
  if t !~ '^[+-]?[0-9]+$' then raise exception 'BAI2: bad amount "%"', coalesce(s, ''); end if;
  return t::numeric / 100;
end $$;

-- Skip the variable fields after a funds-type code. Indexes count from 0, as in the JavaScript (f[i] is f[i + 1] here).
create function public.bai2_funds_skip(f text[], i integer) returns integer language sql immutable as $$
  select case upper(coalesce(f[i + 1], ''))
    when 'V' then i + 3
    when 'S' then i + 4
    when 'D' then i + 2 + 2 * (case when public.bank_trim(f[i + 2]) ~ '^[0-9]{1,4}$' then public.bank_trim(f[i + 2])::int else 0 end)
    else i + 1 end
$$;

-- BAI2 text -> {txns, balances, issues}, the same shape and values readBAI2() returns.
-- Full account numbers never leave this function: only the last four digits are kept.
create function public.bai2_read(p_text text) returns jsonb
  language plpgsql immutable set search_path = public as $$
declare
  v_text text := coalesce(p_text, '');
  recs text[] := '{}'; ln text; body text; t text; f text[]; nf int; i int; k int; n int := 0;
  code_txt text; code int; amt numeric; ctl numeric; gap numeric;
  as_of text; acct text; cur int;
  b_acct text[] := '{}'; b_date text[] := '{}'; b_cr numeric[] := '{}'; b_db numeric[] := '{}';
  b_ol numeric[] := '{}'; b_cl numeric[] := '{}'; b_oa numeric[] := '{}'; b_ca numeric[] := '{}';
  txns jsonb[] := '{}'; bals jsonb[] := '{}'; issues text[] := '{}';
  acct_total numeric := 0; grp_total numeric := 0; file_total numeric := 0;
begin
  if left(v_text, 1) = chr(65279) then v_text := substr(v_text, 2); end if;
  -- 1. physical lines -> logical records (88 = continuation of the previous record)
  for ln in select x from regexp_split_to_table(v_text, E'\r?\n') with ordinality as s(x, o) order by o loop
    ln := bank_trim(ln);
    continue when ln = '';
    body := regexp_replace(ln, '/$', '');
    if left(body, 3) = '88,' then
      if cardinality(recs) = 0 then raise exception 'BAI2: continuation record with nothing to continue'; end if;
      -- detail text continues mid-word; other records continue with a new field
      recs[cardinality(recs)] := recs[cardinality(recs)]
        || case when left(recs[cardinality(recs)], 2) = '16' then '' else ',' end || substr(body, 4);
    else
      recs := array_append(recs, body);
    end if;
  end loop;
  if cardinality(recs) = 0 or left(recs[1], 2) <> '01' then
    raise exception 'This doesn''t look like a BAI2 file (no 01 file header).';
  end if;

  -- 2. records
  foreach t in array recs loop
    f := string_to_array(t, ','); nf := cardinality(f);
    case left(t, 2)
    when '02' then
      if coalesce(f[5], '') !~ '^[0-9]{6}$' then raise exception 'BAI2: bad date "%"', coalesce(f[5], ''); end if;
      as_of := '20' || substr(f[5], 1, 2) || '-' || substr(f[5], 3, 2) || '-' || substr(f[5], 5, 2);
      grp_total := 0;
    when '03' then
      acct := bank_trim(f[2]); acct_total := 0;
      b_acct := array_append(b_acct, right(acct, 4)); b_date := array_append(b_date, as_of);
      b_cr := array_append(b_cr, 0::numeric); b_db := array_append(b_db, 0::numeric);
      b_ol := array_append(b_ol, null::numeric); b_cl := array_append(b_cl, null::numeric);
      b_oa := array_append(b_oa, null::numeric); b_ca := array_append(b_ca, null::numeric);
      cur := cardinality(b_acct);
      i := 3;
      while i + 1 < nf and f[i + 1] <> '' loop
        code_txt := bank_trim(f[i + 1]); amt := bai2_cents(f[i + 2]); acct_total := acct_total + amt;
        if code_txt = '010' then b_ol[cur] := amt;
        elsif code_txt = '015' then b_cl[cur] := amt;
        elsif code_txt = '040' then b_oa[cur] := amt;
        elsif code_txt = '045' then b_ca[cur] := amt; end if;
        i := bai2_funds_skip(f, i + 3);
      end loop;
    when '16' then
      if acct is null then raise exception 'BAI2: transaction before any account record'; end if;
      code_txt := bank_trim(f[2]);
      code := case when code_txt = '' then 0 when code_txt ~ '^[+-]?[0-9]{1,9}$' then code_txt::int end;
      amt := bai2_cents(f[3]); acct_total := acct_total + amt;
      i := bai2_funds_skip(f, 3);
      if code between 100 and 399 then b_cr[cur] := b_cr[cur] + amt;
      elsif code between 400 and 699 then b_db[cur] := b_db[cur] + amt;
      else continue;                                                    -- 890 etc. are information only
      end if;
      txns := array_append(txns, jsonb_build_object(
        'n', n, 'date', as_of, 'amount', round(case when code < 400 then amt else -amt end, 2), 'acct', right(acct, 4),
        'acctName', '', 'desc', bai2_label(code), 'ref', bank_trim(f[i + 1]), 'ref2', bank_trim(f[i + 2]),
        'text', bank_trim(array_to_string(f[i + 3:nf], ',')), 'type', code::text, 'trc', ''));
      n := n + 1;
    when '49' then
      ctl := bai2_cents(f[2]);
      if abs(ctl - acct_total) > 0.005 then
        issues := array_append(issues, format('Account ending %s on %s: control total $%s doesn''t match its records ($%s).',
          right(coalesce(acct, ''), 4), as_of, to_char(ctl, 'FM999999999990.00'), to_char(acct_total, 'FM999999999990.00')));
      end if;
      grp_total := grp_total + ctl; acct := null;
    when '98' then
      ctl := bai2_cents(f[2]);
      if abs(ctl - grp_total) > 0.005 then issues := array_append(issues, format('Group %s: control total doesn''t match.', as_of)); end if;
      file_total := file_total + ctl;
    when '99' then
      ctl := bai2_cents(f[2]);
      if abs(ctl - file_total) > 0.005 then issues := array_append(issues, 'File control total doesn''t match.'); end if;
    else null;
    end case;
  end loop;
  if not exists (select 1 from unnest(recs) r where left(r, 2) = '99') then
    issues := array_append(issues, 'The file has no 99 trailer: it may be incomplete.');
  end if;

  -- 3. daily balances, and whether each account's day ties
  for k in 1 .. cardinality(b_acct) loop
    gap := case when b_ol[k] is not null and b_cl[k] is not null then round(b_ol[k] + b_cr[k] - b_db[k] - b_cl[k], 2) end;
    if abs(gap) >= 0.005 then
      issues := array_append(issues, format('Account ending %s on %s: opening %s + credits - debits doesn''t reach the closing balance %s (off by $%s).',
        b_acct[k], b_date[k], to_char(b_ol[k], 'FM999,999,999,990.00'), to_char(b_cl[k], 'FM999,999,999,990.00'), to_char(gap, 'FM999999999990.00')));
    end if;
    bals := array_append(bals, jsonb_build_object('acct', b_acct[k], 'date', b_date[k],
      'credits', round(b_cr[k], 2), 'debits', round(b_db[k], 2),
      'openingLedger', b_ol[k], 'closingLedger', b_cl[k], 'openingAvailable', b_oa[k], 'closingAvailable', b_ca[k],
      'ties', case when gap is not null then abs(gap) < 0.005 end, 'gap', gap));
  end loop;
  return jsonb_build_object('txns', to_jsonb(txns), 'balances', to_jsonb(bals), 'issues', to_jsonb(issues));
end $$;

-- ---------------------------------------------------------------------
-- The clerk: read one inbox file, sort it with Radar's rules, store it
-- ---------------------------------------------------------------------
create function public.bank_inbox_process(p_id uuid) returns jsonb
  language plpgsql security definer set search_path = public as $$
declare
  r public.bank_inbox; v_read jsonb; v_file uuid; v_first date; v_last date;
  v_n int; v_new int; v_skip int; v_uncat int; v_issues text[]; v_status text; v_msg text;
begin
  select * into r from bank_inbox where id = p_id for update;
  if not found then raise exception 'There is no inbox file %', p_id; end if;
  perform set_config('app.via', 'bank-inbox', true);

  v_read := bai2_read(r.content);
  v_n := jsonb_array_length(v_read -> 'txns');
  select min(d::date), max(d::date) into v_first, v_last from (
    select e ->> 'date' as d from jsonb_array_elements(v_read -> 'txns') e
    union all select e ->> 'date' from jsonb_array_elements(v_read -> 'balances') e) s;

  insert into bank_files (file_name, storage_path, sha256, row_count, first_date, last_date, format, uploaded_by)
  values (r.file_name, 'inbox/' || r.id, r.sha256, v_n, v_first, v_last, 'bai2', null)
  on conflict (sha256) do update set storage_path = coalesce(bank_files.storage_path, excluded.storage_path)
  returning id into v_file;

  -- Sort each transaction exactly as Radar's categorize() does, and fingerprint it exactly as cloudImportFile() does.
  with t as (
    select (e ->> 'n')::int as n, e ->> 'acct' as acct, e ->> 'date' as d, (e ->> 'amount')::numeric as amount,
           e ->> 'desc' as descr, e ->> 'ref' as ref, e ->> 'ref2' as ref2, e ->> 'text' as detail, e ->> 'type' as txn_type
      from jsonb_array_elements(v_read -> 'txns') e),
  x as (
    select t.*,
           bank_squash(concat_ws(' ', ref, descr, detail, txn_type)) as hay,
           (regexp_match(upper(concat_ws(' ', ref, descr, detail)), 'X{4,}([0-9]{4})\M'))[1] as other_acct,
           upper(concat_ws(' ', ref, descr, detail)) like '%TRANSFER%' as says_transfer,
           concat_ws('|', acct, d, round(amount, 2)::text, descr, ref, ref2, detail, txn_type, '') as k
      from t),
  y as (
    select x.*,
           -- a transfer to or from another account in this same file is money moving between our own accounts
           coalesce(other_acct is not null and says_transfer and other_acct <> acct
                    and other_acct in (select acct from t), false) as internal,
           row_number() over (partition by k order by n) as seq
      from x),
  z as (
    select y.*, ru.id as rule_id, ru.action as rule_action, ru.line_id as rule_line,
           encode(sha256(convert_to(y.k || '#' || y.seq, 'UTF8')), 'hex') as fingerprint,
           exists (select 1 from bank_transactions bt join bank_files bf on bf.id = bt.file_id
                    where bt.account_last4 = y.acct and bt.post_date = y.d::date and bf.format <> 'bai2') as overlap
      from y left join lateral (
        select ir.id, ir.action, ir.line_id from import_rules ir
         where not y.internal
           and (ir.action = 'ignore' or ir.line_id is not null)
           and (coalesce(ir.min_amount, 0) = 0 or abs(y.amount) >= ir.min_amount)
           and (ir.direction = 'any' or (ir.direction = 'in' and y.amount > 0) or (ir.direction = 'out' and y.amount < 0))
           and (coalesce(ir.account_last4, '') = '' or right(y.acct, 4) = ir.account_last4)
           and (ir.match_text = '' or strpos(y.hay, bank_squash(ir.match_text)) > 0
                or strpos(replace(y.hay, ' ', ''), replace(bank_squash(ir.match_text), ' ', '')) > 0)
         order by ir.priority limit 1) ru on true),
  ins as (
    insert into bank_transactions (file_id, fingerprint, account_last4, account_name, post_date, amount, description,
                                   reference, additional_reference, detail, txn_type, trc, line_id, ignored, categorized_by, rule_id)
    select v_file, fingerprint, acct, '', d::date, round(amount, 2), descr, ref, ref2, detail, txn_type, '',
           case when internal or rule_action = 'ignore' then null else rule_line end,
           internal or coalesce(rule_action = 'ignore', false),
           case when internal or rule_id is not null then 'rule' end,
           case when internal then null else rule_id end
      from z where not overlap
    on conflict (fingerprint) do nothing                  -- already on file: left exactly as it is
    returning line_id, ignored)
  select (select count(*) from z where overlap), count(*), count(*) filter (where line_id is null and not ignored)
    into v_skip, v_new, v_uncat from ins;

  -- daily balances, one row per account and day (the bank's latest file wins)
  insert into bank_balances (account_last4, account, as_of, opening_ledger, closing_ledger, opening_available, closing_available,
                             credits, debits, ties, file_id)
  select distinct on (b ->> 'acct', b ->> 'date')
         b ->> 'acct', '', (b ->> 'date')::date, (b ->> 'openingLedger')::numeric, (b ->> 'closingLedger')::numeric,
         (b ->> 'openingAvailable')::numeric, (b ->> 'closingAvailable')::numeric, (b ->> 'credits')::numeric,
         (b ->> 'debits')::numeric, (b ->> 'ties')::boolean, v_file
    from jsonb_array_elements(v_read -> 'balances') with ordinality as s(b, o)
   order by b ->> 'acct', b ->> 'date', o desc
  on conflict (account_last4, as_of) do update set opening_ledger = excluded.opening_ledger, closing_ledger = excluded.closing_ledger,
    opening_available = excluded.opening_available, closing_available = excluded.closing_available, credits = excluded.credits,
    debits = excluded.debits, ties = excluded.ties, file_id = excluded.file_id;

  v_issues := array(select jsonb_array_elements_text(v_read -> 'issues'));
  if jsonb_array_length(v_read -> 'balances') = 0 then
    v_issues := array_append(v_issues, 'The file has no accounts in it.');
  end if;
  v_status := case when cardinality(v_issues) > 0 then 'needs_attention' else 'imported' end;
  v_msg := array_to_string(v_issues, E'\n');
  update bank_inbox set status = v_status, message = v_msg, first_date = v_first, last_date = v_last,
         transactions = v_n, new_transactions = v_new, already_known = v_n - v_new - v_skip, skipped_overlap = v_skip,
         uncategorized = v_uncat, bank_file_id = v_file, processed_at = now()
   where id = p_id;
  return jsonb_build_object('status', v_status, 'message', v_msg, 'firstDate', v_first, 'lastDate', v_last,
                            'transactions', v_n, 'newTransactions', v_new, 'alreadyKnown', v_n - v_new - v_skip,
                            'skippedOverlap', v_skip, 'uncategorized', v_uncat);
end $$;

-- Process a file; if anything goes wrong, nothing from it is stored and the logbook says why.
create function public.bank_inbox_run(p_id uuid) returns jsonb
  language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  begin
    v := bank_inbox_process(p_id);
  exception when others then
    update bank_inbox set status = 'error', message = left(sqlerrm, 500), processed_at = now(), first_date = null, last_date = null,
           transactions = null, new_transactions = null, already_known = null, skipped_overlap = null, uncategorized = null,
           bank_file_id = null
     where id = p_id;
    v := jsonb_build_object('status', 'error', 'message', left(sqlerrm, 500));
  end;
  return jsonb_build_object('inboxId', p_id) || v;
end $$;

-- ---------------------------------------------------------------------
-- The mail slot
-- ---------------------------------------------------------------------
create function public.bank_inbox_drop(p_name text, p_content text) returns jsonb
  language plpgsql security definer set search_path = public as $$
declare v_content text; v_sha text; v_id uuid; v_old record;
begin
  if coalesce(p_content, '') = '' then raise exception 'The file is empty' using errcode = '22023'; end if;
  if octet_length(p_content) > 5000000 then
    raise exception 'The file is larger than 5 MB, which is far more than a daily bank file' using errcode = '22023';
  end if;
  -- the same text a browser reads from the file (a leading byte-order mark is dropped), so both get the same file fingerprint
  v_content := case when left(p_content, 1) = chr(65279) then substr(p_content, 2) else p_content end;
  v_sha := encode(sha256(convert_to(v_content, 'UTF8')), 'hex');
  insert into bank_inbox (file_name, content, sha256, bytes)
  values (left(regexp_replace(coalesce(nullif(bank_trim(p_name), ''), 'bank-file'), '[^A-Za-z0-9_. -]+', '_', 'g'), 200),
          v_content, v_sha, octet_length(v_content))
  on conflict (sha256) do nothing
  returning id into v_id;
  if v_id is null then
    select id, status into v_old from bank_inbox where sha256 = v_sha;
    return jsonb_build_object('inboxId', v_old.id, 'status', 'duplicate',
                              'message', 'This exact file was already received (' || v_old.status || ')');
  end if;
  return bank_inbox_run(v_id);
end $$;

-- An admin can run a file through again, e.g. after the reader has been fixed for something it couldn't read.
create function public.bank_inbox_reprocess(p_id uuid) returns jsonb
  language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Only Radar admins can reprocess inbox files' using errcode = '42501'; end if;
  return bank_inbox_run(p_id);
end $$;

-- ---------------------------------------------------------------------
-- For Radar: the logbook (no file contents), the week's bank activity, and saving its categories
-- ---------------------------------------------------------------------
create function public.bank_feed_status() returns jsonb
  language sql stable security definer set search_path = public as $$
  select case when public.is_member() then jsonb_build_object(
    'through', (select max(last_date) from bank_inbox where status in ('imported', 'needs_attention')),
    'files', coalesce((
      select jsonb_agg(jsonb_build_object('id', id, 'fileName', file_name, 'receivedAt', received_at, 'status', status,
                                          'message', message, 'firstDate', first_date, 'lastDate', last_date,
                                          'transactions', transactions, 'newTransactions', new_transactions,
                                          'uncategorized', uncategorized) order by received_at desc)
        from (select * from bank_inbox order by received_at desc limit 15) x), '[]'::jsonb))
  end
$$;

-- Every bank transaction on file for a range of days, whichever way it arrived (inbox, BAI2 or CSV dropped into Radar).
create function public.bank_activity(p_from date, p_to date) returns jsonb
  language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
    'through', greatest((select max(as_of) from bank_balances), (select max(post_date) from bank_transactions)),
    'txns', coalesce((
      select jsonb_agg(jsonb_build_object('fp', t.fingerprint, 'acct', t.account_last4, 'acctName', t.account_name,
                                          'date', t.post_date, 'amount', t.amount, 'desc', t.description, 'ref', t.reference,
                                          'ref2', t.additional_reference, 'text', t.detail, 'type', t.txn_type, 'trc', t.trc,
                                          'line', case when t.ignored then 'ignore' else coalesce(l.key, '') end,
                                          'manual', coalesce(t.categorized_by = 'manual', false),
                                          'rule', coalesce(t.rule_id::text, ''), 'file', f.file_name)
                       order by t.account_last4, t.post_date, f.uploaded_at, t.amount desc)
        from bank_transactions t join bank_files f on f.id = t.file_id left join forecast_lines l on l.id = t.line_id
       where t.post_date between p_from and p_to), '[]'::jsonb),
    'balances', coalesce((
      select jsonb_agg(jsonb_build_object('acct', account_last4, 'date', as_of, 'openingLedger', opening_ledger,
                                          'closingLedger', closing_ledger, 'credits', credits, 'debits', debits, 'ties', ties)
                       order by account_last4, as_of)
        from bank_balances where as_of between p_from and p_to), '[]'::jsonb))
$$;

-- The categories chosen when closing a week from the bank feed, saved onto the stored transactions.
create function public.sort_bank_transactions(p_items jsonb) returns integer
  language plpgsql security invoker set search_path = public as $$
declare n int;
begin
  if not public.can_edit() then raise exception 'Only Radar editors can sort bank transactions' using errcode = '42501'; end if;
  perform public.set_via('import');
  with incoming as (
    select t ->> 'fp' as fingerprint,
           case when coalesce(t ->> 'line', '') in ('', 'ignore') then null else line_id_of(t ->> 'line') end as line_id,
           coalesce(t ->> 'line', '') = 'ignore' as ignored,
           case when coalesce(t ->> 'line', '') = '' then null
                when coalesce((t ->> 'manual')::boolean, false) then 'manual' else 'rule' end as categorized_by,
           (select id from import_rules where id::text = t ->> 'rule') as rule_id
      from jsonb_array_elements(p_items) t)
  update bank_transactions b
     set line_id = i.line_id, ignored = i.ignored, categorized_by = i.categorized_by, rule_id = i.rule_id
    from incoming i
   where b.fingerprint = i.fingerprint
     and (b.line_id, b.ignored, b.categorized_by, b.rule_id) is distinct from (i.line_id, i.ignored, i.categorized_by, i.rule_id);
  get diagnostics n = row_count;
  return n;
end $$;

-- For the hub's alerts (a late or unreadable file): the logbook without file contents or transaction descriptions.
create view reporting.bank_feed as
  select received_at, file_name, status, message, first_date, last_date, transactions, new_transactions, already_known,
         skipped_overlap, uncategorized, processed_at
    from public.bank_inbox;
grant select on reporting.bank_feed to radar_readonly, radar_hub;

-- ---------------------------------------------------------------------
-- Who can call what
-- ---------------------------------------------------------------------
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'bank_courier') then
    create role bank_courier nologin;   -- the admin turns on login + password when the bank feed is connected
  end if;
end $$;
grant usage on schema public to bank_courier;

revoke all on function public.bank_trim(text), public.bank_squash(text), public.bai2_label(integer), public.bai2_cents(text),
  public.bai2_funds_skip(text[], integer), public.bai2_read(text), public.bank_inbox_process(uuid), public.bank_inbox_run(uuid),
  public.bank_inbox_drop(text, text), public.bank_inbox_reprocess(uuid), public.bank_feed_status(),
  public.bank_activity(date, date), public.sort_bank_transactions(jsonb)
  from public, anon, authenticated;
grant execute on function public.bank_inbox_drop(text, text) to bank_courier;
grant execute on function public.bank_inbox_reprocess(uuid), public.bank_feed_status(), public.bank_activity(date, date),
  public.sort_bank_transactions(jsonb) to authenticated;
