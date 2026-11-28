alter table public.outbound_sms enable row level security;
revoke all on table public.outbound_sms from public, anon, authenticated;
grant select, update on table public.outbound_sms to service_role;

create or replace function public.queue_auth_sms(event jsonb)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  recipient text := event #>> '{user,phone}';
  otp text := event #>> '{sms,otp}';
begin
  if recipient is null
    or recipient !~ '^\+[1-9][0-9]{1,14}$'
    or otp is null
    or otp !~ '^[0-9]{4,10}$'
  then
    raise exception 'Invalid phone OTP event';
  end if;

  insert into public.outbound_sms (phone, message, status)
  values (
    recipient,
    format('Your FASBEC verification code is %s. Do not share this code.', otp),
    'pending'
  );
end;
$$;

alter function public.queue_auth_sms(jsonb) owner to postgres;

revoke all on function public.queue_auth_sms(jsonb)
  from public, anon, authenticated;
grant execute on function public.queue_auth_sms(jsonb)
  to supabase_auth_admin;
