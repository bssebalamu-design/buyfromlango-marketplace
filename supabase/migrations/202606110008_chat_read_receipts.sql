alter table public.chat_inbox_settings
  add column if not exists last_read_at timestamptz;
