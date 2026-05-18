import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:rhttp/rhttp.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateState {
  final bool hasUpdate;
  final String latestVersion;
  final String currentVersion;
  final String downloadUrl;
  final String changelog;
  final double downloadProgress; // 0.0 to 1.0
  final String downloadStatus; // 'idle', 'downloading', 'completed', 'failed'
  final String errorMessage;

  UpdateState({
    required this.hasUpdate,
    required this.latestVersion,
    required this.currentVersion,
    required this.downloadUrl,
    required this.changelog,
    required this.downloadProgress,
    required this.downloadStatus,
    required this.errorMessage,
  });

  UpdateState.empty()
      : hasUpdate = false,
        latestVersion = '',
        currentVersion = '',
        downloadUrl = '',
        changelog = '',
        downloadProgress = 0.0,
        downloadStatus = 'idle',
        errorMessage = '';

  UpdateState copyWith({
    bool? hasUpdate,
    String? latestVersion,
    String? currentVersion,
    String? downloadUrl,
    String? changelog,
    double? downloadProgress,
    String? downloadStatus,
    String? errorMessage,
  }) {
    return UpdateState(
      hasUpdate: hasUpdate ?? this.hasUpdate,
      latestVersion: latestVersion ?? this.latestVersion,
      currentVersion: currentVersion ?? this.currentVersion,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      changelog: changelog ?? this.changelog,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      downloadStatus: downloadStatus ?? this.downloadStatus,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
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
        } else if ((name.endsWith('.exe') || name.endsWith('.msix')) && Theme.of(context).platform == TargetPlatform.windows) {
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
        downloadProgress: 0.0,
        downloadStatus: 'idle',
        errorMessage: '',
      );

      if (hasUpdate && context.mounted) {
        await showUpdateDialog(context);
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
          downloadProgress: 0.0,
          downloadStatus: 'idle',
          errorMessage: '',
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

  Future<void> startDownloadAndInstall(BuildContext context) async {
    if (state.downloadUrl.isEmpty || state.downloadStatus == 'downloading') return;

    state = state.copyWith(
      downloadStatus: 'downloading',
      downloadProgress: 0.0,
      errorMessage: '',
    );

    try {
      final tempDir = await getTemporaryDirectory();
      
      // Determine file extension
      String fileExt = '.apk';
      if (Theme.of(context).platform == TargetPlatform.windows) {
        fileExt = state.downloadUrl.contains('.msix') ? '.msix' : '.exe';
      }
      
      final savePath = '${tempDir.path}/sendaliya_update_${state.latestVersion.replaceAll(RegExp(r'[^0-9.]'), '')}$fileExt';
      final file = File(savePath);
      
      if (await file.exists()) {
        await file.delete();
      }

      final httpClient = HttpClient();
      httpClient.connectionTimeout = const Duration(seconds: 15);
      
      final request = await httpClient.getUrl(Uri.parse(state.downloadUrl));
      final response = await request.close();
      
      if (response.statusCode != 200) {
        throw Exception('Server returned status code ${response.statusCode}');
      }
      
      final contentLength = response.contentLength;
      int downloadedBytes = 0;
      
      final sink = file.openWrite();
      
      await for (final chunk in response) {
        sink.add(chunk);
        downloadedBytes += chunk.length;
        if (contentLength > 0) {
          state = state.copyWith(
            downloadProgress: downloadedBytes / contentLength,
          );
        }
      }
      
      await sink.close();
      
      state = state.copyWith(
        downloadStatus: 'completed',
        downloadProgress: 1.0,
      );

      // Open and install the downloaded file!
      final result = await OpenFilex.open(savePath);
      if (result.type != ResultType.done) {
        throw Exception('Could not open file: ${result.message}');
      }
    } catch (e) {
      state = state.copyWith(
        downloadStatus: 'failed',
        errorMessage: e.toString(),
      );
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

Future<void> showUpdateDialog(BuildContext context) async {
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => Consumer(
      builder: (context, ref) {
        final updateState = ref.watch(updateProvider);
        return Dialog(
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
                if (updateState.changelog.isNotEmpty && updateState.downloadStatus == 'idle') ...[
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
                if (updateState.downloadStatus == 'downloading') ...[
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Downloading update...',
                        style: TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${(updateState.downloadProgress * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: Color(0xFF6366F1),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: updateState.downloadProgress,
                      backgroundColor: const Color(0xFFEFF6FF),
                      color: const Color(0xFF6366F1),
                      minHeight: 8,
                    ),
                  ),
                ] else if (updateState.downloadStatus == 'completed') ...[
                  const SizedBox(height: 28),
                  const Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Download completed! Starting installer...',
                          style: TextStyle(
                            color: Colors.green,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ] else if (updateState.downloadStatus == 'failed') ...[
                  const SizedBox(height: 28),
                  Text(
                    'Download failed: ${updateState.errorMessage}',
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),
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
                        child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: () => ref.notifier(updateProvider).startDownloadAndInstall(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6366F1),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Retry', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ] else ...[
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
                          if (updateState.downloadUrl.startsWith('http')) {
                            await ref.notifier(updateProvider).startDownloadAndInstall(context);
                          } else {
                            try {
                              await launchUrl(
                                Uri.parse(updateState.downloadUrl),
                                mode: LaunchMode.externalApplication,
                              );
                            } catch (_) {
                              await launchUrl(Uri.parse(updateState.downloadUrl));
                            }
                            if (context.mounted) {
                              Navigator.pop(context);
                            }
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
              ],
            ),
          ),
        );
      },
    ),
  );
}
