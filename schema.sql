-- Velora Database Schema & Row Level Security (RLS)
-- Run this entire script in your Supabase Project -> SQL Editor.
-- Every personal student table enforces RLS so authenticated users can only
-- read, insert, update, and delete their own records. Unauthenticated users
-- have zero access to personal data.

create extension if not exists "pgcrypto";

-- Helper trigger function to keep updated_at fresh
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

-- 1. Student Profiles & Daily Plan Settings
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  daily_task_goal integer not null default 3 check (daily_task_goal between 1 and 20),
  daily_focus_minutes_goal integer not null default 50 check (daily_focus_minutes_goal between 10 and 600),
  focus_duration_min integer not null default 25 check (focus_duration_min between 5 and 90),
  break_duration_min integer not null default 5 check (break_duration_min between 1 and 30),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Automatically create a profile row when a new student signs up
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'display_name', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 2. Assignments & Homework
create table if not exists public.assignments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null check (char_length(trim(title)) > 0),
  subject text not null default 'General',
  description text not null default '',
  due_date date not null,
  due_time time not null default '23:59',
  completed boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists assignments_user_due_idx
  on public.assignments (user_id, due_date, due_time);

drop trigger if exists assignments_set_updated_at on public.assignments;
create trigger assignments_set_updated_at
  before update on public.assignments
  for each row execute function public.set_updated_at();

-- 3. Class Schedules (recurring weekly classes)
create table if not exists public.class_schedules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  subject text not null check (char_length(trim(subject)) > 0),
  course_code text not null default '',
  days_of_week integer[] not null default '{1,3,5}' check (cardinality(days_of_week) > 0),
  start_time time not null,
  end_time time not null,
  location text not null default '',
  instructor text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists class_schedules_user_idx
  on public.class_schedules (user_id, start_time);

drop trigger if exists class_schedules_set_updated_at on public.class_schedules;
create trigger class_schedules_set_updated_at
  before update on public.class_schedules
  for each row execute function public.set_updated_at();

-- 4. Upcoming Tests & Exams
create table if not exists public.tests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null check (char_length(trim(title)) > 0),
  subject text not null default 'General',
  test_date date not null,
  test_time time not null default '09:00',
  location text not null default '',
  syllabus_topics text[] not null default '{}',
  notes text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists tests_user_date_idx
  on public.tests (user_id, test_date, test_time);

drop trigger if exists tests_set_updated_at on public.tests;
create trigger tests_set_updated_at
  before update on public.tests
  for each row execute function public.set_updated_at();

-- 5. Personal Notes & Syllabus Topics
create table if not exists public.notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  subject text not null default 'General',
  unit text not null default 'Unit 1',
  title text not null check (char_length(trim(title)) > 0),
  content text not null default '',
  syllabus_topic text not null default '',
  included_in_test_id uuid references public.tests(id) on delete set null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists notes_user_subject_idx
  on public.notes (user_id, subject, unit);

drop trigger if exists notes_set_updated_at on public.notes;
create trigger notes_set_updated_at
  before update on public.notes
  for each row execute function public.set_updated_at();

-- 6. Focus Timer Sessions
create table if not exists public.focus_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  duration_minutes integer not null check (duration_minutes between 1 and 180),
  mode text not null default 'focus' check (mode in ('focus', 'break')),
  subject text not null default '',
  completed_at timestamptz not null default timezone('utc', now())
);

create index if not exists focus_sessions_user_completed_idx
  on public.focus_sessions (user_id, completed_at desc);

-- 7. Manageable Daily Routine Checklist Items
create table if not exists public.routine_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null check (char_length(trim(title)) > 0),
  target_minutes integer not null default 20 check (target_minutes between 5 and 180),
  last_completed_date date,
  created_at timestamptz not null default timezone('utc', now())
);

create index if not exists routine_items_user_idx
  on public.routine_items (user_id, created_at);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS)
-- Enforce strict per-student isolation at the database layer.
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.assignments enable row level security;
alter table public.class_schedules enable row level security;
alter table public.tests enable row level security;
alter table public.notes enable row level security;
alter table public.focus_sessions enable row level security;
alter table public.routine_items enable row level security;

-- Profiles policies (id = auth.uid())
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select to authenticated
  using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated
  with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "profiles_delete_own" on public.profiles;
create policy "profiles_delete_own" on public.profiles
  for delete to authenticated
  using (auth.uid() = id);

-- Assignments policies
drop policy if exists "assignments_select_own" on public.assignments;
create policy "assignments_select_own" on public.assignments
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "assignments_insert_own" on public.assignments;
create policy "assignments_insert_own" on public.assignments
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "assignments_update_own" on public.assignments;
create policy "assignments_update_own" on public.assignments
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "assignments_delete_own" on public.assignments;
create policy "assignments_delete_own" on public.assignments
  for delete to authenticated
  using (auth.uid() = user_id);

-- Class Schedules policies
drop policy if exists "class_schedules_select_own" on public.class_schedules;
create policy "class_schedules_select_own" on public.class_schedules
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "class_schedules_insert_own" on public.class_schedules;
create policy "class_schedules_insert_own" on public.class_schedules
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "class_schedules_update_own" on public.class_schedules;
create policy "class_schedules_update_own" on public.class_schedules
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "class_schedules_delete_own" on public.class_schedules;
create policy "class_schedules_delete_own" on public.class_schedules
  for delete to authenticated
  using (auth.uid() = user_id);

-- Tests policies
drop policy if exists "tests_select_own" on public.tests;
create policy "tests_select_own" on public.tests
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "tests_insert_own" on public.tests;
create policy "tests_insert_own" on public.tests
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "tests_update_own" on public.tests;
create policy "tests_update_own" on public.tests
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "tests_delete_own" on public.tests;
create policy "tests_delete_own" on public.tests
  for delete to authenticated
  using (auth.uid() = user_id);

-- Notes policies
drop policy if exists "notes_select_own" on public.notes;
create policy "notes_select_own" on public.notes
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "notes_insert_own" on public.notes;
create policy "notes_insert_own" on public.notes
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "notes_update_own" on public.notes;
create policy "notes_update_own" on public.notes
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "notes_delete_own" on public.notes;
create policy "notes_delete_own" on public.notes
  for delete to authenticated
  using (auth.uid() = user_id);

-- Focus Sessions policies
drop policy if exists "focus_sessions_select_own" on public.focus_sessions;
create policy "focus_sessions_select_own" on public.focus_sessions
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "focus_sessions_insert_own" on public.focus_sessions;
create policy "focus_sessions_insert_own" on public.focus_sessions
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "focus_sessions_update_own" on public.focus_sessions;
create policy "focus_sessions_update_own" on public.focus_sessions
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "focus_sessions_delete_own" on public.focus_sessions;
create policy "focus_sessions_delete_own" on public.focus_sessions
  for delete to authenticated
  using (auth.uid() = user_id);

-- Routine Items policies
drop policy if exists "routine_items_select_own" on public.routine_items;
create policy "routine_items_select_own" on public.routine_items
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "routine_items_insert_own" on public.routine_items;
create policy "routine_items_insert_own" on public.routine_items
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "routine_items_update_own" on public.routine_items;
create policy "routine_items_update_own" on public.routine_items
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "routine_items_delete_own" on public.routine_items;
create policy "routine_items_delete_own" on public.routine_items
  for delete to authenticated
  using (auth.uid() = user_id);

-- ============================================================================
-- 8. Shared Opportunities Directory (Hackathons)
-- Kept separate from private student tables (assignments, notes, etc.).
-- Authenticated students can read active shared listings only; inserts/updates
-- are restricted to SQL Editor / server-side curator or authorized feed sync.
-- ============================================================================

create table if not exists public.hackathon_opportunities (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(trim(title)) > 0),
  organizer text not null check (char_length(trim(organizer)) > 0),
  registration_deadline timestamptz not null,
  mode text not null default 'online' check (mode in ('online', 'offline', 'hybrid')),
  location text not null default '',
  eligibility text not null default 'College students',
  summary text not null default '',
  details text not null default '',
  team_size text not null default '',
  unstop_url text not null check (unstop_url ~ '^https://'),
  source_type text not null default 'curated' check (source_type in ('curated', 'unstop_api')),
  external_id text unique,
  is_active boolean not null default true,
  last_checked_at timestamptz not null default timezone('utc', now()),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists hackathon_opportunities_active_deadline_idx
  on public.hackathon_opportunities (is_active, registration_deadline asc);

drop trigger if exists hackathon_opportunities_set_updated_at on public.hackathon_opportunities;
create trigger hackathon_opportunities_set_updated_at
  before update on public.hackathon_opportunities
  for each row execute function public.set_updated_at();

alter table public.hackathon_opportunities enable row level security;

drop policy if exists "hackathon_opportunities_select_authenticated" on public.hackathon_opportunities;
create policy "hackathon_opportunities_select_authenticated" on public.hackathon_opportunities
  for select to authenticated
  using (is_active = true);

-- Example curated insert template (run manually in SQL Editor with verified listings):
-- insert into public.hackathon_opportunities
--   (title, organizer, registration_deadline, mode, location, eligibility, summary, details, team_size, unstop_url, source_type, last_checked_at)
-- values
--   (
--     'Verified Hackathon Name',
--     'Organizer Name',
--     '2026-12-20T18:29:00Z',
--     'online',
--     '',
--     'First-year & Undergraduate Students',
--     'Short 1-2 sentence summary from the official listing.',
--     'Full verified event notes, tracks, and prize details.',
--     '1-4 members',
--     'https://unstop.com/hackathons/your-verified-listing',
--     'curated',
--     timezone('utc', now())
--   );
