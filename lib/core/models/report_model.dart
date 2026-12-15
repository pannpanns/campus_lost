class ReportModel {
  const ReportModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.category,
    required this.title,
    required this.publicDescription,
    required this.areaName,
    required this.eventDate,
    required this.status,
    this.clientDraftId,
    this.latitude,
    this.longitude,
    this.publicPhotoUrl,
    this.adminNote,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? clientDraftId;
  final String userId;
  final String type; // 'lost' | 'found'
  final String category;
  final String title;
  final String publicDescription;
  final String areaName;
  final double? latitude;
  final double? longitude;
  final DateTime eventDate;
  final String? publicPhotoUrl;
  final String status;
  final String? adminNote;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isFound => type == 'found';
  bool get isLost => type == 'lost';
  bool get isPublished => isFound && status == 'published';

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    return ReportModel(
      id: json['id'] as String,
      clientDraftId: json['client_draft_id'] as String?,
      userId: json['user_id'] as String,
      type: json['type'] as String,
      category: json['category'] as String,
      title: json['title'] as String,
      publicDescription: json['public_description'] as String,
      areaName: json['area_name'] as String,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      eventDate: DateTime.parse(json['event_date'] as String),
      publicPhotoUrl: json['public_photo_url'] as String?,
      status: json['status'] as String,
      adminNote: json['admin_note'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'client_draft_id': clientDraftId,
      'user_id': userId,
      'type': type,
      'category': category,
      'title': title,
      'public_description': publicDescription,
      'area_name': areaName,
      'latitude': latitude,
      'longitude': longitude,
      'event_date': eventDate.toIso8601String().split('T').first,
      'public_photo_url': publicPhotoUrl,
      'status': status,
      'admin_note': adminNote,
    };
  }
}

class ReportPrivateDetails {
  const ReportPrivateDetails({
    required this.reportId,
    required this.secretClue,
    this.originalPhotoUrl,
    this.createdAt,
  });

  final String reportId;
  final String secretClue;
  final String? originalPhotoUrl;
  final DateTime? createdAt;

  factory ReportPrivateDetails.fromJson(Map<String, dynamic> json) {
    return ReportPrivateDetails(
      reportId: json['report_id'] as String,
      secretClue: json['secret_clue'] as String,
      originalPhotoUrl: json['original_photo_url'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}
