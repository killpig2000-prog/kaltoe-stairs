-- 칼퇴 계단 랭킹 추가분 3: 닉네임 기준으로 한 줄만 (kaltoe_mode.sql 다음에 Run)
-- 기록은 여전히 기기별로 저장되지만, 순위표/내 순위/등수는 같은 닉네임(대소문자·앞뒤 공백 무시)을 하나로 묶는다.
-- 묶인 닉네임의 기록 = 그 닉네임 기기들 중 최장 걸음 + 최단 퇴근

-- 내부용: 모드별 닉네임 묶음 (직접 호출은 막음)
create or replace function public.kaltoe_groups(p_mode text)
returns table (k text, nick text, best int, best_time double precision, t timestamptz)
language sql stable security definer set search_path = public as $$
  select lower(btrim(s.nick)) as k,
         (array_agg(s.nick order by s.best desc, s.updated_at asc))[1] as nick,
         max(s.best) as best, min(s.best_time) as best_time, min(s.updated_at) as t
  from public.kaltoe_scores s
  where s.mode = case when p_mode = 'hell' then 'hell' else 'normal' end
  group by lower(btrim(s.nick));
$$;
revoke all on function public.kaltoe_groups(text) from public, anon, authenticated;

-- 점수 올리기: 저장은 그대로, 돌려주는 등수만 닉네임 기준
create or replace function public.kaltoe_submit(p_device uuid, p_nick text, p_best int, p_time double precision, p_mode text default 'normal')
returns json language plpgsql security definer set search_path = public as $$
declare
  n text := left(btrim(coalesce(p_nick, '')), 12);
  m text := case when p_mode = 'hell' then 'hell' else 'normal' end;
  g record;
  r_steps int; r_time int; tot int;
begin
  if n = '' then raise exception 'nick required'; end if;
  if p_best is null or p_best < 0 or p_best > 100000 then raise exception 'bad best'; end if;
  if p_time is not null and (p_time < 5 or p_time > 100000) then p_time := null; end if;
  insert into public.kaltoe_scores as s (device, mode, nick, best, best_time) values (p_device, m, n, p_best, p_time)
  on conflict (device, mode) do update set
    nick = excluded.nick,
    best = greatest(s.best, excluded.best),
    best_time = case when s.best_time is null then excluded.best_time
                     when excluded.best_time is null then s.best_time
                     else least(s.best_time, excluded.best_time) end,
    updated_at = case when excluded.best > s.best
                        or (excluded.best_time is not null and (s.best_time is null or excluded.best_time < s.best_time))
                      then now() else s.updated_at end;
  update public.kaltoe_scores set nick = n where device = p_device and nick <> n;
  select * into g from public.kaltoe_groups(m) x where x.k = lower(n);
  select count(*) + 1 into r_steps from public.kaltoe_groups(m) x where x.best > g.best;
  if g.best_time is not null then
    select count(*) + 1 into r_time from public.kaltoe_groups(m) x where x.best_time < g.best_time;
  end if;
  select count(*) into tot from public.kaltoe_groups(m);
  return json_build_object('steps', r_steps, 'time', r_time, 'total', tot);
end $$;

-- 순위표: 닉네임마다 한 줄
create or replace function public.kaltoe_top(p_kind text default 'steps', p_limit int default 20, p_mode text default 'normal')
returns table (nick text, best int, best_time double precision)
language sql stable security definer set search_path = public as $$
  select g.nick, g.best, g.best_time from public.kaltoe_groups(p_mode) g
  where (p_kind <> 'time' or g.best_time is not null)
  order by case when p_kind = 'time' then g.best_time end asc nulls last, g.best desc, g.t asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
$$;

-- 내 순위: 이 기기의 닉네임 묶음 기준
create or replace function public.kaltoe_me(p_device uuid, p_mode text default 'normal')
returns json language sql stable security definer set search_path = public as $$
  with g as (select * from public.kaltoe_groups(p_mode)),
  me as (
    select s.nick, x.best, x.best_time from public.kaltoe_scores s
    join g x on x.k = lower(btrim(s.nick))
    where s.device = p_device and s.mode = case when p_mode = 'hell' then 'hell' else 'normal' end
  )
  select json_build_object(
    'nick', me.nick, 'best', me.best, 'best_time', me.best_time,
    'steps', (select count(*) + 1 from g where g.best > me.best),
    'time', case when me.best_time is null then null
                 else (select count(*) + 1 from g where g.best_time < me.best_time) end,
    'total', (select count(*) from g),
    'total_time', (select count(*) from g where g.best_time is not null))
  from me;
$$;

grant execute on function public.kaltoe_submit(uuid, text, int, double precision, text) to anon, authenticated;
grant execute on function public.kaltoe_top(text, int, text) to anon, authenticated;
grant execute on function public.kaltoe_me(uuid, text) to anon, authenticated;
notify pgrst, 'reload schema';
