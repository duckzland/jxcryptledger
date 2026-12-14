import '../../core/decimal.dart';
import '../../core/extensions/decimals.dart';
import '../../core/abstracts/models/with_id.dart';
import '../../core/utils.dart';

class RatesModel implements CoreModelWithId {
  final String sourceSymbol;
  final int sourceId;
  final CoreDecimal sourceAmount;

  final String targetSymbol;
  final int targetId;
  final CoreDecimal targetAmount;

  final int timestamp;

  @override
  String get uuid => "$sourceId-$targetId";

  RatesModel({
    required this.sourceSymbol,
    required this.sourceId,
    required this.sourceAmount,
    required this.targetSymbol,
    required this.targetId,
    required this.targetAmount,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'sourceSymbol': sourceSymbol,
      'sourceId': sourceId,
      'sourceAmount': sourceAmount.toString(),
      'targetSymbol': targetSymbol,
      'targetId': targetId,
      'targetAmount': targetAmount.toString(),
      'timestamp': timestamp,
    };
  }

  factory RatesModel.fromMap(Map<String, dynamic> map) {
    return RatesModel(
      sourceSymbol: map['sourceSymbol'] as String,
      sourceId: map['sourceId'] is int ? map['sourceId'] as int : 0,
      sourceAmount: (map['sourceAmount'] as Object?).toDecimal() ?? CoreDecimal.zero,
      targetSymbol: map['targetSymbol'] as String,
      targetId: map['sourceId'] is int ? map['sourceId'] as int : 0,
      targetAmount: (map['targetAmount'] as Object?).toDecimal() ?? CoreDecimal.zero,
      timestamp: map['timestamp'] != null
          ? CoreUtils.sanitizeTimestamp((map['timestamp'] as num).toInt())
          : DateTime.now().toUtc().microsecondsSinceEpoch,
    );
  }

  RatesModel copyWith({
    String? sourceSymbol,
    int? sourceId,
    CoreDecimal? sourceAmount,
    String? targetSymbol,
    int? targetId,
    CoreDecimal? targetAmount,
    int? timestamp,
  }) {
    return RatesModel(
      sourceSymbol: sourceSymbol ?? this.sourceSymbol,
      sourceId: sourceId ?? this.sourceId,
      sourceAmount: sourceAmount ?? this.sourceAmount,
      targetSymbol: targetSymbol ?? this.targetSymbol,
      targetId: targetId ?? this.targetId,
      targetAmount: targetAmount ?? this.targetAmount,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  String get rateText => CoreUtils.formatSmartDecimal(rate, smartCoreDecimal: false, maxCoreDecimals: 18);

  CoreDecimal get rate {
    if (sourceAmount <= CoreDecimal.zero || targetAmount <= CoreDecimal.zero) {
      return CoreDecimal.zero;
    }

    return (targetAmount / sourceAmount).toDecimal(scaleOnInfinitePrecision: 18);
  }
}
