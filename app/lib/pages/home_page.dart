import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:common/model/device.dart';
import 'package:common/model/session_status.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/config/aetheric_theme.dart';
import 'package:localsend_app/config/init.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/model/state/nearby_devices_state.dart';
import 'package:localsend_app/model/state/send/send_session_state.dart';
import 'package:localsend_app/model/state/server/receive_session_state.dart';
import 'package:localsend_app/model/state/server/server_state.dart';
import 'package:localsend_app/model/state/settings_state.dart';
import 'package:localsend_app/pages/aetheric_settings_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/progress_page.dart';
import 'package:localsend_app/pages/receive_history_page.dart';
import 'package:localsend_app/pages/receive_page.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/scan_facade.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/progress_provider.dart';
import 'package:localsend_app/provider/receive_history_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/provider/local_ip_provider.dart';
import 'package:localsend_app/provider/update_provider.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_app/util/file_speed_helper.dart';
import 'package:localsend_app/util/file_size_helper.dart';
import 'package:localsend_app/widget/aetheric_top_bar.dart';
import 'package:localsend_app/widget/file_thumbnail.dart';
import 'package:localsend_app/widget/dialogs/aetheric_dialog.dart';
import 'package:localsend_app/widget/dialogs/add_file_dialog.dart';
import 'package:localsend_app/widget/dialogs/address_input_dialog.dart';
import 'package:localsend_app/widget/dialogs/no_files_dialog.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:localsend_app/widget/rotating_widget.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

enum AethericTab { send, receive, transfer, settings }

class HomePage extends StatefulWidget {
  final HomeTab initialTab;
  final bool appStart;

  const HomePage({
    required this.initialTab,
    required this.appStart,
    super.key,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with Refena {
  bool _dragAndDropIndicator = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstStart();
    });
  }

  void _checkFirstStart() {
    ensureRef((ref) async {
      ref
          .redux(homePageControllerProvider)
          .dispatch(ChangeTabAction(widget.initialTab));
      await postInit(context, ref, widget.appStart);

      if (!context.mounted) return;

      final devices = ref.read(nearbyDevicesProvider).devices;
      if (devices.isEmpty) {
        await ref.global.dispatchAsync(StartSmartScan(forceLegacy: false));
      }

      if (context.mounted) {
        unawaited(ref.notifier(updateProvider).checkForUpdates(silent: true, context: context));
      }

      if (ref.read(persistenceProvider).isFirstAppStart) {
        unawaited(showAethericDialog(
          context: context,
          title: 'Set Device Name',
          description:
              'Choose a unique name for this device so others can identify you on the network.',
          placeholder: 'Enter device name',
          prefixIcon: Icons.person_outline,
          initialValue: ref.read(settingsProvider).alias,
          onAccept: (alias) {
            if (alias.trim().isNotEmpty) {
              unawaited(ref.notifier(settingsProvider).setAlias(alias.trim()));
            }
          },
        ));
      }
    });
  }

  void _showIncomingDialog(ReceiveSessionState session) {
    if (ModalRoute.of(context)?.isCurrent == false) return;

    unawaited(showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F0FF),
                  shape: BoxShape.circle,
                ),
                child: Icon(session.sender.deviceType.icon,
                    color: const Color(0xFF6366F1), size: 32),
              ),
              const SizedBox(height: 24),
              const Text(
                'Incoming Connection',
                style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 24,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                '${session.senderAlias} wants to send you ${session.files.length} files.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 16),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        ref.notifier(serverProvider).declineFileRequest();
                        Navigator.pop(context);
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: const Text('Decline',
                          style: TextStyle(
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        final selection = {
                          for (final f in session.files.values)
                            f.file.id: f.file.fileName,
                        };
                        ref
                            .notifier(serverProvider)
                            .acceptFileRequest(selection);
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                        elevation: 0,
                      ),
                      child: const Text('Accept',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final incomingSession = ref.watch(serverProvider.select((s) => s?.session));
    final serverState = ref.watch(serverProvider);
    final nearbyDevicesState = ref.watch(nearbyDevicesProvider);
    final selectedFiles = ref.watch(selectedSendingFilesProvider);
    final sendState = ref.watch(sendProvider);
    final progressState = ref.watch(progressProvider);
    final receiveHistory = ref.watch(receiveHistoryProvider);
    final currentTab = ref.watch(homePageControllerProvider).currentTab;
    final localIps = ref.watch(localIpProvider).localIps;
    final settings = ref.watch(settingsProvider);

    if (incomingSession != null &&
        incomingSession.status == SessionStatus.waiting) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showIncomingDialog(incomingSession);
      });
    }

    return DropTarget(
      onDragEntered: (_) {
        setState(() {
          _dragAndDropIndicator = true;
        });
      },
      onDragExited: (_) {
        setState(() {
          _dragAndDropIndicator = false;
        });
      },
      onDragDone: (event) async {
        if (event.files.length == 1 &&
            Directory(event.files.first.path).existsSync()) {
          // user dropped a directory
          await ref
              .redux(selectedSendingFilesProvider)
              .dispatchAsync(AddDirectoryAction(event.files.first.path));
        } else {
          // user dropped one or more files
          await ref
              .redux(selectedSendingFilesProvider)
              .dispatchAsync(AddFilesAction(
                files: event.files,
                converter: CrossFileConverters.convertXFile,
              ));
        }
        ref
            .redux(homePageControllerProvider)
            .dispatch(ChangeTabAction(HomeTab.send));
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;

          final shouldExit = await showDialog<bool>(
            context: context,
            builder: (context) => Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(32)),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 400),
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFEE2E2), // Soft red background
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.exit_to_app_rounded,
                        color: Color(0xFFEF4444), // Accent red icon
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Exit Sendaliya?',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Active transfers and background file sharing will stop when you exit.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                                side:
                                    const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFEF4444),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Exit',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );

          if (shouldExit == true) {
            exit(0);
          }
        },
        child: Theme(
          data: getAethericTheme(),
          child: Scaffold(
            backgroundColor: AethericColors.background,
            body: Stack(
              children: [
                ResponsiveBuilder(
                  builder: (sizing) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                              opacity: animation,
                              child: child,
                            ),
                            child: _buildTabContent(
                              sizing: sizing,
                              serverState: serverState,
                              nearbyDevicesState: nearbyDevicesState,
                              selectedFiles: selectedFiles,
                              sendState: sendState,
                              progressNotifier: progressState,
                              receiveHistory: receiveHistory,
                              currentTab: currentTab,
                              localIps: localIps,
                              settings: settings,
                            ),
                          ),
                        ),
                        const AethericTopBar(isBottom: true),
                      ],
                    );
                  },
                ),
                if (_dragAndDropIndicator)
                  Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: AethericColors.background.withValues(alpha: 0.95),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AethericColors.accentBlue
                                .withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.file_download_rounded,
                            size: 64,
                            color: AethericColors.accentBlue,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Place items here to send',
                          style: TextStyle(
                            color: AethericColors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Drop files to add them to your sending queue',
                          style: TextStyle(
                            color: AethericColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent({
    required SizingInformation sizing,
    required ServerState? serverState,
    required NearbyDevicesState nearbyDevicesState,
    required List<CrossFile> selectedFiles,
    required Map<String, SendSessionState> sendState,
    required ProgressNotifier progressNotifier,
    required List<ReceiveHistoryEntry> receiveHistory,
    required HomeTab currentTab,
    required List<String> localIps,
    required SettingsState settings,
  }) {
    switch (currentTab) {
      case HomeTab.send:
        if (sizing.isMobile) {
          return _buildMainContent(
            sizing: sizing,
            nearbyDevicesState: nearbyDevicesState,
            selectedFiles: selectedFiles,
            sendState: sendState,
            serverState: serverState,
            progressNotifier: progressNotifier,
            receiveHistory: receiveHistory,
          );
        }
        return SingleChildScrollView(
            child: _buildMainContent(
          sizing: sizing,
          nearbyDevicesState: nearbyDevicesState,
          selectedFiles: selectedFiles,
          sendState: sendState,
          serverState: serverState,
          progressNotifier: progressNotifier,
          receiveHistory: receiveHistory,
        ));
      case HomeTab.receive:
        return _buildReceiveContent(serverState, localIps, settings, progressNotifier);
      case HomeTab.transfer:
        return _buildTransferContent(sendState, serverState);
      case HomeTab.settings:
        return const AethericSettingsPage();
      case HomeTab.history:
        return const ReceiveHistoryPage();
    }
  }

  Widget _buildReceiveContent(
      ServerState? serverState, List<String> localIps, SettingsState settings, ProgressNotifier progressNotifier) {
    final session = serverState?.session;
    if (session != null) {
      if (session.status == SessionStatus.waiting) {
        return const ReceivePage();
      } else {
        return Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 600),
            padding: const EdgeInsets.all(24.0),
            child: SingleChildScrollView(
              child: _buildCurrentTransmission(
                sendState: const {},
                serverState: serverState,
                progressNotifier: progressNotifier,
              ),
            ),
          ),
        );
      }
    }

    // Read device info + network state
    final primaryIp = localIps.isNotEmpty ? localIps.first : '—';

    // Derive a short 3-digit PIN directly from the last octet of the primary local IP address
    final alias = settings.alias;
    final lastOctet = primaryIp.split('.').lastOrNull ?? '0';
    final intOctet = int.tryParse(lastOctet) ?? 0;
    final pin = intOctet.toString().padLeft(3, '0');

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _ReceiveAnimationWidget(),
          const SizedBox(height: 24),
          const Text(
            'Ready to Receive',
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AethericColors.textPrimary),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your device is visible to others',
            style: TextStyle(color: AethericColors.textSecondary),
          ),

          const SizedBox(height: 60),

          // ── Device info card ──────────────────────────────────────
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F6FF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AethericColors.accentBlue.withValues(alpha: 0.15),
              ),
            ),
            child: Column(
              children: [
                // Device name row
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.phone_android_rounded,
                        size: 16, color: AethericColors.accentBlue),
                    const SizedBox(width: 8),
                    Text(
                      alias,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: AethericColors.textPrimary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // IP address row
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_rounded,
                        size: 15, color: AethericColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      primaryIp,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AethericColors.textSecondary,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xFFE5E7EB)),
                const SizedBox(height: 14),

                // Connect PIN
                const Text(
                  'CONNECT PIN',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                    color: AethericColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  pin,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 8,
                    color: AethericColors.accentBlue,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Share this PIN to let others connect directly',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: AethericColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransferContent(
    Map<String, SendSessionState> sendState,
    ServerState? serverState,
  ) {
    final sessionId = sendState.values.firstOrNull?.sessionId ??
        serverState?.session?.sessionId;

    if (sessionId != null) {
      return ProgressPage(
        showAppBar: false,
        closeSessionOnClose: false,
        sessionId: sessionId,
      );
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.swap_horiz_rounded,
              size: 64, color: AethericColors.textSecondary),
          const SizedBox(height: 16),
          const Text('No active transfers',
              style: TextStyle(color: AethericColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildMainContent({
    required SizingInformation sizing,
    required NearbyDevicesState nearbyDevicesState,
    required List<CrossFile> selectedFiles,
    required Map<String, SendSessionState> sendState,
    required ServerState? serverState,
    required ProgressNotifier progressNotifier,
    required List<ReceiveHistoryEntry> receiveHistory,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(32, 15, 32, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 24),
          if (sizing.isMobile) ...[
            _buildDropZone(selectedFiles, true),
            const SizedBox(height: 20),
            Expanded(
              child: _buildPeersList(nearbyDevicesState, selectedFiles),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    children: [
                      _buildDropZone(selectedFiles, false),
                      const SizedBox(height: 24),
                      _buildPeersList(nearbyDevicesState, selectedFiles),
                    ],
                  ),
                ),
                if (sizing.isDesktop) ...[
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 1,
                    child: Column(
                      children: [
                        _buildCurrentTransmission(
                          sendState: sendState,
                          serverState: serverState,
                          progressNotifier: progressNotifier,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 15),
            Text(
              'ALIYAA',
              style: TextStyle(
                color: AethericColors.textPrimary,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        Row(
          children: [
            _buildHeaderIcon(Icons.history_rounded, onTap: () {
              ref
                  .redux(homePageControllerProvider)
                  .dispatch(ChangeTabAction(HomeTab.history));
            }),
            const SizedBox(width: 16),
            _buildAvatar(),
          ],
        ),
      ],
    );
  }

  Widget _buildAvatar({double radius = 18}) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.pink.shade50, width: 1.5),
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: AethericColors.background,
        backgroundImage: const NetworkImage(
            'https://api.dicebear.com/7.x/avataaars/png?seed=Jaseem'),
      ),
    );
  }

  Future<void> _pickFiles(BuildContext context) async {
    final options = FilePickerOption.getOptionsForPlatform();
    if (options.length == 1) {
      await ref.global.dispatchAsync(PickFileAction(
        option: options.first,
        context: context,
      ));
    } else {
      await AddFileDialog.open(
        context: context,
        options: options,
      );
    }
  }

  Widget _buildDropZone(List<CrossFile> selectedFiles, bool isMobile) {
    return Container(
      height: isMobile ? 220 : 280,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AethericColors.sidebar,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AethericColors.textSecondary.withValues(alpha: 0.1),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Background subtle network image decoration
            Positioned.fill(
              child: Opacity(
                opacity: 0.03,
                child: Image.network(
                  'https://images.unsplash.com/photo-1614850523296-d8c1af93d400?q=80&w=2070&auto=format&fit=crop',
                  fit: BoxFit.cover,
                ),
              ),
            ),

            // Dynamic Content: Empty Drop Zone vs Selected Files List
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: selectedFiles.isEmpty
                    ? _buildEmptyDropZoneContent(isMobile)
                    : _buildSelectedFilesListContent(selectedFiles, isMobile),
              ),
            ),

            // Flawless gliding floating action selector buttons
            AnimatedAlign(
              alignment: selectedFiles.isEmpty
                  ? const Alignment(0, -0.3)
                  : const Alignment(0.92, -0.85),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOutCubic,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: selectedFiles.isEmpty ? 0 : 20,
                  vertical: selectedFiles.isEmpty ? 0 : 16,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Clear All button (only visible when selectedFiles is not empty)
                    if (selectedFiles.isNotEmpty) ...[
                      GestureDetector(
                        onTap: () {
                          ref
                              .redux(selectedSendingFilesProvider)
                              .dispatch(ClearSelectionAction());
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFD1D5DB), // Thin grey border like mock-up
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: const Text(
                            'Clear All',
                            style: TextStyle(
                              color: Color(0xFF374151), // Muted dark grey text like mock-up
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],

                    // Add Files button
                    GestureDetector(
                      onTap: () => _pickFiles(context),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeInOutCubic,
                        padding: selectedFiles.isEmpty
                            ? EdgeInsets.all(isMobile ? 18 : 24)
                            : const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: AethericColors.accentBlue,
                          borderRadius: BorderRadius.circular(
                              selectedFiles.isEmpty ? 50 : 12),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AethericColors.accentBlue.withValues(alpha: 0.3),
                              blurRadius: selectedFiles.isEmpty ? 25 : 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (selectedFiles.isEmpty) ...[
                              Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: isMobile ? 32 : 44,
                              ),
                            ] else ...[
                              const Text(
                                'Add Files',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyDropZoneContent(bool isMobile) {
    return Column(
      key: const ValueKey('empty_drop_zone'),
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(height: isMobile ? 120 : 155),
        Text(
          isMobile ? 'Add files to send' : 'Drop files',
          style: TextStyle(
              color: AethericColors.textPrimary,
              fontSize: isMobile ? 18 : 24,
              fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          isMobile ? 'Tap to browse storage' : 'Or click to browse storage',
          style: TextStyle(
              color: AethericColors.textSecondary,
              fontSize: isMobile ? 12 : 14),
        ),
        SizedBox(height: isMobile ? 14 : 24),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildPulseDot(),
            const SizedBox(width: 12),
            Text(
              'SCANNING FOR NEARBY DEVICES...',
              style: TextStyle(
                color: AethericColors.accentBlue,
                fontSize: isMobile ? 9 : 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildSelectedFilesListContent(
      List<CrossFile> selectedFiles, bool isMobile) {
    return Padding(
      key: const ValueKey('files_list'),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Selected Files',
                style: TextStyle(
                  color: AethericColors.textPrimary,
                  fontSize: isMobile ? 16 : 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AethericColors.accentBlue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${selectedFiles.length}',
                  style: const TextStyle(
                    color: AethericColors.accentBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              itemCount: selectedFiles.length,
              physics: const BouncingScrollPhysics(),
              itemBuilder: (context, index) {
                final file = selectedFiles[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F6FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SmartFileThumbnail.fromCrossFile(
                            file,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              file.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AethericColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              file.size.asReadableFileSize,
                              style: const TextStyle(
                                color: AethericColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          ref.redux(selectedSendingFilesProvider).dispatch(
                                RemoveSelectedFileAction(index),
                              );
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AethericColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPulseDot() {
    return Container(
      width: 8,
      height: 8,
      decoration: const BoxDecoration(
        color: AethericColors.accentBlue,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
              color: AethericColors.accentBlue,
              blurRadius: 10,
              spreadRadius: 2),
        ],
      ),
    );
  }

  Widget _buildPeersList(
    NearbyDevicesState nearbyDevicesState,
    List<CrossFile> selectedFiles,
  ) {
    final seenFingerprints = <String>{};
    final devices = nearbyDevicesState.devices.values.where((device) {
      if (seenFingerprints.contains(device.fingerprint)) {
        return false;
      }
      seenFingerprints.add(device.fingerprint);
      return true;
    }).toList();
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AethericColors.sidebar,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Detected Peers',
                style: TextStyle(
                    color: AethericColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
              Row(
                children: [
                  IconButton(
                    icon: RotatingWidget(
                      duration: const Duration(seconds: 2),
                      spinning: nearbyDevicesState.runningIps.isNotEmpty ||
                          nearbyDevicesState.runningFavoriteScan,
                      reverse: true,
                      child: const Icon(Icons.refresh,
                          color: AethericColors.textPrimary, size: 16),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      ref
                          .redux(nearbyDevicesProvider)
                          .dispatch(ClearFoundDevicesAction());
                      unawaited(ref.global
                          .dispatchAsync(StartSmartScan(forceLegacy: true)));
                    },
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    icon: const Icon(Icons.link_rounded,
                        color: AethericColors.textPrimary, size: 18),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'Send to custom address / PIN',
                    onPressed: () async {
                      final files = ref.read(selectedSendingFilesProvider);
                      if (files.isEmpty) {
                        await context
                            .pushBottomSheet(() => const NoFilesDialog());
                        return;
                      }
                      final device = await showDialog<Device?>(
                        context: context,
                        builder: (_) => const AddressInputDialog(),
                      );
                      if (device != null && context.mounted) {
                        await ref.notifier(sendProvider).startSession(
                              target: device,
                              files: files,
                              background: false,
                            );
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (devices.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('Searching for devices...',
                    style: TextStyle(color: AethericColors.textSecondary)),
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: devices
                      .map((device) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildPeerItem(device, selectedFiles),
                          ))
                      .toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPeerItem(Device device, List<CrossFile> selectedFiles) {
    IconData icon;
    switch (device.deviceType) {
      case DeviceType.mobile:
        icon = Icons.phone_android;
        break;
      case DeviceType.desktop:
        icon = Icons.laptop;
        break;
      case DeviceType.web:
        icon = Icons.public;
        break;
      case DeviceType.server:
        icon = Icons.dns;
        break;
      case DeviceType.headless:
        icon = Icons.memory;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AethericColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: AethericColors.textSecondary.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AethericColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AethericColors.textPrimary, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(device.alias,
                    style: const TextStyle(
                        color: AethericColors.textPrimary,
                        fontWeight: FontWeight.bold)),
                Text('${device.deviceModel ?? 'Unknown'} • ${device.ip}',
                    style: TextStyle(
                        color: AethericColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: selectedFiles.isEmpty
                ? null
                : () async {
                    await ref.notifier(sendProvider).startSession(
                          target: device,
                          files: selectedFiles,
                          background: true,
                        );
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  AethericColors.accentPurple.withValues(alpha: 0.2),
              foregroundColor: AethericColors.accentPurple,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('SEND'),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTransmission({
    required Map<String, SendSessionState> sendState,
    required ServerState? serverState,
    required ProgressNotifier progressNotifier,
  }) {
    final sendSession = sendState.values.firstOrNull;
    final receiveSession = serverState?.session;

    if (sendSession == null && receiveSession == null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AethericColors.sidebar,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            const Text('NO ACTIVE TRANSMISSION',
                style: TextStyle(
                    color: AethericColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 32),
            Icon(Icons.swap_horiz_rounded,
                color: AethericColors.textSecondary.withValues(alpha: 0.2),
                size: 48),
            const SizedBox(height: 32),
          ],
        ),
      );
    }

    final double progress;
    final SessionStatus sessionStatus;
    final String fileName;
    final String targetAlias;
    final int currBytes;
    final int totalBytes;
    final int? speedInBytes;

    final int totalFilesCount;
    final int finishedCount;
    final int remainingCount;
    final int folderCount;

    final IconData senderIcon;
    final IconData receiverIcon;
    final bool isSending;

    if (sendSession != null) {
      senderIcon = ref.read(deviceFullInfoProvider).deviceType.icon;
      receiverIcon = sendSession.target.deviceType.icon;
      isSending = true;

      sessionStatus = sendSession.status;
      fileName =
          sendSession.files.values.firstOrNull?.file.fileName ?? 'Unknown File';
      targetAlias = 'Sending to ${sendSession.target.alias}';

      final files = sendSession.files.values.where((f) => f.token != null);
      currBytes = files.fold<int>(
          0,
          (prev, curr) =>
              prev +
              ((progressNotifier.getProgress(
                          sessionId: sendSession.sessionId,
                          fileId: curr.file.id) *
                      curr.file.size)
                  .round()));
      totalBytes = files.fold<int>(0, (prev, curr) => prev + curr.file.size);
      progress = totalBytes == 0 ? 0 : currBytes / totalBytes;
      speedInBytes = sendSession.status == SessionStatus.sending
          ? getFileSpeed(
              start: sendSession.startTime ??
                  DateTime.now().millisecondsSinceEpoch,
              end: sendSession.endTime ?? DateTime.now().millisecondsSinceEpoch,
              bytes: currBytes)
          : null;

      totalFilesCount = sendSession.files.length;
      finishedCount = sendSession.files.values.where((f) {
        final fileProgress = progressNotifier.getProgress(
            sessionId: sendSession.sessionId, fileId: f.file.id);
        return fileProgress >= 1.0;
      }).length;
      remainingCount = totalFilesCount - finishedCount;

      final folderNames = <String>{};
      for (final f in sendSession.files.values) {
        final name = f.file.fileName;
        if (name.contains('/') || name.contains('\\')) {
          final parts = name.split(RegExp(r'[/\\]'));
          if (parts.length > 1) {
            folderNames.add(parts.first);
          }
        }
      }
      folderCount = folderNames.length;
    } else {
      senderIcon = receiveSession!.sender.deviceType.icon;
      receiverIcon = ref.read(deviceFullInfoProvider).deviceType.icon;
      isSending = false;

      sessionStatus = receiveSession.status;
      fileName = receiveSession.files.values.firstOrNull?.file.fileName ??
          'Unknown File';
      targetAlias = 'Receiving from ${receiveSession.sender.alias}';

      final files = receiveSession.files.values;
      currBytes = files.fold<int>(
          0,
          (prev, curr) =>
              prev +
              ((progressNotifier.getProgress(
                          sessionId: receiveSession.sessionId,
                          fileId: curr.file.id) *
                      curr.file.size)
                  .round()));
      totalBytes = files.fold<int>(0, (prev, curr) => prev + curr.file.size);
      progress = totalBytes == 0 ? 0 : currBytes / totalBytes;
      speedInBytes = receiveSession.status == SessionStatus.sending
          ? getFileSpeed(
              start: receiveSession.startTime ??
                  DateTime.now().millisecondsSinceEpoch,
              end: receiveSession.endTime ??
                  DateTime.now().millisecondsSinceEpoch,
              bytes: currBytes)
          : null;

      totalFilesCount = receiveSession.files.length;
      finishedCount = receiveSession.files.values.where((f) {
        final fileProgress = progressNotifier.getProgress(
            sessionId: receiveSession.sessionId, fileId: f.file.id);
        return fileProgress >= 1.0;
      }).length;
      remainingCount = totalFilesCount - finishedCount;

      final folderNames = <String>{};
      for (final f in receiveSession.files.values) {
        final name = f.file.fileName;
        if (name.contains('/') || name.contains('\\')) {
          final parts = name.split(RegExp(r'[/\\]'));
          if (parts.length > 1) {
            folderNames.add(parts.first);
          }
        }
      }
      folderCount = folderNames.length;
    }

    final speedStr =
        speedInBytes != null ? '${speedInBytes.asReadableFileSize}/s' : '-';
    final remainingTimeStr = speedInBytes != null && speedInBytes > 0
        ? getRemainingTime(
            bytesPerSeconds: speedInBytes,
            remainingBytes: totalBytes - currBytes)
        : '-';

    String estVal = '-';
    String estUnit = '';
    if (remainingTimeStr != '-') {
      final parts = remainingTimeStr.split(':');
      if (parts.length == 2) {
        if (parts[0] == '0') {
          estVal = parts[1];
          estUnit = 'Seconds';
        } else {
          estVal = parts[0];
          estUnit = 'Minutes';
        }
      }
    }

    final speedParts = speedStr.split(' ');
    final speedVal = speedParts.isNotEmpty ? speedParts[0] : '-';
    final speedUnit = speedParts.length > 1 ? speedParts[1] : '';

    final isFinished = const {
      SessionStatus.finished,
      SessionStatus.finishedWithErrors,
      SessionStatus.canceledBySender,
      SessionStatus.canceledByReceiver,
      SessionStatus.declined,
      SessionStatus.recipientBusy,
      SessionStatus.tooManyAttempts,
    }.contains(sessionStatus);

    String getStatusShortLabel(SessionStatus status) {
      switch (status) {
        case SessionStatus.waiting:
          return t.sendPage.waiting.toUpperCase();
        case SessionStatus.sending:
          return 'SENDING';
        case SessionStatus.finished:
          return t.general.finished.toUpperCase();
        case SessionStatus.finishedWithErrors:
          return 'FINISHED (ERR)';
        case SessionStatus.canceledBySender:
        case SessionStatus.canceledByReceiver:
          return 'CANCELLED';
        case SessionStatus.declined:
          return 'DECLINED';
        case SessionStatus.recipientBusy:
          return 'BUSY';
        default:
          return status.name.toUpperCase();
      }
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEFF6FF), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'CURRENT TRANSMISSION',
                  style: TextStyle(
                      color: Color(0xFF9CA3AF),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.more_vert, color: Colors.grey.shade400, size: 20),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              // Left: Circular Progress Indicator
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                          blurRadius: 15,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 6,
                      backgroundColor: const Color(0xFFEFF6FF),
                      color: const Color(0xFF3B82F6),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${(progress * 100).toInt()}%',
                          style: const TextStyle(
                              color: Color(0xFF1F2937),
                              fontSize: 22,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(
                        getStatusShortLabel(sessionStatus),
                        style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 8,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(width: 24),
              // Right: Transmission Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TOTAL FILES',
                      style: TextStyle(
                          color: Color(0xFF9CA3AF),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      folderCount > 0
                          ? '$folderCount Folder${folderCount > 1 ? "s" : ""} ($totalFilesCount files, ${totalBytes.asReadableFileSize})'
                          : '$totalFilesCount File${totalFilesCount > 1 ? "s" : ""} (${totalBytes.asReadableFileSize})',
                      style: const TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: 15,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'TRANSFER PROGRESS',
                      style: TextStyle(
                          color: Color(0xFF9CA3AF),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.check_circle_outline_rounded,
                            color: Color(0xFF10B981), size: 15),
                        const SizedBox(width: 6),
                        Text(
                          '$finishedCount completed',
                          style: const TextStyle(
                              color: Color(0xFF4B5563),
                              fontSize: 13,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.hourglass_empty_rounded,
                            color: Color(0xFFF59E0B), size: 15),
                        const SizedBox(width: 6),
                        Text(
                          '$remainingCount remaining',
                          style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 13,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          _TransferAnimationWidget(
            senderIcon: senderIcon,
            receiverIcon: receiverIcon,
            progress: progress,
            isSending: isSending,
          ),
          const SizedBox(height: 12),
          Text(
            fileName,
            style: const TextStyle(
                color: Color(0xFF1F2937),
                fontSize: 18,
                fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(targetAlias,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          if (isFinished) ...[
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () {
                if (sendSession != null) {
                  ref.notifier(sendProvider).closeSession(sendSession.sessionId);
                } else {
                  ref.notifier(serverProvider).closeSession();
                }
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: AethericColors.accentBlue,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AethericColors.accentBlue.withValues(alpha: 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    'DISMISS TRANSMISSION',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: const Color(0xFFF3F4F6), width: 1.0),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('SPEED',
                            style: TextStyle(
                                color: Color(0xFF9CA3AF),
                                fontSize: 10,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(speedVal,
                            style: const TextStyle(
                                color: Color(0xFF3B82F6),
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                        Text(speedUnit,
                            style: const TextStyle(
                                color: Color(0xFF3B82F6), fontSize: 14)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: const Color(0xFFF3F4F6), width: 1.0),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('ESTIMATED',
                            style: TextStyle(
                                color: Color(0xFF9CA3AF),
                                fontSize: 10,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(estVal,
                            style: const TextStyle(
                                color: Color(0xFF1F2937),
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                        Text(estUnit,
                            style: TextStyle(
                                color: Colors.grey.shade500, fontSize: 14)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // Widget _buildRecentActivity(List<ReceiveHistoryEntry> receiveHistory) {
  //   final history = receiveHistory.take(5).toList();
  //   return Container(
  //     padding: const EdgeInsets.all(24),
  //     decoration: BoxDecoration(
  //       color: AethericColors.sidebar,
  //       borderRadius: BorderRadius.circular(24),
  //     ),
  //     child: Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         const Text('RECENT ACTIVITY',
  //             style: TextStyle(
  //                 color: AethericColors.textSecondary,
  //                 fontSize: 10,
  //                 fontWeight: FontWeight.bold)),
  //         const SizedBox(height: 24),
  //         if (history.isEmpty)
  //           const Center(
  //             child: Padding(
  //               padding: EdgeInsets.symmetric(vertical: 10),
  //               child: Text('No recent activity',
  //                   style: TextStyle(color: AethericColors.textSecondary)),
  //             ),
  //           ),
  //         ...history.map((entry) => Padding(
  //               padding: const EdgeInsets.only(bottom: 16),
  //               child: _buildActivityItem(entry),
  //             )),
  //       ],
  //     ),
  //   );
  // }

  // Widget _buildActivityItem(ReceiveHistoryEntry entry) {
  //   return Row(
  //     children: [
  //       const Icon(Icons.check_circle_outline,
  //           color: AethericColors.success, size: 24),
  //       const SizedBox(width: 16),
  //       Expanded(
  //         child: Column(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //             Text(
  //               entry.fileName,
  //               style: const TextStyle(
  //                   color: AethericColors.textPrimary,
  //                   fontSize: 14,
  //                   fontWeight: FontWeight.bold),
  //               overflow: TextOverflow.ellipsis,
  //             ),
  //             Text(
  //               'Received from ${entry.senderAlias} • ${entry.timestamp.hour}:${entry.timestamp.minute}',
  //               style: TextStyle(
  //                   color: AethericColors.textSecondary, fontSize: 11),
  //               overflow: TextOverflow.ellipsis,
  //             ),
  //           ],
  //         ),
  //       ),
  //     ],
  //   );
  // }


  Widget _buildHeaderIcon(IconData icon, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AethericColors.sidebar,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: AethericColors.textSecondary.withValues(alpha: 0.1)),
        ),
        child: Icon(icon, color: AethericColors.textPrimary, size: 20),
      ),
    );
  }
}

class _ReceiveAnimationWidget extends StatefulWidget {
  const _ReceiveAnimationWidget();

  @override
  State<_ReceiveAnimationWidget> createState() =>
      _ReceiveAnimationWidgetState();
}

class _ReceiveAnimationWidgetState extends State<_ReceiveAnimationWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fileTranslationX;
  late Animation<double> _fileTranslationY;
  late Animation<double> _fileOpacity;
  late Animation<double> _fileScale;
  late Animation<double> _receiverPulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat();

    _fileTranslationX = Tween<double>(begin: -90.0, end: 90.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.1, 0.9, curve: Curves.easeInOutCubic),
      ),
    );

    _fileTranslationY = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: -40.0)
            .chain(CurveTween(curve: Curves.easeOutQuad)),
        weight: 50.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -40.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInQuad)),
        weight: 50.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.1, 0.9),
      ),
    );

    _fileScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 20.0,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 60.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInBack)),
        weight: 20.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.1, 0.9),
      ),
    );

    _fileOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        weight: 15.0,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 70.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0),
        weight: 15.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.1, 0.9),
      ),
    );

    _receiverPulse = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 80.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.15)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 10.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.15, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 10.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SizedBox(
          height: 180,
          width: 320,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 50,
                child: CustomPaint(
                  size: const Size(200, 40),
                  painter: _ConnectionWavePainter(_controller.value),
                ),
              ),
              Positioned(
                left: 20,
                bottom: 25,
                child: Container(
                  width: 50,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.phone_android_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 20,
                bottom: 25,
                child: Transform.scale(
                  scale: _receiverPulse.value,
                  child: Container(
                    width: 75,
                    height: 80,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF06B6D4), Color(0xFF0891B2)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF06B6D4).withValues(alpha: 0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.laptop_mac_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                ),
              ),
              if (_controller.value > 0.1 && _controller.value < 0.9)
                Transform.translate(
                  offset: Offset(
                      _fileTranslationX.value, _fileTranslationY.value - 20),
                  child: Transform.scale(
                    scale: _fileScale.value,
                    child: Opacity(
                      opacity: _fileOpacity.value,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.insert_drive_file_rounded,
                          color: Color(0xFFEC4899),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ConnectionWavePainter extends CustomPainter {
  final double animationValue;

  _ConnectionWavePainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF3B82F6).withValues(alpha: 0.2)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    path.moveTo(10, size.height / 2);

    for (double x = 10; x <= size.width - 10; x += 5) {
      final y =
          size.height / 2 + 5 * math.sin(x / 20 - animationValue * 2 * math.pi);
      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ConnectionWavePainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}

class _TransferAnimationWidget extends StatefulWidget {
  final IconData senderIcon;
  final IconData receiverIcon;
  final double progress;
  final bool isSending;

  const _TransferAnimationWidget({
    required this.senderIcon,
    required this.receiverIcon,
    required this.progress,
    required this.isSending,
  });

  @override
  State<_TransferAnimationWidget> createState() =>
      _TransferAnimationWidgetState();
}

class _TransferAnimationWidgetState extends State<_TransferAnimationWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fileTranslationX;
  late Animation<double> _fileTranslationY;
  late Animation<double> _fileOpacity;
  late Animation<double> _fileScale;
  late Animation<double> _receiverPulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();

    _fileTranslationX = Tween<double>(begin: -60.0, end: 60.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0, curve: Curves.easeInOut),
      ),
    );

    _fileTranslationY = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: -25.0)
            .chain(CurveTween(curve: Curves.easeOutQuad)),
        weight: 50.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -25.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInQuad)),
        weight: 50.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0),
      ),
    );

    _fileScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 15.0,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 70.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 15.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0),
      ),
    );

    _fileOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        weight: 10.0,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 80.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0),
        weight: 10.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0),
      ),
    );

    _receiverPulse = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 85.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.25)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 7.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.25, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 8.0,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          height: 80,
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEFF6FF), width: 1.0),
          ),
          child: Center(
            child: SizedBox(
              width: 300,
              height: 60,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    child: CustomPaint(
                      size: const Size(120, 20),
                      painter: _ConnectionWavePainter(_controller.value),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: widget.isSending
                            ? const Color(0xFF3B82F6)
                            : const Color(0xFF8B5CF6),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (widget.isSending
                                    ? const Color(0xFF3B82F6)
                                    : const Color(0xFF8B5CF6))
                                .withValues(alpha: 0.2),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Icon(
                        widget.senderIcon,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 20,
                    child: Transform.scale(
                      scale: _receiverPulse.value,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: widget.isSending
                              ? const Color(0xFF10B981)
                              : const Color(0xFF06B6D4),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: (widget.isSending
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF06B6D4))
                                  .withValues(alpha: 0.2),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Icon(
                          widget.receiverIcon,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset:
                        Offset(_fileTranslationX.value, _fileTranslationY.value),
                    child: Transform.scale(
                      scale: _fileScale.value,
                      child: Opacity(
                        opacity: _fileOpacity.value,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 3,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.insert_drive_file_rounded,
                            color: Color(0xFF3B82F6),
                            size: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}


enum HomeTab {
  receive(Icons.wifi),
  send(Icons.send),
  transfer(Icons.swap_horiz),
  history(Icons.history),
  settings(Icons.settings);

  const HomeTab(this.icon);

  final IconData icon;

  String get label {
    switch (this) {
      case HomeTab.receive:
        return t.receiveTab.title;
      case HomeTab.send:
        return t.sendTab.title;
      case HomeTab.settings:
        return t.settingsTab.title;
      case HomeTab.transfer:
        return 'Transfer';
      case HomeTab.history:
        return t.receiveHistoryPage.title;
    }
  }
}