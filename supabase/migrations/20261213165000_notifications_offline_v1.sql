create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null,
  safe_title text,
  safe_body text,
  scheduled_at timestamptz,
  sent_at timestamptz,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  token text not null,
  platform text not null,
  last_seen_at timestamptz not null default now(),
  unique (user_id, token)
);

alter table public.notifications enable row level security;
alter table public.device_tokens enable row level security;

create policy "users own notifications"
  on public.notifications
  for all using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "users own device tokens"
  on public.device_tokens
  for all using (user_id = auth.uid())
  with check (user_id = auth.uid());

create index notifications_user_idx
  on public.notifications(user_id, scheduled_at, read_at);
create index device_tokens_user_idx
  on public.device_tokens(user_id, last_seen_at desc);
