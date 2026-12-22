// mock_server/db.json 의 가짜 데이터를 담는 모델. 계산 로직 없음 — 받은 값을 그대로 보여준다.

class PrepStep {
  final String time;
  final String label;
  final bool done;
  final bool isDeparture;

  PrepStep.fromJson(Map<String, dynamic> j)
      : time = j['time'] as String,
        label = j['label'] as String,
        done = j['done'] as bool? ?? false,
        isDeparture = j['isDeparture'] as bool? ?? false;
}

class RouteSummary {
  final int durationMin;
  final int transfers;
  final int walkMin;

  RouteSummary.fromJson(Map<String, dynamic> j)
      : durationMin = j['durationMin'] as int,
        transfers = j['transfers'] as int,
        walkMin = j['walkMin'] as int;
}

class Appointment {
  final int id;
  final String title;
  final String arriveAt;
  final String place;
  final int leaveInMin;
  final String leaveAt;
  final String etaAt;
  final int slackMin;
  final double progress;
  final RouteSummary recommended;
  final List<PrepStep> prep;

  Appointment.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        title = j['title'] as String,
        arriveAt = j['arriveAt'] as String,
        place = j['place'] as String,
        leaveInMin = j['leaveInMin'] as int,
        leaveAt = j['leaveAt'] as String,
        etaAt = j['etaAt'] as String,
        slackMin = j['slackMin'] as int,
        progress = (j['progress'] as num).toDouble(),
        recommended =
            RouteSummary.fromJson(j['recommended'] as Map<String, dynamic>),
        prep = (j['prep'] as List)
            .map((e) => PrepStep.fromJson(e as Map<String, dynamic>))
            .toList();
}

class Segment {
  final String type; // walk · subway · bus
  final int min;

  Segment.fromJson(Map<String, dynamic> j)
      : type = j['type'] as String,
        min = j['min'] as int;
}

class RouteOption {
  final int id;
  final int durationMin;
  final String departAt;
  final String arriveAt;
  final int leaveInMin;
  final int slackMin;
  final int transfers;
  final int walkMin;
  final String modes;
  final List<Segment> segments;

  RouteOption.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        durationMin = j['durationMin'] as int,
        departAt = j['departAt'] as String,
        arriveAt = j['arriveAt'] as String,
        leaveInMin = j['leaveInMin'] as int,
        slackMin = j['slackMin'] as int,
        transfers = j['transfers'] as int,
        walkMin = j['walkMin'] as int,
        modes = j['modes'] as String,
        segments = (j['segments'] as List)
            .map((e) => Segment.fromJson(e as Map<String, dynamic>))
            .toList();
}

/// 정렬 기준 칩 — 정렬은 json-server의 `_sort`가 하고, 앱은 결과만 표시한다.
enum RouteSort {
  fastest('최단시간순', 'durationMin', '소요 시간이 짧은 경로부터'),
  leaveLate('늦게 출발순', 'departRank', '가장 늦게 나가도 되는 경로부터'),
  fewTransfers('환승 적은순', 'transfers', '갈아타는 횟수가 적은 경로부터'),
  lessWalk('도보 적은순', 'walkMin', '걷는 시간이 짧은 경로부터');

  const RouteSort(this.label, this.field, this.description);
  final String label;
  final String field;
  final String description;
}

class LastTrainStep {
  final String label;
  final String time;
  final bool tight;

  LastTrainStep.fromJson(Map<String, dynamic> j)
      : label = j['label'] as String,
        time = j['time'] as String,
        tight = j['tight'] as bool? ?? false;
}

class Fallback {
  final String label;
  final String detail;

  Fallback.fromJson(Map<String, dynamic> j)
      : label = j['label'] as String,
        detail = j['detail'] as String;
}

class LastTrain {
  final int leaveInMin;
  final String station;
  final String departAt;
  final String leaveBy;
  final List<LastTrainStep> steps;
  final List<Fallback> fallbacks;

  LastTrain.fromJson(Map<String, dynamic> j)
      : leaveInMin = j['leaveInMin'] as int,
        station = j['station'] as String,
        departAt = j['departAt'] as String,
        leaveBy = j['leaveBy'] as String,
        steps = (j['steps'] as List)
            .map((e) => LastTrainStep.fromJson(e as Map<String, dynamic>))
            .toList(),
        fallbacks = (j['fallbacks'] as List)
            .map((e) => Fallback.fromJson(e as Map<String, dynamic>))
            .toList();
}

class Address {
  final int id;
  final String road;
  final String jibun;
  final String building;

  Address.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        road = j['road'] as String,
        jibun = j['jibun'] as String,
        building = j['building'] as String? ?? '';
}

/// 출발지 설정(S4)이 닫힐 때 돌려주는 값 — 저장하지 않고 화면 안에서만 사용
class OriginResult {
  final String label; // 집 · 학교 · 현재 위치
  final Address? address;
  const OriginResult(this.label, this.address);
}
