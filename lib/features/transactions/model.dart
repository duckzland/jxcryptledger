import 'package:decimal/decimal.dart';
import '../../app/exceptions.dart';
import '../../core/abstracts/models/exportable.dart';
import '../../core/abstracts/models/with_id.dart';
import '../../core/abstracts/models/rateable.dart';
import '../../core/extensions/decimals.dart';
import '../../core/math.dart';
import '../../core/utils.dart';

enum TransactionStatus { inactive, active, partial, closed, finalized, unknown }

class TransactionsModel implements CoreModelWithId, CoreModelExportable, CoreModelRateable {
  final String tid;
  final String rid;
  final String pid;
  final Decimal srAmount;
  final Decimal rrAmount;
  final Decimal balance;
  final int status;
  final bool closable;
  final int timestamp;
  final Map<String, dynamic> meta;

  @override
  final int srId;

  @override
  final int rrId;

  @override
  String get uuid => tid;

  TransactionsModel({
    required this.tid,
    required this.rid,
    required this.pid,
    required Decimal srAmount,
    required this.srId,
    required Decimal rrAmount,
    required this.rrId,
    required Decimal balance,
    required this.status,
    required this.closable,
    required this.timestamp,
    required this.meta,
  }) : srAmount = Utils.sanitizeFractalDecimal(srAmount),
       rrAmount = Utils.sanitizeFractalDecimal(rrAmount),
       balance = Utils.sanitizeFractalDecimal(balance) {
    // --- Basic ID checks ---
    if (tid.isEmpty) {
      throw ValidationException(AppErrorCode.txBasicInvalidTid, "tid cannot be empty.", "Please enter a transaction ID.");
    }

    if (tid == '0') {
      throw ValidationException(AppErrorCode.txBasicInvalidTid, "tid cannot be '0'.", "This transaction ID is not allowed.");
    }

    if (rid.isEmpty) {
      throw ValidationException(AppErrorCode.txBasicInvalidRid, "rid cannot be empty.", "Please enter a reference ID.");
    }

    if (pid.isEmpty) {
      throw ValidationException(AppErrorCode.txBasicInvalidPid, "pid cannot be empty.", "Please enter a parent reference.");
    }

    // --- Root relationship ---
    final isRidRoot = rid == '0';
    final isPidRoot = pid == '0';
    if (isRidRoot != isPidRoot) {
      throw ValidationException(
        AppErrorCode.txBasicInvalidRootRelation,
        "Invalid root relationship: rid=$rid pid=$pid",
        "This transaction's parent reference is incorrect.",
      );
    }

    // --- Amounts ---
    if (srAmount <= Decimal.zero) {
      throw ValidationException(
        AppErrorCode.txBasicInvalidSrAmount,
        "srAmount must be > 0 (srAmount=$srAmount).",
        "Source amount must be greater than zero.",
      );
    }

    if (rrAmount <= Decimal.zero) {
      throw ValidationException(
        AppErrorCode.txBasicInvalidRrAmount,
        "rrAmount must be > 0 (rrAmount=$rrAmount).",
        "Result amount must be greater than zero.",
      );
    }

    if (balance < Decimal.zero) {
      throw ValidationException(
        AppErrorCode.txBasicInvalidBalance,
        "balance must be >= 0 (balance=$balance).",
        "Balance cannot be negative.",
      );
    }

    // --- Source/Target IDs ---
    if (srId <= 0) {
      throw ValidationException(AppErrorCode.txBasicInvalidSrId, "srId must be > 0 (srId=$srId).", "Please select a valid source account.");
    }

    if (rrId <= 0) {
      throw ValidationException(AppErrorCode.txBasicInvalidRrId, "rrId must be > 0 (rrId=$rrId).", "Please select a valid target account.");
    }

    if (srId == rrId && !isCapital) {
      throw ValidationException(
        AppErrorCode.txBasicSrIdEqualsRrId,
        "srId must not equal rrId (srId=$srId, rrId=$rrId).",
        "Source and target coin must be different.",
      );
    }

    // --- Status ---
    if (status < 0 || status >= TransactionStatus.values.length) {
      throw ValidationException(AppErrorCode.txBasicInvalidStatus, "Invalid status value: $status", "Please select a valid status.");
    }

    // --- Timestamp ---
    final now = DateTime.now().microsecondsSinceEpoch;

    if (timestamp <= 0) {
      throw ValidationException(AppErrorCode.txBasicInvalidTimestamp, "timestamp must be > 0 (timestamp=$timestamp).", "Invalid date.");
    }

    if (timestamp > now) {
      throw ValidationException(
        AppErrorCode.txBasicTimestampInFuture,
        "timestamp cannot be in the future (timestamp=$timestamp, now=$now).",
        "Date cannot be in the future.",
      );
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'tid': tid,
      'rid': rid,
      'pid': pid,
      'srAmount': srAmount,
      'srId': srId,
      'rrAmount': rrAmount,
      'rrId': rrId,
      'balance': balance,
      'status': status,
      'closable': closable,
      'timestamp': timestamp,
      'meta': meta,
    };
  }

  factory TransactionsModel.fromMap(Map<String, dynamic> map) {
    return TransactionsModel(
      tid: map['tid'] as String,
      rid: map['rid'] as String,
      pid: map['pid'] as String,
      srAmount: map['srAmount'] as Decimal,
      srId: map['srId'] as int,
      rrAmount: map['rrAmount'] as Decimal,
      rrId: map['rrId'] as int,
      balance: map['balance'] as Decimal,
      status: map['status'] as int,
      closable: map['closable'] as bool,
      timestamp: map['timestamp'] as int,
      meta: Map<String, dynamic>.from(map['meta'] ?? {}),
    );
  }

  TransactionsModel copyWith({
    String? tid,
    String? rid,
    String? pid,
    Decimal? srAmount,
    int? srId,
    Decimal? rrAmount,
    int? rrId,
    Decimal? balance,
    int? timestamp,
    int? status,
    bool? closable,
    Map<String, dynamic>? meta,
  }) {
    return TransactionsModel(
      tid: tid ?? this.tid,
      rid: rid ?? this.rid,
      pid: pid ?? this.pid,
      srAmount: srAmount ?? this.srAmount,
      srId: srId ?? this.srId,
      rrAmount: rrAmount ?? this.rrAmount,
      rrId: rrId ?? this.rrId,
      balance: balance ?? this.balance,
      status: status ?? this.status,
      closable: closable ?? this.closable,
      timestamp: timestamp ?? this.timestamp,
      meta: meta ?? Map<String, dynamic>.from(this.meta),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'tid': tid,
      'rid': rid,
      'pid': pid,
      'srAmount': srAmount.toString(),
      'srId': srId,
      'rrAmount': rrAmount.toString(),
      'rrId': rrId,
      'balance': balance.toString(),
      'status': status,
      'closable': closable,
      'timestamp': timestamp,
      'meta': meta,
    };
  }

  factory TransactionsModel.fromJson(Map<String, dynamic> json) {
    final requiredKeys = [
      'tid',
      'rid',
      'pid',
      'srAmount',
      'srId',
      'rrAmount',
      'rrId',
      'balance',
      'status',
      'closable',
      'timestamp',
      'meta',
    ];

    for (final key in requiredKeys) {
      if (!json.containsKey(key)) {
        throw ValidationException(AppErrorCode.txJsonMissingField, "Missing required field: $key", "Invalid transaction data.");
      }
    }

    if (json['tid'] is! String) {
      throw ValidationException(AppErrorCode.txJsonInvalidTidType, "tid must be a string.", "Invalid transaction data.");
    }

    if (json['rid'] is! String) {
      throw ValidationException(AppErrorCode.txJsonInvalidRidType, "rid must be a string.", "Invalid transaction data.");
    }

    if (json['pid'] is! String) {
      throw ValidationException(AppErrorCode.txJsonInvalidPidType, "pid must be a string.", "Invalid transaction data.");
    }

    if (json['srAmount'] is! num && !(json['srAmount'] is String && Decimal.tryParse(json['srAmount'] as String) != null)) {
      throw ValidationException(AppErrorCode.txJsonInvalidSrAmountType, "srAmount must be numeric.", "Invalid transaction data.");
    }

    if (json['rrAmount'] is! num && !(json['rrAmount'] is String && Decimal.tryParse(json['rrAmount'] as String) != null)) {
      throw ValidationException(AppErrorCode.txJsonInvalidRrAmountType, "rrAmount must be numeric.", "Invalid transaction data.");
    }

    if (json['balance'] is! num && !(json['balance'] is String && Decimal.tryParse(json['balance'] as String) != null)) {
      throw ValidationException(AppErrorCode.txJsonInvalidBalanceType, "balance must be numeric.", "Invalid transaction data.");
    }

    if (json['srId'] is! num) {
      throw ValidationException(AppErrorCode.txJsonInvalidSrIdType, "srId must be numeric.", "Invalid transaction data.");
    }
    if (json['rrId'] is! num) {
      throw ValidationException(AppErrorCode.txJsonInvalidRrIdType, "rrId must be numeric.", "Invalid transaction data.");
    }

    if (json['status'] is! num) {
      throw ValidationException(AppErrorCode.txJsonInvalidStatusType, "status must be numeric.", "Invalid transaction data.");
    }

    if (json['timestamp'] is! num) {
      throw ValidationException(AppErrorCode.txJsonInvalidTimestampType, "timestamp must be numeric.", "Invalid transaction data.");
    }

    if (json['closable'] is! bool) {
      throw ValidationException(AppErrorCode.txJsonInvalidClosableType, "closable must be boolean.", "Invalid transaction data.");
    }

    if (json['meta'] is! Map) {
      throw ValidationException(AppErrorCode.txJsonInvalidMetaType, "meta must be a JSON object.", "Invalid transaction data.");
    }

    return TransactionsModel(
      tid: json['tid'] as String,
      rid: json['rid'] as String,
      pid: json['pid'] as String,
      srAmount: (json['srAmount'] as Object?).toDecimal() ?? Decimal.zero,
      srId: (json['srId'] as num).toInt(),
      rrAmount: (json['rrAmount'] as Object?).toDecimal() ?? Decimal.zero,
      rrId: (json['rrId'] as num).toInt(),
      balance: (json['balance'] as Object?).toDecimal() ?? Decimal.zero,
      status: (json['status'] as num).toInt(),
      closable: json['closable'] as bool,
      timestamp: (json['timestamp'] as num).toInt(),
      meta: Map<String, dynamic>.from(json['meta'] as Map),
    );
  }

  late final String srAmountText = Utils.formatSmartDecimal(srAmount);
  late final String rrAmountText = Utils.formatSmartDecimal(rrAmount);
  late final String balanceText = Utils.formatSmartDecimal(balance);
  late final String rateText = Utils.formatSmartDecimal(rate);
  late final String rateReversedText = Utils.formatSmartDecimal(reverseRate);

  late final String srAmountTextRaw = Utils.formatSmartDecimal(srAmount, smartDecimal: false, maxDecimals: 18);
  late final String rrAmountTextRaw = Utils.formatSmartDecimal(rrAmount, smartDecimal: false, maxDecimals: 18);
  late final String balanceTextRaw = Utils.formatSmartDecimal(balance, smartDecimal: false, maxDecimals: 18);
  late final String rateTextRaw = Utils.formatSmartDecimal(rate, smartDecimal: false, maxDecimals: 18);
  late final String rateReversedTextRaw = Utils.formatSmartDecimal(reverseRate, smartDecimal: false, maxDecimals: 18);
  late final String timestampAsFormattedDate = Utils.timestampToFormattedDate(timestamp);

  late final Decimal rate = (srAmount <= Decimal.zero || rrAmount <= Decimal.zero) ? Decimal.zero : Math.divide(rrAmount, srAmount);
  late final Decimal reverseRate = (srAmount <= Decimal.zero || rrAmount <= Decimal.zero) ? Decimal.zero : Math.divide(srAmount, rrAmount);
  late final Decimal profitAmount = balance > rrAmount ? Math.subtract(balance, rrAmount) : Decimal.zero;

  TransactionStatus get statusEnum {
    switch (status) {
      case 0:
        return TransactionStatus.inactive;
      case 1:
        return TransactionStatus.active;
      case 2:
        return TransactionStatus.partial;
      case 3:
        return TransactionStatus.closed;
      case 4:
        return TransactionStatus.finalized;
      default:
        return TransactionStatus.unknown;
    }
  }

  String get statusText {
    switch (statusEnum) {
      case TransactionStatus.active:
        return 'Active';
      case TransactionStatus.inactive:
        return 'Inactive';
      case TransactionStatus.partial:
        return 'Partial';
      case TransactionStatus.closed:
        return 'Closed';
      case TransactionStatus.finalized:
        return 'Finalized';
      case TransactionStatus.unknown:
        return 'Unknown';
    }
  }

  int get sanitizedTimestamp {
    return Utils.sanitizeTimestamp(timestamp);
  }

  String? get noteText {
    if (meta['group_notes'] != null && meta['group_notes'] != "") {
      return meta['group_notes'];
    }
    if (meta['trading_notes'] != null && meta['trading_notes'] != "") {
      return meta['trading_notes'];
    }
    if (meta['purchase_notes'] != null && meta['purchase_notes'] != "") {
      return meta['purchase_notes'];
    }
    return null;
  }

  @override
  bool get isRateable {
    return isTradable;
  }

  bool get isActive {
    return statusEnum == TransactionStatus.active;
  }

  bool get isPartial {
    return statusEnum == TransactionStatus.partial;
  }

  bool get isClosed {
    return statusEnum == TransactionStatus.closed;
  }

  bool get isFinalized {
    return statusEnum == TransactionStatus.finalized;
  }

  bool get isCapital {
    return isRoot && srId == rrId && srAmount == rrAmount;
  }

  bool get isRoot {
    return pid == '0' && rid == '0';
  }

  bool get isLeaf {
    return !isRoot;
  }

  bool get isClosable {
    if (isRoot || !isActive) {
      return false;
    }

    return closable;
  }

  bool get isTradable {
    return (isActive || isPartial) && hasBalance;
  }

  bool get isDeletable {
    return isRoot && isActive;
  }

  bool get isEditable {
    return isActive;
  }

  bool get hasParent {
    return pid != '0';
  }

  bool get hasRoot {
    return rid != '0';
  }

  bool get hasBalance {
    return balance > Decimal.zero;
  }
}
