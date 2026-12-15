class HandoverModel {
  const HandoverModel({
    required this.id,
    required this.claimId,
    required this.foundReportId,
    required this.adminId,
    required this.receiverName,
    required this.receiverNim,
    required this.handedOverAt,
    this.notes,
  });

  final String id;
  final String claimId;
  final String foundReportId;
  final String adminId;
  final String receiverName;
  final String receiverNim;
  final DateTime handedOverAt;
  final String? notes;

  factory HandoverModel.fromJson(Map<String, dynamic> json) {
    return HandoverModel(
      id: json['id'] as String,
      claimId: json['claim_id'] as String,
      foundReportId: json['found_report_id'] as String,
      adminId: json['admin_id'] as String,
      receiverName: json['receiver_name'] as String,
      receiverNim: json['receiver_nim'] as String,
      handedOverAt: DateTime.parse(json['handed_over_at'] as String),
      notes: json['notes'] as String?,
    );
  }
}
