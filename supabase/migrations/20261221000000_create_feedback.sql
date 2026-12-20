-- 소개 페이지의 "의견 남기기"에서 들어오는 글을 모으는 표.
-- 누구나 넣을 수만 있고, 읽기와 고치기는 대시보드(서비스 키)에서만 해요.
-- 2026-12-21 psst 프로젝트 SQL Editor에서 실행함.

create table if not exists public.feedback (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  message text not null check (char_length(btrim(message)) between 2 and 2000),
  contact text check (contact is null or char_length(contact) <= 200),
  source text not null default 'site' check (source in ('site', 'app')),
  lang text check (lang is null or lang in ('ko', 'en', 'ja'))
);

comment on table public.feedback is
'Feedback sent from the Psst site. Insert only for anon; read it in the dashboard.';

alter table public.feedback enable row level security;

revoke all on table public.feedback from anon, authenticated;
grant insert on table public.feedback to anon;

drop policy if exists "Allow anonymous feedback inserts" on public.feedback;
create policy "Allow anonymous feedback inserts"
on public.feedback
for insert
to anon
with check (
  char_length(btrim(message)) between 2 and 2000
  and (contact is null or char_length(contact) <= 200)
  and source in ('site', 'app')
);

create index if not exists feedback_created_at_idx
on public.feedback (created_at desc);

-- 앱 안 "의견 보내기"에서 보낼 때 버그를 찾기 쉽도록 앱 버전과 macOS 버전을 함께 받아요.
-- 2026-12-21 추가 실행함.
alter table public.feedback
  add column if not exists app_version text check (app_version is null or char_length(app_version) <= 32),
  add column if not exists os_version text check (os_version is null or char_length(os_version) <= 32);
