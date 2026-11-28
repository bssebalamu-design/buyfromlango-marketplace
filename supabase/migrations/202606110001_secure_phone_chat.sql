create table if not exists public.chat_conversations (
  id uuid primary key default gen_random_uuid(),
  product_id text not null,
  listing_title text not null,
  created_by uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  last_message_text text not null default '',
  last_message_kind text not null default 'text',
  last_message_at timestamptz not null default now()
);

create table if not exists public.chat_conversation_keys (
  conversation_id uuid primary key
    references public.chat_conversations (id) on delete cascade,
  product_id text not null,
  buyer_phone text not null,
  seller_phone text not null,
  unique (product_id, buyer_phone, seller_phone),
  check (buyer_phone <> seller_phone)
);

create index if not exists chat_conversation_keys_buyer_phone_idx
  on public.chat_conversation_keys (buyer_phone);
create index if not exists chat_conversation_keys_seller_phone_idx
  on public.chat_conversation_keys (seller_phone);

create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.chat_conversations (id) on delete cascade,
  sender_user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  body text not null default '',
  kind text not null default 'text'
    check (kind in ('text', 'photo', 'video', 'video_note', 'audio', 'audio_note')),
  storage_path text,
  reply_text text,
  reaction text,
  created_at timestamptz not null default now(),
  check (length(body) <= 4000),
  check (
    (kind = 'text' and storage_path is null)
    or (kind <> 'text' and storage_path is not null)
  )
);

create index if not exists chat_messages_conversation_created_idx
  on public.chat_messages (conversation_id, created_at);

create table if not exists public.chat_inbox_settings (
  user_id uuid not null references auth.users (id) on delete cascade,
  conversation_id uuid not null references public.chat_conversations (id) on delete cascade,
  archived boolean not null default false,
  hidden boolean not null default false,
  tag text,
  updated_at timestamptz not null default now(),
  primary key (user_id, conversation_id),
  check (tag is null or length(tag) <= 24)
);

alter table public.chat_conversations enable row level security;
alter table public.chat_conversation_keys enable row level security;
alter table public.chat_messages enable row level security;
alter table public.chat_inbox_settings enable row level security;

create or replace function public.is_chat_participant(p_conversation_id text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select auth.uid() is not null
    and auth.jwt() ->> 'phone' is not null
    and exists (
      select 1
      from public.chat_conversation_keys k
      where k.conversation_id::text = p_conversation_id
        and (auth.jwt() ->> 'phone') in (k.buyer_phone, k.seller_phone)
    );
$$;

revoke all on function public.is_chat_participant(text)
  from public, anon, authenticated;
grant execute on function public.is_chat_participant(text) to authenticated;

create policy "participants can read conversations"
  on public.chat_conversations for select to authenticated
  using (public.is_chat_participant(id::text));

create policy "participants can read messages"
  on public.chat_messages for select to authenticated
  using (
    public.is_chat_participant(conversation_id::text)
  );

create policy "participants can send messages as themselves"
  on public.chat_messages for insert to authenticated
  with check (
    sender_user_id = auth.uid()
    and public.is_chat_participant(conversation_id::text)
  );

create policy "senders can delete their own messages"
  on public.chat_messages for delete to authenticated
  using (
    sender_user_id = auth.uid()
    and public.is_chat_participant(conversation_id::text)
  );

create policy "users can read their own inbox settings"
  on public.chat_inbox_settings for select to authenticated
  using (user_id = auth.uid());

create policy "users can create their own inbox settings"
  on public.chat_inbox_settings for insert to authenticated
  with check (
    user_id = auth.uid()
    and public.is_chat_participant(conversation_id::text)
  );

create policy "users can update their own inbox settings"
  on public.chat_inbox_settings for update to authenticated
  using (user_id = auth.uid())
  with check (
    user_id = auth.uid()
    and public.is_chat_participant(conversation_id::text)
  );

create or replace function public.open_product_chat(p_product_id text)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $$
declare
  v_buyer_phone text := auth.jwt() ->> 'phone';
  v_seller_phone text;
  v_listing_title text;
  v_conversation_id uuid;
  v_existing_conversation_id uuid;
begin
  if auth.uid() is null or v_buyer_phone is null or length(v_buyer_phone) < 8 then
    raise exception 'A verified phone session is required';
  end if;

  select
    regexp_replace(coalesce(p.farmer_phone, ''), '[^0-9+]', '', 'g'),
    coalesce(nullif(trim(p.name), ''), 'Marketplace listing')
  into v_seller_phone, v_listing_title
  from public.products p
  where p.id::text = p_product_id;

  if not found or v_seller_phone is null or length(v_seller_phone) < 8 then
    raise exception 'The listing or seller phone number is unavailable';
  end if;

  if v_buyer_phone = v_seller_phone then
    raise exception 'You cannot start a conversation with your own listing';
  end if;

  insert into public.chat_conversations (product_id, listing_title, created_by)
  values (p_product_id, v_listing_title, auth.uid())
  returning id into v_conversation_id;

  insert into public.chat_conversation_keys (
    conversation_id,
    product_id,
    buyer_phone,
    seller_phone
  )
  values (
    v_conversation_id,
    p_product_id,
    v_buyer_phone,
    v_seller_phone
  )
  on conflict (product_id, buyer_phone, seller_phone) do nothing;

  select k.conversation_id
  into v_existing_conversation_id
  from public.chat_conversation_keys k
  where k.product_id = p_product_id
    and k.buyer_phone = v_buyer_phone
    and k.seller_phone = v_seller_phone;

  if v_existing_conversation_id <> v_conversation_id then
    delete from public.chat_conversations where id = v_conversation_id;
    v_conversation_id := v_existing_conversation_id;
  end if;

  return v_conversation_id;
end;
$$;

revoke all on function public.open_product_chat(text)
  from public, anon, authenticated;
grant execute on function public.open_product_chat(text) to authenticated;

create or replace function public.set_chat_reaction(
  p_message_id uuid,
  p_reaction text
)
returns void
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'A verified session is required';
  end if;
  if p_reaction is not null and length(p_reaction) > 16 then
    raise exception 'Reaction is too long';
  end if;

  update public.chat_messages m
  set reaction = nullif(p_reaction, '')
  where m.id = p_message_id
    and public.is_chat_participant(m.conversation_id::text);

  if not found then
    raise exception 'Message not found or access denied';
  end if;
end;
$$;

revoke all on function public.set_chat_reaction(uuid, text)
  from public, anon, authenticated;
grant execute on function public.set_chat_reaction(uuid, text) to authenticated;

create or replace function public.update_chat_last_message()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $$
begin
  update public.chat_conversations
  set last_message_text = case
        when new.kind = 'text' then left(new.body, 200)
        else initcap(replace(new.kind, '_', ' '))
      end,
      last_message_kind = new.kind,
      last_message_at = new.created_at
  where id = new.conversation_id;
  return new;
end;
$$;

create trigger chat_messages_update_conversation
  after insert on public.chat_messages
  for each row execute function public.update_chat_last_message();

insert into storage.buckets (id, name, public, file_size_limit)
values ('chat-media', 'chat-media', false, 26214400)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit;

create policy "participants can upload chat media"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat-media'
    and public.is_chat_participant((storage.foldername(name))[1])
  );

create policy "participants can read chat media"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'chat-media'
    and public.is_chat_participant((storage.foldername(name))[1])
  );

create policy "uploaders can delete their own chat media"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'chat-media'
    and owner_id = auth.uid()::text
    and public.is_chat_participant((storage.foldername(name))[1])
  );

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'chat_conversations'
    ) then
      alter publication supabase_realtime add table public.chat_conversations;
    end if;
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'chat_messages'
    ) then
      alter publication supabase_realtime add table public.chat_messages;
    end if;
  end if;
end
$$;

revoke all on table public.chat_conversations from public, anon, authenticated;
revoke all on table public.chat_conversation_keys from public, anon, authenticated;
revoke all on table public.chat_messages from public, anon, authenticated;
revoke all on table public.chat_inbox_settings from public, anon, authenticated;
grant select (
  id,
  product_id,
  listing_title,
  created_at,
  last_message_text,
  last_message_kind,
  last_message_at
) on public.chat_conversations to authenticated;
grant select, insert, delete on table public.chat_messages to authenticated;
grant select, insert, update on table public.chat_inbox_settings to authenticated;
