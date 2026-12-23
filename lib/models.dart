// mock_server/db.json 의 데이터를 담는 모델 (GET / POST / PATCH 지원)

int _parseInt(dynamic v) => v is int ? v : int.parse(v.toString());

class PrepStep {
  final String time;
  final String label;
  final bool done;
  final bool isDeparture;

  const PrepStep({
    required this.time,
    required this.label,
    this.done = false,
    this.isDeparture = false,
  });

  PrepStep.fromJson(Map<String, dynamic> j)
      : time = j['time'] as String,
        label = j['label'] as String,
        done = j['done'] as bool? ?? false,
        isDeparture = j['isDeparture'] as bool? ?? false;

  PrepStep copyWith({bool? done}) => PrepStep(
        time: time,
        label: label,
        done: done ?? this.done,
        isDeparture: isDeparture,
      );

  Map<String, dynamic> toJson() => {
        'time': time,
        'label': label,
        'done': done,
        'isDeparture': isDeparture,
      };
}

class RouteSummary {
  final int durationMin;
  final int transfers;
  final int walkMin;

  const RouteSummary({
    required this.durationMin,
    required this.transfers,
    required this.walkMin,
  });

  RouteSummary.fromJson(Map<String, dynamic> j)
      : durationMin = _parseInt(j['durationMin']),
        transfers = _parseInt(j['transfers']),
        walkMin = _parseInt(j['walkMin']);

  Map<String, dynamic> toJson() => {
        'durationMin': durationMin,
        'transfers': transfers,
        'walkMin': walkMin,
      };
}

class Appointment {
  final String id;
  final String title;
  final String? arriveDate;
  final String arriveAt;
  final String place;
  final String? departureStation;
  final String? destinationStation;
  final int leaveInMin;
  final String leaveAt;
  final String etaAt;
  final int slackMin;
  final double progress;
  final RouteSummary recommended;
  final List<PrepStep> prep;

  const Appointment({
    required this.id,
    required this.title,
    this.arriveDate,
    required this.arriveAt,
    required this.place,
    this.departureStation,
    this.destinationStation,
    required this.leaveInMin,
    required this.leaveAt,
    required this.etaAt,
    required this.slackMin,
    required this.progress,
    required this.recommended,
    required this.prep,
  });

  Appointment.fromJson(Map<String, dynamic> j)
      : id = j['id'].toString(),
        title = j['title'] as String,
        arriveDate = j['arriveDate'] as String?,
        arriveAt = j['arriveAt'] as String,
        place = j['place'] as String,
        departureStation = j['departureStation'] as String?,
        destinationStation = j['destinationStation'] as String?,
        leaveInMin = _parseInt(j['leaveInMin']),
        leaveAt = j['leaveAt'] as String,
        etaAt = j['etaAt'] as String,
        slackMin = _parseInt(j['slackMin']),
        progress = (j['progress'] as num).toDouble(),
        recommended =
            RouteSummary.fromJson(j['recommended'] as Map<String, dynamic>),
        prep = (j['prep'] as List)
            .map((e) => PrepStep.fromJson(e as Map<String, dynamic>))
            .toList();

  Appointment copyWith({
    String? id,
    String? arriveDate,
    int? leaveInMin,
    String? leaveAt,
    String? etaAt,
    int? slackMin,
    RouteSummary? recommended,
    List<PrepStep>? prep,
    String? departureStation,
    bool clearDepartureStation = false,
    String? destinationStation,
    bool clearDestinationStation = false,
  }) =>
      Appointment(
        id: id ?? this.id,
        title: title,
        arriveDate: arriveDate ?? this.arriveDate,
        arriveAt: arriveAt,
        place: place,
        departureStation: clearDepartureStation
            ? null
            : departureStation ?? this.departureStation,
        destinationStation: clearDestinationStation
            ? null
            : destinationStation ?? this.destinationStation,
        leaveInMin: leaveInMin ?? this.leaveInMin,
        leaveAt: leaveAt ?? this.leaveAt,
        etaAt: etaAt ?? this.etaAt,
        slackMin: slackMin ?? this.slackMin,
        progress: progress,
        recommended: recommended ?? this.recommended,
        prep: prep ?? this.prep,
      );

  /// POST /appointments 생성 시 id 는 json-server 가 부여하도록 생략 가능
  Map<String, dynamic> toCreateJson() => {
        'title': title,
        if (arriveDate != null) 'arriveDate': arriveDate,
        'arriveAt': arriveAt,
        'place': place,
        if (departureStation != null) 'departureStation': departureStation,
        if (destinationStation != null)
          'destinationStation': destinationStation,
        'leaveInMin': leaveInMin,
        'leaveAt': leaveAt,
        'etaAt': etaAt,
        'slackMin': slackMin,
        'progress': progress,
        'recommended': recommended.toJson(),
        'prep': prep.map((e) => e.toJson()).toList(),
      };

  String get arrivalLabel =>
      arriveDate == null ? arriveAt : '$arriveDate $arriveAt';

  Map<String, dynamic> toJson() => {
        'id': id,
        ...toCreateJson(),
      };
}

class Segment {
  final String type; // walk · subway · bus
  final int min;

  Segment.fromJson(Map<String, dynamic> j)
      : type = j['type'] as String,
        min = _parseInt(j['min']);
}

class RouteOption {
  final String id;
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
      : id = j['id'].toString(),
        durationMin = _parseInt(j['durationMin']),
        departAt = j['departAt'] as String,
        arriveAt = j['arriveAt'] as String,
        leaveInMin = _parseInt(j['leaveInMin']),
        slackMin = _parseInt(j['slackMin']),
        transfers = _parseInt(j['transfers']),
        walkMin = _parseInt(j['walkMin']),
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
      : leaveInMin = _parseInt(j['leaveInMin']),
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
  final String id;
  final String road;
  final String jibun;
  final String building;

  Address.fromJson(Map<String, dynamic> j)
      : id = j['id'].toString(),
        road = j['road'] as String,
        jibun = j['jibun'] as String,
        building = j['building'] as String? ?? '';
}

/// 출발지 설정(S4)이 닫힐 때 돌려주는 값
class OriginResult {
  final String label; // 집 · 학교 · 검색한 주소
  final Address? address;
  const OriginResult(this.label, this.address);
}
