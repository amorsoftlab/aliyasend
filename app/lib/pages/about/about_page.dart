import 'package:flutter/material.dart';
import 'package:localsend_app/config/aetheric_theme.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:localsend_app/provider/update_provider.dart';
import 'package:localsend_app/provider/version_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('About'),
      ),
      body: ResponsiveListView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          const SizedBox(height: 32),
          const Center(
            child: Text(
              'അളിയാ _ സെൻഡ് ',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
                color: AethericColors.accentPurple,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Modernized LocalSend Experience',
              style: TextStyle(
                color: AethericColors.textSecondary,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(height: 48),
          _buildAboutCard(
            title: 'About Developer',
            content:
                'Developed and designed by Jaseem. Focused on creating premium, state-of-the-art user interfaces for open-source tools.',
            icon: Icons.person_rounded,
            extra: InkWell(
              onTap: () async {
                await launchUrl(
                    Uri.parse('https://www.instagram.com/magical_world_i_see/'),
                    mode: LaunchMode.externalApplication);
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF833AB4), // Purple
                      Color(0xFFFD1D1D), // Red
                      Color(0xFFF56040), // Orange
                      Color(0xFFFCAF45), // Yellow
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.camera_alt_outlined,
                        color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    const Text(
                      'Instagram',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildAboutCard(
            title: 'Software Information',
            content:
                'This application is a modified version of LocalSend, a free and open-source cross-platform communication tool. We have enhanced the UI with the Aetheric Design System to provide a more premium feel.',
            icon: Icons.info_outline_rounded,
          ),
          const SizedBox(height: 24),
          _buildAboutCard(
            title: 'Check for Updates',
            content: 'Check if there is a new premium version of Aliyaa Send available on GitHub.',
            icon: Icons.system_update_alt_rounded,
            extra: Consumer(
              builder: (context, ref) {
                return ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AethericColors.accentPurple,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onPressed: () async {
                    await ref.notifier(updateProvider).checkForUpdates(silent: false, context: context);
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Check Now', style: TextStyle(fontWeight: FontWeight.bold)),
                );
              },
            ),
          ),
          const SizedBox(height: 48),
          Center(
            child: Consumer(
              builder: (context, ref) {
                final version = ref.watch(versionProvider).maybeWhen(
                      data: (d) => d,
                      orElse: () => '1.17.3',
                    );
                return Text(
                  'Version $version (Aetheric Build)',
                  style: const TextStyle(color: AethericColors.textSecondary, fontSize: 12),
                );
              },
            ),
          ),
          const SizedBox(height: 50),
        ],
      ),
    );
  }

  Widget _buildAboutCard(
      {required String title,
      required String content,
      required IconData icon,
      Widget? extra}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AethericColors.accentPurple, size: 20),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AethericColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            content,
            style: const TextStyle(
              color: AethericColors.textSecondary,
              height: 1.6,
            ),
          ),
          if (extra != null) ...[
            const SizedBox(height: 20),
            extra,
          ],
        ],
      ),
    );
  }
}
