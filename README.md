# 늦지맵 v2

## 앱 소개

| 항목 | 내용 |
|---|---|
| 앱 이름 | 늦지맵 |
| 부제 | 약속 일정과 2호선 막차 정보를 바탕으로 출발 준비를 돕는 앱 |
| 카테고리 | 내비게이션 (Navigation) |
| 대상 사용자 | 늦거나 막차를 놓치기 일쑤인 대학생·직장인 |

- 입력한 약속을 저장하고 준비 상태를 확인하는 **약속 기능**
- 다가오는 약속을 도착 시각 순으로 보고 선택할 수 있는 **약속 목록**
- 약속 도착 시각에서 직접 입력한 이동 시간과 안전 여유를 빼서 권장 출발 시각을 계산하는 **출발 준비 기능**
- 실제 서울 지하철 2호선 시간표로 목적지 도착이 확인되는 열차를 계산하는 **막차 기능**
- 반복 간섭의 다크패턴과 정직한 대안을 비교하는 **교육용 시뮬레이션**

내 집 이름·주소, 선택적으로 저장한 2호선 역·걷는 시간과 출발 설정은 기기에만 저장됩니다. 역은 직접 선택하며 집 주소로 이동 시간을 계산하거나 역을 추정하지 않습니다. 경로 선택 화면의 경로와 소요 시간은 데모 데이터이며 실제 이동 정보가 아닙니다.

## 데모 영상

- 기말 발표 영상 (12분): [https://www.youtube.com/watch?v=M2oPp-YQGj8](https://www.youtube.com/watch?v=M2oPp-YQGj8)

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

## 화면과 내비게이션

| 화면 | 파일 | 전환 방식 |
|---|---|---|
| 약속 목록 | `lib/screens/appointment_tab.dart` | 도착 시각 순으로 미래 일정을 표시 |
| 약속 상세 | `lib/screens/appointment_detail_screen.dart` | 약속 행을 눌러 `Navigator.push`; 역 선택과 출발 계산 |
| 약속 추가 | `lib/screens/appointment_form_dialog.dart` | 목록의 `+ 약속 추가` 버튼에서 폼 대화상자 |
| 출발 정보 설정 | `lib/screens/appointment_departure_settings_dialog.dart` | 예상 이동 시간, 안전 여유 입력 |
| 내 집 등록·수정 | `lib/screens/appointment_departure_settings_dialog.dart` | 이름 또는 주소와 선택적 2호선 역·걷는 시간을 기기에 저장·삭제 |
| 데모 경로 | `lib/screens/route_list.dart` | 약속 상세의 보조 링크에서 `Navigator.push`; 실제 이동 정보가 아님 |
| 2호선 막차 찾기 | `lib/screens/last_train_tab.dart` | 홈의 막차 모드 |
| 교육용 다크패턴 비교 | `lib/screens/dark_pattern_comparison_screen.dart` | 막차 결과의 실제 알람 설정 근처; 시뮬레이션은 알림을 설정하지 않음 |
| 넓은 화면 내비게이션 | `lib/screens/home_screen.dart` | 폭 600px 이상에서 NavigationRail 사용 |
| 공통 상태 화면 | `lib/widgets/state_views.dart` | 로딩·오류·빈 상태 표시 |

휴대폰 화면은 모드 전환과 스와이프를 지원합니다. 약속 상세 화면 전환에는 브랜드 Hero를 사용하고, 넓은 화면의 전환은 Reduce Motion 설정을 고려합니다. 자세한 내용은 [docs/menu.md](docs/menu.md)를 참고하세요.

## 상태 시연 방법 (데모 영상용)

| 보여줄 상태 | 방법 |
|---|---|
| 로딩 | 모든 GET 에 0.8초 지연이 들어가 있음 |
| 오류 | json-server 를 끄고 앱에서 새로고침 → "다시 시도" |
| 빈 상태 (약속 없음) | `db.json` 의 `"appointments"` 를 `[]` 로 바꾸고 실행 → 빈 안내와 "+ 약속 추가" 버튼 |
| 출발 시각 계산 | 약속을 등록한 뒤 출발 정보에서 예상 이동 시간과 안전 여유 입력 |
| 넓은 화면 | 크롬 창을 600px 이상으로 넓히기 |

## 구현 범위 (가이드라인 준수)

- 약속 생성 폼은 제목·장소·날짜·도착 시각을 검증하고 json-server POST 로 저장
- 약속 모드의 권장 출발 시각은 약속 도착 일시에서 사용자가 입력한 예상 이동 시간과 안전 여유를 빼서 계산. 약속 날짜·도착 시각 또는 이동 시간이 없으면 계산하지 않음
- 출발지 표시명, 예상 이동 시간, 안전 여유와 수동 입력한 내 집 이름·주소는 SharedPreferences로 기기에 저장. 내 집 주소로 이동 시간을 추정하지 않음
- 다가오는 약속은 실제 도착 날짜·시각 기준으로 정렬하고, 선택한 약속 상세와 출발 계산을 표시
- 약속 상세에서 실제 번들 시간표의 2호선 역을 선택하고 약속별로 PATCH 저장. 역 선택은 수동 이동 시간 계산에 영향을 주지 않음
- 내 집에 2호선 역·걷는 시간을 선택적으로 저장할 수 있으며, 역 이름이 현재 시간표의 역 목록에 있을 때만 막차 모드 기본값으로 사용
- 경로 선택 화면은 `db.json`의 데모 경로를 표시하며, 선택한 출발지와 무관하고 실제 이동 시간으로 사용할 수 없음
- 일정 조회는 GET, 일정 생성은 POST, 준비 상태·경로 선택 변경은 PATCH 를 사용
- 막차 화면은 `assets/data/` 의 실제 Line 2 CSV 추출본을 사용해 선택한 출발역에서 목적지까지 도착이 확인되는 직통 열차만 계산
- 막차 결과의 알람은 Android 로컬 알림으로 권장 출발 시각에 예약하며, 알림 및 정확한 알람 권한이 필요함 (웹에서는 미지원)
- 막차 결과 옆의 교육용 반복 간섭 비교는 ×/○ 버전의 거절 반응을 시연하며, 실제 알람 체크박스와 분리되어 알림을 설정하거나 권한을 요청하지 않음
- 약속 상세 화면 전환에는 브랜드 아이콘 Hero를 사용하고, 모드 전환은 탭 스와이프와 넓은 화면의 AnimatedSwitcher로 처리하며 Reduce Motion 설정을 존중함
- **상태관리**: 화면 공유 데이터와 API 작업은 Provider 기반 `ScheduleViewModel` 에서 처리
- Line 2 화면은 검증된 한국 공휴일 달력(2024–2027)을 기준으로 평일은 `DAY`, 토요일은 `SAT` 시간표를 자동 선택. 일요일·공휴일·공휴일 데이터 미지원 연도는 계산하지 않으며 `END` 와 공란의 의미는 추정하지 않음
- 실제 로그인 · 회원가입 · 결제 · 외부 유료 API · 실제 개인정보 없음
- GPS·지도 선택·환승 경로는 구현되지 않음
- 막차 정보에 대해 한국어 상황 인식 TTS 음성 안내를 구현했으며, 생성형 AI API가 아닌 규칙 기반입니다
- 코드 주석 `// P0x` = 닐슨 원칙 번호, 비즈니스 명칭은 가이드 글 · 셀프 논증과 동일

## 비즈니스 명칭 (코드 주석 · 가이드 글 · 셀프 논증 공통)

`모드 전환` · `다가오는 약속 목록` · `+ 약속 추가` · `권장 출발 시각 계산` · `출발 정보 입력` · `내 집 등록` · `준비 체크리스트` · `데모 경로 보기` ·
`정렬 기준 칩` · `정렬 설명 줄` · `경로 카드 목록` · `경로 확정 버튼` ·
`날짜별 운행일 자동 분류` · `출발역·도착역 검색` · `막차 확인 결과`

최종 제출 문서는 [docs/goal.md](docs/goal.md), [docs/progress.md](docs/progress.md), [docs/menu.md](docs/menu.md), [docs/portfolio.md](docs/portfolio.md), [docs/architecture.md](docs/architecture.md), [docs/data_flow.md](docs/data_flow.md)에 정리했습니다. 실제 테스트·스크린샷·발표 자료 등 미제공 증빙은 해당 문서에서 별도로 표시합니다.
