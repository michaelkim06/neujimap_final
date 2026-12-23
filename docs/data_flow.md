# 늦지맵 데이터 흐름

```mermaid
flowchart TB
  VM["Shared Provider: ScheduleViewModel"]
  Api["Api"]
  Server["json-server"]
  Db["mock_server/db.json"]
  Api -->|HTTP| Server --> Db

  subgraph LT["실제 Line 2 막차 계산"]
    User["사용자"]
    Tab["LastTrainTab"]
    Resolver["Line2ServiceDayResolver"]
    Holidays["world_holidays: KR 달력"]
    Unsupported["미지원 날짜 안내"]
    Repo["AssetLine2TimetableRepository"]
    Assets["앱 번들 CSV: DAY / SAT / END / 공란"]
    Parser["CSV parser"]
    Stations["선택 가능한 역 목록"]
    Calculator["목적지 도착 검증 계산기"]
    Result["막차 출발·도착 및 권장 출발 시각"]
    Check["알람 설정 체크박스"]
    Education["교육용 다크패턴 비교 섹션"]
    SimulationNotice["교육용 시뮬레이션 안내"]
    AlarmService["AndroidLocalDepartureAlarmService"]
    Notification["Android 로컬 알림"]

    User -->|운행 날짜 선택| Tab
    User -->|출발역·도착역·걷는 시간 입력| Tab
    Tab --> Resolver
    Holidays -->|검증된 공휴일 정보| Resolver
    Resolver -->|평일 DAY / 토요일 SAT| VM
    Resolver -->|일요일·공휴일·미검증 연도| Unsupported
    VM -->|해당 분류 시간표 요청| Repo
    Repo -->|rootBundle에서 읽기| Assets
    Assets --> Parser
    Parser -->|파싱 후 분류별 캐시| Repo
    Repo -->|파싱된 시간표 레코드| VM
    VM -->|역 목록 파생| Stations
    Stations --> Tab
    Tab -->|현재 시각과 계산 요청| VM
    VM -->|시간표 레코드와 입력| Calculator
    Calculator --> Result --> Tab
    Result --> Check
    Result --> Education
    Education -->|시뮬레이션 알람 버튼| SimulationNotice
    Check -->|선택 시 권장 출발 시각 예약| VM
    VM --> AlarmService
    AlarmService -->|권한·예약 시각 확인| Notification
  end

  subgraph APPT["약속 생성"]
    UserForm["사용자 입력"]
    Form["AppointmentFormDialog"]
    ScheduleRepo["HttpScheduleRepository"]
    Updated["생성 결과를 약속 목록 상태에 반영"]

    UserForm --> Form
    Form -->|필수값 검증 후 draft 전달| VM
    VM --> ScheduleRepo
    ScheduleRepo -->|POST /appointments| Api
    Server -->|생성한 약속 응답| VM
    VM --> Updated
  end

  subgraph APPOINTMENTS["약속 목록과 상세"]
    AppointmentList["AppointmentTab: 미래 약속을 도착 시각순으로 표시"]
    Detail["AppointmentDetailScreen"]
    StationPicker["출발역·도착역 선택 (선택 사항)"]
    Line2Names["번들된 실제 2호선 역 목록"]
    StationSave["약속별 역 정보 저장"]

    VM -->|GET /appointments 결과| AppointmentList
    User -->|약속 선택| AppointmentList
    AppointmentList -->|Navigator.push| Detail
    Detail --> StationPicker
    Detail -->|역 목록 요청| VM
    VM -->|유효한 저장 집 역은 출발역 기본값| Detail
    VM -->|Line2TimetableRepository| Line2Names
    Line2Names --> StationPicker
    StationPicker --> StationSave
    StationSave -->|PATCH /appointments/:id| VM
    VM --> ScheduleRepo
    ScheduleRepo -->|PATCH| Api
  end

  subgraph DEPARTURE["약속 권장 출발 시각"]
    DetailTab["AppointmentDetailScreen"]
    DepartureUser["사용자 입력: 예상 이동 시간·안전 여유·선택 출발명"]
    DepartureDialog["AppointmentDepartureSettingsDialog"]
    HomeDialog["SavedHomeProfileDialog"]
    LocalStore["SharedPreferencesAppointmentSettingsStore"]
    Preferences["기기 로컬 SharedPreferences"]
    DepartureCalc["약속 일시 - 이동 시간 - 안전 여유"]
    DepartureResult["권장 출발 시각·실시간 카운트다운"]
    Missing["출발 정보 입력 필요"]

    DepartureUser --> DepartureDialog
    DepartureDialog --> VM
    HomeDialog --> VM
    VM --> LocalStore --> Preferences
    VM -->|약속·로컬 설정 상태| DetailTab
    DetailTab -->|약속 일시와 수동 입력 시간| DepartureCalc
    DepartureCalc -->|필수 정보 있음| DepartureResult --> DetailTab
    DepartureCalc -->|약속 일시 또는 이동 시간 없음| Missing --> DetailTab
  end

  subgraph ROUTES["출발지와 무관한 데모 경로"]
    DemoEntry["약속 상세의 데모 경로 링크"]
    RouteUI["경로 선택 화면"]

    DemoEntry --> RouteUI
    RouteUI --> VM
    VM -->|GET /routes?appointmentId=...&_sort=...| Api
    Server -->|데모 경로 응답| RouteUI
    RouteUI -->|경로 확정| VM
    VM -->|PATCH /appointments/:id| Api
  end
```

## 흐름 설명

- **막차:** 사용자가 운행 날짜를 선택하면 `Line2ServiceDayResolver`가 한국 공휴일 정보를 확인해 평일 `DAY` 또는 토요일 `SAT`를 결정한다. 코드에서 검증 대상으로 둔 2024–2027년을 벗어나거나, 일요일·공휴일이면 계산을 지원하지 않는다. 선택된 분류의 CSV 자산을 앱에서 읽어 파싱하고 캐시한 뒤 역 목록과 시간표 레코드로 사용한다. 자산에는 `END`와 공란 분류도 포함되어 있지만, UI는 그 의미를 추측해 적용하지 않는다.
- **계산 결과:** 사용자가 출발역과 도착역, 걷는 시간을 선택하면 계산기는 같은 Line 2 열차 운행 정보로 목적지 도착이 확인되는 직통 열차만 살핀다. 현재 시각에서 걷는 시간과 5분 안전 여유를 고려할 수 있는 가장 늦은 열차를 고르고, 열차 출발·목적지 도착·권장 출발 시각을 표시한다. 자정 이후 시각은 운행 기준 날짜의 시간 오프셋으로 유지한다.
- **선택적 알람:** 결과 카드에서 알람을 켜면 권장 출발 시각을 Android 로컬 알림으로 예약한다. Android 알림 및 정확한 알람 권한이 필요하고, 지난 시각이나 지원되지 않는 플랫폼에서는 예약되지 않는다.
- **교육용 비교:** 실제 알람 체크박스 근처에서 ×/○ 반복 간섭 비교를 펼쳐 볼 수 있다. ×는 “괜찮아요” 뒤에도 요청을 유지하고, ○는 거절을 앱 세션 동안 기억한다. 시뮬레이션 버튼은 안내만 표시하며 알림 서비스나 권한을 요청하지 않는다.
- **약속 생성:** 입력 폼이 필수 항목을 검증한 후 `ScheduleViewModel` → `HttpScheduleRepository` → `Api` 순서로 `POST /appointments`를 보낸다. 서버 응답은 Provider의 약속 목록 상태에 반영된다.
- **약속 목록·상세:** 목록은 미래 도착 일시 기준 오름차순이다. 선택한 약속 상세에서 제목·장소·도착 일시와 선택적 출발역·도착역을 확인한다. 역 목록은 앱 번들 시간표에서 가져오며, 선택값은 해당 약속에 `PATCH /appointments/:id`로 저장된다. 저장된 집 역은 유효한 2호선 역인 경우 출발역 기본값으로만 제안한다.
- **약속 출발 시각:** 사용자가 예상 이동 시간과 안전 여유(기본 5분)를 입력하고, 선택적으로 출발지 표시명과 내 집 이름·주소를 저장한다. 설정과 내 집 정보는 기기의 SharedPreferences에만 저장된다. 계산은 약속의 실제 날짜·도착 시각에서 수동 입력 이동 시간과 안전 여유를 뺀다. 출발·도착역 선택, 내 집 주소, 데모 경로로 이동 시간을 추정하지 않으며, 약속 일시 또는 이동 시간이 없으면 계산하지 않는다.
- **데모 경로:** 경로 화면은 `GET /routes`로 json-server의 고정 데모 자료를 조회하며, 요청에는 약속 ID와 정렬 기준만 포함된다. 경로 선택 변경은 약속에 PATCH로 저장될 수 있지만, 실제 길찾기나 약속 출발 시각 계산을 의미하지 않는다.

이 흐름에는 GPS, 지도 서비스, 실시간 지하철 API 또는 AI 음성 기능이 포함되지 않는다.
