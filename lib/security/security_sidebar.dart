import 'package:flutter/material.dart';

import '../security/security_appointments_page.dart';
import '../security/search_patient_security.dart';

class SecuritySidebar extends StatelessWidget {
  const SecuritySidebar({
    super.key,
    required this.primaryColor,
    required this.accentColor,
    required this.userName,
    required this.parentContext,
    required this.translate,
    this.onLogout,
  });

  final Color primaryColor;
  final Color accentColor;
  final String userName;
  final BuildContext parentContext;
  final String Function(BuildContext context, String key) translate;
  final VoidCallback? onLogout;

  String _resolveTranslation(BuildContext context, String key) {
    final text = translate(context, key);
    if (text.trim().isNotEmpty && text != key) {
      return text;
    }
    // Fallback translations
    final fallback = {
      'home': {'ar': 'الرئيسية', 'en': 'Dashboard'},
      'patient_search': {'ar': 'بحث عن مريض', 'en': 'Patient Search'},
      'appointments': {'ar': 'المواعيد', 'en': 'Appointments'},
      'notifications': {'ar': 'الإشعارات', 'en': 'Notifications'},
      'settings': {'ar': 'الإعدادات', 'en': 'Settings'},
      'logout': {'ar': 'تسجيل الخروج', 'en': 'Log Out'},
      'security_officer': {'ar': 'ضابط أمن', 'en': 'Security Officer'},
    };
    return fallback[key]?['en'] ?? key;
  }

  Widget _buildSidebarItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: primaryColor),
      title: Text(label, style: const TextStyle(fontSize: 15)),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      minLeadingWidth: 0,
      horizontalTitleGap: 8,
    );
  }

  @override
  Widget build(BuildContext context) {
    double sidebarWidth = 250;
    if (MediaQuery.of(context).size.width < 700) sidebarWidth = 200;

    return Drawer(
      child: Container(
        width: sidebarWidth,
        color: Colors.white,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: primaryColor),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.security,
                      color: accentColor,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    userName.isNotEmpty ? userName : _resolveTranslation(parentContext, 'security_officer'),
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _resolveTranslation(parentContext, 'security_officer'),
                    style: const TextStyle(fontSize: 14, color: Colors.white70),
                  ),
                ],
              ),
            ),
            _buildSidebarItem(
              context: context,
              icon: Icons.home,
              label: _resolveTranslation(parentContext, 'home'),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamedAndRemoveUntil(
                  parentContext,
                  '/security-dashboard',
                  (route) => false,
                );
              },
            ),
            _buildSidebarItem(
              context: context,
              icon: Icons.search,
              label: _resolveTranslation(parentContext, 'patient_search'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  parentContext,
                  MaterialPageRoute(builder: (_) => const SearchPatientSecurityPage()),
                );
              },
            ),
            _buildSidebarItem(
              context: context,
              icon: Icons.event_note,
              label: _resolveTranslation(parentContext, 'appointments'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  parentContext,
                  MaterialPageRoute(builder: (_) => const SecurityAppointmentsPage()),
                );
              },
            ),
            _buildSidebarItem(
              context: context,
              icon: Icons.settings,
              label: _resolveTranslation(parentContext, 'settings'),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(parentContext).showSnackBar(
                  SnackBar(
                    content: Text(_resolveTranslation(parentContext, 'settings')),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            const Divider(),
            _buildSidebarItem(
              context: context,
              icon: Icons.logout,
              label: _resolveTranslation(parentContext, 'logout'),
              onTap: () {
                Navigator.pop(context);
                onLogout?.call();
              },
            ),
          ],
        ),
      ),
    );
  }
}
