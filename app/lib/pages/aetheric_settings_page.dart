import 'dart:async';
import 'package:flutter/material.dart';
import 'package:localsend_app/config/aetheric_theme.dart';
import 'package:localsend_app/pages/about/about_page.dart';
import 'package:localsend_app/pages/tabs/settings_tab_controller.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/provider/version_provider.dart';
import 'package:localsend_app/util/native/pick_directory_path.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/aetheric_top_bar.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';


class AethericSettingsPage extends StatelessWidget {
  const AethericSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isFirst = ModalRoute.of(context)?.isFirst ?? true;

    Widget content = ViewModelBuilder(
      provider: settingsTabControllerProvider,
      builder: (context, vm) {
        final ref = context.ref;
        final version = ref.watch(versionProvider).maybeWhen(
              data: (v) => v,
              orElse: () => 'Unknown',
            );

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSection(
                    children: [
                      _buildListTile(
                        title: 'Device name',
                        subtitle: vm.settings.alias,
                        onTap: () {
                          _showEditAliasDialog(context, ref, vm.settings.alias);
                        },
                      ),
                      _buildDivider(),
                      _buildListTile(
                        title: 'Device visibility',
                        subtitle: 'Anyone on the same network can share with you',
                        onTap: null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSection(
                    children: [
                      if (checkPlatformWithFileSystem()) ...[
                        _buildListTile(
                          title: 'Save received files to',
                          subtitle: vm.settings.destination ?? 'Downloads',
                          onTap: () async {
                            final directory = await pickDirectoryPath();
                            if (directory != null) {
                              await ref.notifier(settingsProvider).setDestination(directory);
                            }
                          },
                        ),
                        _buildDivider(),
                      ],
                      if (checkPlatformIsDesktop()) ...[
                        _buildSwitchTile(
                          title: 'Run automatically at startup',
                          subtitle: 'Be ready to receive files when your computer starts',
                          value: vm.autoStart,
                          onChanged: (val) => vm.onToggleAutoStart(context),
                        ),
                        _buildDivider(),
                      ],
                      _buildSwitchTile(
                        title: 'Save to history',
                        subtitle: 'Keep a record of all files sent and received',
                        value: vm.settings.saveToHistory,
                        onChanged: (val) async {
                          await ref.notifier(settingsProvider).setSaveToHistory(val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSection(
                    children: [
                      _buildSwitchTile(
                        title: 'Network Encryption (HTTPS)',
                        subtitle: 'Encrypt transfers over local network (Disabling this significantly increases transfer speeds)',
                        value: vm.settings.https,
                        onChanged: (val) async {
                          await ref.notifier(settingsProvider).setHttps(val);
                        },
                      ),
                      _buildDivider(),
                      _buildSwitchTile(
                        title: 'Quick Save',
                        subtitle: 'Automatically accept and save all incoming files',
                        value: vm.settings.quickSave,
                        onChanged: (val) async {
                          await ref.notifier(settingsProvider).setQuickSave(val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildSection(
                    children: [
                      _buildListTile(
                        title: 'About Secure Send',
                        subtitle: 'Version $version',
                        trailing: const Icon(Icons.keyboard_arrow_down, color: AethericColors.textSecondary),
                        onTap: () async {
                          await context.push(() => const AboutPage());
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (isFirst) {
      return content;
    }

    return Theme(
      data: getAethericTheme(),
      child: Scaffold(
        backgroundColor: AethericColors.background,
        body: Column(
          children: [
            const AethericTopBar(),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: AethericColors.sidebar,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AethericColors.textSecondary.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildListTile({
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: AethericColors.textPrimary, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: AethericColors.textSecondary, fontSize: 14)),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AethericColors.textPrimary, fontSize: 16)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: AethericColors.textSecondary, fontSize: 14)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AethericColors.accentBlue,
            inactiveThumbColor: AethericColors.textSecondary,
            inactiveTrackColor: AethericColors.background,
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      height: 1,
      color: AethericColors.textSecondary.withValues(alpha: 0.1),
    );
  }

  void _showEditAliasDialog(BuildContext context, Ref ref, String currentAlias) {
    final controller = TextEditingController(text: currentAlias);
    unawaited(showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AethericColors.sidebar,
        title: const Text('Edit Device Name', style: TextStyle(color: AethericColors.textPrimary)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: AethericColors.textPrimary),
          decoration: InputDecoration(
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AethericColors.textSecondary.withValues(alpha: 0.3))),
            focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AethericColors.accentBlue)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AethericColors.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                await ref.notifier(settingsProvider).setAlias(controller.text.trim());
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save', style: TextStyle(color: AethericColors.accentBlue)),
          ),
        ],
      ),
    ));
  }
}
