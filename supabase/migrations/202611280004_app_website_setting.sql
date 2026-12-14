insert into public.app_settings (key, value)
values (
  'app_website_url',
  'https://www.buyfromlango.fasbecuganda.org'
)
on conflict (key) do update
set value = excluded.value;
