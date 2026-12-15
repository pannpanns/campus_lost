class UserProfile {
  const UserProfile({
    required this.id,
    required this.nim,
    required this.fullName,
    required this.facultyMajor,
    required this.role,
    this.createdAt,
  });

  final String id;
  final String nim;
  final String fullName;
  final String facultyMajor;
  final String role; // 'student' | 'admin'
  final DateTime? createdAt;

  bool get isAdmin => role == 'admin';
  bool get isStudent => role == 'student';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      nim: json['nim'] as String,
      fullName: json['full_name'] as String,
      facultyMajor: json['faculty_major'] as String,
      role: (json['role'] as String?) ?? 'student',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nim': nim,
      'full_name': fullName,
      'faculty_major': facultyMajor,
      'role': role,
    };
  }
}
