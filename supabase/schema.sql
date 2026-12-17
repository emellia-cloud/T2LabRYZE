-- Tier 2 Practice Lab: run this once in Supabase > SQL Editor.

-- 1. Tables ------------------------------------------------------------
create table if not exists public.admins (
  email text primary key                       -- managers who can see the team report and edit scenarios
);

create table if not exists public.responses (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  name       text,
  data       jsonb not null,                   -- answers, feedback and coaching, same shape as before
  updated_at timestamptz not null default now()
);

create table if not exists public.config (
  key        text primary key,                 -- "scenarios"
  value      jsonb not null,
  updated_at timestamptz not null default now()
);

-- 2. Helpers -----------------------------------------------------------
create or replace function public.is_admin() returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.admins a
                 where lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', '')));
$$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to authenticated;

-- EDIT THIS: only work emails on this domain may save answers.
create or replace function public.is_team_email() returns boolean
language sql stable as $$
  select lower(coalesce(auth.jwt() ->> 'email', '')) like '%@ryzewith.com';
$$;

-- 3. Row-level security ------------------------------------------------
alter table public.admins    enable row level security;   -- no policies: only is_admin() can read it
alter table public.responses enable row level security;
alter table public.config    enable row level security;

create policy "own response: read"   on public.responses for select to authenticated
  using (user_id = auth.uid());
create policy "admin: read all"      on public.responses for select to authenticated
  using (public.is_admin());
create policy "own response: insert" on public.responses for insert to authenticated
  with check (user_id = auth.uid());
create policy "own response: update" on public.responses for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "scenarios: anyone reads" on public.config for select to anon, authenticated
  using (true);
create policy "scenarios: admin writes" on public.config for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- 4. Add your managers (replace the address, add one row per person) ----
-- insert into public.admins (email) values ('april@ryzewith.com');

-- 5. Timer: after running everything above, also run supabase/add_timer.sql
