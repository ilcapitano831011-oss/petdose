# PetDose

노령 반려동물(당뇨·심장병·만성신부전 등) 보호자를 위한 초단순 **원페이지(One-Page) 투약·피하수액·바이탈 트래커** Flutter 앱입니다.

## 주요 기능 (v2 완성본)

- **30초 온보딩 & 샘플 체험 분리**
  - 최초 실행 시 내 호칭 → 반려동물 → 첫 약품 30초 온보딩 제공(또는 샘플 데이터 체험 모드 별도 진입 및 초기화 가능)
- **원페이지 원탭 투약 · 과거 날짜 탐색 · 상세 완료**
  - 반응형 2행 헤더(360px 소형 화면·큰 글씨 대응) + `< 어제 · 오늘 >` 날짜 탐색 및 소급 기록
  - 완료된 시간대 자동 접기(아코디언) + 예정 시각 경과 시 지연 투약 앰버 강조
  - `[완료]` 탭으로 원탭 완료, `[완료]` 길게 누르기로 **실제 투여량(예: 피하수액 60ml 부분 투여)·투약 시각·1줄 메모** 기록
- **격일·요일 지정 반복 스케줄 & 약봉투 OCR 자동 입력**
  - 매일 / N일 간격(격일·3일 등) / 특정 요일(월·수·금) 설정 및 정확한 재고 일수·30일 이행률 계산
  - 동물병원 약봉투/처방전 텍스트를 붙여넣으면 약품명·용량·횟수·보유량을 자동 입력하는 `PrescriptionOcrParser` 내장
- **주사·피하수액 4부위 실루엣 맵 + 부음/피하기 제외**
  - 직전 부위 반대쪽 자동 추천 + 통증/부음 부위 피하기 원탭 제외
- **핵심 바이탈 3종 & 30초 안정 시 호흡수(SRR) 타이머**
  - 당뇨 혈당(mg/dL), 심장병 **안정 시 호흡수(SRR) 30초 원탭 카운터**, 체중(kg) 기록 및 주의 범위(예: SRR ≥ 30회/분) 경고
- **오프라인 한글 번들 1페이지 PDF & 수의사 QR/링크 공유**
  - SIL OFL `NanumGothic` TTF 폰트를 앱에 내장해 병원 지하/오프라인에서도 한글 깨짐 없는 A4 1페이지 PDF 생성
  - 진료실 즉시 공유용 QR · 읽기 전용 링크 · 카톡 요약 복사 지원
- **야간 간병 다크모드 · 시니어 큰 글씨 · Android 홈 화면 위젯**
  - 새벽 투약용 눈부심 억제 다크모드, 시니어 큰 글씨 스케일링, 소셜 계정 백업(Apple/Google/카카오), Android 홈 화면 위젯(`PetDoseWidgetProvider`)
- **가족 실시간 동기화 · 원격 푸시(FCM) · 리밸런싱된 Pro 페이월**
  - 무료: 반려동물 1마리 · 약품 5개까지 무료 / Pro: 다둥이·약품·가족 무제한 + 1페이지 PDF·QR
  - Supabase Realtime 인앱 동기화 알림 + `notify-family-dose` FCM Edge Function 포함

## 4계층 단방향 아키텍처

```
Data Layer      (lib/data/)       Models, Mock/Local/Supabase Repository, Preferences, HomeWidgetBridge, NotificationGateway, SubscriptionRepository
    ↓
Core Layer      (lib/core/)       DoseService, InventoryService, InjectionSiteService, ReportService, ReminderService, PdfReportService, PrescriptionOcrParser, VetShareLinkService, SubscriptionService
    ↓
EventBus Layer  (lib/event_bus/)  AppEventBus, AppEvent (sealed), AppStateController
    ↓
View Layer      (lib/view/)       MainShell, OnboardingScreen, HomeScreen, AddMedicationScreen, VitalCard, VetSummaryCard, VetQrShareSheet, SettingsSheet, PaywallSheet
```

## 실행 및 배포

### 1. 검증 (정적 분석 · 테스트)
```bash
flutter pub get
flutter analyze
flutter test
```

### 2. Supabase v2 적용 (실시간 가족 공유 + 원격 푸시)
1. Supabase SQL Editor에서 순서대로 실행:
   - [001_init_petdose.sql](supabase/migrations/001_init_petdose.sql)
   - [002_petdose_v2_features.sql](supabase/migrations/002_petdose_v2_features.sql)
2. (선택) 원격 가족 푸시 Edge Function 배포:
   - [supabase/functions/notify-family-dose/index.ts](supabase/functions/notify-family-dose/index.ts)
3. `--dart-define` 주입 실행:
```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
```

### 3. 프로덕션 빌드 (Web PWA / Android APK)
```bash
flutter build web --release
flutter build apk --release
```
