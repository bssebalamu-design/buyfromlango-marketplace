alter table public.bulk_demands
  add column if not exists description text not null default '',
  add column if not exists buyer_name text,
  add column if not exists buyer_address text;
