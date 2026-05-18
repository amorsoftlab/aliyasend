import 'package:flutter/material.dart';
import 'package:localsend_app/config/aetheric_theme.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';

import 'package:refena_flutter/refena_flutter.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';


class AethericTopBar extends StatelessWidget {
  final bool isBottom;

  const AethericTopBar({super.key, this.isBottom = false});

  @override
  Widget build(BuildContext context) {
    return Consumer(builder: (context, ref) {
      final currentTab = ref.watch(homePageControllerProvider).currentTab;
      final hasActiveTransfer = ref.watch(sendProvider).isNotEmpty || 
                                ref.watch(serverProvider.select((s) => s?.session != null));

      // How tall is the Android system nav bar (back/home/recents)?
      final systemNavBarHeight =
          MediaQuery.of(context).viewPadding.bottom;

      return Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          height: isBottom ? 72 : 80,
          margin: isBottom
              // 12 px gap above system nav bar + the nav bar height itself
              ? EdgeInsets.fromLTRB(12, 0, 12, 12 + systemNavBarHeight)
              : const EdgeInsets.fromLTRB(24, 24, 24, 0),
          padding: isBottom
              ? const EdgeInsets.symmetric(horizontal: 8)
              : const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 20,
                offset: isBottom ? const Offset(0, -4) : const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: isBottom
                ? MainAxisAlignment.spaceAround
                : MainAxisAlignment.start,
            children: isBottom
                ? [
                    // On mobile, each tab gets equal flex so they never crowd
                    _buildNavItem(Icons.download_rounded,
                        isActive: currentTab == HomeTab.receive,
                        onTap: () => _go(context, ref, HomeTab.receive)),
                    _buildNavItem(Icons.send_rounded,
                        isActive: currentTab == HomeTab.send,
                        onTap: () => _go(context, ref, HomeTab.send)),
                    _buildNavItem(Icons.swap_horiz_rounded,
                        isActive: currentTab == HomeTab.transfer,
                        showBadge: hasActiveTransfer,
                        onTap: () => _go(context, ref, HomeTab.transfer)),
                    _buildNavItem(Icons.history_rounded,
                        isActive: currentTab == HomeTab.history,
                        onTap: () => _go(context, ref, HomeTab.history)),
                    _buildNavItem(Icons.settings_rounded,
                        isActive: currentTab == HomeTab.settings,
                        onTap: () => _go(context, ref, HomeTab.settings)),
                  ]
                : [
                    _buildSideBarItem(Icons.download_rounded,
                        isActive: currentTab == HomeTab.receive,
                        onTap: () => _go(context, ref, HomeTab.receive)),
                    _buildSideBarItem(Icons.send_rounded,
                        isActive: currentTab == HomeTab.send,
                        onTap: () => _go(context, ref, HomeTab.send)),
                    _buildSideBarItem(Icons.swap_horiz_rounded,
                        isActive: currentTab == HomeTab.transfer,
                        showBadge: hasActiveTransfer,
                        onTap: () => _go(context, ref, HomeTab.transfer)),
                    _buildSideBarItem(Icons.history_rounded,
                        isActive: currentTab == HomeTab.history,
                        onTap: () => _go(context, ref, HomeTab.history)),
                    _buildSideBarItem(Icons.settings_rounded,
                        isActive: currentTab == HomeTab.settings,
                        onTap: () => _go(context, ref, HomeTab.settings)),
                    const Spacer(),
                    const Spacer(),
                  ],
          ),
        ),
      );
    });
  }

  void _go(BuildContext context, Ref ref, HomeTab tab) {
    ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(tab));
    if (ModalRoute.of(context)?.isCurrent == false) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  /// Mobile bottom nav — each item is an Expanded so all 5 share equal width
  Widget _buildNavItem(IconData icon,
      {bool isActive = false,
      bool showBadge = false,
      VoidCallback? onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 44,
              decoration: BoxDecoration(
                color: isActive ? Colors.pink.shade50 : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                icon,
                color: isActive
                    ? AethericColors.accentRed
                    : AethericColors.textPrimary,
                size: 22,
              ),
            ),
            if (showBadge)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF22D3EE),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF22D3EE),
                        blurRadius: 5,
                        spreadRadius: 1,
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



  Widget _buildSideBarItem(IconData icon,
      {bool isActive = false, bool showBadge = false, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            margin: EdgeInsets.only(right: isBottom ? 0 : 12),
            decoration: BoxDecoration(
              color: isActive ? Colors.pink.shade50 : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color:
                  isActive ? AethericColors.accentRed : AethericColors.textPrimary,
              size: 22,
            ),
          ),
          if (showBadge)
            Positioned(
              top: 8,
              right: isBottom ? 8 : 20,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF22D3EE),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF22D3EE),
                      blurRadius: 5,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
