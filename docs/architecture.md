# 늦지맵 아키텍처

```mermaid
flowchart TB
  App["main.dart: NeujiMapApp"]
  Provider["ChangeNotifierProvider: ScheduleViewModel"]
  VM["ScheduleViewModel"]
  Home["HomeScreen"]

  subgraph UI["Flutter 화면"]
    Appt["AppointmentTab"]
    AppointmentDetail["AppointmentDetailScreen"]
    Form["AppointmentFormDialog"]
    DepartureSettings["AppointmentDepartureSettingsDialog"]
    HomeSettings["SavedHomeProfileDialog"]
    Routes["RouteListScreen / RouteListPane"]
    Last["LastTrainTab"]
    Dark["DarkPatternComparisonScreen (compact section)"]
  end

  subgraph DEPARTURE["약속 출발 정보"]
    DepartureCalculator["appointment_departure_calculator"]
    LocalSettings["AppointmentLocalSettingsStore"]
    Preferences["SharedPreferences"]
  end

  App --> Provider --> Home
  Provider --> VM
  Home --> Appt
  Home -->|일정 선택·상세로 이동| AppointmentDetail
  Home --> Last
  Home --> Form

  Appt --> VM
  AppointmentDetail --> VM
  AppointmentDetail --> Routes
  Form --> VM
  DepartureSettings --> VM
  HomeSettings --> VM
  Routes --> VM
  Last --> VM
  Last -->|막차 결과 아래 교육용 비교| Dark
  AppointmentDetail -->|약속 일시와 입력 시간| DepartureCalculator
  VM -->|로컬 출발 설정·저장된 집 역| AppointmentDetail
  VM --> LocalSettings --> Preferences
  AppointmentDetail -->|역 목록 요청·역 정보 저장| VM

  VM --> ScheduleRepo["ScheduleRepository"]
  ScheduleRepo --> HttpRepo["HttpScheduleRepository"]
  HttpRepo --> Api["Api"]
  Api -->|GET / POST / PATCH| JsonServer["json-server"]
  JsonServer --> Db["mock_server/db.json"]

  VM --> LineRepo["Line2TimetableRepository"]
  LineRepo -->|rootBundle 로드| Assets["assets/data/line2_*.csv"]
  Assets --> Parser["Line2 timetable parser"]
  Parser -->|파싱·분류별 캐시| LineRepo
  LineRepo -->|시간표 레코드| VM
  Last --> ServiceDay["Line2ServiceDayResolver"]
  ServiceDay -->|검증된 DAY / SAT 분류| VM
  VM --> Calculator["Line 2 last-train calculator"]
  Calculator -->|계산 결과| Last

  ServiceDay -->|공휴일 판별| Holidays["world_holidays: KR 달력"]

  VM --> Alarm["DepartureAlarmService"]
  Alarm --> AndroidService["AndroidLocalDepartureAlarmService"]
  AndroidService --> Plugin["flutter_local_notifications"]
  Plugin --> Android["Android 알림 시스템"]
```

`NeujiMapApp`이 `ScheduleViewModel`을 Provider로 제공하고 약속 목록·상세, 막차 화면, 약속 입력 폼이 이를 공유한다. 약속·경로 데이터는 Repository와 API를 통해 json-server에서 읽고 쓴다. 약속 상세의 선택적 2호선 역은 번들 시간표에서 가져와 약속별 PATCH로 저장하며, 역 간 이동 시간은 추정하지 않는다. 권장 출발 시각은 약속 도착 일시와 사용자가 입력한 이동 시간·안전 여유로 계산한다. 출발 설정과 수동 입력한 내 집 정보는 SharedPreferences에 로컬 저장하며 서버로 보내지 않는다.

Line 2 시간표는 앱에 포함된 CSV 자산을 `rootBundle`로 읽고 파서가 분류별 레코드로 변환해 캐시한다. 앱의 날짜 분류는 검증 가능한 평일 `DAY`와 토요일 `SAT`만 계산에 사용한다. Android 출발 알림은 막차 결과 카드의 실제 체크박스가 알림 서비스에 요청한다. 인접한 교육용 다크패턴 비교 섹션은 별도 시뮬레이션이며 알림 서비스를 호출하지 않는다.

약속 경로 목록은 json-server의 데모 자료이며 약속 출발 시각 계산에 사용되지 않는다. 저장한 집 주소로 이동 시간을 계산하지 않는다. GPS·지도·실시간 지하철 API·AI 음성 기능은 구현되어 있지 않다.
