import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:rhttp/rhttp.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateState {
  final bool hasUpdate;
  final String latestVersion;
  final String currentVersion;
  final String downloadUrl;
  final String changelog;

  UpdateState({
    required this.hasUpdate,
    required this.latestVersion,
    required this.currentVersion,
    required this.downloadUrl,
    required this.changelog,
  });

  UpdateState.empty()
      : hasUpdate = false,
        latestVersion = '',
        currentVersion = '',
        downloadUrl = '',
        changelog = '';
}

class UpdateNotifier extends Notifier<UpdateState> {
  @override
  UpdateState init() => UpdateState.empty();

  Future<void> checkForUpdates({bool silent = true, required BuildContext context}) async {
    String currentVersionStr = '';
    try {
      final info = await PackageInfo.fromPlatform();
      currentVersionStr = info.version;

      final client = RhttpClient.createSync(
        settings: const ClientSettings(
          timeoutSettings: TimeoutSettings(
            timeout: Duration(seconds: 10),
          ),
        ),
      );

      final response = await client.get(
        'https://api.github.com/repos/guhandesktop-beep/aliyaa_send_versions/releases/latest',
        headers: const HttpHeaders.rawMap({
          'User-Agent': 'Aliyaa-Send-App',
          'Accept': 'application/vnd.github.v3+json',
        }),
      );

      if (response.statusCode != 200) return;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final latestTag = data['tag_name'] as String? ?? '';
      final latestVersionStr = latestTag.replaceAll(RegExp(r'[^0-9.]'), '');
      final changelog = data['body'] as String? ?? '';
      final releaseUrl = data['html_url'] as String? ?? 'https://github.com/guhandesktop-beep/aliyaa_send_versions/releases';

      // Find platform specific download asset (apk or exe)
      String downloadUrl = releaseUrl;
      final assets = data['assets'] as List<dynamic>? ?? [];
      for (final asset in assets) {
        final name = asset['name'] as String? ?? '';
        final url = asset['browser_download_url'] as String? ?? '';
        if (name.endsWith('.apk') && Theme.of(context).platform == TargetPlatform.android) {
          downloadUrl = url;
          break;
        } else if (name.endsWith('.exe') && Theme.of(context).platform == TargetPlatform.windows) {
          downloadUrl = url;
          break;
        }
      }

      final hasUpdate = _isNewer(latestVersionStr, currentVersionStr);

      state = UpdateState(
        hasUpdate: hasUpdate,
        latestVersion: latestTag,
        currentVersion: currentVersionStr,
        downloadUrl: downloadUrl,
        changelog: changelog,
      );

      if (hasUpdate && context.mounted) {
        await showUpdateDialog(context, state);
      } else if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You are on the latest version!')),
        );
      }
    } on RhttpStatusCodeException catch (e) {
      if (e.statusCode == 404) {
        state = UpdateState(
          hasUpdate: false,
          latestVersion: 'No releases yet',
          currentVersion: currentVersionStr,
          downloadUrl: '',
          changelog: '',
        );
        if (!silent && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No releases published on GitHub yet!')),
          );
        }
        return;
      }
      if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to check for updates: $e')),
        );
      }
    } catch (e) {
      if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to check for updates: $e')),
        );
      }
    }
  }

  bool _isNewer(String latest, String current) {
    try {
      final latestParts = latest.split('.').map(int.parse).toList();
      final currentParts = current.split('.').map(int.parse).toList();

      for (var i = 0; i < latestParts.length; i++) {
        if (currentParts.length <= i) return true;
        if (latestParts[i] > currentParts[i]) return true;
        if (latestParts[i] < currentParts[i]) return false;
      }
      return false;
    } catch (_) {
      return latest != current;
    }
  }
}

final updateProvider = NotifierProvider<UpdateNotifier, UpdateState>((ref) {
  return UpdateNotifier();
});

Future<void> showUpdateDialog(BuildContext context, UpdateState updateState) async {
  await showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Container(
        width: 480,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: const Color(0xFFEFF6FF), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEFF6FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.system_update_alt_rounded,
                    color: Color(0xFF6366F1),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                const Text(
                  'UPDATE AVAILABLE',
                  style: TextStyle(
                    color: Color(0xFF1F2937),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'A new version (${updateState.latestVersion}) is ready to download! You are currently on v${updateState.currentVersion}.',
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: 14,
                height: 1.5,
              ),
            ),
            if (updateState.changelog.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'What\'s New:',
                style: TextStyle(
                  color: Color(0xFF1F2937),
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 150),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    updateState.changelog,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF4B5563),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Later', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () async {
                    await launchUrl(
                      Uri.parse(updateState.downloadUrl),
                      mode: LaunchMode.externalApplication,
                    );
                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.download_rounded, size: 18),
                      SizedBox(width: 6),
                      Text('Download & Update', style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
