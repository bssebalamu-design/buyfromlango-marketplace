alter table public.app_settings
  add column if not exists updated_at timestamptz not null default now();

create or replace function public.touch_app_settings_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists app_settings_set_updated_at on public.app_settings;
create trigger app_settings_set_updated_at
  before update on public.app_settings
  for each row execute function public.touch_app_settings_updated_at();

insert into public.app_settings (key, value)
values
  (
    'android_guide_intro',
    'Answers to common questions about using the Buy From Lango Android app.'
  ),
  ('android_faq_01_question', 'How do I create an account?'),
  (
    'android_faq_01_answer',
    'Choose SMS registration on the sign-in screen. Complete registration by SMS, then sign in using your registered phone number and PIN.'
  ),
  ('android_faq_02_question', 'How do I find products?'),
  (
    'android_faq_02_answer',
    'Open the Market tab to browse listings. Search by product, seller, or location, and use the sort and filter controls to narrow results.'
  ),
  ('android_faq_03_question', 'How do I post a listing?'),
  (
    'android_faq_03_answer',
    'Open the Post tab, add product details, quantity, price type, price, and location, then confirm the marketplace guidelines and publish.'
  ),
  ('android_faq_04_question', 'How do I contact a buyer or seller?'),
  (
    'android_faq_04_answer',
    'Open a listing and start an in-app chat. You can call the seller only when they have chosen to share their phone number.'
  ),
  ('android_faq_05_question', 'How can I trade safely?'),
  (
    'android_faq_05_answer',
    'Confirm price and quantity directly, inspect goods, meet in a public place, and avoid sending advance payments to people you do not know.'
  ),
  ('sms_faq_01_question', 'How do I send an SMS request?'),
  (
    'sms_faq_01_answer',
    'Create a text message, send it to {sms_gateway_number}, and follow the instructions in the reply. Standard SMS charges may apply.'
  ),
  ('sms_faq_02_question', 'How do I register by SMS?'),
  (
    'sms_faq_02_answer',
    'Text {sms_registration_command} to {sms_gateway_number}. Follow the prompts to complete registration.'
  ),
  ('sms_faq_03_question', 'How do I access marketplace services?'),
  (
    'sms_faq_03_answer',
    'Text {sms_marketplace_command} to {sms_gateway_number} and follow the instructions in the reply.'
  ),
  ('sms_faq_04_question', 'How do I check orders or product information?'),
  (
    'sms_faq_04_answer',
    'Text {sms_product_details_command} to {sms_gateway_number}. Follow the prompts in the response.'
  ),
  ('sms_faq_05_question', 'Can I use the marketplace without internet?'),
  (
    'sms_faq_05_answer',
    'Yes. Use the SMS commands above from a phone that can send text messages. SMS features and replies depend on gateway availability, and standard charges may apply.'
  )
on conflict (key) do nothing;
