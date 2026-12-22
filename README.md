# 늦지맵 v2

## 앱 소개

| 항목 | 내용 |
|---|---|
| 앱 이름 | 늦지맵 |
| 부제 | 막차 놓침도, 약속 지각도 없는 스마트 출발 알림 |
| 카테고리 | 내비게이션 (Navigation) |
| 대상 사용자 | 늦거나 막차를 놓치기 일쑤인 대학생·직장인 |

- 약속 장소 도착 시간과 막차 시각에 맞춘 **출발 카운트다운 & 준비 알림**
- 집 주소 미등록·검색 오류와 정렬 기준 때문에 생기는 답답함 해결 (**출발지 칩 · 정렬 기준 칩**)
- '약속 모드'와 '막차 모드'를 전환해 **지각하지 않도록 최적의 준비·출발 타이밍** 제공

v1 → v2 한 문장: **"길 찾기"에서 "언제 나갈지 알려주는 앱"으로**

## 데모 영상

- 데모 영상 (1분): [링크 넣기]

## 실행 방법

```bash
# 1) 가짜 데이터 서버 — 터미널 1
npx json-server mock_server/db.json --port 3000

# 2) 앱 — 터미널 2
flutter pub get
flutter run -d chrome        # 가장 간단 (웹)
# 안드로이드 에뮬레이터: 자동으로 http://10.0.2.2:3000 사용
# 실제 기기: flutter run --dart-define=API_BASE=http://<PC의 IP>:3000
```

Line 2 timetable assets are included under `assets/data/`. If the source CSV in
`data/` is updated, regenerate the compact category files with
`python tool/prepare_line2_assets.py` before building the app.

> 안드로이드에서 `Cleartext HTTP traffic not permitted` 오류가 나면
> `android/app/src/main/AndroidManifest.xml` 의 `<application>` 태그에
> `android:usesCleartextTraffic="true"` 를 추가합니다 (로컬 http 서버 접속용).

## 화면 (디자인 가이드에 있는 화면만 구현)

| 화면 | 파일 | 전환 방식 |
|---|---|---|
| S1 홈 · 약속 모드 | `lib/screens/appointment_tab.dart` | 시작 화면 |
| S3 홈 · 막차 모드 | `lib/screens/last_train_tab.dart` | 모드 전환(SegmentedButton) + TabBarView 스와이프 |
| S2 경로 선택 | `lib/screens/route_list.dart` | `Navigator.push` / `pop` + 브랜드 Hero, 확정 시 `showDialog` |
| S4 출발지 설정 | `lib/screens/origin_sheet.dart` | `showModalBottomSheet` |
| S5 로딩 · 오류 · 빈 상태 | `lib/widgets/state_views.dart` | API 화면 공통 |
| S6 넓은 화면 | `lib/screens/home_screen.dart` | 폭 ≥ 600 이면 NavigationRail + 2단 |
| S7 다크패턴 비교 | `lib/screens/dark_pattern_comparison_screen.dart` | 반복 간섭의 교육용 시뮬레이션 |

## 상태 시연 방법 (데모 영상용)

| 보여줄 상태 | 방법 |
|---|---|
| 로딩 | 모든 GET 에 0.8초 지연이 들어가 있음 |
| 오류 | json-server 를 끄고 앱에서 새로고침 → "다시 시도" |
| 빈 상태 (약속 없음) | `db.json` 의 `"appointments"` 를 `[]` 로 바꾸고 실행 → "예시 약속으로 둘러보기" |
| 검색 결과 없음 | 출발지 설정에서 `송도동 1234` 입력 |
| 여유 0분 (주황 경고) | 경로 선택에서 `늦게 출발순` → 47분 경로 확정 |
| 넓은 화면 | 크롬 창을 600px 이상으로 넓히기 |

## 구현 범위 (가이드라인 준수)

- 약속·경로 화면은 `db.json` 데모 데이터를 사용하며, 출발지 선택은 경로에 반영되지 않음. 표시되는 경로·시간은 실제 이동 정보가 아님
- 일정 생성·준비 상태·경로 선택은 json-server POST/PATCH 를 사용
- 막차 화면은 `assets/data/` 의 실제 Line 2 CSV 추출본을 사용해 선택한 출발역에서 목적지까지 도착이 확인되는 직통 열차만 계산
- 막차 결과의 알람은 Android 로컬 알림으로 권장 출발 시각에 예약하며, 알림 및 정확한 알람 권한이 필요함 (웹에서는 미지원)
- 다크패턴 비교 화면은 반복 간섭(나깅)의 예시와 정직한 버전을 비교하는 교육용 시뮬레이션이며, 실제 알람을 설정하지 않음
- 홈에서 경로 선택으로 이동할 때 브랜드 아이콘 Hero를 사용하고, 모드 전환은 탭 스와이프와 넓은 화면의 AnimatedSwitcher로 처리하며 Reduce Motion 설정을 존중함
- **상태관리**: 화면 공유 데이터와 API 작업은 Provider 기반 `ScheduleViewModel` 에서 처리
- Line 2 화면은 검증된 한국 공휴일 달력(2024–2027)을 기준으로 평일은 `DAY`, 토요일은 `SAT` 시간표를 자동 선택. 일요일·공휴일·공휴일 데이터 미지원 연도는 계산하지 않으며 `END` 와 공란의 의미는 추정하지 않음
- 실제 로그인 · 회원가입 · 결제 · 외부 유료 API · 실제 개인정보 없음
- GPS와 지도 선택은 지원하지 않으며, 주소 검색과 데모 경로의 한계를 화면에 안내
- 코드 주석 `// P0x` = 닐슨 원칙 번호, 비즈니스 명칭은 가이드 글 · 셀프 논증과 동일

## 비즈니스 명칭 (코드 주석 · 가이드 글 · 셀프 논증 공통)

`모드 전환` · `출발지 칩` · `출발 카운트다운` · `준비 알림 타임라인` · `추천 경로 요약` ·
`정렬 기준 칩` · `정렬 설명 줄` · `경로 카드 목록` · `경로 확정 버튼` ·
`날짜별 운행일 자동 분류` · `출발역·도착역 검색` · `막차 확인 결과` ·
`출발지 설정` · `빠른 출발지` · `주소 검색창` · `검색 결과 목록` · `대체 경로` · `출발지 확정`
