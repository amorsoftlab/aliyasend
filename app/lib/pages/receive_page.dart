import 'dart:async';

import 'package:common/model/session_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/config/aetheric_theme.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/receive_options_page.dart';
import 'package:localsend_app/pages/receive_page_controller.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/selection/selected_receiving_files_provider.dart';

import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/favorites.dart';
import 'package:localsend_app/util/ip_helper.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/util/native/taskbar_helper.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/aetheric_top_bar.dart';

import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';
import 'package:url_launcher/url_launcher.dart';

class ReceivePage extends StatefulWidget {
  const ReceivePage({super.key});

  @override
  State<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<ReceivePage> with Refena {
  @override
  void dispose() {
    super.dispose();
    unawaited(TaskbarHelper.clearProgressBar());
  }

  @override
  Widget build(BuildContext context) {
    final vm =
        context.watch(receivePageControllerProvider, listener: (prev, next) {
      if (prev.status != next.status) {
        // ignore: discarded_futures
        TaskbarHelper.visualizeStatus(next.status);
      }
    });

    if (vm.status == null && vm.message == null) {
      return const SizedBox();
    }

    final senderFavoriteEntry = ref.watch(
        favoritesProvider.select((state) => state.findDevice(vm.sender)));

    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          vm.onDecline();
        }
      },
      canPop: true,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          width: 400,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Builder(
            builder: (context) {
              final height = MediaQuery.of(context).size.height;
              final smallUi = vm.message != null && height < 600;
              return Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: 24, vertical: smallUi ? 24 : 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (vm.showSenderInfo && !smallUi)
                          Container(
                            margin: const EdgeInsets.only(bottom: 24),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Icon(vm.sender.deviceType.icon,
                                size: 64, color: AethericColors.accentPurple),
                          ),
                        Text(
                          senderFavoriteEntry?.alias ?? vm.sender.alias,
                          style: TextStyle(
                            color: AethericColors.textPrimary,
                            fontSize: smallUi ? 32 : 44,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -1,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (vm.showSenderInfo) ...[
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildChip(
                                context,
                                icon: Icons.network_check_rounded,
                                label: vm.showFullIp
                                    ? vm.sender.ip
                                    : '#${vm.sender.ip.visualId}',
                                onTap: () => context
                                    .redux(receivePageControllerProvider)
                                    .dispatch(
                                        SetShowFullIpAction(!vm.showFullIp)),
                              ),
                              if (vm.sender.deviceModel != null) ...[
                                const SizedBox(width: 12),
                                _buildChip(
                                  context,
                                  icon: Icons.devices_rounded,
                                  label: vm.sender.deviceModel!,
                                ),
                              ],
                            ],
                          ),
                        ],
                        const SizedBox(height: 48),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: AethericColors.accentPurple
                                    .withValues(alpha: 0.1)),
                          ),
                          child: Text(
                            vm.message != null
                                ? (vm.isLink
                                    ? t.receivePage.subTitleLink
                                    : t.receivePage.subTitleMessage)
                                : t.receivePage.subTitle(n: vm.fileCount),
                            style: const TextStyle(
                              color: AethericColors.accentPurple,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        if (vm.message != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 24),
                                child: Container(
                                  height: 140,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.03),
                                        blurRadius: 15,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: SingleChildScrollView(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: SelectableText(
                                        vm.message!,
                                        style: const TextStyle(
                                          color: AethericColors.textPrimary,
                                          fontSize: 16,
                                          height: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _buildMessageButton(
                                    context,
                                    icon: Icons.copy_all_rounded,
                                    label: t.general.copy,
                                    onTap: () {
                                      unawaited(Clipboard.setData(
                                          ClipboardData(text: vm.message!)));
                                      if (checkPlatformIsDesktop()) {
                                        context.showSnackBar(
                                            t.general.copiedToClipboard);
                                      }
                                      vm.onAccept();
                                      context.pop();
                                    },
                                  ),
                                  if (vm.isLink) ...[
                                    const SizedBox(width: 16),
                                    _buildMessageButton(
                                      context,
                                      icon: Icons.open_in_new_rounded,
                                      label: t.general.open,
                                      isPrimary: true,
                                      onTap: () {
                                        unawaited(launchUrl(
                                            Uri.parse(vm.message!),
                                            mode: LaunchMode
                                                .externalApplication));
                                        vm.onAccept();
                                        context.pop();
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    _Actions(vm),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildChip(BuildContext context,
      {required IconData icon, required String label, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AethericColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: AethericColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageButton(BuildContext context,
      {required IconData icon,
      required String label,
      required VoidCallback onTap,
      bool isPrimary = false}) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: isPrimary ? AethericColors.accentPurple : Colors.white,
        foregroundColor: isPrimary ? Colors.white : AethericColors.accentPurple,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isPrimary
              ? BorderSide.none
              : BorderSide(
                  color: AethericColors.accentPurple.withValues(alpha: 0.2)),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final ReceivePageVm vm;

  const _Actions(this.vm);

  @override
  Widget build(BuildContext context) {
    final selectedFiles = context.watch(selectedReceivingFilesProvider);

    if (vm.message != null) {
      return Center(
        child: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () {
            vm.onAccept();
            context.pop();
          },
          icon: const Icon(Icons.close),
          label: Text(t.general.close),
        ),
      );
    }

    if (vm.status == SessionStatus.canceledBySender) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(
              t.receivePage.canceled,
              style: TextStyle(color: Theme.of(context).colorScheme.warning),
              textAlign: TextAlign.center,
            ),
          ),
          Center(
            child: ElevatedButton.icon(
              onPressed: () {
                vm.onClose();
                context.pop();
              },
              icon: const Icon(Icons.check_circle),
              label: Text(t.general.close),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AethericColors.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onPressed: () async {
              await context.push(() => const ReceiveOptionsPage());
            },
            icon: const Icon(Icons.settings_outlined, size: 20),
            label: Text(t.receiveOptionsPage.title,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AethericColors.accentRed,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(
                        color: AethericColors.accentRed.withValues(alpha: 0.2)),
                  ),
                ),
                onPressed: () {
                  vm.onDecline();
                  context.pop();
                },
                icon: const Icon(Icons.close_rounded),
                label: Text(t.general.decline,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AethericColors.accentPurple,
                  foregroundColor: Colors.white,
                  elevation: 8,
                  shadowColor:
                      AethericColors.accentPurple.withValues(alpha: 0.3),
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: selectedFiles.isEmpty ? null : () => vm.onAccept(),
                icon: const Icon(Icons.check_rounded),
                label: Text(t.general.accept,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
