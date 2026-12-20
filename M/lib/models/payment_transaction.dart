class BankOption {
  final String code;
  final String name;
  final String type;
  final String paymentType;
  final bool active;

  const BankOption({
    required this.code,
    required this.name,
    required this.type,
    required this.paymentType,
    required this.active,
  });

  factory BankOption.fromJson(Map<String, dynamic> json) {
    return BankOption(
      code: '${json['code'] ?? ''}'.trim(),
      name: '${json['name'] ?? json['nama'] ?? ''}'.trim(),
      type: '${json['type'] ?? ''}'.trim(),
      paymentType: '${json['payment_type'] ?? ''}'.trim(),
      active:
          json['aktif'] == true ||
          json['aktif'] == 1 ||
          '${json['aktif']}'.toLowerCase() == 'true',
    );
  }
}

class PaymentTransactionModel {
  final int id;
  final int orderId;
  final String provider;
  final String? midtransOrderId;
  final String? midtransTransactionId;
  final String bank;
  final String bankName;
  final String paymentType;
  final String paymentTypeLabel;
  final String status;
  final String statusLabel;
  final int grossAmount;
  final String? vaNumber;
  final String? billKey;
  final String? billerCode;
  final String? qrUrl;
  final String? deeplinkUrl;
  final String? transactionTime;
  final String? expiryTime;
  final String? paidAt;
  final List<String> instructions;

  const PaymentTransactionModel({
    required this.id,
    required this.orderId,
    required this.provider,
    this.midtransOrderId,
    this.midtransTransactionId,
    required this.bank,
    required this.bankName,
    required this.paymentType,
    required this.paymentTypeLabel,
    required this.status,
    required this.statusLabel,
    required this.grossAmount,
    this.vaNumber,
    this.billKey,
    this.billerCode,
    this.qrUrl,
    this.deeplinkUrl,
    this.transactionTime,
    this.expiryTime,
    this.paidAt,
    this.instructions = const [],
  });

  bool get isPending => status == 'pending';
  bool get isSettlement => status == 'settlement';
  bool get isExpired => status == 'expire';
  bool get isCancelled => status == 'cancel';
  bool get isDenied => status == 'deny';
  bool get isMandiri => bank.toLowerCase() == 'mandiri';
  bool get isQris => bank.toLowerCase() == 'qris';
  bool get isEwallet {
    final b = bank.toLowerCase();
    return b == 'gopay' || b == 'shopeepay';
  }

  String get qrisOrderSeed =>
      '${midtransOrderId ?? 'ORD-$orderId'}-$grossAmount';

  factory PaymentTransactionModel.fromJson(Map<String, dynamic> json) {
    final instructions = json['instructions'] is List
        ? (json['instructions'] as List)
              .map((e) => '$e')
              .where((e) => e.isNotEmpty)
              .toList()
        : const <String>[];

    return PaymentTransactionModel(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      orderId: int.tryParse('${json['order_id'] ?? 0}') ?? 0,
      provider: '${json['provider'] ?? 'midtrans'}',
      midtransOrderId: json['midtrans_order_id']?.toString(),
      midtransTransactionId: json['midtrans_transaction_id']?.toString(),
      bank: '${json['bank'] ?? ''}'.trim(),
      bankName: '${json['bank_name'] ?? json['bank'] ?? ''}'.trim(),
      paymentType: '${json['payment_type'] ?? ''}'.trim(),
      paymentTypeLabel:
          '${json['payment_type_label'] ?? json['payment_type'] ?? ''}'.trim(),
      status: '${json['status'] ?? 'unknown'}'.trim(),
      statusLabel: '${json['status_label'] ?? ''}'.trim(),
      grossAmount: int.tryParse('${json['gross_amount'] ?? 0}') ?? 0,
      vaNumber: json['va_number']?.toString(),
      billKey: json['bill_key']?.toString(),
      billerCode: json['biller_code']?.toString(),
      qrUrl: json['qr_url']?.toString(),
      deeplinkUrl: json['deeplink_url']?.toString(),
      transactionTime: json['transaction_time']?.toString(),
      expiryTime: json['expiry_time']?.toString(),
      paidAt: json['paid_at']?.toString(),
      instructions: instructions,
    );
  }
}
