# 익명 사용 통계

Psst은 사용자가 동의한 경우에만 다음 네 가지 이벤트를 Supabase로 전송합니다.

1. `app_open`: 앱 실행
2. `style_selected`: 기본형 또는 동물형 선택
3. `character_selected`: 동물 선택
4. `basic_variant_selected`: 기본형 종류 선택

이름, 이메일, Zoom 회의 정보, 마이크와 카메라 상태, 음성, 영상은 수집하지 않습니다. 설치마다 생성되는 무작위 UUID는 대략적인 고유 설치 수를 계산하는 용도로만 사용합니다.

## 개발자용 Supabase 연결

배포 빌드는 `psst` Supabase 프로젝트에 연결되어 있으며, Publishable key만 앱 번들에 포함합니다. Secret key는 앱이나 저장소에 넣지 않습니다.

아래 절차는 앱을 배포하는 개발자용입니다. 앱 사용자는 Supabase 계정이나 별도의 연결 설정 없이, 첫 실행에서 익명 통계 전송 여부만 선택합니다. 동의한 사용자의 이벤트는 앱에 설정된 공통 프로젝트로 전송됩니다.

1. Supabase에서 새 프로젝트를 만듭니다.
2. SQL Editor에서 `supabase/migrations/20261012000000_create_analytics.sql`을 실행합니다.
3. 프로젝트의 Connect 화면에서 Project URL과 Publishable key를 확인합니다.
4. `Resources/Info.plist`의 `OACSupabaseURL`과 `OACSupabasePublishableKey`에 값을 넣습니다.
5. `./scripts/build-app.sh`로 앱을 다시 빌드합니다.

다른 Supabase 프로젝트로 교체할 때만 위 연결 절차를 다시 진행합니다.

## 통계 확인

1. Supabase Dashboard에서 `psst` 프로젝트를 엽니다.
2. Table Editor에서 `public.analytics_events` 테이블을 선택합니다.
3. `style` 열의 `basic`은 기본형, `animal`은 동물형입니다.
4. `event_name`이 `style_selected`인 행은 스타일 선택 기록입니다. `app_open` 행에는 앱 실행 당시의 스타일이 기록됩니다.
5. 합계와 비율은 SQL Editor에서 아래 집계 쿼리를 실행해 확인합니다.

동의한 뒤 발생한 이벤트만 집계됩니다. 데이터가 없으면 동의한 사용자가 있는지, 인터넷에 연결되어 있는지, 앱에 올바른 프로젝트 설정이 포함되어 있는지 확인합니다.

## 확인 가능한 수치

GitHub Release에서는 DMG 파일마다 받은 횟수를 확인할 수 있습니다(`gh api repos/arajung-hub/psst/releases`의 download_count). 같은 사람이 여러 번 받아도 모두 세고, 공증 확인용으로 받은 것도 들어갑니다. 개인별 다운로드 정보는 제공하지 않습니다. 앱을 설치한 뒤의 기본형과 동물형 선택 비율은 사용자가 익명 통계에 동의한 경우에만 Supabase에서 확인할 수 있습니다.

## 소개 페이지 방문과 받기 버튼

소개 페이지(psst-mac.vercel.app, arajung-hub.github.io/psst)는 페이지를 연 시각과 링크를 누른 시각을 `public.site_events` 표에 남깁니다(2026년 12월 21일부터). 표는 `supabase/migrations/20261221010000_create_site_events.sql`로 만들었고, 누구나 넣을 수만 있고 읽기는 대시보드에서만 됩니다.

1. `page_view`: 페이지를 연 시각
2. `download_click`: 받기 버튼을 누른 시각, `target`에 받은 DMG 파일 이름
3. `releases_click`: 모든 버전 보기를 누른 시각
4. `github_click`: GitHub 링크를 누른 시각

`site`는 어느 소개 페이지인지(vercel, github_pages), `referrer_host`는 어디서 들어왔는지(예: slack.com), `visit_id`는 페이지를 열 때마다 새로 만드는 무작위 번호입니다. IP, 쿠키, 기기 번호는 남기지 않아서 같은 사람이 두 번 들어오면 두 번 셉니다. 내 컴퓨터에서 페이지를 열어 볼 때는 남기지 않습니다.

받기 버튼을 누른 시각(한국 시간):

```sql
select created_at at time zone 'Asia/Seoul' as kst, site, referrer_host, target
from public.site_events
where event_name = 'download_click'
order by created_at desc;
```

날짜별 방문과 받기:

```sql
select date_trunc('day', created_at at time zone 'Asia/Seoul') as day,
       count(*) filter (where event_name = 'page_view') as visits,
       count(*) filter (where event_name = 'download_click') as downloads
from public.site_events
group by 1
order by 1 desc;
```

GitHub Releases 페이지에서 바로 받은 것은 이 표에 남지 않고 GitHub의 받은 횟수에만 들어갑니다.

## 집계 쿼리

대략적인 고유 설치 수:

```sql
select count(distinct install_id) as unique_installs
from public.analytics_events
where event_name = 'app_open';
```

설치별 마지막 표시 스타일과 비율:

```sql
with latest_style as (
  select distinct on (install_id) install_id, style
  from public.analytics_events
  where style in ('basic', 'animal')
  order by install_id, created_at desc, id desc
)
select
  case style when 'basic' then '기본형' else '동물형' end as style,
  count(*) as installs,
  round(100.0 * count(*) / sum(count(*)) over (), 1) as percentage
from latest_style
group by style
order by installs desc;
```

설치 ID마다 마지막으로 수신한 스타일을 한 번씩 집계합니다. 동물이나 기본형 종류를 직접 선택해 스타일이 바뀐 기록도 포함합니다. 기본형과 동물형을 여러 번 바꿔도 한 설치는 한쪽에만 포함됩니다. 사람 수와 정확히 같지는 않으며, 통계 전송을 끈 뒤의 변경 사항은 반영되지 않습니다.

기본형과 동물형 선택 횟수:

```sql
select style, count(*) as selections
from public.analytics_events
where event_name = 'style_selected'
group by style
order by selections desc;
```

이 쿼리는 선택 행동의 횟수를 셉니다. 같은 설치에서 여러 번 선택하면 여러 번 집계됩니다.

동물별 선택 수:

```sql
select selection as character, count(*) as selections
from public.analytics_events
where event_name = 'character_selected'
group by selection
order by selections desc;
```

날짜별 요약은 `public.analytics_daily_summary` 뷰에서 확인할 수 있습니다.
