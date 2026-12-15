import 'package:material_ui/material_ui.dart';

/// Badge status seragam untuk laporan temuan, kehilangan, dan klaim.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final style = _resolveStyle(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        style.label,
        style: TextStyle(
          color: style.foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  _BadgeStyle _resolveStyle(String code) {
    switch (code) {
      case 'pending_pos':
        return const _BadgeStyle(
          label: 'Menunggu Pos',
          background: Color(0xFFFEF3C7),
          foreground: Color(0xFF92400E),
        );
      case 'received':
        return const _BadgeStyle(
          label: 'Diterima Pos',
          background: Color(0xFFE0F2FE),
          foreground: Color(0xFF075985),
        );
      case 'published':
        return const _BadgeStyle(
          label: 'Tersedia di Pos',
          background: Color(0xFFDCFCE7),
          foreground: Color(0xFF166534),
        );
      case 'claimed':
      case 'approved':
        return const _BadgeStyle(
          label: 'Klaim Disetujui',
          background: Color(0xFFDBEAFE),
          foreground: Color(0xFF1E40AF),
        );
      case 'handed_over':
      case 'completed':
      case 'resolved':
        return const _BadgeStyle(
          label: 'Sudah Diambil',
          background: Color(0xFFF1F5F9),
          foreground: Color(0xFF334155),
        );
      case 'need_more_proof':
        return const _BadgeStyle(
          label: 'Perlu Bukti',
          background: Color(0xFFFFEDD5),
          foreground: Color(0xFF9A3412),
        );
      case 'rejected':
        return const _BadgeStyle(
          label: 'Ditolak',
          background: Color(0xFFFEE2E2),
          foreground: Color(0xFF991B1B),
        );
      case 'open':
        return const _BadgeStyle(
          label: 'Masih Dicari',
          background: Color(0xFFE0E7FF),
          foreground: Color(0xFF3730A3),
        );
      default:
        return _BadgeStyle(
          label: code,
          background: const Color(0xFFF1F5F9),
          foreground: const Color(0xFF334155),
        );
    }
  }
}

class _BadgeStyle {
  const _BadgeStyle({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;
}
