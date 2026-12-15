import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Navigasi bawah petugas pos Orbit 02: 3 slot setara (Penerimaan, Klaim, Serah terima).
class OrbitAdminNav extends StatelessWidget {
  const OrbitAdminNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// 0 = Penerimaan (13), 1 = Klaim (14), 2 = Serah terima (15)
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        height: 70,
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(color: AppTheme.line),
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _AdminNavItem(
                icon: Icons.inventory_2_outlined,
                label: 'Penerimaan',
                isActive: currentIndex == 0,
                onTap: () => onTap(0),
              ),
            ),
            Expanded(
              child: _AdminNavItem(
                icon: Icons.shield_outlined,
                label: 'Klaim',
                isActive: currentIndex == 1,
                onTap: () => onTap(1),
              ),
            ),
            Expanded(
              child: _AdminNavItem(
                icon: Icons.check_rounded,
                label: 'Serah terima',
                isActive: currentIndex == 2,
                onTap: () => onTap(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminNavItem extends StatelessWidget {
  const _AdminNavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 52,
            height: 30,
            decoration: BoxDecoration(
              color: isActive ? AppTheme.selected : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              size: 22,
              color: isActive ? AppTheme.primary : AppTheme.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
              color: isActive ? AppTheme.primary : AppTheme.muted,
            ),
          ),
        ],
      ),
    );
  }
}
