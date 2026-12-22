# 늦지맵 아키텍처

```mermaid
flowchart TB
  App["main.dart: NeujiMapApp"]
  Provider["ChangeNotifierProvider: ScheduleViewModel"]
  VM["ScheduleViewModel"]
  Home["HomeScreen"]

  subgraph UI["Flutter 화면"]
    Appt["AppointmentTab"]
    Form["AppointmentFormDialog"]
    Origin["OriginSheet"]
    Routes["RouteListScreen / RouteListPane"]
    Last["LastTrainTab"]
    Dark["DarkPatternComparisonScreen"]
  end

  App --> Provider --> Home
  Provider --> VM
  Home --> Appt
  Home --> Last
  Home --> Dark
  Home --> Form
  Home --> Origin
  Home --> Routes

  Appt --> VM
  Form --> VM
  Routes --> VM
  Last --> VM
  Origin -->|주소 GET| Api
  Origin -->|선택 결과| Home
  Home -->|setOrigin: 표시용 상태| VM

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

`NeujiMapApp`이 `ScheduleViewModel`을 Provider로 제공하고, 약속·막차 화면과 약속 입력 폼이 이를 공유한다. 약속·경로 데이터는 Repository와 API를 통해 json-server에서 읽고 쓴다. 출발지 설정 시트는 주소 목록을 API에서 직접 조회하며, 선택 결과는 표시용 상태로만 저장된다.

Line 2 시간표는 앱에 포함된 CSV 자산을 `rootBundle`로 읽고 파서가 분류별 레코드로 변환해 캐시한다. 앱의 날짜 분류는 검증 가능한 평일 `DAY`와 토요일 `SAT`만 계산에 사용한다. Android 출발 알림은 별도의 알림 서비스가 예약하며, 다크패턴 비교 화면은 이 서비스를 호출하지 않는 교육용 시뮬레이션이다.

약속 경로 목록은 json-server의 데모 자료다. 선택한 출발지에 따라 경로가 달라지지 않으며, GPS·지도·실시간 지하철 API·AI 음성 기능은 구현되어 있지 않다.
