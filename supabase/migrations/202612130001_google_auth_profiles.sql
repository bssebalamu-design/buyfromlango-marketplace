do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'users'
      and column_name = 'pin'
  ) then
    alter table public.users alter column pin type text using pin::text;
  end if;
end
$$;

create unique index if not exists users_normalized_phone_uidx
  on public.users (regexp_replace(phone, '[^0-9]', '', 'g'))
  where phone is not null;

create table if not exists public.pin_login_attempts (
  phone text primary key,
  attempts integer not null default 0,
  window_started_at timestamptz not null default now(),
  locked_until timestamptz
);

revoke all on table public.pin_login_attempts from public, anon, authenticated;
grant all on table public.pin_login_attempts to service_role;

create or replace function public.consume_pin_login_attempt(p_phone text)
returns boolean
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  attempt_state public.pin_login_attempts%rowtype;
begin
  insert into public.pin_login_attempts (
    phone,
    attempts,
    window_started_at,
    locked_until
  )
  values (p_phone, 1, now(), null)
  on conflict (phone) do update
  set attempts = case
        when public.pin_login_attempts.window_started_at < now() - interval '15 minutes'
          or (public.pin_login_attempts.locked_until is not null
              and public.pin_login_attempts.locked_until <= now())
          then 1
        when public.pin_login_attempts.locked_until > now()
          then public.pin_login_attempts.attempts
        else public.pin_login_attempts.attempts + 1
      end,
      window_started_at = case
        when public.pin_login_attempts.window_started_at < now() - interval '15 minutes'
          or (public.pin_login_attempts.locked_until is not null
              and public.pin_login_attempts.locked_until <= now())
          then now()
        else public.pin_login_attempts.window_started_at
      end,
      locked_until = case
        when public.pin_login_attempts.window_started_at < now() - interval '15 minutes'
          or (public.pin_login_attempts.locked_until is not null
              and public.pin_login_attempts.locked_until <= now())
          then null
        when public.pin_login_attempts.locked_until > now()
          then public.pin_login_attempts.locked_until
        when public.pin_login_attempts.attempts + 1 >= 6
          then now() + interval '15 minutes'
        else null
      end;

  select * into attempt_state
  from public.pin_login_attempts
  where phone = p_phone;

  return attempt_state.attempts <= 5
    and (attempt_state.locked_until is null or attempt_state.locked_until <= now());
end;
$$;

alter function public.consume_pin_login_attempt(text) owner to postgres;
revoke all on function public.consume_pin_login_attempt(text)
  from public, anon, authenticated;
grant execute on function public.consume_pin_login_attempt(text) to service_role;

create or replace function public.reset_pin_login_attempt(p_phone text)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
  delete from public.pin_login_attempts
  where phone = p_phone;
end;
$$;

alter function public.reset_pin_login_attempt(text) owner to postgres;
revoke all on function public.reset_pin_login_attempt(text)
  from public, anon, authenticated;
grant execute on function public.reset_pin_login_attempt(text) to service_role;
