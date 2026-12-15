import 'package:material_ui/material_ui.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/theme/app_theme.dart';

/// Halaman Tentang Tim (mengikuti referensi visual `docs/orbit02/screens/21.png`)
/// menampilkan 4 NIM, nama, dan pembagian layar resmi tim CampusLost.
class AboutTeamScreen extends StatelessWidget {
  const AboutTeamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: <Widget>[
            Row(
              children: <Widget>[
                SizedBox(
                  width: 48,
                  height: 48,
                  child: Material(
                    color: AppTheme.surface,
                    shape: const CircleBorder(
                      side: BorderSide(color: AppTheme.line),
                    ),
                    child: IconButton(
                      tooltip: 'Kembali',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Tentang tim',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                'assets/images/wordmark.png',
                height: 36,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Pemrograman Mobile  ·  Undiksha',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: AppTheme.muted,
              ),
            ),
            const SizedBox(height: 22),
            ...CampusConstants.teamMembers.map(
              (member) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        member.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${member.nim}  ·  ${member.screenNumbers}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        member.roleDescription,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
