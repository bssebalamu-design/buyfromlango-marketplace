create table if not exists public.product_comments (
  id uuid primary key default gen_random_uuid(),
  product_id text not null,
  parent_comment_id uuid references public.product_comments (id) on delete cascade,
  author_name text not null check (length(trim(author_name)) between 1 and 80),
  body text not null check (length(trim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);

create table if not exists public.product_comment_authors (
  comment_id uuid primary key
    references public.product_comments (id) on delete cascade,
  author_user_id uuid not null references auth.users (id) on delete cascade,
  author_phone text not null
);

create index if not exists product_comments_listing_created_idx
  on public.product_comments (product_id, created_at desc);
create index if not exists product_comments_parent_created_idx
  on public.product_comments (parent_comment_id, created_at desc);

alter table public.product_comments enable row level security;
alter table public.product_comment_authors enable row level security;

create policy "listing comments are public to read"
  on public.product_comments for select to anon, authenticated
  using (true);

create or replace function public.post_listing_comment(
  p_product_id text,
  p_parent_comment_id uuid,
  p_author_name text,
  p_body text
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $$
declare
  v_author_phone text := auth.jwt() ->> 'phone';
  v_seller_phone text;
  v_comment_id uuid;
begin
  if auth.uid() is null or v_author_phone is null then
    raise exception 'Verified phone sign-in is required to comment';
  end if;
  if length(trim(coalesce(p_author_name, ''))) not between 1 and 80 then
    raise exception 'Display name must be between 1 and 80 characters';
  end if;
  if length(trim(coalesce(p_body, ''))) not between 1 and 1000 then
    raise exception 'Comment must be between 1 and 1000 characters';
  end if;

  select regexp_replace(coalesce(p.farmer_phone, ''), '[^0-9+]', '', 'g')
  into v_seller_phone
  from public.products p
  where p.id::text = p_product_id;

  if not found or v_seller_phone is null or length(v_seller_phone) < 8 then
    raise exception 'The listing or seller phone number is unavailable';
  end if;

  if p_parent_comment_id is null then
    if v_author_phone = v_seller_phone then
      raise exception 'Listing owners must reply to a viewer comment';
    end if;
  else
    if v_author_phone <> v_seller_phone then
      raise exception 'Only the listing owner can reply to comments';
    end if;
    if not exists (
      select 1
      from public.product_comments parent
      where parent.id = p_parent_comment_id
        and parent.product_id = p_product_id
        and parent.parent_comment_id is null
    ) then
      raise exception 'Replies must reference a top-level comment on this listing';
    end if;
  end if;

  insert into public.product_comments (
    product_id,
    parent_comment_id,
    author_name,
    body
  )
  values (
    p_product_id,
    p_parent_comment_id,
    trim(p_author_name),
    trim(p_body)
  )
  returning id into v_comment_id;

  insert into public.product_comment_authors (
    comment_id,
    author_user_id,
    author_phone
  )
  values (v_comment_id, auth.uid(), v_author_phone);

  return v_comment_id;
end;
$$;

revoke all on function public.post_listing_comment(text, uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.post_listing_comment(text, uuid, text, text)
  to authenticated;

revoke all on table public.product_comments from public, anon, authenticated;
grant select on table public.product_comments to anon, authenticated;
revoke all on table public.product_comment_authors
  from public, anon, authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
    and not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'product_comments'
    ) then
    alter publication supabase_realtime add table public.product_comments;
  end if;
end
$$;
