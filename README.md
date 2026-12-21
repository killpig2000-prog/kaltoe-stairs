# 칼퇴 계단

30층 사무실에서 1층 퇴근 게이트까지 계단을 내려가는 사내용 키보드 게임입니다. 1층을 지나 주차장까지 가면 다음 날 30층에서 다시 시작하고, 끝없이 이어집니다.

- 실행: `index.html`을 브라우저로 열면 됩니다. 서버는 필요 없습니다.
- 조작: ↓ 내려가기 · Space 방향 바꾸기 · 결재 서류 탑에서는 Space 연타

## 폴더 구조

```
index.html              게임 전체 (HTML + CSS + JS 한 파일)
assets/
  sprites.js            캐릭터 시트 (자동 생성 · 직접 고치지 않음)
  blockers.js           길막이 시트 (자동 생성 · 직접 고치지 않음)
  title.js              타이틀 화면 캐릭터 시트 (자동 생성 · 직접 고치지 않음)
  fever.js              피버 돌진 시트 (자동 생성 · 없어도 됨: 없으면 달리기 그림을 눕혀 씀)
  bg/*.webp             층 배경 + title.webp(타이틀 배경) (자동 생성 · 직접 고치지 않음)
  src/                  GPT로 뽑은 원본. 다시 만들 때 여기서 시작
    sheet_characters.png  4×4 캐릭터 시트
    sheet_blockers.png    4×4 길막이 시트 (윗줄 4칸만 사용)
    sheet_title.png       4×4 타이틀 시트 (비는 주인공, 부장님, 시계 등)
    sheet_fever.png       4×4 피버 시트 (윗줄 2칸: 눈 돌아간 돌진 자세, 서 있는 방향으로 그림)
    bg_title.png          타이틀 배경 (건물 단면도, 마젠타 처리 안 함)
    bg_*.png              층 배경 원본 (창문 유리 = 마젠타 #FF00FF)
tools/
  slicer.html           시트 PNG → sprites.js / blockers.js / title.js / fever.js
  bg.html               배경 PNG → bg/*.webp (마젠타 창문을 투명하게)
```

`assets/src/`는 게임이 읽지 않습니다. 원본 보관용이므로 배포할 때는 빼도 됩니다.

## 층별 배경과 길막이

| 층 | 구역 | 배경 | 길막이 |
|---|---|---|---|
| 30~26F | 임원층 | `exec` | 팀장님 |
| 25~21F | 회의실 층 | `office` + 파란 덧칠 | 팀장님 |
| 20~16F | 설계팀 사무실 | `design` | 팀장님 |
| 15~11F | 탕비실 층 | `pantry` | 팀장님 |
| 10~6F | 품질관리팀 | `office` + 보라 덧칠 | 팀장님 |
| 5~2F | 생산 현장 | `factory` | 현장 반장님 (남/여) |
| 1F | 로비 · 퇴근 게이트 | `lobby` | 시설관리 기사 |
| B1 | 지하 주차장 | `parking` | 주차 관리원 |

`index.html`의 `ZONES`에서 바꿉니다. 각 항목의 필드는 다음과 같습니다.
- `bg`: 배경 이름
- `tint`: 같은 배경을 다른 층에 다시 쓸 때 덧칠할 색
- `who`: 길막이 스프라이트 이름
- `lines`: 길막이 대사

배경을 한 층 높이에 맞춰 보여 줄 세로 구간은 `BG_DEF`에서 정합니다. `y0`는 위쪽 끝, `y1`은 바닥 끝선이에요.

## 타이틀 화면

배경 그림 위에 주인공(왼쪽)과 부장님(오른쪽)이 크게 서서 티키타카를 해요. "칼퇴하기!"를 누르면 주인공이 왼쪽으로 줄행랑친 뒤 게임이 시작돼요. 주인공을 클릭하면 펄쩍 뛰어요.

- 대사와 포즈 순서: `index.html`의 `TITLE_BEATS`
- 타이틀 그림이 없으면 예전처럼 게임 화면이 자동 스크롤되는 배경으로 대신해요.

## 그림을 바꾸거나 추가하는 방법

**배경**
1. 새 PNG를 `assets/src/bg_이름.png`로 저장합니다. 가로로 긴 그림이 좋고, 창문 유리는 마젠타로 칠합니다.
2. `tools/bg.html`을 열고 PNG를 넣어 `이름.webp`를 받습니다.
3. 받은 파일을 `assets/bg/`에 넣습니다.
4. `index.html`에서 `BG_DEF`에 `이름: { y0, y1 }`을 추가하고, `ZONES`의 원하는 구역에 `bg: '이름'`을 적습니다.

**캐릭터 / 길막이 시트**
1. 4×4 시트 PNG를 `assets/src/`에 저장합니다. 칸 순서는 `tools/slicer.html`의 `PRESETS`를 참고하세요.
2. `tools/slicer.html`을 열고 시트 종류를 고른 뒤 PNG를 넣고 `.js`를 받습니다.
3. 받은 파일을 `assets/`에 덮어씁니다.

그림 파일이 없거나 아직 로딩 중이면 게임은 코드로 그린 기본 그림을 씁니다. 그래서 그림을 하나 빠뜨려도 게임이 멈추지 않습니다.

## 기록

브라우저 `localStorage`의 `kaltoe.v1` 키에 저장됩니다 (기기·브라우저마다 따로). 계단 배치는 매일 똑같은 고정 코스(`COURSE_SEED`)이고, 저장하는 값은 다음과 같습니다.
- 최장 기록: 가장 멀리 내려간 걸음 수
- 최단 퇴근: 1층 퇴근 게이트에 가장 빨리 도착한 게임 속 시각
- 도전 횟수

## 랭킹 (Supabase)

닉네임을 넣고 플레이하면 게임이 끝날 때 이 기기의 최고 기록이 올라가요. 순위는 최장 기록과 최단 퇴근, 두 가지예요. 설정 전에는 닉네임 칸과 랭킹이 숨고, 게임은 그대로 돌아가요.

1. supabase.com에서 프로젝트를 만듭니다.
2. SQL Editor에 `supabase/kaltoe.sql`을 통째로 붙여 넣고 Run.
3. Project Settings → API에서 Project URL과 공개 키(anon 또는 publishable)를 복사해 `index.html`의 `const RANK = { url: '', key: '' }`에 넣습니다.

- 기기(브라우저)마다 한 줄로 저장되고, 더 좋은 기록일 때만 바뀝니다. 닉네임은 바꾸면 바로 반영돼요.
- 장난 기록 지우기: SQL Editor에서 `delete from public.kaltoe_scores where nick = '닉네임';`
- 공개 키는 페이지에 그대로 보이는 게 정상이에요. 표는 잠겨 있고 `kaltoe_submit` / `kaltoe_top` 함수로만 읽고 씁니다.

## 배포

GitHub Pages로 배포합니다 (Settings → Pages → `main` / root). `assets/src/`는 `.gitignore`로 빠져 있어 저장소에 올라가지 않습니다.
