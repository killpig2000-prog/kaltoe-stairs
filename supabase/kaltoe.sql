-- 칼퇴 계단 랭킹 (Supabase → SQL Editor 에 통째로 붙여 넣고 Run)
-- 기기(브라우저)마다 한 줄: 닉네임 · 최장 걸음 · 최단 퇴근(게임 속 초, 0 = 18:00)
-- 표는 직접 읽고 쓸 수 없게 잠그고, 아래 두 함수로만 점수를 올리고 순위를 읽는다 (기기 id는 밖으로 안 나감)

create table if not exists public.kaltoe_scores (
  device     uuid primary key,
  nick       text not null check (char_length(nick) between 1 and 12),
  best       int  not null default 0 check (best between 0 and 100000),
  best_time  double precision check (best_time is null or best_time between 5 and 100000),
  updated_at timestamptz not null default now()
);
alter table public.kaltoe_scores enable row level security;
revoke all on public.kaltoe_scores from anon, authenticated;

-- 점수 올리기: 내 최고 기록보다 좋을 때만 바뀐다. 닉네임은 항상 최신으로. 내 순위를 돌려준다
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
    updated_at = now()
  returning * into me;
  select count(*) + 1 into r_steps from public.kaltoe_scores where best > me.best;
  if me.best_time is not null then
    select count(*) + 1 into r_time from public.kaltoe_scores where best_time < me.best_time;
  end if;
  return json_build_object('steps', r_steps, 'time', r_time, 'total', (select count(*) from public.kaltoe_scores));
end $$;

-- 순위표: p_kind = 'steps'(최장 기록) 또는 'time'(최단 퇴근)
create or replace function public.kaltoe_top(p_kind text default 'steps', p_limit int default 20)
returns table (nick text, best int, best_time double precision)
language sql stable security definer set search_path = public as $$
  select s.nick, s.best, s.best_time from public.kaltoe_scores s
  where p_kind <> 'time' or s.best_time is not null
  order by case when p_kind = 'time' then s.best_time end asc nulls last, s.best desc, s.updated_at asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
$$;

grant execute on function public.kaltoe_submit(uuid, text, int, double precision) to anon, authenticated;
grant execute on function public.kaltoe_top(text, int) to anon, authenticated;

-- 내 순위 함수와 동점 처리 개선은 kaltoe_me.sql, 헬 모드 랭킹 분리는 kaltoe_mode.sql (이 파일 다음에 차례로 Run)

-- 관리: 장난 기록 지우기 →  delete from public.kaltoe_scores where nick = '닉네임';
-- 전체 초기화         →  truncate public.kaltoe_scores;
