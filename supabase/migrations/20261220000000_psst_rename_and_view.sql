-- Psst 이름 반영과 요약 뷰 권한 정리.
-- 2026-12-20 psst 프로젝트 SQL Editor에서 실행함.

comment on table public.analytics_events is
'Anonymous, opt-in product usage events for Psst. No Zoom device state or personal account data is stored.';

-- 요약 뷰가 만든 사람 권한이 아니라 읽는 사람 권한으로 돌게 한다(Supabase 보안 점검 항목).
alter view public.analytics_daily_summary set (security_invoker = on);
