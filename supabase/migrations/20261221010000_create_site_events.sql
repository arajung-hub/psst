-- 소개 페이지(psst-mac.vercel.app, arajung-hub.github.io/psst)에 들어온 시각과
-- 받기 버튼을 누른 시각을 남기는 표.
-- 사람을 알아볼 수 있는 값(IP, 쿠키, 기기 번호)은 넣지 않아요. visit_id는 페이지를 열 때마다
-- 새로 만드는 무작위 번호라서, 같은 방문 안에서 들어옴과 누름을 이어 보는 데만 써요.
-- 누구나 넣을 수만 있고, 읽기는 대시보드에서만 해요.
-- 2026-12-21 psst 프로젝트 SQL Editor에서 실행함.

create table if not exists public.site_events (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  event_name text not null check (
    event_name in ('page_view', 'download_click', 'releases_click', 'github_click')
  ),
  site text not null check (site in ('vercel', 'github_pages', 'other')),
  visit_id uuid not null,
  referrer_host text check (referrer_host is null or char_length(referrer_host) <= 100),
  target text check (target is null or char_length(target) <= 200),
  lang text check (lang is null or char_length(lang) <= 16)
);

comment on table public.site_events is
'Visits and download button clicks on the Psst site. No IP, cookie or device ID is stored.';

alter table public.site_events enable row level security;

revoke all on table public.site_events from anon, authenticated;
grant insert on table public.site_events to anon;

drop policy if exists "Allow anonymous site event inserts" on public.site_events;
create policy "Allow anonymous site event inserts"
on public.site_events
for insert
to anon
with check (
  event_name in ('page_view', 'download_click', 'releases_click', 'github_click')
  and site in ('vercel', 'github_pages', 'other')
  and (referrer_host is null or char_length(referrer_host) <= 100)
  and (target is null or char_length(target) <= 200)
);

create index if not exists site_events_created_at_idx
on public.site_events (created_at desc);
