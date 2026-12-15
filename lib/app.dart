import 'package:material_ui/material_ui.dart';

import 'core/config/app_env.dart';
import 'core/constants/campus_constants.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/status_badge.dart';

class CampusLostApp extends StatelessWidget {
  const CampusLostApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: CampusConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const FoundationHomeScreen(),
    );
  }
}

/// Layar verifikasi fondasi T00 (akan digantikan oleh AuthGate pada T01).
class FoundationHomeScreen extends StatelessWidget {
  const FoundationHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSupabaseReady = SupabaseService.isInitialized;

    return Scaffold(
      appBar: AppBar(
        title: const Text(CampusConstants.appName),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: StatusBadge(
                status: isSupabaseReady ? 'published' : 'pending_pos',
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Fondasi T00 Siap Digunakan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    CampusConstants.campusName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    icon: Icons.cloud_outlined,
                    label: 'Supabase (--dart-define)',
                    value: AppEnv.isConfigured
                        ? (isSupabaseReady
                              ? 'Terhubung'
                              : 'Konfigurasi terbaca')
                        : 'Belum diset (jalur aman aktif)',
                  ),
                  const SizedBox(height: 8),
                  const _InfoRow(
                    icon: Icons.storage_outlined,
                    label: 'SQLite Lokal (Draf)',
                    value: 'Siap (tabel local_drafts per user_id)',
                  ),
                  const SizedBox(height: 8),
                  const _InfoRow(
                    icon: Icons.location_on_outlined,
                    label: 'Pos Pengambilan',
                    value: CampusConstants.pickupPostLocation,
                  ),
                  const SizedBox(height: 8),
                  const _InfoRow(
                    icon: Icons.schedule_outlined,
                    label: 'Jam Layanan',
                    value: CampusConstants.pickupPostHours,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Tim Pengembang (4 Anggota — 15 Layar)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...CampusConstants.teamMembers.map(
            (member) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE0E7FF),
                    foregroundColor: AppTheme.primary,
                    child: Text(
                      member.name.substring(0, 1),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  title: Text(
                    member.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'NIM ${member.nim} • ${member.moduleSummary}',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Langkah Berikutnya (Anggota 1)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• T01 — Layar 01: Masuk (Login) & Role Routing\n'
                    '• T02 — Layar 02: Daftar Mahasiswa (Validasi NIM Unik)\n'
                    '• T03 — Layar 03: Aktivitas Saya (+ Tentang Tim)\n'
                    '• T15 — Layar 15: Serah Terima Admin (RPC Atomik)',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: AppTheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.textPrimary,
              ),
              children: <TextSpan>[
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
