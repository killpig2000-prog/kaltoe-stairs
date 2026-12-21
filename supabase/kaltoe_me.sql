-- 칼퇴 계단 랭킹 추가분 (kaltoe.sql 을 이미 실행했다면 이것만 SQL Editor 에서 Run)
-- 1) 내 순위 보기  2) 같은 기록을 다시 올려도 동점자 순서(먼저 세운 사람이 위)가 바뀌지 않게

create or replace function public.kaltoe_me(p_device uuid)
returns json language sql stable security definer set search_path = public as $$
  select json_build_object(
    'nick', me.nick, 'best', me.best, 'best_time', me.best_time,
    'steps', (select count(*) + 1 from public.kaltoe_scores where best > me.best),
    'time', case when me.best_time is null then null
                 else (select count(*) + 1 from public.kaltoe_scores where best_time < me.best_time) end,
    'total', (select count(*) from public.kaltoe_scores),
    'total_time', (select count(*) from public.kaltoe_scores where best_time is not null))
  from public.kaltoe_scores me where me.device = p_device;
$$;
grant execute on function public.kaltoe_me(uuid) to anon, authenticated;

create or replace function public.kaltoe_submit(p_device uuid, p_nick text, p_best int, p_time double precision)
returns json language plpgsql security definer set search_path = public as $$
declare
  n text := left(btrim(coalesce(p_nick, '')), 12);
  me public.kaltoe_scores;
  r_steps int; r_time int;
begin
  if n = '' then raise exception 'nick required'; end if;
  if p_best is null or p_best < 0 or p_best > 100000 then raise exception 'bad best'; end if;
  if p_time is not null and (p_time < 5 or p_time > 100000) then p_time := null; end if;
  insert into public.kaltoe_scores as s (device, nick, best, best_time) values (p_device, n, p_best, p_time)
  on conflict (device) do update set
    nick = excluded.nick,
    best = greatest(s.best, excluded.best),
    best_time = case when s.best_time is null then excluded.best_time
                     when excluded.best_time is null then s.best_time
                     else least(s.best_time, excluded.best_time) end,
    updated_at = case when excluded.best > s.best
                        or (excluded.best_time is not null and (s.best_time is null or excluded.best_time < s.best_time))
                      then now() else s.updated_at end
  returning * into me;
  select count(*) + 1 into r_steps from public.kaltoe_scores where best > me.best;
  if me.best_time is not null then
    select count(*) + 1 into r_time from public.kaltoe_scores where best_time < me.best_time;
  end if;
  return json_build_object('steps', r_steps, 'time', r_time, 'total', (select count(*) from public.kaltoe_scores));
end $$;
grant execute on function public.kaltoe_submit(uuid, text, int, double precision) to anon, authenticated;
