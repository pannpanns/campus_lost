class ClaimModel {
  const ClaimModel({
    required this.id,
    required this.foundReportId,
    required this.claimantId,
    required this.claimedClue,
    required this.status,
    this.lostReportId,
    this.proofPhotoUrl,
    this.additionalNote,
    this.additionalProofPhotoUrl,
    this.additionalProofSubmittedAt,
    this.adminNote,
    this.pickupCode,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String foundReportId;
  final String? lostReportId;
  final String claimantId;
  final String claimedClue;
  final String? proofPhotoUrl;
  final String? additionalNote;
  final String? additionalProofPhotoUrl;
  final DateTime? additionalProofSubmittedAt;
  final String status; // pending | need_more_proof | approved | rejected | completed
  final String? adminNote;
  final String? pickupCode;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get needsMoreProof => status == 'need_more_proof';
  bool get isApproved => status == 'approved';
  bool get isCompleted => status == 'completed';
  bool get canSubmitAdditionalProof =>
      needsMoreProof && additionalProofSubmittedAt == null;

  factory ClaimModel.fromJson(Map<String, dynamic> json) {
    return ClaimModel(
      id: json['id'] as String,
      foundReportId: json['found_report_id'] as String,
      lostReportId: json['lost_report_id'] as String?,
      claimantId: json['claimant_id'] as String,
      claimedClue: json['claimed_clue'] as String,
      proofPhotoUrl: json['proof_photo_url'] as String?,
      additionalNote: json['additional_note'] as String?,
      additionalProofPhotoUrl: json['additional_proof_photo_url'] as String?,
      additionalProofSubmittedAt: json['additional_proof_submitted_at'] != null
          ? DateTime.tryParse(json['additional_proof_submitted_at'] as String)
          : null,
      status: json['status'] as String,
      adminNote: json['admin_note'] as String?,
      pickupCode: json['pickup_code'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }
}
