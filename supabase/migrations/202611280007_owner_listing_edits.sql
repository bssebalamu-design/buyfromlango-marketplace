alter table public.products enable row level security;

grant select on table public.products to anon, authenticated;
grant insert, update on table public.products to authenticated;

drop policy if exists "available listings are public" on public.products;
create policy "available listings are public"
  on public.products for select to anon, authenticated
  using (status = 'available');

drop policy if exists "owners can read their listings" on public.products;
create policy "owners can read their listings"
  on public.products for select to authenticated
  using (
    farmer_id = auth.uid()
    or (
      nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      ) is not null
      and nullif(
        regexp_replace(coalesce(auth.jwt() ->> 'phone', ''), '[^0-9]', '', 'g'),
        ''
      ) = nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      )
    )
  );

drop policy if exists "authenticated users can create their listings"
  on public.products;
create policy "authenticated users can create their listings"
  on public.products for insert to authenticated
  with check (farmer_id = auth.uid());

drop policy if exists "owners can update their listings" on public.products;
create policy "owners can update their listings"
  on public.products for update to authenticated
  using (
    farmer_id = auth.uid()
    or (
      nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      ) is not null
      and nullif(
        regexp_replace(coalesce(auth.jwt() ->> 'phone', ''), '[^0-9]', '', 'g'),
        ''
      ) = nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      )
    )
  )
  with check (
    farmer_id = auth.uid()
    or (
      nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      ) is not null
      and nullif(
        regexp_replace(coalesce(auth.jwt() ->> 'phone', ''), '[^0-9]', '', 'g'),
        ''
      ) = nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      )
    )
  );

drop policy if exists "listing updates require owner identity"
  on public.products;
create policy "listing updates require owner identity"
  on public.products as restrictive for update to authenticated
  using (
    farmer_id = auth.uid()
    or (
      nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      ) is not null
      and nullif(
        regexp_replace(coalesce(auth.jwt() ->> 'phone', ''), '[^0-9]', '', 'g'),
        ''
      ) = nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      )
    )
  )
  with check (
    farmer_id = auth.uid()
    or (
      nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      ) is not null
      and nullif(
        regexp_replace(coalesce(auth.jwt() ->> 'phone', ''), '[^0-9]', '', 'g'),
        ''
      ) = nullif(
        regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g'),
        ''
      )
    )
  );
