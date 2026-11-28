alter table public.products
  add column if not exists view_count bigint not null default 0;

create table if not exists public.product_price_history (
  id uuid primary key default gen_random_uuid(),
  product_id uuid references public.products (id) on delete cascade,
  product_name text not null,
  price numeric not null,
  recorded_at timestamptz not null default now()
);

create index if not exists product_price_history_name_time_idx
  on public.product_price_history (lower(product_name), recorded_at);

alter table public.product_price_history enable row level security;

drop policy if exists "price history is public" on public.product_price_history;
create policy "price history is public"
  on public.product_price_history for select
  using (true);

create or replace function public.record_product_price()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT'
    or (tg_op = 'UPDATE' and old.price_per_kg is distinct from new.price_per_kg) then
    insert into public.product_price_history (
      product_id,
      product_name,
      price,
      recorded_at
    ) values (
      new.id,
      coalesce(nullif(trim(new.name), ''), 'Unknown'),
      coalesce(new.price_per_kg, 0),
      now()
    );
  end if;
  return new;
end;
$$;

drop trigger if exists products_record_price_history on public.products;
create trigger products_record_price_history
  after insert or update of price_per_kg on public.products
  for each row execute function public.record_product_price();

create or replace function public.record_listing_view(p_listing_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.products
  set view_count = coalesce(view_count, 0) + 1
  where id = p_listing_id
    and status = 'available';
end;
$$;

revoke all on function public.record_listing_view(uuid) from public, anon;
grant execute on function public.record_listing_view(uuid) to anon, authenticated;

grant select on table public.product_price_history to anon, authenticated;
