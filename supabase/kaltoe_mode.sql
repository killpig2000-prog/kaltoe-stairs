-- 칼퇴 계단 랭킹 추가분 2: 헬 모드 랭킹을 따로 (kaltoe.sql → kaltoe_me.sql 다음에 Run)
-- 기기마다 모드별로 한 줄씩 (normal / hell). 기존 기록은 모두 normal 로 남는다

alter table public.kaltoe_scores add column if not exists mode text not null default 'normal';
alter table public.kaltoe_scores drop constraint if exists kaltoe_scores_mode_check;
alter table public.kaltoe_scores add constraint kaltoe_scores_mode_check check (mode in ('normal', 'hell'));
alter table public.kaltoe_scores drop constraint if exists kaltoe_scores_pkey;
alter table public.kaltoe_scores add primary key (device, mode);

drop function if exists public.kaltoe_submit(uuid, text, int, double precision);
drop function if exists public.kaltoe_top(text, int);
drop function if exists public.kaltoe_me(uuid);

-- 점수 올리기 (모드별). 닉네임은 그 기기의 모든 모드 기록에 같이 반영
create or replace function public.kaltoe_submit(p_device uuid, p_nick text, p_best int, p_time double precision, p_mode text default 'normal')
returns json language plpgsql security definer set search_path = public as $$
declare
  n text := left(btrim(coalesce(p_nick, '')), 12);
  m text := case when p_mode = 'hell' then 'hell' else 'normal' end;
  me public.kaltoe_scores;
  r_steps int; r_time int;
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
                      then now() else s.updated_at end
  returning * into me;
  update public.kaltoe_scores set nick = n where device = p_device and nick <> n;
  select count(*) + 1 into r_steps from public.kaltoe_scores where mode = m and best > me.best;
  if me.best_time is not null then
    select count(*) + 1 into r_time from public.kaltoe_scores where mode = m and best_time < me.best_time;
  end if;
  return json_build_object('steps', r_steps, 'time', r_time, 'total', (select count(*) from public.kaltoe_scores where mode = m));
end $$;

-- 순위표 (모드별): p_kind = 'steps' 또는 'time'
create or replace function public.kaltoe_top(p_kind text default 'steps', p_limit int default 20, p_mode text default 'normal')
returns table (nick text, best int, best_time double precision)
language sql stable security definer set search_path = public as $$
  select s.nick, s.best, s.best_time from public.kaltoe_scores s
  where s.mode = case when p_mode = 'hell' then 'hell' else 'normal' end
    and (p_kind <> 'time' or s.best_time is not null)
  order by case when p_kind = 'time' then s.best_time end asc nulls last, s.best desc, s.updated_at asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
$$;

-- 내 순위 (모드별)
create or replace function public.kaltoe_me(p_device uuid, p_mode text default 'normal')
returns json language sql stable security definer set search_path = public as $$
  select json_build_object(
    'nick', me.nick, 'best', me.best, 'best_time', me.best_time,
    'steps', (select count(*) + 1 from public.kaltoe_scores where mode = me.mode and best > me.best),
    'time', case when me.best_time is null then null
                 else (select count(*) + 1 from public.kaltoe_scores where mode = me.mode and best_time < me.best_time) end,
    'total', (select count(*) from public.kaltoe_scores where mode = me.mode),
    'total_time', (select count(*) from public.kaltoe_scores where mode = me.mode and best_time is not null))
  from public.kaltoe_scores me
  where me.device = p_device and me.mode = case when p_mode = 'hell' then 'hell' else 'normal' end;
$$;

grant execute on function public.kaltoe_submit(uuid, text, int, double precision, text) to anon, authenticated;
grant execute on function public.kaltoe_top(text, int, text) to anon, authenticated;
grant execute on function public.kaltoe_me(uuid, text) to anon, authenticated;
notify pgrst, 'reload schema';
