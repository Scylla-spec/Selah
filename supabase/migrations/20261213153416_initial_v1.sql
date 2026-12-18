create extension if not exists pgcrypto;

create type public.record_visibility as enum ('private', 'shared');
create type public.prayer_status as enum ('ongoing', 'still_trusting', 'answered', 'archived');
create type public.session_type as enum ('morning', 'evening');
create type public.space_type as enum ('personal', 'partnership');
create type public.invitation_status as enum ('pending', 'accepted', 'declined', 'revoked', 'expired');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  timezone text not null default 'UTC',
  bible_translation_id uuid,
  onboarding_completed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_preferences (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  theme text not null default 'system',
  locale text not null default 'en',
  morning_reminder_enabled boolean not null default false,
  morning_reminder_time time,
  evening_reminder_enabled boolean not null default false,
  evening_reminder_time time,
  notifications_enabled boolean not null default true,
  quiet_hours jsonb not null default '{}'::jsonb
);

create table public.spiritual_spaces (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  space_type public.space_type not null,
  created_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.space_members (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spiritual_spaces(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member',
  status text not null default 'active',
  joined_at timestamptz not null default now(),
  unique(space_id, user_id)
);

create table public.space_invitations (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spiritual_spaces(id) on delete cascade,
  invited_by uuid not null references public.profiles(id),
  recipient_email text not null,
  recipient_id uuid references public.profiles(id),
  token_hash text not null unique,
  status public.invitation_status not null default 'pending',
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  accepted_at timestamptz
);

create table public.prayer_requests (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  space_id uuid references public.spiritual_spaces(id),
  title text not null,
  description text,
  category text,
  status public.prayer_status not null default 'ongoing',
  visibility public.record_visibility not null default 'private',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  archived_at timestamptz,
  constraint prayer_shared_has_space check (
    (visibility = 'private' and space_id is null)
    or (visibility = 'shared' and space_id is not null)
  )
);

create table public.testimonies (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  space_id uuid references public.spiritual_spaces(id),
  title text not null,
  story text not null,
  category text,
  experience_date date,
  reflection text,
  visibility public.record_visibility not null default 'private',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.testimony_prayers (
  testimony_id uuid not null references public.testimonies(id) on delete cascade,
  prayer_request_id uuid not null references public.prayer_requests(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (testimony_id, prayer_request_id)
);

create table public.reflections (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  space_id uuid references public.spiritual_spaces(id),
  content text not null,
  visibility public.record_visibility not null default 'private',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.gratitude_entries (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  space_id uuid references public.spiritual_spaces(id),
  entry text not null,
  visibility public.record_visibility not null default 'private',
  created_at timestamptz not null default now()
);

create table public.devotionals (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text unique,
  introduction text,
  biblical_context text,
  explanation text,
  practical_application text,
  prayer_focus text,
  publication_date date,
  status text not null default 'draft',
  created_by uuid references public.profiles(id),
  reviewed_by uuid references public.profiles(id),
  published_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.devotional_sessions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  devotional_id uuid references public.devotionals(id),
  session_type public.session_type not null,
  session_date date not null,
  status text not null default 'in_progress',
  started_at timestamptz not null default now(),
  completed_at timestamptz
);

alter table public.profiles enable row level security;
alter table public.user_preferences enable row level security;
alter table public.spiritual_spaces enable row level security;
alter table public.space_members enable row level security;
alter table public.space_invitations enable row level security;
alter table public.prayer_requests enable row level security;
alter table public.testimonies enable row level security;
alter table public.testimony_prayers enable row level security;
alter table public.reflections enable row level security;
alter table public.gratitude_entries enable row level security;
alter table public.devotionals enable row level security;
alter table public.devotional_sessions enable row level security;

create policy "profiles own record" on public.profiles
  for all using (id = auth.uid()) with check (id = auth.uid());

create policy "preferences own record" on public.user_preferences
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "member reads spiritual space" on public.spiritual_spaces
  for select using (exists (
    select 1 from public.space_members m
    where m.space_id = id and m.user_id = auth.uid() and m.status = 'active'
  ));

create policy "member reads active membership" on public.space_members
  for select using (exists (
    select 1 from public.space_members own
    where own.space_id = space_id and own.user_id = auth.uid() and own.status = 'active'
  ));

create policy "creator creates spiritual space" on public.spiritual_spaces
  for insert with check (created_by = auth.uid());

create policy "member updates active membership" on public.space_members
  for update using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "inviter creates invitation" on public.space_invitations
  for insert with check (invited_by = auth.uid());

create policy "recipient updates invitation" on public.space_invitations
  for update using (
    recipient_id = auth.uid()
    or recipient_email = (select email from auth.users where id = auth.uid())
  ) with check (
    recipient_id = auth.uid()
    or recipient_email = (select email from auth.users where id = auth.uid())
  );

create policy "owner reads own invitations" on public.space_invitations
  for select using (
    invited_by = auth.uid()
    or recipient_id = auth.uid()
  );

create policy "users own prayer rows" on public.prayer_requests
  for all using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and exists (
        select 1 from public.space_members m
        where m.space_id = space_id and m.user_id = auth.uid() and m.status = 'active'
      )
    )
  ) with check (owner_id = auth.uid());

create policy "users own testimony rows" on public.testimonies
  for all using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and exists (
        select 1 from public.space_members m
        where m.space_id = space_id and m.user_id = auth.uid() and m.status = 'active'
      )
    )
  ) with check (owner_id = auth.uid());

create policy "users own reflection rows" on public.reflections
  for all using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and exists (
        select 1 from public.space_members m
        where m.space_id = space_id and m.user_id = auth.uid() and m.status = 'active'
      )
    )
  ) with check (owner_id = auth.uid());

create policy "users own gratitude rows" on public.gratitude_entries
  for all using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and exists (
        select 1 from public.space_members m
        where m.space_id = space_id and m.user_id = auth.uid() and m.status = 'active'
      )
    )
  ) with check (owner_id = auth.uid());

create policy "published devotionals are public" on public.devotionals
  for select using (status = 'published');

create policy "users own session rows" on public.devotional_sessions
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy "testimony prayer links follow owned records" on public.testimony_prayers
  for all using (
    exists (
      select 1 from public.testimonies t
      where t.id = testimony_id
        and t.owner_id = auth.uid()
    )
  ) with check (
    exists (
      select 1 from public.testimonies t
      where t.id = testimony_id
        and t.owner_id = auth.uid()
    )
  );

create index prayer_requests_owner_idx on public.prayer_requests(owner_id, updated_at desc);
create index prayers_status_idx on public.prayer_requests(owner_id, status);
create index testimonies_owner_idx on public.testimonies(owner_id, created_at desc);
create index reflections_owner_idx on public.reflections(owner_id, created_at desc);
create index gratitude_owner_idx on public.gratitude_entries(owner_id, created_at desc);
create index devotionals_publication_idx on public.devotionals(publication_date, status);
create index sessions_owner_date_idx on public.devotional_sessions(owner_id, session_date);

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data->>'display_name', ''), 'Friend')
  )
  on conflict (id) do nothing;

  insert into public.user_preferences (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

revoke all on function public.handle_new_auth_user() from public;
grant execute on function public.handle_new_auth_user() to authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();
