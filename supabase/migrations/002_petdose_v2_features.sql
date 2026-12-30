-- PetDose v2: 격일/요일 반복 주기, 부분 투여량/메모, 핵심 바이탈(혈당·호흡수·체중), 원격 푸시 토큰

-- 1. 약품 반복 주기 컬럼 추가
alter table public.medications
  add column if not exists recurrence_type text not null default 'daily'
    check (recurrence_type in ('daily', 'every_n_days', 'specific_weekdays')),
  add column if not exists interval_days integer not null default 1 check (interval_days >= 1),
  add column if not exists weekdays jsonb not null default '[1,2,3,4,5,6,7]'::jsonb,
  add column if not exists start_date timestamptz;

-- 2. 투약 기록 실제 투여량 및 1줄 메모 컬럼 추가
alter table public.dose_logs
  add column if not exists actual_dosage double precision,
  add column if not exists memo text;

-- 3. 특이사항 관찰 기록 1줄 메모 컬럼 추가
alter table public.observation_notes
  add column if not exists memo text;

-- 4. 핵심 바이탈 3종 테이블 (당뇨 혈당 · 심장병 안정 시 호흡수 SRR · 체중)
create table if not exists public.vital_records (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets(id) on delete cascade,
  type text not null check (type in ('blood_glucose', 'respiratory_rate', 'weight')),
  value double precision not null,
  logged_by_nickname text not null,
  recorded_at timestamptz not null default now(),
  context_tag text,
  memo text
);

alter table public.vital_records enable row level security;

create policy "family members can manage vital_records"
  on public.vital_records for all
  using (
    exists (
      select 1 from public.pets p
      where p.id = vital_records.pet_id
        and public.is_family_member(p.family_id)
    )
  )
  with check (
    exists (
      select 1 from public.pets p
      where p.id = vital_records.pet_id
        and public.is_family_member(p.family_id)
    )
  );

-- 5. 가족 원격 푸시(FCM/APNs) 기기 토큰 테이블
create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  user_id uuid not null,
  platform text not null check (platform in ('android', 'ios', 'web')),
  push_token text not null,
  updated_at timestamptz not null default now(),
  unique (user_id, push_token)
);

alter table public.device_push_tokens enable row level security;

create policy "users can manage own push tokens"
  on public.device_push_tokens for all
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Realtime Publication에 vital_records 등록
alter publication supabase_realtime add table public.vital_records;
