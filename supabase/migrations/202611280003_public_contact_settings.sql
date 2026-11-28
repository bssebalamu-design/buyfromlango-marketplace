create table if not exists public.app_settings (
  key text primary key,
  value text
);

alter table public.app_settings enable row level security;
revoke all on table public.app_settings from public, anon, authenticated;
grant select on table public.app_settings to anon, authenticated;

drop policy if exists "public can read app contact settings"
  on public.app_settings;
create policy "public can read app contact settings"
  on public.app_settings for select to anon, authenticated
  using (true);

insert into public.app_settings (key, value)
values
  ('sms_gateway_number', '+256773896818'),
  ('support_phone', null),
  ('sms_registration_command', 'REGISTER'),
  ('sms_marketplace_command', 'BUYFROMLANGO'),
  ('sms_product_details_command', 'CHECK ORDERS'),
  (
    'sms_guide_intro',
    'Use a phone that can send SMS. Type a command exactly as shown and send it to the marketplace gateway.'
  ),
  (
    'sms_guide_step_one',
    'Open your phone''s Messages app and start a new text message.'
  ),
  (
    'sms_guide_step_two',
    'Enter the SMS gateway number, type one of the commands below, and send the message.'
  ),
  (
    'sms_guide_step_three',
    'Read the reply and follow its prompts. Standard SMS charges may apply.'
  ),
  (
    'sms_registration_help',
    'Start the account registration process. Follow the SMS prompts to complete registration.'
  ),
  (
    'sms_marketplace_help',
    'Request marketplace services and follow the instructions in the reply.'
  ),
  (
    'sms_product_details_help',
    'Send this command to request order or product information.'
  ),
  (
    'sms_guide_notice',
    'SMS availability and response options depend on the marketplace gateway. Standard SMS charges may apply.'
  )
on conflict (key) do nothing;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
    and not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'app_settings'
    ) then
    alter publication supabase_realtime add table public.app_settings;
  end if;
end
$$;
