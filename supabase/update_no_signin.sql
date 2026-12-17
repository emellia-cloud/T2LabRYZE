-- Run once in Supabase > SQL Editor (for a project that already ran schema.sql).
drop policy if exists "own response: insert" on public.responses;
drop policy if exists "own response: update" on public.responses;
create policy "own response: insert" on public.responses for insert to authenticated
  with check (user_id = auth.uid());
create policy "own response: update" on public.responses for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
