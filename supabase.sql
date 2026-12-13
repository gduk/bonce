-- Bonce Launch leaderboard. Safe to run in a shared project: everything is prefixed "bonce".
create table if not exists public.bonce_scores (
  id text primary key,
  name text not null check (char_length(name) between 1 and 18),
  best numeric not null check (best >= 0 and best <= 400),
  updated_at timestamptz not null default now()
);
alter table public.bonce_scores enable row level security;
-- anyone can read the board
drop policy if exists "bonce read scores" on public.bonce_scores;
create policy "bonce read scores" on public.bonce_scores for select to anon, authenticated using (true);
-- no direct writes for anon; writes only go through this function, which can only ever raise a player's best
revoke insert, update, delete, truncate on public.bonce_scores from anon, authenticated;
create or replace function public.bonce_submit_score(p_id text, p_name text, p_best numeric)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_best is null or p_best <= 0 or p_best > 400 or char_length(coalesce(trim(p_name), '')) = 0 then return; end if;
  insert into public.bonce_scores (id, name, best) values (left(p_id, 64), left(trim(p_name), 18), round(p_best, 2))
  on conflict (id) do update set name = excluded.name, best = greatest(public.bonce_scores.best, excluded.best), updated_at = now();
end $$;
revoke execute on function public.bonce_submit_score(text, text, numeric) from public;
grant execute on function public.bonce_submit_score(text, text, numeric) to anon, authenticated;
