-- PetDose Phase 2: Supabase PostgreSQL Schema, RLS, RPCs & Realtime Setup
-- Supabase Dashboard > SQL Editor에 그대로 붙여넣고 실행하세요.

create extension if not exists pgcrypto;

-- 1. 가족 그룹
create table if not exists public.families (
  id uuid primary key default gen_random_uuid(),
  invite_code text unique not null check (char_length(invite_code) = 6),
  created_at timestamptz not null default now()
);

-- 2. 가족 구성원
create table if not exists public.family_members (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  user_id uuid not null,
  nickname text not null,
  created_at timestamptz not null default now(),
  unique (family_id, user_id)
);

-- 3. 반려동물 (부음/피하기 주사 부위 목록 포함)
create table if not exists public.pets (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  name text not null,
  species text not null check (species in ('dog', 'cat')),
  weight_kg double precision not null default 5.0,
  avoided_sites jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

-- 4. 약품 / 인슐린 / 피하수액
create table if not exists public.medications (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets(id) on delete cascade,
  name text not null,
  type text not null check (type in ('pill', 'injection', 'fluid')),
  dosage_amount double precision not null,
  dosage_unit text not null,
  stock_remaining double precision not null default 0,
  schedule_times jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

-- 5. 투약 기록 (실시간 중복 투약 방지)
create table if not exists public.dose_logs (
  id uuid primary key default gen_random_uuid(),
  medication_id uuid not null references public.medications(id) on delete cascade,
  logged_by_nickname text not null,
  administered_at timestamptz not null default now(),
  schedule_slot text,
  injection_site text,
  symptom_tags jsonb not null default '[]'::jsonb
);

-- 6. 특이사항 원탭 메모 (수의사 리포트용)
create table if not exists public.observation_notes (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets(id) on delete cascade,
  tag text not null,
  logged_by_nickname text not null,
  recorded_at timestamptz not null default now()
);

-- RLS 활성화
alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.pets enable row level security;
alter table public.medications enable row level security;
alter table public.dose_logs enable row level security;
alter table public.observation_notes enable row level security;

-- 가족 구성원 여부 검증 함수
create or replace function public.is_family_member(target_family_id uuid)
returns boolean
language sql
security definer
stable
as $$
  select exists (
    select 1
    from public.family_members fm
    where fm.family_id = target_family_id
      and fm.user_id = auth.uid()
  );
$$;

-- RLS 정책
create policy "family members can view family"
  on public.families for select
  using (public.is_family_member(id));

create policy "family members can view members"
  on public.family_members for select
  using (public.is_family_member(family_id));

create policy "family members can update own nickname"
  on public.family_members for update
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "family members can manage pets"
  on public.pets for all
  using (public.is_family_member(family_id))
  with check (public.is_family_member(family_id));

create policy "family members can manage medications"
  on public.medications for all
  using (
    exists (
      select 1 from public.pets p
      where p.id = medications.pet_id
        and public.is_family_member(p.family_id)
    )
  )
  with check (
    exists (
      select 1 from public.pets p
      where p.id = medications.pet_id
        and public.is_family_member(p.family_id)
    )
  );

create policy "family members can manage dose_logs"
  on public.dose_logs for all
  using (
    exists (
      select 1
      from public.medications m
      join public.pets p on p.id = m.pet_id
      where m.id = dose_logs.medication_id
        and public.is_family_member(p.family_id)
    )
  )
  with check (
    exists (
      select 1
      from public.medications m
      join public.pets p on p.id = m.pet_id
      where m.id = dose_logs.medication_id
        and public.is_family_member(p.family_id)
    )
  );

create policy "family members can manage observation_notes"
  on public.observation_notes for all
  using (
    exists (
      select 1 from public.pets p
      where p.id = observation_notes.pet_id
        and public.is_family_member(p.family_id)
    )
  )
  with check (
    exists (
      select 1 from public.pets p
      where p.id = observation_notes.pet_id
        and public.is_family_member(p.family_id)
    )
  );

-- RPC 1: 새 가족 그룹 생성 (6자리 초대 코드 자동 발급 + 생성자 등록)
create or replace function public.create_family_with_member(p_nickname text)
returns jsonb
language plpgsql
security definer
as $$
declare
  v_code text;
  v_family public.families;
begin
  v_code := upper(substr(encode(gen_random_bytes(4), 'hex'), 1, 6));
  insert into public.families (invite_code)
  values (v_code)
  returning * into v_family;

  insert into public.family_members (family_id, user_id, nickname)
  values (v_family.id, auth.uid(), coalesce(nullif(trim(p_nickname), ''), '보호자'));

  return to_jsonb(v_family);
end;
$$;

-- RPC 2: 6자리 초대 코드로 가족 그룹 합류
create or replace function public.join_family_by_code(p_invite_code text, p_nickname text)
returns jsonb
language plpgsql
security definer
as $$
declare
  v_family public.families;
begin
  select * into v_family
  from public.families
  where upper(invite_code) = upper(trim(p_invite_code))
  limit 1;

  if v_family.id is null then
    return null;
  end if;

  insert into public.family_members (family_id, user_id, nickname)
  values (v_family.id, auth.uid(), coalesce(nullif(trim(p_nickname), ''), '가족'))
  on conflict (family_id, user_id)
  do update set nickname = excluded.nickname;

  return to_jsonb(v_family);
end;
$$;

-- Realtime Publication 등록 (가족 기기 간 즉시 동기화)
alter publication supabase_realtime add table public.family_members;
alter publication supabase_realtime add table public.pets;
alter publication supabase_realtime add table public.medications;
alter publication supabase_realtime add table public.dose_logs;
alter publication supabase_realtime add table public.observation_notes;
