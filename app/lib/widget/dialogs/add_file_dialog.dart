import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/big_button.dart';
import 'package:localsend_app/widget/dialogs/custom_bottom_sheet.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

class AddFileDialog extends StatelessWidget {
  final List<FilePickerOption> options;

  const AddFileDialog({required this.options});

  static Future<void> open({required BuildContext context, required List<FilePickerOption> options}) async {
    if (checkPlatformIsDesktop()) {
      await showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520),
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEFF6FF), // Light blue circle
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add_to_photos_rounded, color: Color(0xFF1D4ED8), size: 24),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  t.dialogs.addFile.title,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  t.dialogs.addFile.content,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                AddFileDialog(options: options),
              ],
            ),
          ),
        ),
      );
    } else {
      await context.pushBottomSheet(() => CustomBottomSheet(
            title: t.dialogs.addFile.title,
            description: t.dialogs.addFile.content,
            child: AddFileDialog(options: options),
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: options.map((option) {
          final Color bgCircleColor;
          final Color iconColor;
          final IconData iconData;

          switch (option) {
            case FilePickerOption.file:
              bgCircleColor = const Color(0xFFE0F2FE); // Soft Blue
              iconColor = const Color(0xFF0284C7);
              iconData = Icons.insert_drive_file_rounded;
              break;
            case FilePickerOption.folder:
              bgCircleColor = const Color(0xFFFEF3C7); // Soft Orange/Yellow
              iconColor = const Color(0xFFD97706);
              iconData = Icons.folder_rounded;
              break;
            case FilePickerOption.media:
              bgCircleColor = const Color(0xFFFCE7F3); // Soft Pink
              iconColor = const Color(0xFFDB2777);
              iconData = Icons.image_rounded;
              break;
            case FilePickerOption.text:
              bgCircleColor = const Color(0xFFDCFCE7); // Soft Green
              iconColor = const Color(0xFF16A34A);
              iconData = Icons.edit_note_rounded;
              break;
            case FilePickerOption.app:
              bgCircleColor = const Color(0xFFCCFBF1); // Soft Teal
              iconColor = const Color(0xFF0D9488);
              iconData = Icons.apps_rounded;
              break;
            case FilePickerOption.clipboard:
              bgCircleColor = const Color(0xFFF3E8FF); // Soft Purple
              iconColor = const Color(0xFF9333EA);
              iconData = Icons.assignment_rounded;
              break;
          }

          return GestureDetector(
            onTap: () async {
              context.popUntilRoot();
              await context.global.dispatchAsync(PickFileAction(option: option, context: context));
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                width: 95,
                height: 105,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey.shade100, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: bgCircleColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        iconData,
                        color: iconColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        option.label,
                        style: const TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
