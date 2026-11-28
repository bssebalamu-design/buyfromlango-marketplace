alter table public.products
  add column if not exists description text,
  add column if not exists category text default 'Crops',
  add column if not exists farmer_phone text;
