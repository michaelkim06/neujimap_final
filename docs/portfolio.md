# 늦지맵 개발 포트폴리오 (11–15주)

> **주차 배정 유의:** Git 이력에 기록된 구현 커밋 날짜는 2026-12-22와 2026-12-23이지만, 저장소에는 수업 일정표나 주차별 작업일지가 없다. 따라서 아래 주차별 항목은 확인된 프로젝트 마일스톤을 제출 양식에 맞춰 묶은 것이며, 해당 기능이 실제 그 주차에 개발됐다는 뜻은 아니다. 각 활동의 수업 주차 귀속은 **미확인**이다.
>
> AI 협업 내용은 [progress.md](progress.md)에 기록된 프로젝트 전반의 판단만 요약한다. 주차별 AI 제안 원문이나 각 제안의 정확한 시점은 확인되지 않는다.

## 11주차 — 앱 기반과 상태 관리

- **개발 목표:** 초기 화면 흐름에 공유 상태와 저장 경로를 연결하는 것. 주차별 목표 기록은 **미확인**.
- **실제 구현:** 초기 Flutter UI 및 Provider 기반 일정 상태 관리·json-server 연동이 Git 이력에 있다. 해당 주차 구현이라는 귀속은 **미확인**.
- **근거:** `37aebf3`, `5370d18`; [main.dart](../lib/main.dart), [schedule_view_model.dart](../lib/schedule_view_model.dart), [schedule_repository.dart](../lib/schedule_repository.dart), [api.dart](../lib/api.dart).
- **AI 협업:** 이 마일스톤에 대응하는 주차별 AI 제안·판단 기록은 없음.
- **문제와 개선:** 화면 중심 초기 상태에서 Provider/ViewModel과 Repository/API를 통한 공유·저장 구조로 확장했다.
- **증빙 대기:** 주차별 계획·작업일지, 당시 화면 캡처 및 주차를 확인할 수 있는 수업 일정.

## 12주차 — 실제 2호선 시간표와 막차 계산

- **개발 목표:** 원본 시간표에서 목적지 도착이 확인되는 직통 막차를 계산하는 것. 주차별 목표 기록은 **미확인**.
- **실제 구현:** CSV 파서, 목적지 도착 확인 계산기, 로컬 자산 저장소, 평일 `DAY`·토요일 `SAT` 분류가 확인된다. `END`와 공란을 임의의 휴일 분류로 해석하지 않는다. 주차 귀속은 **미확인**.
- **근거:** `d6cdf42`, `51d8faf`, `fb7d403`, `f1be38b`; [line2_timetable_parser.dart](../lib/data/line2_timetable_parser.dart), [line2_last_train_calculator.dart](../lib/data/line2_last_train_calculator.dart), [line2_timetable_repository.dart](../lib/data/line2_timetable_repository.dart), [line2_service_day_resolver.dart](../lib/data/line2_service_day_resolver.dart), [시간표 자산](../assets/data/), [관련 테스트](../test/).
- **AI 협업:** 문서화된 프로젝트 전반 결정으로 로컬 시간표 자산·직통 도착 검증·5분 여유를 수용했고, `END`·공란의 의미를 추정하지 않기로 했다. 주차별 시점은 **미확인**.
- **문제와 개선:** 시간표 분류의 의미가 확인되지 않는 경우 계산을 지원하지 않고, 실제 레코드의 운행 정보로 목적지 도착을 확인하도록 했다.
- **증빙 대기:** 주차별 실행 화면·원본 CSV 대조 기록 및 실제 주차를 확인할 자료.

## 13주차 — Android 출발 알림과 다크패턴 비교

- **개발 목표:** 막차 결과에 선택적 Android 알림을 연결하고, 반복 간섭의 영향을 교육용으로 비교하는 것. 주차별 목표 기록은 **미확인**.
- **실제 구현:** Android 로컬 알림 서비스와 반복 간섭 비교 화면이 Git 이력에 있다. 비교 화면의 알람 버튼은 교육용 피드백만 보이며 실제 알림을 예약하지 않는다. 주차 귀속은 **미확인**.
- **근거:** `fdfccd4`, `8e4a6c7`; [departure_alarm_service.dart](../lib/data/departure_alarm_service.dart), [dark_pattern_comparison_screen.dart](../lib/screens/dark_pattern_comparison_screen.dart), [알림 테스트](../test/departure_alarm_service_test.dart).
- **AI 협업:** 문서화된 프로젝트 전반 결정은 Android 권한·예약 오류 처리를 적용하고 교육용 화면을 실제 알람과 분리한 것이다. 주차별 제안 기록은 없음.
- **문제와 개선:** 권한 거부, 지난 출발 시각, Android 외 플랫폼은 성공으로 가장하지 않고 사용자에게 안내하도록 했다.
- **증빙 대기:** Android 실기기 예약·취소 확인, 권한 처리 화면 및 주차별 작업 기록. 실기기 결과는 현재 확인되지 않음.

## 14주차 — 화면 전환과 Reduce Motion

- **개발 목표:** 기존 화면 구조에 일관된 전환 효과를 적용하고 움직임 감소 설정을 존중하는 것. 주차별 목표 기록은 **미확인**.
- **실제 구현:** 경로 화면 전환과 브랜드 Hero, 모드 전환 효과 및 Reduce Motion 처리가 추가됐다. 주차 귀속은 **미확인**.
- **근거:** `b6aba65`; [home_screen.dart](../lib/screens/home_screen.dart), [route_list.dart](../lib/screens/route_list.dart), [widget 테스트](../test/widget_test.dart).
- **AI 협업:** 문서화된 프로젝트 전반 결정으로 적절한 화면 전환에 Hero를 적용하고 Reduce Motion을 고려했다. 주차별 시점은 **미확인**.
- **문제와 개선:** 탭 기반 화면에는 Navigator Hero를 억지로 적용하지 않고 모드 전환 애니메이션을 사용하며, 넓은 화면과 접근성 설정을 고려했다.
- **증빙 대기:** 애니메이션 전·후 화면 영상, Reduce Motion 동작 캡처 및 주차별 작업 기록.

## 15주차 — 약속 입력과 위치 기능의 정확한 안내

- **개발 목표:** 약속을 사용자 입력으로 생성하고, 지원되지 않는 경로·위치 기능을 실제 기능처럼 보이지 않게 하는 것. 주차별 목표 기록은 **미확인**.
- **실제 구현:** 필수 입력 폼과 날짜·시간 선택, POST 저장 흐름을 추가했다. 출발지 선택은 표시용이며 약속 경로는 데모 자료라고 명시하고, GPS·지도 기능이 있는 것처럼 보이지 않도록 수정했다. 주차 귀속은 **미확인**.
- **근거:** `52c5edd`, `743fdcd`; [appointment_form_dialog.dart](../lib/screens/appointment_form_dialog.dart), [appointment_tab.dart](../lib/screens/appointment_tab.dart), [origin_sheet.dart](../lib/screens/origin_sheet.dart), [route_list.dart](../lib/screens/route_list.dart), [widget 테스트](../test/widget_test.dart).
- **AI 협업:** 문서화된 프로젝트 전반 결정으로 고정 데모 일정 대신 실제 입력 폼을 수용했다. 출발지 기반 경로가 존재하지 않는 점을 반영해 데모로 명시하도록 수정했고, GPS·지도·환승·AI 음성 기능은 구현 범위에서 보류했다. 주차별 시점은 **미확인**.
- **문제와 개선:** 기존 고정 일정 생성과 출발지에 따라 달라지지 않는 경로의 오해 가능성을 사용자 입력 및 명확한 데모 안내로 개선했다.
- **증빙 대기:** 사용자 입력·POST 성공 화면, 실제 사용자 평가, 주차별 작업 기록. 사용자 평가 결과는 현재 확인되지 않음.

## 공통 증빙 현황

- 데모 영상: [링크 넣기]
- 주차별 수업 일정·개발 일지 및 AI 제안 원문: **미등록**
- 사용자 테스트와 Android 실기기 결과: **미등록**
- 앱스토어 목업 스크린샷 3장 및 최종 발표 자료: **미등록**
- `6589977`과 `56c8892`는 최종 제출 문서 커밋이며, 특정 개발 주차의 기능 구현 증거로 배정하지 않았다.

기능 범위와 AI 협업 의사결정의 상세 요약은 [progress.md](progress.md), 앱의 실제 동작은 [README.md](../README.md)를 참고한다. 이 문서는 주차별 활동이나 테스트를 새로 주장하지 않으며, 해당 정보가 확인되면 주차 배정과 증빙을 보완해야 한다.
