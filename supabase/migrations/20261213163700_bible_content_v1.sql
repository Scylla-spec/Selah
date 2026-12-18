create table public.bible_translations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  abbreviation text not null,
  language_code text not null default 'en',
  licence_name text not null,
  licence_url text,
  attribution_text text,
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.bible_books (
  id uuid primary key default gen_random_uuid(),
  translation_id uuid not null references public.bible_translations(id) on delete cascade,
  name text not null,
  book_order integer not null,
  testament text not null,
  chapter_count integer not null,
  unique (translation_id, book_order)
);

create table public.scripture_passages (
  id uuid primary key default gen_random_uuid(),
  translation_id uuid not null references public.bible_translations(id) on delete cascade,
  book_id uuid not null references public.bible_books(id) on delete cascade,
  chapter_number integer not null,
  verse_number integer not null,
  verse_text text not null,
  unique (translation_id, book_id, chapter_number, verse_number)
);

create table public.bookmarks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  passage_id uuid not null references public.scripture_passages(id) on delete cascade,
  note text,
  created_at timestamptz not null default now(),
  unique (user_id, passage_id)
);

create table public.devotional_scriptures (
  devotional_id uuid not null references public.devotionals(id) on delete cascade,
  passage_id uuid not null references public.scripture_passages(id) on delete cascade,
  is_primary boolean not null default false,
  primary key (devotional_id, passage_id)
);

create table public.devotional_questions (
  id uuid primary key default gen_random_uuid(),
  devotional_id uuid not null references public.devotionals(id) on delete cascade,
  question_text text not null,
  display_order integer not null,
  unique (devotional_id, display_order)
);

alter table public.bible_translations enable row level security;
alter table public.bible_books enable row level security;
alter table public.scripture_passages enable row level security;
alter table public.bookmarks enable row level security;
alter table public.devotional_scriptures enable row level security;
alter table public.devotional_questions enable row level security;

create policy "active translations are readable" on public.bible_translations
  for select using (is_active);

create policy "books of active translations are readable" on public.bible_books
  for select using (exists (
    select 1 from public.bible_translations t
    where t.id = translation_id and t.is_active
  ));

create policy "passages of active translations are readable" on public.scripture_passages
  for select using (exists (
    select 1 from public.bible_translations t
    where t.id = translation_id and t.is_active
  ));

create policy "users manage own bookmarks" on public.bookmarks
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "published devotional scriptures are readable"
  on public.devotional_scriptures
  for select using (exists (
    select 1 from public.devotionals d
    where d.id = devotional_id and d.status = 'published'
  ));

create policy "published devotional questions are readable"
  on public.devotional_questions
  for select using (exists (
    select 1 from public.devotionals d
    where d.id = devotional_id and d.status = 'published'
  ));

create index bible_books_translation_idx
  on public.bible_books(translation_id, book_order);
create index scripture_passage_lookup_idx
  on public.scripture_passages(translation_id, book_id, chapter_number, verse_number);
create index bookmarks_user_idx
  on public.bookmarks(user_id, created_at desc);
