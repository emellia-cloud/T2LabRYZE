-- Run once in Supabase > SQL Editor. Safe to run again.
-- Adds the 1 hour timer: a server-side start time, and a "void" flag set by the database itself.

create table if not exists public.attempts (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  started_at timestamptz not null default now()
);
alter table public.attempts enable row level security;
drop policy if exists "a read own"     on public.attempts;
drop policy if exists "a read admin"   on public.attempts;
drop policy if exists "a insert own"   on public.attempts;
drop policy if exists "a delete admin" on public.attempts;
create policy "a read own"     on public.attempts for select to authenticated using (user_id = auth.uid());
create policy "a read admin"   on public.attempts for select to authenticated using (public.is_admin());
create policy "a insert own"   on public.attempts for insert to authenticated with check (user_id = auth.uid());
create policy "a delete admin" on public.attempts for delete to authenticated using (public.is_admin());
grant select, insert, delete on public.attempts to authenticated;

-- One submission per person: agents can no longer overwrite their answers. Managers can delete a row to let someone retry.
drop policy if exists "r update own"          on public.responses;
drop policy if exists "own response: update"  on public.responses;
drop policy if exists "r delete admin"        on public.responses;
create policy "r delete admin" on public.responses for delete to authenticated using (public.is_admin());
grant delete on public.responses to authenticated;

create or replace function public.server_now() returns timestamptz
language sql stable as $$ select now() $$;
grant execute on function public.server_now() to authenticated;

-- The database decides if an answer is late, so it cannot be changed from the browser.
create or replace function public.mark_late() returns trigger
language plpgsql security definer set search_path = public as $$
declare s timestamptz;
begin
  select started_at into s from public.attempts where user_id = new.user_id;
  new.data := coalesce(new.data, '{}'::jsonb);
  new.data := jsonb_set(new.data, '{void}', to_jsonb(s is null or now() > s + interval '1 hour'));
  if s is not null then
    new.data := jsonb_set(new.data, '{startedAt}', to_jsonb((extract(epoch from s) * 1000)::bigint));
    new.data := jsonb_set(new.data, '{durationSec}', to_jsonb(floor(extract(epoch from (now() - s)))::int));
  end if;
  return new;
end $$;
drop trigger if exists responses_mark_late on public.responses;
create trigger responses_mark_late before insert or update on public.responses
  for each row execute function public.mark_late();

-- OPTIONAL, to clear your test data before agents start:
-- delete from public.responses;
-- delete from public.attempts;
