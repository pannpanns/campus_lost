class LocalDraftModel {
  const LocalDraftModel({
    required this.clientDraftId,
    required this.userId,
    required this.type,
    required this.category,
    required this.title,
    required this.publicDescription,
    required this.areaName,
    required this.eventDate,
    required this.syncStatus,
    required this.updatedAt,
    this.secretClue,
    this.latitude,
    this.longitude,
    this.localPhotoPath,
  });

  final String clientDraftId;
  final String userId;
  final String type; // 'lost' | 'found'
  final String category;
  final String title;
  final String publicDescription;
  final String? secretClue;
  final String areaName;
  final double? latitude;
  final double? longitude;
  final DateTime eventDate;
  final String? localPhotoPath;
  final String syncStatus; // 'draft' | 'sending' | 'sent'
  final DateTime updatedAt;

  bool get isFound => type == 'found';
  bool get isSent => syncStatus == 'sent';

  factory LocalDraftModel.fromMap(Map<String, Object?> map) {
    return LocalDraftModel(
      clientDraftId: map['client_draft_id'] as String,
      userId: map['user_id'] as String,
      type: map['type'] as String,
      category: map['category'] as String,
      title: map['title'] as String,
      publicDescription: map['public_description'] as String,
      secretClue: map['secret_clue'] as String?,
      areaName: map['area_name'] as String,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      eventDate: DateTime.parse(map['event_date'] as String),
      localPhotoPath: map['local_photo_path'] as String?,
      syncStatus: map['sync_status'] as String,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'client_draft_id': clientDraftId,
      'user_id': userId,
      'type': type,
      'category': category,
      'title': title,
      'public_description': publicDescription,
      'secret_clue': secretClue,
      'area_name': areaName,
      'latitude': latitude,
      'longitude': longitude,
      'event_date': eventDate.toIso8601String().split('T').first,
      'local_photo_path': localPhotoPath,
      'sync_status': syncStatus,
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
