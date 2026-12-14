create table if not exists public.marketplace_requests (
  id uuid primary key default gen_random_uuid(),
  listing_id text not null,
  listing_title text not null,
  listing_category text not null,
  request_type text not null check (request_type in ('offer', 'order')),
  buyer_id uuid not null references auth.users (id) on delete cascade,
  seller_id uuid not null references auth.users (id) on delete cascade,
  unit_price numeric(12, 2) not null check (unit_price >= 0),
  quantity numeric(12, 3),
  unit text not null,
  message text check (message is null or length(trim(message)) <= 1000),
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined', 'cancelled', 'completed')),
  created_at timestamptz not null default now(),
  check (
    (request_type = 'offer' and quantity is null and unit_price > 0)
    or (request_type = 'order' and quantity is not null and quantity > 0)
  ),
  check (request_type = 'order' or status <> 'completed'),
  check (buyer_id <> seller_id)
);

create index if not exists marketplace_requests_buyer_created_idx
  on public.marketplace_requests (buyer_id, created_at desc);
create index if not exists marketplace_requests_seller_created_idx
  on public.marketplace_requests (seller_id, created_at desc);
create unique index if not exists marketplace_requests_one_pending_per_type_idx
  on public.marketplace_requests (buyer_id, listing_id, request_type)
  where status = 'pending';

alter table public.marketplace_requests enable row level security;
revoke all on table public.marketplace_requests from public, anon, authenticated;
grant select on table public.marketplace_requests to authenticated;
grant update (status) on table public.marketplace_requests to authenticated;

create policy "participants can read marketplace requests"
  on public.marketplace_requests for select to authenticated
  using (buyer_id = auth.uid() or seller_id = auth.uid());

create policy "sellers can respond to pending marketplace requests"
  on public.marketplace_requests for update to authenticated
  using (seller_id = auth.uid() and status = 'pending')
  with check (
    seller_id = auth.uid()
    and status in ('accepted', 'declined')
  );

create policy "buyers can cancel pending marketplace requests"
  on public.marketplace_requests for update to authenticated
  using (buyer_id = auth.uid() and status = 'pending')
  with check (buyer_id = auth.uid() and status = 'cancelled');

create policy "participants can complete accepted orders"
  on public.marketplace_requests for update to authenticated
  using (
    request_type = 'order'
    and status = 'accepted'
    and (buyer_id = auth.uid() or seller_id = auth.uid())
  )
  with check (
    request_type = 'order'
    and status = 'completed'
    and (buyer_id = auth.uid() or seller_id = auth.uid())
  );

create or replace function public.create_marketplace_request(
  p_listing_id text,
  p_request_type text,
  p_amount numeric default null,
  p_quantity numeric default null,
  p_message text default null
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_buyer_id uuid := auth.uid();
  v_seller_id uuid;
  v_listing_title text;
  v_listing_category text;
  v_unit text;
  v_listing_price numeric;
  v_unit_price numeric;
  v_quantity numeric;
  v_request_id uuid;
begin
  if v_buyer_id is null then
    raise exception 'Sign in is required to send an offer or order';
  end if;
  if p_request_type is null or p_request_type not in ('offer', 'order') then
    raise exception 'Choose an offer or order';
  end if;
  if length(trim(coalesce(p_message, ''))) > 1000 then
    raise exception 'Message must be 1000 characters or fewer';
  end if;

  select
    coalesce(p.farmer_id, u.user_id),
    p.name,
    coalesce(nullif(trim(p.category), ''), 'Other'),
    coalesce(nullif(trim(p.unit), ''), 'Unit'),
    coalesce(p.price_per_kg, 0)
  into v_seller_id, v_listing_title, v_listing_category, v_unit, v_listing_price
  from public.products p
  left join public.users u
    on p.farmer_id is null
    and nullif(regexp_replace(coalesce(p.farmer_phone, ''), '[^0-9]', '', 'g'), '') is not null
    and regexp_replace(coalesce(p.farmer_phone, ''), '[^0-9]', '', 'g')
      = regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')
  where p.id::text = p_listing_id
    and p.status = 'available'
  limit 1;

  if not found or v_seller_id is null then
    raise exception 'This listing is not available for orders or offers';
  end if;
  if v_seller_id = v_buyer_id then
    raise exception 'You cannot send an offer or order for your own listing';
  end if;
  if exists (
    select 1
    from public.marketplace_requests r
    where r.listing_id = p_listing_id
      and r.request_type = p_request_type
      and r.buyer_id = v_buyer_id
      and r.status = 'pending'
  ) then
    raise exception 'You already have a pending request of this type for this listing';
  end if;

  if p_request_type = 'offer' then
    if p_amount is null or p_amount <= 0 then
      raise exception 'Offer amount must be greater than zero';
    end if;
    v_unit_price := p_amount;
    v_quantity := null;
  else
    if p_quantity is null or p_quantity <= 0 then
      raise exception 'Order quantity must be greater than zero';
    end if;
    v_unit_price := v_listing_price;
    v_quantity := p_quantity;
  end if;

  insert into public.marketplace_requests (
    listing_id,
    listing_title,
    listing_category,
    request_type,
    buyer_id,
    seller_id,
    unit_price,
    quantity,
    unit,
    message
  )
  values (
    p_listing_id,
    v_listing_title,
    v_listing_category,
    p_request_type,
    v_buyer_id,
    v_seller_id,
    v_unit_price,
    v_quantity,
    v_unit,
    nullif(trim(coalesce(p_message, '')), '')
  )
  returning id into v_request_id;

  return v_request_id;
end;
$$;

alter function public.create_marketplace_request(text, text, numeric, numeric, text)
  owner to postgres;
revoke all on function public.create_marketplace_request(text, text, numeric, numeric, text)
  from public, anon, authenticated;
grant execute on function public.create_marketplace_request(text, text, numeric, numeric, text)
  to authenticated;
