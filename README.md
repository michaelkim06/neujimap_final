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
# 1) 가짜 데이터 서버 (GET 전용) — 터미널 1
npx json-server mock_server/db.json --port 3000

# 2) 앱 — 터미널 2
flutter pub get
flutter run -d chrome        # 가장 간단 (웹)
# 안드로이드 에뮬레이터: 자동으로 http://10.0.2.2:3000 사용
# 실제 기기: flutter run --dart-define=API_BASE=http://<PC의 IP>:3000
```

> 안드로이드에서 `Cleartext HTTP traffic not permitted` 오류가 나면
> `android/app/src/main/AndroidManifest.xml` 의 `<application>` 태그에
> `android:usesCleartextTraffic="true"` 를 추가합니다 (로컬 http 서버 접속용).

## 화면 (디자인 가이드에 있는 화면만 구현)

| 화면 | 파일 | 전환 방식 |
|---|---|---|
| S1 홈 · 약속 모드 | `lib/screens/appointment_tab.dart` | 시작 화면 |
| S3 홈 · 막차 모드 | `lib/screens/last_train_tab.dart` | 모드 전환(SegmentedButton) + TabBarView 스와이프 |
| S2 경로 선택 | `lib/screens/route_list.dart` | `Navigator.push` / `pop`, 확정 시 `showDialog` |
| S4 출발지 설정 | `lib/screens/origin_sheet.dart` | `showModalBottomSheet` |
| S5 로딩 · 오류 · 빈 상태 | `lib/widgets/state_views.dart` | 모든 GET 화면 공통 |
| S6 넓은 화면 | `lib/screens/home_screen.dart` | 폭 ≥ 600 이면 NavigationRail + 2단 |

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

- **UI만 구현**: 카운트다운·도착 시각·경로는 모두 `db.json` 의 가짜 값. 실제 경로 계산·추천 알고리즘 없음
- **GET 만 사용**: POST · PUT · DELETE · 영구 저장 없음 (출발지·경로 선택은 앱을 끄면 초기화)
- **상태관리**: `setState` 만 사용. 여러 화면이 공유하는 값은 `// STATE:` 주석으로 **표시만** 했고 Provider · Riverpod · Bloc 은 구현하지 않음
- 실제 로그인 · 회원가입 · 결제 · 외부 유료 API · 실제 개인정보 없음
- 지도 선택 화면은 디자인 가이드에 없으므로 만들지 않고 안내 다이얼로그만 표시
- 코드 주석 `// P0x` = 닐슨 원칙 번호, 비즈니스 명칭은 가이드 글 · 셀프 논증과 동일

## 비즈니스 명칭 (코드 주석 · 가이드 글 · 셀프 논증 공통)

`모드 전환` · `출발지 칩` · `출발 카운트다운` · `준비 알림 타임라인` · `추천 경로 요약` ·
`정렬 기준 칩` · `정렬 설명 줄` · `경로 카드 목록` · `경로 확정 버튼` ·
`막차 카운트다운` · `출발 마감 배너` · `막차 연결 타임라인` · `놓쳤을 때 대안` · `막차 알림 토글` ·
`출발지 설정` · `빠른 출발지` · `주소 검색창` · `검색 결과 목록` · `대체 경로` · `출발지 확정`
