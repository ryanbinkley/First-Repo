-- Radar sends the weekly update itself, from its own address (radar@adn.com) through Gmail.
--
-- How it fits together:
--   * A Radar admin clicks "Connect" in Settings. The Edge Function `gmail-connect` makes a one-time link (7 days).
--     Whoever has the radar@adn.com login opens it, signs in to Google and clicks Allow. Google hands the function
--     a refresh token, which is kept here, in a private schema.
--   * "Send" in the Publish dialog calls the Edge Function `radar-send`. It checks the person may publish and that
--     every recipient is a Radar user or on the email list, then sends through Gmail and logs the send.
--
-- The refresh token never leaves the database owner's connection (the one the Edge Functions use): the private schema
-- has no grants, so people in Radar, the API and the hub can't read it. Radar itself only sees whether sending is
-- connected (email_sender_status). Google's client ID and secret are Edge Function secrets, not stored here.

create schema radar_private;
revoke all on schema radar_private from public;
comment on schema radar_private is 'Server-only data (the Gmail refresh token). No grants: only the database owner, used by the Edge Functions, can read it.';

create table radar_private.mail_sender (
  id                  smallint primary key default 1 check (id = 1),   -- one sending address
  email               text not null,
  refresh_token       text,                                            -- null once Google refused it: needs connecting again
  scope               text not null default '',
  connected_by        uuid,
  connected_by_email  text not null default '',
  connected_at        timestamptz not null default now(),
  problem             text                                             -- why sending stopped, in plain words
);

create table radar_private.mail_connect_links (
  state       text primary key,                  -- the one-time code in the Google link
  started_by  uuid not null,
  started_at  timestamptz not null default now(),
  expires_at  timestamptz not null,
  used_at     timestamptz
);

-- Every send (and failed attempt): who, to whom, when. Editors and admins can read it; only the server writes it.
create table public.email_sends (
  id             uuid primary key default gen_random_uuid(),
  as_of          date,
  sent_by        uuid,
  sent_by_email  text not null default '',
  sender         text not null default '',
  recipients     text[] not null,
  subject        text not null default '',
  gmail_id       text,                           -- Gmail's id for the sent message
  error          text,                           -- null = sent
  sent_at        timestamptz not null default now()
);
create index on public.email_sends (sent_at desc);
comment on table public.email_sends is 'Weekly updates Radar sent from its own address (and failed attempts). Written only by the radar-send Edge Function.';
alter table public.email_sends enable row level security;
create policy read on public.email_sends for select to authenticated using (public.can_edit());
grant select on public.email_sends to authenticated;
create trigger email_sends_append_only before update or delete on public.email_sends
  for each row execute function public.forbid_change();

-- A change_log entry for connecting/disconnecting, without the token
create function radar_private.log_sender(p_by uuid, p_action text, p_email text) returns void
  language sql security definer set search_path = public as $$
  insert into public.change_log (user_id, user_email, via, table_name, action, row_key, new_row)
  values (p_by, (select email from public.members where user_id = p_by), 'radar', 'mail_sender', p_action,
          jsonb_build_object('id', 1), jsonb_build_object('email', p_email));
$$;

-- ---- called by the gmail-connect Edge Function ----
-- Start: a Radar admin asks for a link. Returns the one-time code to put in it.
create function radar_private.mail_start(p_user uuid) returns text
  language plpgsql security definer set search_path = public as $$
declare v text;
begin
  if not exists (select 1 from public.members where user_id = p_user and role = 'admin') then
    raise exception 'Only a Radar admin can connect the sending address' using errcode = '42501';
  end if;
  delete from radar_private.mail_connect_links where expires_at < now() - interval '1 day';
  v := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  insert into radar_private.mail_connect_links (state, started_by, expires_at) values (v, p_user, now() + interval '7 days');
  return v;
end $$;

-- Google sent the person back: check the code (p_use = false) or use it up (true). Returns the admin who started it.
create function radar_private.mail_take(p_state text, p_use boolean default true) returns uuid
  language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  if p_use then
    update radar_private.mail_connect_links set used_at = now()
     where state = p_state and used_at is null and expires_at > now()
    returning started_by into v;
  else
    select started_by into v from radar_private.mail_connect_links where state = p_state and used_at is null and expires_at > now();
  end if;
  if v is null then
    raise exception 'This link has expired or was already used. Make a new one in Radar: Settings, Email.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.members where user_id = v and role = 'admin') then
    raise exception 'The person who made this link is no longer a Radar admin.' using errcode = '42501';
  end if;
  return v;
end $$;

-- Keep the refresh token (replaces any earlier connection).
create function radar_private.mail_save(p_by uuid, p_email text, p_refresh_token text, p_scope text) returns void
  language plpgsql security definer set search_path = public as $$
begin
  if coalesce(p_refresh_token, '') = '' or coalesce(p_email, '') = '' then
    raise exception 'Missing email or token' using errcode = '22023';
  end if;
  insert into radar_private.mail_sender (id, email, refresh_token, scope, connected_by, connected_by_email, connected_at, problem)
  values (1, lower(p_email), p_refresh_token, coalesce(p_scope, ''), p_by, coalesce((select email from public.members where user_id = p_by), ''), now(), null)
  on conflict (id) do update set email = excluded.email, refresh_token = excluded.refresh_token, scope = excluded.scope,
    connected_by = excluded.connected_by, connected_by_email = excluded.connected_by_email, connected_at = excluded.connected_at, problem = null;
  perform radar_private.log_sender(p_by, 'insert', lower(p_email));
end $$;

-- ---- called by the radar-send Edge Function ----
-- May this person send to these addresses? Returns the sending address and token if so.
create function radar_private.mail_for_send(p_user uuid, p_to text[])
  returns table (sender text, refresh_token text, sent_by_email text)
  language plpgsql security definer set search_path = public as $$
declare v_unknown text[]; v_by text;
begin
  select m.email into v_by from public.members m where m.user_id = p_user and m.role in ('editor', 'admin');
  if v_by is null then raise exception 'Only Radar editors and admins can send the update' using errcode = '42501'; end if;
  if coalesce(cardinality(p_to), 0) = 0 then raise exception 'Pick at least one person to send to' using errcode = '22023'; end if;
  if cardinality(p_to) > 100 then raise exception 'Too many recipients (100 at most)' using errcode = '22023'; end if;
  select array_agg(t order by t) into v_unknown from (
    select distinct lower(trim(x)) as t from unnest(p_to) x
    except select lower(email) from public.members
    except select email from public.email_recipients) u;
  if v_unknown is not null then
    raise exception 'Not a Radar user or on the email list: %', array_to_string(v_unknown, ', ') using errcode = '22023';
  end if;
  if (select count(*) from public.email_sends where sent_at > now() - interval '1 hour' and error is null) >= 10 then
    raise exception 'Radar has already sent 10 emails in the last hour. Please try again later.' using errcode = '54000';
  end if;
  if not exists (select 1 from radar_private.mail_sender s where s.refresh_token is not null) then
    raise exception 'Sending from Radar''s address isn''t connected. An admin can connect it in Settings, Email.' using errcode = '55000';
  end if;
  return query select s.email, s.refresh_token, v_by from radar_private.mail_sender s where s.id = 1;
end $$;

create function radar_private.mail_log(p_user uuid, p_by_email text, p_sender text, p_to text[], p_subject text,
                                       p_as_of date, p_gmail_id text, p_error text) returns void
  language sql security definer set search_path = public as $$
  insert into public.email_sends (sent_by, sent_by_email, sender, recipients, subject, as_of, gmail_id, error)
  values (p_user, coalesce(p_by_email, ''), coalesce(p_sender, ''), coalesce(p_to, '{}'), left(coalesce(p_subject, ''), 300), p_as_of, p_gmail_id, left(p_error, 500));
$$;

-- Google refused the token (access removed, password reset, ...): stop using it until someone connects again.
create function radar_private.mail_broken(p_problem text) returns void
  language sql security definer set search_path = public as $$
  update radar_private.mail_sender set refresh_token = null, problem = left(coalesce(p_problem, 'Google refused the connection'), 300) where id = 1;
$$;

revoke all on all functions in schema radar_private from public, anon, authenticated, service_role;
revoke all on all tables in schema radar_private from public, anon, authenticated, service_role;

-- ---- for Radar (signed-in people) ----
-- Is sending connected? Never returns the token.
create function public.email_sender_status() returns jsonb
  language plpgsql stable security definer set search_path = public as $$
declare r radar_private.mail_sender;
begin
  if not public.is_member() then raise exception 'Members only' using errcode = '42501'; end if;
  select * into r from radar_private.mail_sender where id = 1;
  if r.id is null then return jsonb_build_object('connected', false); end if;
  return jsonb_build_object('connected', r.refresh_token is not null, 'email', r.email, 'connectedAt', r.connected_at,
                            'connectedBy', r.connected_by_email, 'problem', r.problem);
end $$;

-- An admin stops Radar sending from its address (forgets the token).
create function public.email_sender_disconnect() returns void
  language plpgsql security definer set search_path = public as $$
declare v text;
begin
  if not public.is_admin() then raise exception 'Only a Radar admin can disconnect the sending address' using errcode = '42501'; end if;
  delete from radar_private.mail_sender where id = 1 returning email into v;
  if v is not null then perform radar_private.log_sender(auth.uid(), 'delete', v); end if;
end $$;

revoke all on function public.email_sender_status(), public.email_sender_disconnect() from public, anon;
grant execute on function public.email_sender_status(), public.email_sender_disconnect() to authenticated;
