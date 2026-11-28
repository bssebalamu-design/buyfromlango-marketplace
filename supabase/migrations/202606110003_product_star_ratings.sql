create table if not exists public.product_ratings (
  id uuid primary key default gen_random_uuid(),
  product_id text not null,
  author_user_id uuid not null references auth.users (id) on delete cascade,
  author_phone text not null,
  stars smallint not null check (stars between 1 and 5),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (product_id, author_user_id)
);

create index if not exists product_ratings_listing_idx
  on public.product_ratings (product_id);

alter table public.product_ratings enable row level security;

create or replace function public.submit_product_rating(
  p_product_id text,
  p_stars smallint
)
returns void
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $$
declare
  v_author_phone text := auth.jwt() ->> 'phone';
  v_seller_phone text;
begin
  if auth.uid() is null or v_author_phone is null then
    raise exception 'Verified phone sign-in is required to rate a listing';
  end if;
  if p_stars is null or p_stars < 1 or p_stars > 5 then
    raise exception 'A rating must be between 1 and 5 stars';
  end if;

  select regexp_replace(coalesce(p.farmer_phone, ''), '[^0-9+]', '', 'g')
  into v_seller_phone
  from public.products p
  where p.id::text = p_product_id;

  if not found or v_seller_phone is null or length(v_seller_phone) < 8 then
    raise exception 'The listing or seller phone number is unavailable';
  end if;
  if v_author_phone = v_seller_phone then
    raise exception 'Listing owners cannot rate their own listing';
  end if;

  insert into public.product_ratings (
    product_id,
    author_user_id,
    author_phone,
    stars
  )
  values (p_product_id, auth.uid(), v_author_phone, p_stars)
  on conflict (product_id, author_user_id)
  do update set
    stars = excluded.stars,
    updated_at = now();
end;
$$;

create or replace function public.product_rating_summary(p_product_id text)
returns table (
  average_rating numeric,
  rating_count bigint,
  my_rating smallint
)
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    coalesce(avg(r.stars), 0)::numeric,
    count(*)::bigint,
    max(r.stars) filter (where r.author_user_id = auth.uid())
  from public.product_ratings r
  where r.product_id = p_product_id;
$$;

revoke all on function public.submit_product_rating(text, smallint)
  from public, anon, authenticated;
grant execute on function public.submit_product_rating(text, smallint)
  to authenticated;
revoke all on function public.product_rating_summary(text)
  from public;
grant execute on function public.product_rating_summary(text)
  to anon, authenticated;

revoke all on table public.product_ratings from public, anon, authenticated;
