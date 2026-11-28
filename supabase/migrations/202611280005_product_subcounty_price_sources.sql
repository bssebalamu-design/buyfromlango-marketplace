alter table public.products
  add column if not exists subcounty text not null default 'Unknown',
  add column if not exists price_source text not null default 'Farmgate';

alter table public.product_price_history
  add column if not exists price_source text not null default 'Farmgate';

update public.products
set
  subcounty = coalesce(nullif(btrim(subcounty), ''), 'Unknown'),
  price_source = case lower(btrim(price_source))
    when 'wholesale' then 'Wholesale'
    when 'retail' then 'Retail'
    else 'Farmgate'
  end;

update public.product_price_history
set price_source = case lower(btrim(price_source))
  when 'wholesale' then 'Wholesale'
  when 'retail' then 'Retail'
  else 'Farmgate'
end;

alter table public.products
  alter column subcounty set default 'Unknown',
  alter column subcounty set not null,
  alter column price_source set default 'Farmgate',
  alter column price_source set not null;

alter table public.product_price_history
  alter column price_source set default 'Farmgate',
  alter column price_source set not null;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'products_price_source_check'
      and conrelid = 'public.products'::regclass
  ) then
    alter table public.products
      add constraint products_price_source_check
      check (price_source in ('Farmgate', 'Wholesale', 'Retail'));
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'product_price_history_price_source_check'
      and conrelid = 'public.product_price_history'::regclass
  ) then
    alter table public.product_price_history
      add constraint product_price_history_price_source_check
      check (price_source in ('Farmgate', 'Wholesale', 'Retail'));
  end if;
end
$$;

create or replace function public.record_product_price()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'UPDATE' then
    if old.price_per_kg is not distinct from new.price_per_kg
      and old.price_source is not distinct from new.price_source then
      return new;
    end if;
  end if;

  insert into public.product_price_history (
    product_id,
    product_name,
    price,
    price_source,
    recorded_at
  ) values (
    new.id,
    coalesce(nullif(trim(new.name), ''), 'Unknown'),
    coalesce(new.price_per_kg, 0),
    new.price_source,
    now()
  );
  return new;
end;
$$;

drop trigger if exists products_record_price_history on public.products;
create trigger products_record_price_history
  after insert or update of price_per_kg, price_source on public.products
  for each row execute function public.record_product_price();
