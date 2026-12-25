import '../../../app/exceptions.dart';
import '../../../core/abstracts/models/exportable.dart';
import '../../../core/abstracts/models/with_id.dart';
import '../../../core/abstracts/models/rateable.dart';
import '../../../core/decimal.dart';
import '../../../core/extensions/decimals.dart';

class PanelsModel implements CoreModelWithId, CoreModelExportable, CoreModelRateable {
  final String tid;
  final CoreDecimal srAmount;
  final int digit;
  CoreDecimal rate;
  int? _order;
  Map<String, dynamic> meta;

  @override
  final int srId;

  @override
  final int rrId;

  @override
  String get uuid => tid;

  PanelsModel({
    required this.tid,
    required this.srAmount,
    required this.srId,
    required this.rrId,
    required this.digit,
    required this.rate,
    int? order,
    Map<String, dynamic>? meta,
  }) : _order = normalizeOrder(order),
       meta = meta ?? {} {
    if (tid.isEmpty) {
      throw ValidationException(AppErrorCode.panelBasicInvalidTid, "tid cannot be empty.", "Please enter a watchboard panel ID.");
    }

    if (tid == '0') {
      throw ValidationException(AppErrorCode.panelBasicInvalidTid, "tid cannot be '0'.", "This watchboard panel ID is not allowed.");
    }

    if (srAmount <= CoreDecimal.zero) {
      throw ValidationException(AppErrorCode.panelBasicInvalidSrAmount, "srAmount must be > 0.", "Invalid watchboard data.");
    }

    if (srId <= 0) {
      throw ValidationException(AppErrorCode.panelBasicInvalidSrId, "srId must be > 0.", "Invalid watchboard data.");
    }

    if (rrId <= 0) {
      throw ValidationException(AppErrorCode.panelBasicInvalidRrId, "srId must be > 0.", "Invalid watchboard data.");
    }

    if (digit < 2) {
      throw ValidationException(AppErrorCode.panelBasicInvalidDigit, "digit must be > 2.", "Invalid watchboard data.");
    }

    if (srId == rrId) {
      throw ValidationException(AppErrorCode.panelBasicInvalidCoin, "srId must not equal rrId.", "Source coin must not equal target coin.");
    }

    if (order != null && order < 0) {
      throw ValidationException(AppErrorCode.panelBasicInvalidOrder, "order must be > 0.", "Invalid ordering.");
    }

    this.meta.putIfAbsent("oldRate", () => null);
    this.meta.putIfAbsent("txLinx", () => null);
  }

  Map<String, dynamic> toMap() {
    return {'tid': tid, 'srAmount': srAmount, 'srId': srId, 'rrId': rrId, 'digit': digit, 'rate': rate, 'order': order, 'meta': meta};
  }

  factory PanelsModel.fromMap(Map<String, dynamic> map) {
    return PanelsModel(
      tid: map['tid'] as String,
      srAmount: map['srAmount'] as CoreDecimal,
      srId: map['srId'] as int,
      rrId: map['rrId'] as int,
      digit: map['digit'] as int,
      rate: map['rate'] as CoreDecimal,
      order: map['order'] as int?,
      meta: map['meta'] != null ? Map<String, dynamic>.from(map['meta']) : {},
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'tid': tid,
      'srAmount': srAmount.toString(),
      'srId': srId,
      'rrId': rrId,
      'digit': digit,
      'rate': rate.toString(),
      'order': order,
      'meta': meta,
    };
  }

  factory PanelsModel.fromJson(Map<String, dynamic> json) {
    if (!json.containsKey('tid')) {
      throw ValidationException(AppErrorCode.panelBasicInvalidTid, "Missing required field: tid", "Invalid watchboard data.");
    }

    if (json['tid'] is! String) {
      throw ValidationException(AppErrorCode.panelBasicInvalidTid, "tid must be a string.", "Invalid watchboard data.");
    }

    if (json['srAmount'] is! num && !(json['srAmount'] is String && CoreDecimal.tryParse(json['srAmount'] as String) != null)) {
      throw ValidationException(AppErrorCode.panelBasicInvalidSrAmount, "srAmount must be numeric.", "Invalid watchboard data.");
    }

    if (json['srId'] is! num) {
      throw ValidationException(AppErrorCode.panelBasicInvalidSrId, "srId must be numeric.", "Invalid watchboard data.");
    }

    if (json['rrId'] is! num) {
      throw ValidationException(AppErrorCode.panelBasicInvalidRrId, "rrId must be numeric.", "Invalid watchboard data.");
    }

    if (json['digit'] is! num) {
      throw ValidationException(AppErrorCode.panelBasicInvalidDigit, "digit must be numeric.", "Invalid watchboard data.");
    }

    if (json['rate'] is! num && !(json['rate'] is String && CoreDecimal.tryParse(json['rate'] as String) != null)) {
      throw ValidationException(AppErrorCode.panelBasicInvalidRate, "rate must be numeric.", "Invalid watchboard data.");
    }

    return PanelsModel(
      tid: json['tid'] as String,
      srAmount: (json['srAmount'] as Object?).toDecimal() ?? CoreDecimal.zero,
      srId: (json['srId'] as num).toInt(),
      rrId: (json['rrId'] as num).toInt(),
      digit: (json['digit'] as num).toInt(),
      rate: (json['rate'] as Object?).toDecimal() ?? CoreDecimal.zero,
      order: json['order'] as int?,
      meta: json['meta'] != null ? Map<String, dynamic>.from(json['meta']) : {},
    );
  }

  PanelsModel copyWith({
    String? tid,
    int? type,
    CoreDecimal? srAmount,
    int? srId,
    int? rrId,
    int? digit,
    CoreDecimal? rate,
    String? value,
    int? order,
    Map<String, dynamic>? meta,
  }) {
    return PanelsModel(
      tid: tid ?? this.tid,
      srAmount: srAmount ?? this.srAmount,
      srId: srId ?? this.srId,
      rrId: rrId ?? this.rrId,
      digit: digit ?? this.digit,
      rate: rate ?? this.rate,
      order: order ?? this.order,
      meta: meta ?? this.meta,
    );
  }

  int? get order => _order;

  set order(int? value) {
    if (value != null && value < 0) {
      throw ValidationException(AppErrorCode.panelBasicInvalidOrder, "order must be >= 0.", "Invalid ordering.");
    }

    _order = normalizeOrder(value);
  }

  void setRate(CoreDecimal newRate) {
    final oldRateStr = meta["oldRate"]?.toString();
    final oldRate = oldRateStr != null ? CoreDecimal.tryParse(oldRateStr) : null;

    if (newRate == CoreDecimal.fromInt(-9999) && oldRate != CoreDecimal.fromInt(-9999)) {
      return;
    }

    if (newRate != rate) {
      meta["oldRate"] = rate.toString();
      rate = newRate;
    }
  }

  int get status {
    if (rate == CoreDecimal.fromInt(-9999)) {
      return 0;
    }

    final oldRateStr = meta["oldRate"]?.toString();
    if (oldRateStr == null || oldRateStr.isEmpty) return 0;

    final prevRate = CoreDecimal.tryParse(oldRateStr);
    if (prevRate == null) return 0;

    if (rate > prevRate) return 1;
    if (rate < prevRate) return -1;
    return 0;
  }

  @override
  bool get isRateable {
    return true;
  }

  bool get isLinked {
    return meta.containsKey('txLink');
  }

  CoreDecimal get oldRate {
    final oldRateStr = meta["oldRate"]?.toString();
    if (oldRateStr == null || oldRateStr.isEmpty) return CoreDecimal.zero;

    return CoreDecimal.tryParse(oldRateStr) ?? CoreDecimal.zero;
  }

  static int? normalizeOrder(int? order) {
    if (order == null || order < 0) return order;

    if (order >= 10000001) return order;

    return (1000 + order ~/ 1000) * 10000 + (order % 1000 + 1);
  }
}
