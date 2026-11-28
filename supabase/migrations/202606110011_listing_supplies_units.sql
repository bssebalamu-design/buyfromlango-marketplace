alter table public.products
  add column if not exists unit text;

update public.products
set unit = 'KG'
where unit is null or btrim(unit) = '';

alter table public.products
  alter column unit set default 'KG',
  alter column unit set not null;

alter table public.bulk_demands
  add column if not exists unit text;

update public.bulk_demands
set unit = 'KG'
where unit is null or btrim(unit) = '';

alter table public.bulk_demands
  alter column unit set default 'KG',
  alter column unit set not null;
