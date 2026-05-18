import 'dart:async';

import 'package:collection/collection.dart';
import 'package:common/model/device.dart';
import 'package:common/model/session_status.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/config/aetheric_theme.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/state/send/send_session_state.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/favorites.dart';
import 'package:localsend_app/util/native/taskbar_helper.dart';
import 'package:localsend_app/widget/dialogs/error_dialog.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

class SendPage extends StatefulWidget {
  final bool showAppBar;
  final bool closeSessionOnClose;
  final String sessionId;

  const SendPage({
    required this.showAppBar,
    required this.closeSessionOnClose,
    required this.sessionId,
  });

  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> with Refena {
  Device? _myDevice;
  Device? _targetDevice;

  @override
  void dispose() {
    super.dispose();
    unawaited(TaskbarHelper.clearProgressBar());
  }

  void _cancel() {
    final myDevice = ref.read(deviceFullInfoProvider);
    final sendState = ref.read(sendProvider)[widget.sessionId];
    if (sendState == null) {
      return;
    }

    setState(() {
      _myDevice = myDevice;
      _targetDevice = sendState.target;
    });
    ref.notifier(sendProvider).cancelSession(widget.sessionId);
  }

  Widget _buildStatusWidget(BuildContext context, SendSessionState sendState) {
    switch (sendState.status) {
      case SessionStatus.waiting:
        return Text(
          t.sendPage.waiting,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AethericColors.textSecondary,
          ),
        );
      case SessionStatus.declined:
        return Text(
          t.sendPage.rejected,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AethericColors.accentRed,
          ),
          textAlign: TextAlign.center,
        );
      case SessionStatus.tooManyAttempts:
        return Text(
          t.sendPage.tooManyAttempts,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AethericColors.accentRed,
          ),
          textAlign: TextAlign.center,
        );
      case SessionStatus.recipientBusy:
        return Text(
          t.sendPage.busy,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AethericColors.accentRed,
          ),
          textAlign: TextAlign.center,
        );
      case SessionStatus.finishedWithErrors:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              t.general.error,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AethericColors.accentRed,
              ),
            ),
            if (sendState.errorMessage != null)
              IconButton(
                style: IconButton.styleFrom(
                  foregroundColor: AethericColors.accentRed,
                ),
                onPressed: () async => showDialog(
                  context: context,
                  builder: (_) => ErrorDialog(error: sendState.errorMessage!),
                ),
                icon: const Icon(Icons.info, size: 20),
              ),
          ],
        );
      default:
        return const SizedBox();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sendState = ref.watch(sendProvider.select((state) => state[widget.sessionId]), listener: (prev, next) {
      final prevStatus = prev[widget.sessionId]?.status;
      final nextStatus = next[widget.sessionId]?.status;
      if (prevStatus != nextStatus) {
        // ignore: discarded_futures
        TaskbarHelper.visualizeStatus(nextStatus);
      }
    });

    if (sendState == null && _myDevice == null && _targetDevice == null) {
      return const SizedBox();
    }

    final myDevice = ref.watch(deviceFullInfoProvider);
    final targetDevice = sendState?.target ?? _targetDevice!;
    final targetFavoriteEntry = ref.watch(favoritesProvider.select((state) => state.findDevice(targetDevice)));
    final waiting = sendState?.status == SessionStatus.waiting;

    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && widget.closeSessionOnClose) {
          _cancel();
        }
      },
      canPop: true,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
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
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title / Header
              Text(
                waiting ? 'Connecting...' : 'Sending Request',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AethericColors.textPrimary,
                ),
              ),
              const SizedBox(height: 24),

              // Horizontal connection visualization
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _DeviceNode(
                    alias: myDevice.alias,
                    deviceType: myDevice.deviceType,
                    isMe: true,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: _ConnectingAnimation(),
                  ),
                  _DeviceNode(
                    alias: targetFavoriteEntry?.alias ?? targetDevice.alias,
                    deviceType: targetDevice.deviceType,
                    isMe: false,
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Status message
              if (sendState != null)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: KeyedSubtree(
                    key: ValueKey(sendState.status),
                    child: _buildStatusWidget(context, sendState),
                  ),
                ),
              const SizedBox(height: 24),

              // Action button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: waiting ? const Color(0xFFF3F4F6) : AethericColors.accentBlue,
                    foregroundColor: waiting ? const Color(0xFF4B5563) : Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    if (widget.closeSessionOnClose) {
                      _cancel();
                    }
                    context.pop();
                  },
                  child: Text(
                    waiting ? t.general.cancel : t.general.close,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceNode extends StatelessWidget {
  final String alias;
  final DeviceType deviceType;
  final bool isMe;

  const _DeviceNode({
    required this.alias,
    required this.deviceType,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isMe
                ? AethericColors.accentBlue.withOpacity(0.1)
                : AethericColors.textSecondary.withOpacity(0.06),
            shape: BoxShape.circle,
            border: Border.all(
              color: isMe
                  ? AethericColors.accentBlue.withOpacity(0.2)
                  : AethericColors.textSecondary.withOpacity(0.1),
              width: 1.5,
            ),
          ),
          child: Icon(
            deviceType.icon,
            color: isMe ? AethericColors.accentBlue : AethericColors.textPrimary,
            size: 26,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 80,
          child: Text(
            alias,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AethericColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ConnectingAnimation extends StatefulWidget {
  const _ConnectingAnimation();

  @override
  State<_ConnectingAnimation> createState() => _ConnectingAnimationState();
}

class _ConnectingAnimationState extends State<_ConnectingAnimation> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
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
        return CustomPaint(
          size: const Size(60, 20),
          painter: _ConnectionPainter(_controller.value),
        );
      },
    );
  }
}

class _ConnectionPainter extends CustomPainter {
  final double progress;
  _ConnectionPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AethericColors.accentBlue.withOpacity(0.2)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Draw background line
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), paint);

    // Draw moving dot
    final dotPaint = Paint()
      ..color = AethericColors.accentBlue
      ..style = PaintingStyle.fill;

    final x = size.width * progress;
    canvas.drawCircle(Offset(x, size.height / 2), 4.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
