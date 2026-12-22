create role anon; create role authenticated;
create schema extensions; create extension pgcrypto schema extensions;
create schema vault; create table vault.secrets (name text, secret text);
create view vault.decrypted_secrets as select name, secret as decrypted_secret from vault.secrets;
create function vault.create_secret(s text, n text) returns void language sql as 'insert into vault.secrets values (n, s)';
create schema net; create function net.http_post(url text, headers jsonb, timeout_milliseconds int) returns bigint language sql as 'select 1::bigint';
create schema cron; create function cron.schedule(a text, b text, c text) returns bigint language sql as 'select 1::bigint';
