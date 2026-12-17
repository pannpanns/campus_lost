/// Konstanta bersama untuk seluruh 15 layar CampusLost (1 kampus, 1 pos).
class CampusConstants {
  const CampusConstants._();

  static const String appName = 'CampusLost';
  static const String campusName = 'Universitas Pendidikan Ganesha (Undiksha)';
  static const String pickupPostName = 'Pos Pengambilan Barang Kampus';
  static const String pickupPostLocation =
      'Pos Keamanan Utama / Pusat Layanan Mahasiswa';
  static const String pickupPostHours = 'Senin – Jumat, 08.00 – 16.00 WITA';

  static const String publicPhotoBucket = 'public-item-photos';
  static const String privateEvidenceBucket = 'private-evidence';

  static const List<String> itemCategories = <String>[
    'Kunci',
    'KTM / Kartu Identitas',
    'Dompet',
    'Elektronik / HP',
    'Botol / Tumbler',
    'Buku / Alat Tulis',
    'Aksesoris',
    'Lainnya',
  ];

  static const List<String> campusAreas = <String>[
    'Perpustakaan Pusat',
    'Gedung Rektorat',
    'FTK / Lab Komputer',
    'Kantin Kampus',
    'Parkiran Utama',
    'Auditorium',
    'Lapangan Olahraga',
    'Masjid / Pura Kampus',
    'Area Lainnya',
  ];

  static const Map<String, List<String>> facultyPrograms =
      <String, List<String>>{
    'Teknik dan Kejuruan': <String>[
      'Pendidikan Teknik Informatika',
      'Ilmu Komputer',
      'Sistem Informasi',
      'Teknologi Rekayasa Perangkat Lunak',
      'Pendidikan Teknik Elektro',
      'Pendidikan Teknik Mesin',
    ],
    'Matematika dan Ilmu Pengetahuan Alam': <String>[
      'Pendidikan Matematika',
      'Pendidikan Fisika',
      'Pendidikan Biologi',
      'Pendidikan Kimia',
    ],
    'Ilmu Pendidikan': <String>[
      'Pendidikan Guru Sekolah Dasar',
      'Bimbingan dan Konseling',
      'Teknologi Pendidikan',
    ],
    'Ekonomi': <String>[
      'Manajemen',
      'Akuntansi',
      'Pendidikan Ekonomi',
    ],
    'Bahasa dan Seni': <String>[
      'Pendidikan Bahasa Inggris',
      'Pendidikan Bahasa dan Sastra Indonesia',
      'Desain Komunikasi Visual',
    ],
    'Hukum dan Ilmu Sosial': <String>[
      'Ilmu Hukum',
      'Pendidikan Sejarah',
      'Pendidikan Geografi',
    ],
    'Olahraga dan Kesehatan': <String>[
      'Pendidikan Jasmani, Kesehatan dan Rekreasi',
      'Ilmu Keolahragaan',
    ],
    'Kedokteran': <String>[
      'Kedokteran',
      'Keperawatan',
      'Kebidanan',
    ],
  };

  static const List<TeamMemberInfo> teamMembers = <TeamMemberInfo>[
    TeamMemberInfo(
      name: 'Putu Evan Jagadish Satriana',
      nim: '2415051069',
      githubUsername: '@pannpanns',
      screenNumbers: '01–03, 15',
      roleDescription: 'Akun, aktivitas dan serah terima',
      moduleSummary: 'Modul 1 (Layar 01–03) + Admin Layar 15',
    ),
    TeamMemberInfo(
      name: 'I Putu Agus Martha Jaya',
      nim: '2415051097',
      githubUsername: '@agusmarthajaya-lab',
      screenNumbers: '04–06, 13',
      roleDescription: 'Laporan, draf dan penerimaan',
      moduleSummary: 'Modul 2 (Layar 04–06) + Admin Layar 13',
    ),
    TeamMemberInfo(
      name: 'Moch Rafael Firzallah',
      nim: '2415051083',
      githubUsername: '@rafaelfirzallah-30',
      screenNumbers: '07–09',
      roleDescription: 'Katalog, kandidat dan integrasi',
      moduleSummary: 'Modul 3 (Layar 07–09) + Koordinator T16',
    ),
    TeamMemberInfo(
      name: 'I Putu Anggara Rega Daffiary',
      nim: '2415051020',
      githubUsername: '@anggara-oss',
      screenNumbers: '10–12, 14',
      roleDescription: 'Klaim, pengambilan dan pemeriksaan',
      moduleSummary: 'Modul 4 (Layar 10–12) + Admin Layar 14',
    ),
  ];
}

class TeamMemberInfo {
  const TeamMemberInfo({
    required this.name,
    required this.nim,
    required this.githubUsername,
    required this.screenNumbers,
    required this.roleDescription,
    required this.moduleSummary,
  });

  final String name;
  final String nim;
  final String githubUsername;
  final String screenNumbers;
  final String roleDescription;
  final String moduleSummary;
}
