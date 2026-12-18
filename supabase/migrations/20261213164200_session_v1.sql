create table public.session_responses (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.devotional_sessions(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  prompt_key text not null,
  content text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (session_id, prompt_key)
);

alter table public.devotional_sessions
  add constraint devotional_sessions_owner_type_date_unique
  unique (owner_id, session_type, session_date);

alter table public.session_responses enable row level security;

create policy "users own session responses"
  on public.session_responses
  for all using (owner_id = auth.uid())
  with check (owner_id = auth.uid());

create index session_responses_owner_idx
  on public.session_responses(owner_id, updated_at desc);
