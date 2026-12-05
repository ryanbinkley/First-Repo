-- Bank inbox tests. Run after test_security.sql (it reuses its test people), with:
--   psql -v bai2=/abs/path/sample.bai2 -v expected=/abs/path/expected.json -f test_bank_inbox.sql
-- expected.json is what the browser makes of the same file (bai2_parity.js); leave it '' to skip that comparison.
-- Each block raises an exception (and stops the run) if a rule is broken.
\set ON_ERROR_STOP on
set client_min_messages = warning;

create or replace function pg_temp.act_as(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', (select id from auth.users where email = who), 'email', who)::text, false);
  perform set_config('request.headers', '{"x-radar-via":"radar"}', false);
end $$;

select pg_read_file(:'bai2') as content \gset
select case when :'expected' = '' then '' else pg_read_file(:'expected') end as expected \gset
select set_config('test.expected', :'expected', false) \g /dev/null

-- 1. The courier login can't see or change anything ---------------------------------------------
do $$ begin
  if exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname in ('public', 'reporting', 'auth', 'storage') and c.relkind in ('r', 'v', 'm', 'p')
                and has_table_privilege('bank_courier', c.oid, 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE')) then
    raise exception 'FAIL: the courier has rights on a table or view';
  end if;
end $$;
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
set session authorization bank_courier;   -- as the courier login itself (no Radar user signed in)
do $$ begin
  begin perform 1 from public.bank_transactions; raise exception 'FAIL: courier reads bank transactions'; exception when insufficient_privilege then null; end;
  begin perform 1 from public.bank_inbox; raise exception 'FAIL: courier reads the inbox'; exception when insufficient_privilege then null; end;
  begin perform 1 from public.settings; raise exception 'FAIL: courier reads settings'; exception when insufficient_privilege then null; end;
  begin perform 1 from reporting.bank_feed; raise exception 'FAIL: courier reads reporting'; exception when insufficient_privilege then null; end;
  begin perform public.bank_feed_status(); raise exception 'FAIL: courier reads the logbook'; exception when insufficient_privilege then null; end;
  begin perform public.bank_activity('2020-01-01', '2030-01-01'); raise exception 'FAIL: courier reads activity'; exception when insufficient_privilege then null; end;
  begin perform public.bank_inbox_reprocess(gen_random_uuid()); raise exception 'FAIL: courier reprocesses'; exception when insufficient_privilege then null; end;
  begin perform public.bank_inbox_run(gen_random_uuid()); raise exception 'FAIL: courier runs the clerk'; exception when insufficient_privilege then null; end;
  begin perform public.bank_inbox_process(gen_random_uuid()); raise exception 'FAIL: courier runs the clerk'; exception when insufficient_privilege then null; end;
  begin perform public.bai2_read('01,'); raise exception 'FAIL: courier runs the reader'; exception when insufficient_privilege then null; end;
  begin perform public.sort_bank_transactions('[]'); raise exception 'FAIL: courier sorts'; exception when insufficient_privilege then null; end;
  begin perform public.import_bank_file('{}', '[]'); raise exception 'FAIL: courier imports'; exception when insufficient_privilege then null; end;
  begin perform public.save_radar('[]'); raise exception 'FAIL: courier changed the forecast'; exception when insufficient_privilege then null; end;
  begin if public.radar_state() is not null then raise exception 'FAIL: courier reads radar_state'; end if;
  exception when insufficient_privilege then null; end;
end $$;
reset session authorization;
-- ...and nobody else can use the mail slot
select pg_temp.act_as('admin@example.com'); set role authenticated;
do $$ begin
  begin perform public.bank_inbox_drop('x.bai2', '01,'); raise exception 'FAIL: a user dropped a file'; exception when insufficient_privilege then null; end;
end $$;
reset role;
set role radar_hub;
do $$ begin
  begin perform public.bank_inbox_drop('x.bai2', '01,'); raise exception 'FAIL: the hub dropped a file'; exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 2. The courier drops the day's file: it's read, sorted and stored --------------------------------
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
set session authorization bank_courier;   -- as the courier login itself (no Radar user signed in)
select public.bank_inbox_drop('sample.bai2', :'content') as drop1 \gset
reset session authorization;
select set_config('test.drop1', :'drop1', false) \g /dev/null
do $$ declare r jsonb := current_setting('test.drop1')::jsonb; i public.bank_inbox; begin
  if r ->> 'status' <> 'imported' then raise exception 'FAIL: sample file not imported: %', r; end if;
  select * into i from public.bank_inbox where id = (r ->> 'inboxId')::uuid;
  if i.transactions <> 8 or i.new_transactions <> 8 or i.already_known <> 0 or i.first_date <> '2026-12-02' or i.last_date <> '2026-12-03'
    then raise exception 'FAIL: inbox counts %', row_to_json(i); end if;
  if i.content not like '01,SAMPLEBANK%' or i.received_by <> 'bank_courier' then raise exception 'FAIL: original not kept as received'; end if;
  if (select count(*) from public.bank_transactions where file_id = i.bank_file_id) <> 8 then raise exception 'FAIL: transactions not stored'; end if;
  if exists (select 1 from public.bank_transactions where account_last4 !~ '^[0-9]{4}$') then raise exception 'FAIL: more than the last four digits kept'; end if;
  if (select count(*) from public.bank_balances where file_id = i.bank_file_id and ties) <> 4 then raise exception 'FAIL: daily balances'; end if;
  if (select format from public.bank_files where id = i.bank_file_id) <> 'bai2' then raise exception 'FAIL: file format'; end if;
  -- the two transfers between our own accounts are set aside, as Radar does
  if (select count(*) from public.bank_transactions where file_id = i.bank_file_id and ignored and categorized_by = 'rule' and rule_id is null) <> 2
    then raise exception 'FAIL: internal transfers not ignored'; end if;
  -- the audit trail says it came from the bank inbox
  if not exists (select 1 from public.change_log where table_name = 'bank_files' and action = 'insert'
                   and via = 'bank-inbox' and user_email = 'bank_courier' and row_key ->> 'id' = i.bank_file_id::text)
    then raise exception 'FAIL: inbox import not in the change log'; end if;
  if exists (select 1 from public.change_log where table_name = 'bank_inbox') then raise exception 'FAIL: original copied into the change log'; end if;
end $$;

-- 3. Exactly what the browser would have stored: same transactions, categories and fingerprints -----
do $$ declare e jsonb := nullif(current_setting('test.expected'), '')::jsonb; n int; begin
  if e is null then raise notice 'browser comparison skipped (no node)'; return; end if;
  if (select sha256 from public.bank_inbox where file_name = 'sample.bai2') <> e ->> 'sha256' then raise exception 'FAIL: file fingerprint differs from the browser'; end if;
  if jsonb_array_length(e -> 'txns') <> 8 then raise exception 'FAIL: browser read % transactions', jsonb_array_length(e -> 'txns'); end if;
  select count(*) into n from jsonb_array_elements(e -> 'txns') x
   where not exists (
     select 1 from public.bank_transactions t left join public.forecast_lines l on l.id = t.line_id
      where t.fingerprint = x ->> 'fp' and t.account_last4 = x ->> 'acct' and t.post_date = (x ->> 'date')::date
        and t.amount = (x ->> 'amount')::numeric and t.description = x ->> 'desc' and t.reference = x ->> 'ref'
        and t.additional_reference = x ->> 'ref2' and t.detail = x ->> 'text' and t.txn_type = x ->> 'type'
        and (case when t.ignored then 'ignore' else coalesce(l.key, '') end) = x ->> 'line'
        and coalesce(t.rule_id::text, '') = x ->> 'rule');
  if n > 0 then raise exception 'FAIL: % transaction(s) differ from the browser''s reading', n; end if;
  select count(*) into n from jsonb_array_elements(e -> 'balances') b
   where not exists (select 1 from public.bank_balances x where x.account_last4 = b ->> 'acct' and x.as_of = (b ->> 'date')::date
                        and x.opening_ledger is not distinct from (b ->> 'openingLedger')::numeric
                        and x.closing_ledger is not distinct from (b ->> 'closingLedger')::numeric
                        and x.opening_available is not distinct from (b ->> 'openingAvailable')::numeric
                        and x.closing_available is not distinct from (b ->> 'closingAvailable')::numeric
                        and x.credits = (b ->> 'credits')::numeric and x.debits = (b ->> 'debits')::numeric
                        and x.ties is not distinct from (b ->> 'ties')::boolean);
  if n > 0 then raise exception 'FAIL: % balance(s) differ from the browser''s reading', n; end if;
  if (e ->> 'issues')::int <> 0 then raise exception 'FAIL: the browser found issues in the sample file'; end if;
end $$;

-- 4. Never counted twice: the same file again, a re-sent copy, or the same file dropped into Radar by hand
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
set session authorization bank_courier;   -- as the courier login itself (no Radar user signed in)
select public.bank_inbox_drop('sample-again.bai2', :'content') ->> 'status' as again \gset
select public.bank_inbox_drop('sample-resent.bai2', replace(:'content', '261203,0700', '261203,0800')) as resent \gset
reset session authorization;
select set_config('test.again', :'again', false), set_config('test.resent', :'resent', false) \g /dev/null
do $$ declare r jsonb := current_setting('test.resent')::jsonb; begin
  if current_setting('test.again') <> 'duplicate' then raise exception 'FAIL: same file stored twice'; end if;
  if r ->> 'status' <> 'imported' or (r ->> 'newTransactions')::int <> 0 or (r ->> 'alreadyKnown')::int <> 8
    then raise exception 'FAIL: re-sent copy counted again: %', r; end if;
  if (select count(*) from public.bank_transactions where post_date between '2026-12-02' and '2026-12-03') <> 8
    then raise exception 'FAIL: duplicates stored'; end if;
end $$;
select pg_temp.act_as('editor@example.com'); set role authenticated;
do $$ declare e jsonb := nullif(current_setting('test.expected'), '')::jsonb; r jsonb; begin
  if e is null then return; end if;
  r := public.import_bank_file(jsonb_build_object('name', 'sample.bai2', 'path', 'x/sample.bai2', 'sha256', e ->> 'sha256',
         'firstDate', '2026-12-02', 'lastDate', '2026-12-03', 'format', 'bai2', 'balances', e -> 'balances'),
       (select jsonb_agg(x || '{"trc":"","manual":false}') from jsonb_array_elements(e -> 'txns') x));
  if (r ->> 'newTransactions')::int <> 0 or (r ->> 'recategorized')::int <> 0
    then raise exception 'FAIL: the same file dropped into Radar was counted again: %', r; end if;
end $$;
reset role;

-- 5. Problems are logged, not lost ---------------------------------------------------------------
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
set session authorization bank_courier;   -- as the courier login itself (no Radar user signed in)
select public.bank_inbox_drop('letter.txt', 'Dear customer, this is not a bank file') as bad1 \gset
select public.bank_inbox_drop('badamount.bai2', E'01,SAMPLEBANK,ADNTEST,261205,0700,1,,,2/\n02,ADNTEST,SAMPLEBANK,1,261204,2359,USD,2/\n03,9990001111,USD,010,1,,/\n16,475,12A45,Z,1,,X/\n') as bad2 \gset
select public.bank_inbox_drop('truncated.bai2', E'01,SAMPLEBANK,ADNTEST,261212,0700,1,,,2/\n02,ADNTEST,SAMPLEBANK,1,261211,2359,USD,2/\n03,9990001111,USD,010,39647655,,,015,39637655,,/\n16,475,10000,Z,90031,1003,CHECK 1003/\n') as trunc \gset
reset session authorization;
select set_config('test.bad1', :'bad1', false), set_config('test.bad2', :'bad2', false), set_config('test.trunc', :'trunc', false) \g /dev/null
do $$ declare b1 jsonb := current_setting('test.bad1'); b2 jsonb := current_setting('test.bad2'); tr jsonb := current_setting('test.trunc'); begin
  if b1 ->> 'status' <> 'error' or b1 ->> 'message' not like '%doesn''t look like a BAI2 file%' then raise exception 'FAIL: non-BAI2 file: %', b1; end if;
  if b2 ->> 'status' <> 'error' or b2 ->> 'message' not like '%bad amount%' then raise exception 'FAIL: bad amount: %', b2; end if;
  if exists (select 1 from public.bank_transactions where post_date = '2026-12-04') then raise exception 'FAIL: part of a failed file was stored'; end if;
  if (select count(*) from public.bank_inbox where status = 'error') <> 2 then raise exception 'FAIL: errors not in the logbook'; end if;
  if tr ->> 'status' <> 'needs_attention' or tr ->> 'message' not like '%no 99 trailer%' or (tr ->> 'newTransactions')::int <> 1
    then raise exception 'FAIL: truncated file: %', tr; end if;
end $$;

-- 6. A day already loaded from the CSV isn't counted twice ----------------------------------------
select pg_temp.act_as('editor@example.com'); set role authenticated;
select public.import_bank_file('{"name":"activity.csv","sha256":"csv-1210","firstDate":"2026-12-10","lastDate":"2026-12-10","format":"csv"}',
  '[{"fp":"csv-1210-a","acct":"1111","date":"2026-12-10","amount":-100,"desc":"CHECK 1002","line":"ap"}]') \g /dev/null
reset role;
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
set session authorization bank_courier;   -- as the courier login itself (no Radar user signed in)
select public.bank_inbox_drop('overlap.bai2', E'01,SAMPLEBANK,ADNTEST,261211,0700,1,,,2/\n02,ADNTEST,SAMPLEBANK,1,261210,2359,USD,2/\n03,9990001111,USD,010,39657655,,,015,39647655,,/\n16,475,10000,Z,90021,1002,CHECK 1002/\n49,79315310,3/\n98,79315310,1,5/\n99,79315310,1,7/\n') as ov \gset
reset session authorization;
select set_config('test.ov', :'ov', false) \g /dev/null
do $$ declare r jsonb := current_setting('test.ov'); begin
  if r ->> 'status' <> 'imported' or (r ->> 'skippedOverlap')::int <> 1 or (r ->> 'newTransactions')::int <> 0 then raise exception 'FAIL: CSV overlap: %', r; end if;
  if (select count(*) from public.bank_transactions where post_date = '2026-12-10') <> 1 then raise exception 'FAIL: CSV day counted twice'; end if;
end $$;

-- 7. Who sees what: originals are admins-only; members see the logbook and the week's activity ------
select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ declare s jsonb := public.bank_feed_status(); a jsonb := public.bank_activity('2026-11-28', '2026-12-04'); begin
  if (select count(*) from public.bank_inbox) <> 0 then raise exception 'FAIL: viewer reads original files'; end if;
  if jsonb_array_length(s -> 'files') <> 6 or s::text like '%SAMPLEBANK%' or s ->> 'through' <> '2026-12-11'
    then raise exception 'FAIL: viewer logbook %', s; end if;
  if jsonb_array_length(a -> 'txns') <> 8 or jsonb_array_length(a -> 'balances') <> 4 then raise exception 'FAIL: viewer activity'; end if;
  begin perform public.sort_bank_transactions('[]'); raise exception 'FAIL: viewer sorted'; exception when insufficient_privilege then null; end;
  begin perform public.bank_inbox_reprocess((select id from public.bank_inbox limit 1)); raise exception 'FAIL: viewer reprocessed';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.act_as('stranger@example.com'); set role authenticated;
do $$ begin
  if public.bank_feed_status() is not null then raise exception 'FAIL: non-member reads the logbook'; end if;
  if jsonb_array_length(public.bank_activity('2026-11-28', '2026-12-04') -> 'txns') <> 0 then raise exception 'FAIL: non-member reads activity'; end if;
end $$;
reset role;
select pg_temp.act_as('admin@example.com'); set role authenticated;
do $$ begin
  if (select count(*) from public.bank_inbox) <> 6 then raise exception 'FAIL: admin cannot read original files'; end if;
end $$;
reset role;
set role radar_hub;
do $$ begin
  if (select count(*) from reporting.bank_feed where status = 'error') <> 2 then raise exception 'FAIL: hub cannot see the logbook'; end if;
  begin perform 1 from public.bank_inbox; raise exception 'FAIL: hub reads original files'; exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 8. Closing the week from the feed saves its categories; the inbox never overrides them -----------
select pg_temp.act_as('editor@example.com'); set role authenticated;
do $$ declare fp text; n int; begin
  select t.fingerprint into fp from public.bank_transactions t where t.description = 'PREAUTHORIZED ACH CREDIT' and t.post_date = '2026-12-02';
  n := public.sort_bank_transactions(jsonb_build_array(jsonb_build_object('fp', fp, 'line', 'other_in', 'manual', true, 'rule', '')));
  if n <> 1 then raise exception 'FAIL: sort saved % rows', n; end if;
  n := public.sort_bank_transactions(jsonb_build_array(jsonb_build_object('fp', fp, 'line', 'other_in', 'manual', true, 'rule', '')));
  if n <> 0 then raise exception 'FAIL: unchanged sort rewrote rows'; end if;
  if not exists (select 1 from public.change_log where table_name = 'bank_transactions' and action = 'update'
                   and user_email = 'editor@example.com' and changed ? 'line_id') then raise exception 'FAIL: sort not logged'; end if;
  begin perform public.sort_bank_transactions(jsonb_build_array(jsonb_build_object('fp', fp, 'line', 'no_such_line')));
        raise exception 'FAIL: unknown line accepted';
  exception when others then if sqlerrm like 'FAIL%' then raise; end if; end;
end $$;
reset role;
select pg_temp.act_as('admin@example.com'); set role authenticated;
do $$ declare r jsonb; begin
  r := public.bank_inbox_reprocess((select id from public.bank_inbox where file_name = 'sample.bai2'));
  if r ->> 'status' <> 'imported' or (r ->> 'alreadyKnown')::int <> 8 then raise exception 'FAIL: reprocess %', r; end if;
  if (select l.key from public.bank_transactions t join public.forecast_lines l on l.id = t.line_id
       where t.description = 'PREAUTHORIZED ACH CREDIT' and t.post_date = '2026-12-02') <> 'other_in'
    then raise exception 'FAIL: the inbox overrode a category chosen by hand'; end if;
end $$;
reset role;

select 'ALL BANK INBOX TESTS PASSED' as result;
