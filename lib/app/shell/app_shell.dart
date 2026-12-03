import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';


import '../../features/auth/presentation/providers/auth_notifier.dart';
import '../../features/business/presentation/providers/business_notifier.dart';
import '../../features/business/presentation/providers/business_state.dart';
import '../../features/business/presentation/business_feature_policy.dart';
import '../../features/business/data/models/business_response.dart';
import '../../features/subscription/presentation/providers/subscription_notifier.dart';
import '../../features/subscription/presentation/providers/subscription_state.dart';
import '../theme/app_colors.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  ConsumerState<AppShell> createState() =>
      _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  // ============================================================
  // DESKTOP / TABLET NAVIGATION
  // ============================================================

  List<_NavigationItem> _itemsFor(BusinessResponse? business) {
    final type = BusinessFeaturePolicy.normalizeType(business?.businessType);
    final items = <_NavigationItem>[
      const _NavigationItem(label: 'Dashboard', icon: Icons.dashboard_outlined, selectedIcon: Icons.dashboard_rounded, route: '/dashboard'),
      const _NavigationItem(label: 'Business', icon: Icons.storefront_outlined, selectedIcon: Icons.storefront_rounded, route: '/business'),
      const _NavigationItem(label: 'Catalogue', icon: Icons.inventory_2_outlined, selectedIcon: Icons.inventory_2_rounded, route: '/menu'),
    ];
    if (BusinessFeaturePolicy.supportsOrders(business)) {
      items.add(const _NavigationItem(label: 'Orders', icon: Icons.receipt_long_outlined, selectedIcon: Icons.receipt_long, route: '/orders'));
    }
    if (BusinessFeaturePolicy.isServices(business)) {
      items.add(const _NavigationItem(label: 'Appointments', icon: Icons.calendar_month_outlined, selectedIcon: Icons.calendar_month, route: '/appointments'));
      items.add(const _NavigationItem(label: 'Queue', icon: Icons.groups_outlined, selectedIcon: Icons.groups, route: '/queue'));
    }
    if (BusinessFeaturePolicy.isHotel(business)) {
      items.add(const _NavigationItem(label: 'Hotel', icon: Icons.hotel_outlined, selectedIcon: Icons.hotel, route: '/hotel'));
      items.add(const _NavigationItem(label: 'Rooms', icon: Icons.meeting_room_outlined, selectedIcon: Icons.meeting_room, route: '/hotel/rooms'));
      items.add(const _NavigationItem(label: 'Room service orders', icon: Icons.room_service_outlined, selectedIcon: Icons.room_service, route: '/hotel/orders'));
    }
    if (type != 'HOTEL') {
      items.add(const _NavigationItem(label: 'Activity', icon: Icons.auto_awesome_outlined, selectedIcon: Icons.auto_awesome_rounded, route: '/activity'));
    }
    items.add(const _NavigationItem(label: 'QR', icon: Icons.qr_code_2_outlined, selectedIcon: Icons.qr_code_2_rounded, route: '/qr'));
    items.add(const _NavigationItem(label: 'Subscription', icon: Icons.credit_card_outlined, selectedIcon: Icons.credit_card_rounded, route: '/subscription'));
    return items;
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final businessState =
      ref.read(businessNotifierProvider);

      if (businessState.status ==
          BusinessStatus.initial) {
        ref
            .read(
          businessNotifierProvider.notifier,
        )
            .loadMyBusiness();
      }
      final subscriptionState = ref.read(subscriptionNotifierProvider);
      if (subscriptionState.status == SubscriptionStatusState.initial) {
        ref.read(subscriptionNotifierProvider.notifier).loadSubscription();
      }
    });
  }


  Future<void> _exitBusinessSupportSession() async {
    final restored = await ref
        .read(authNotifierProvider.notifier)
        .exitBusinessSupportSession();

    if (!mounted) return;

    if (restored) {
      context.go('/admin');
    } else {
      context.go('/login');
    }
  }


  // ============================================================
  // SELECTED NAVIGATION
  // ============================================================

  int _selectedIndex(String location, List<_NavigationItem> items) {
    var selected = -1;
    var longestMatch = -1;
    for (var i = 0; i < items.length; i++) {
      final route = items[i].route;
      if (location.startsWith(route) && route.length > longestMatch) {
        selected = i;
        longestMatch = route.length;
      }
    }
    return selected == -1 ? 0 : selected;
  }

  void _navigate(
      BuildContext context,
      int index,
      List<_NavigationItem> items,
      ) {
    context.go(
      items[index].route,
    );
  }

  // ============================================================
  // LOYALTY SCANNER
  // ============================================================

  void _openLoyaltyScanner() {
    context.go('/activity/loyalty/scan');
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> _logout() async {
    await ref
        .read(
      authNotifierProvider.notifier,
    )
        .logout();

    if (mounted) {
      context.go('/login');
    }
  }

  // ============================================================
  // SUPPORT
  // ============================================================

  Future<void> _openScanAuraSupport() async {
    const phone = '917056222557';

    const message =
        'Hi ScanAura Support, I need help with my business account.';

    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Unable to open WhatsApp.',
              ),
              behavior:
              SnackBarBehavior.floating,
            ),
          );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Unable to open WhatsApp.',
              ),
              behavior:
              SnackBarBehavior.floating,
            ),
          );
      }
    }
  }

  // ============================================================
  // CONTACT US
  // ============================================================

  void _openContactUs() {
    context.go('/contact-us');
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final location =
        GoRouterState.of(context).uri.path;

    final authState = ref.watch(authNotifierProvider);
    final supportSessionActive = authState.isSupportSession;

    final businessState =
    ref.watch(
      businessNotifierProvider,
    );

    final business =
        businessState.business;
    final navigationItems = _itemsFor(business);
    final selectedIndex = _selectedIndex(location, navigationItems);
    final businessName =
    business?.businessName.trim().isNotEmpty == true
        ? business!.businessName.trim()
        : 'Business';

    return LayoutBuilder(
      builder: (
          context,
          constraints,
          ) {
        final width =
            constraints.maxWidth;

        // ========================================================
        // MOBILE
        // < 600
        // ========================================================

        if (width < 600) {
          return Scaffold(
            appBar: _MobileHeader(
              logoUrl: business?.logoUrl,
              businessName: businessName,
              onContactUs: _openContactUs,
              onScanLoyalty: _openLoyaltyScanner,
              onLogout: _logout,
            ),

            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  if (supportSessionActive)
                    _supportSessionBanner(),
                  Expanded(
                    child: widget.child,
                  ),
                ],
              ),
            ),

            // floatingActionButton: _MobileSupportButton(
            //   onPressed: _openScanAuraSupport,
            // ),

            // floatingActionButtonLocation:
            // FloatingActionButtonLocation.endFloat,

            bottomNavigationBar: _MobileNavigation(
              items: navigationItems,
              selectedIndex: selectedIndex,
              onSelected: (route) {
                context.go(route);
              },
            ),
          );
        }

        // ========================================================
        // TABLET
        // 600 - 999
        // ========================================================

        if (width < 1000) {
          return Scaffold(
            body: Row(
              children: [
                _TabletNavigation(
                  items: navigationItems,
                  selectedIndex:
                  selectedIndex,
                  logoUrl:
                  business?.logoUrl,
                  onSelected:
                      (index) {
                    _navigate(
                      context,
                      index,
                      navigationItems,
                    );
                  },
                ),

                Expanded(
                  child: Column(
                    children: [
                      _DesktopHeader(
                        logoUrl:
                        business?.logoUrl,
                        onContactUs:
                        _openContactUs,
                        onScanLoyalty:
                        _openLoyaltyScanner,
                        onLogout:
                        _logout,
                      ),

                      Expanded(
                        child: Column(
                          children: [
                            if (supportSessionActive) _supportSessionBanner(),
                            Expanded(child: widget.child),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            floatingActionButton:
            FloatingActionButton.extended(
              onPressed:
              _openScanAuraSupport,
              backgroundColor:
              const Color(0xFF00674F),
              foregroundColor:
              Colors.white,
              icon: const Icon(
                Icons.message_rounded,
              ),
              label: const Text(
                'Support',
                style: TextStyle(
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),

            floatingActionButtonLocation:
            FloatingActionButtonLocation
                .endFloat,
          );
        }

        // ========================================================
        // DESKTOP
        // >= 1000
        // ========================================================

        return Scaffold(
          body: Row(
            children: [
              _DesktopNavigation(
                items: navigationItems,
                selectedIndex:
                selectedIndex,
                logoUrl:
                business?.logoUrl,
                businessName:
                businessName,
                onSelected:
                    (index) {
                  _navigate(
                    context,
                    index,
                    navigationItems,
                  );
                },
                onLogout:
                _logout,
              ),

              Expanded(
                child: Column(
                  children: [
                    _DesktopHeader(
                      logoUrl:
                      business?.logoUrl,
                      onLogout:
                      _logout,
                      onContactUs:
                      _openContactUs,
                      onScanLoyalty:
                      _openLoyaltyScanner,
                    ),

                    Expanded(
                      child: Column(
                        children: [
                          if (supportSessionActive) _supportSessionBanner(),
                          Expanded(child: widget.child),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          floatingActionButton:
          FloatingActionButton.extended(
            onPressed:
            _openScanAuraSupport,
            backgroundColor:
            const Color(0xFF00674F),
            foregroundColor:
            Colors.white,
            icon: const Icon(
              Icons.message_rounded,
            ),
            label: const Text(
              'Support',
              style: TextStyle(
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ),

          floatingActionButtonLocation:
          FloatingActionButtonLocation
              .endFloat,
        );
      },
    );
  }

  Widget _supportSessionBanner() {
    return Material(
      color: const Color(0xFFFFF3CD),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.admin_panel_settings_outlined,
              color: Color(0xFF664D03),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Admin support session — viewing as this business',
                style: TextStyle(
                  color: Color(0xFF664D03),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: _exitBusinessSupportSession,
              child: const Text('Exit Session'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// DESKTOP NAVIGATION
// ============================================================

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({
    required this.items,
    required this.selectedIndex,
    required this.logoUrl,
    required this.businessName,
    required this.onSelected,
    required this.onLogout,
  });

  final List<_NavigationItem> items;
  final int selectedIndex;
  final String? logoUrl;
  final String businessName;
  final ValueChanged<int> onSelected;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      decoration:
      const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          right: BorderSide(
            color: AppColors.border,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // ========================================================
            // BRAND
            // ========================================================

            Padding(
              padding:
              const EdgeInsets.fromLTRB(
                24,
                24,
                24,
                28,
              ),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/scanaura_logo.png',
                    width: 36,
                    height: 36,
                    fit: BoxFit.contain,
                  ),

                  const SizedBox(
                    width: 12,
                  ),

                  const Text(
                    'ScanAura',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight:
                      FontWeight.w700,
                      color:
                      AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            // ========================================================
            // NAVIGATION
            // ========================================================

            Expanded(
              child: ListView.builder(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 12,
                ),
                itemCount:
                items.length,
                itemBuilder:
                    (context, index) {
                  final item =
                  items[index];

                  final selected =
                      index ==
                          selectedIndex;

                  return Padding(
                    padding:
                    const EdgeInsets.only(
                      bottom: 4,
                    ),
                    child: Material(
                      // Give ListTile its own Material surface so its selected
                      // background and ink splashes are not painted underneath
                      // the white DecoratedBox used by the desktop sidebar.
                      color: Colors.transparent,
                      child: ListTile(
                        onTap: () =>
                            onSelected(
                              index,
                            ),
                        selected:
                        selected,
                        selectedTileColor:
                        AppColors
                            .primaryLight,
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius
                              .circular(
                            12,
                          ),
                        ),
                        leading: Icon(
                          selected
                              ? item.selectedIcon
                              : item.icon,
                          color: selected
                              ? AppColors
                              .primary
                              : AppColors
                              .textSecondary,
                        ),
                        title: Text(
                          item.label,
                          style:
                          TextStyle(
                            fontWeight:
                            selected
                                ? FontWeight
                                .w600
                                : FontWeight
                                .w400,
                            color: selected
                                ? AppColors
                                .primary
                                : AppColors
                                .textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // ========================================================
            // BUSINESS FOOTER
            // ========================================================

            Padding(
              padding:
              const EdgeInsets.all(
                16,
              ),
              child: Container(
                width: double.infinity,
                padding:
                const EdgeInsets.all(
                  12,
                ),
                decoration:
                BoxDecoration(
                  color: AppColors
                      .primaryLight,
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                ),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Row(
                      children: [
                        _BusinessAvatar(
                          logoUrl: logoUrl,
                          size: 42,
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        Expanded(
                          child: Text(
                            businessName,
                            maxLines: 1,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              fontWeight:
                              FontWeight
                                  .w700,
                              color: AppColors
                                  .textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    const Text(
                      'Powered by ScanAura',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                        FontWeight.w500,
                        color: AppColors
                            .textSecondary,
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    SizedBox(
                      width:
                      double.infinity,
                      child:
                      OutlinedButton.icon(
                        onPressed:
                        onLogout,
                        icon:
                        const Icon(
                          Icons
                              .logout_rounded,
                          size: 18,
                        ),
                        label:
                        const Text(
                          'Logout',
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
}

// ============================================================
// TABLET NAVIGATION
// ============================================================

class _TabletNavigation
    extends StatelessWidget {
  const _TabletNavigation({
    required this.items,
    required this.selectedIndex,
    required this.logoUrl,
    required this.onSelected,
  });

  final List<_NavigationItem> items;
  final int selectedIndex;
  final String? logoUrl;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      decoration:
      const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          right: BorderSide(
            color: AppColors.border,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding:
              const EdgeInsets.symmetric(
                vertical: 20,
              ),
              child: Image.asset(
                'assets/images/scanaura_logo.png',
                width: 34,
                height: 34,
                fit: BoxFit.contain,
              ),
            ),

            Expanded(
              child: ListView.builder(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 8,
                ),
                itemCount:
                items.length,
                itemBuilder:
                    (context, index) {
                  final item =
                  items[index];

                  final selected =
                      index ==
                          selectedIndex;

                  return Padding(
                    padding:
                    const EdgeInsets.only(
                      bottom: 8,
                    ),
                    child: Tooltip(
                      message:
                      item.label,
                      child: Material(
                        color:
                        Colors.transparent,
                        child: InkWell(
                          borderRadius:
                          BorderRadius
                              .circular(
                            12,
                          ),
                          onTap: () =>
                              onSelected(
                                index,
                              ),
                          child:
                          Container(
                            height: 52,
                            decoration:
                            BoxDecoration(
                              color: selected
                                  ? AppColors
                                  .primaryLight
                                  : Colors
                                  .transparent,
                              borderRadius:
                              BorderRadius
                                  .circular(
                                12,
                              ),
                            ),
                            child: Icon(
                              selected
                                  ? item
                                  .selectedIcon
                                  : item.icon,
                              color: selected
                                  ? AppColors
                                  .primary
                                  : AppColors
                                  .textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            Padding(
              padding:
              const EdgeInsets.only(
                bottom: 16,
              ),
              child:
              _BusinessAvatar(
                logoUrl: logoUrl,
                size: 42,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// DESKTOP HEADER
// ============================================================

class _DesktopHeader
    extends StatelessWidget {
  const _DesktopHeader({
    required this.logoUrl,
    required this.onContactUs,
    required this.onScanLoyalty,
    required this.onLogout,
  });

  final String? logoUrl;
  final VoidCallback onContactUs;
  final VoidCallback onScanLoyalty;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding:
      const EdgeInsets.symmetric(
        horizontal: 28,
      ),
      decoration:
      const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(
            color: AppColors.border,
          ),
        ),
      ),
      child: Row(
        children: [
          const Spacer(),

          _BusinessAvatar(
            logoUrl: logoUrl,
            size: 38,
          ),

          const SizedBox(
            width: 10,
          ),

          // ======================================================
          // LOYALTY SCANNER
          // ======================================================

          IconButton(
            tooltip: 'Scan loyalty QR',
            onPressed:
            onScanLoyalty,
            icon: const Icon(
              Icons
                  .qr_code_scanner_rounded,
            ),
          ),

          const SizedBox(
            width: 2,
          ),

          IconButton(
            tooltip: 'Contact Us',
            onPressed:
            onContactUs,
            icon: const Icon(
              Icons
                  .support_agent_rounded,
            ),
          ),

          const SizedBox(
            width: 2,
          ),

          IconButton(
            tooltip: 'Logout',
            onPressed: onLogout,
            icon: const Icon(
              Icons.logout_rounded,
            ),
          ),

          const SizedBox(
            width: 4,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// MOBILE HEADER
// ============================================================

class _MobileHeader
    extends StatelessWidget
    implements PreferredSizeWidget {
  const _MobileHeader({
    required this.logoUrl,
    required this.businessName,
    required this.onContactUs,
    required this.onScanLoyalty,
    required this.onLogout,
  });

  final String? logoUrl;
  final String businessName;
  final VoidCallback onContactUs;
  final VoidCallback onScanLoyalty;
  final VoidCallback onLogout;

  @override
  Size get preferredSize =>
      const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading:
      false,
      titleSpacing: 16,

      title: Row(
        children: [
          _BusinessAvatar(
            logoUrl: logoUrl,
            size: 34,
          ),

          const SizedBox(
            width: 10,
          ),

          Flexible(
            child: Text(
              businessName,
              maxLines: 1,
              overflow:
              TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ),
        ],
      ),

      actions: [
        // ======================================================
        // QUICK LOYALTY SCANNER
        // ======================================================

        IconButton(
          tooltip: 'Scan loyalty QR',
          onPressed:
          onScanLoyalty,
          icon: const Icon(
            Icons
                .qr_code_scanner_rounded,
          ),
        ),

        const SizedBox(
          width: 2,
        ),

        // ======================================================
        // SUPPORT / CONTACT
        // ======================================================

        IconButton(
          tooltip: 'Contact Us',
          onPressed:
          onContactUs,
          icon: const Icon(
            Icons
                .support_agent_rounded,
          ),
        ),

        const SizedBox(
          width: 4,
        ),

        // ======================================================
        // LOGOUT
        // ICON + TEXT BELOW
        // ======================================================

        Padding(
          padding:
          const EdgeInsets.only(
            right: 10,
            top: 5,
            bottom: 3,
          ),
          child: InkWell(
            borderRadius:
            BorderRadius.circular(
              10,
            ),
            onTap: onLogout,
            child: SizedBox(
              width: 42,
              child: Column(
                mainAxisAlignment:
                MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.logout_rounded,
                    size: 21,
                  ),
                  const SizedBox(
                    height: 1,
                  ),
                  Text(
                    'Logout',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight:
                      FontWeight.w600,
                      color: Theme.of(
                        context,
                      )
                          .colorScheme
                          .onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// MOBILE NAVIGATION
//
// Dashboard | Business | Catalog | Activity | QR
//
// Catalog remains the prominent center action.
// Subscription is intentionally replaced by QR.
// ============================================================

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation({required this.items, required this.selectedIndex, required this.onSelected});
  final List<_NavigationItem> items;
  final int selectedIndex;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.55))),
        ),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 4),
          itemBuilder: (context, index) {
            final item = items[index];
            final selected = index == selectedIndex;
            return SizedBox(
              width: 76,
              child: _MobileNavItem(
                icon: item.icon, selectedIcon: item.selectedIcon, label: item.label, selected: selected,
                onTap: () => onSelected(item.route),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MobileNavItem extends StatelessWidget {
  const _MobileNavItem({required this.icon, required this.selectedIcon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? selectedIcon : icon, size: 22, color: selected ? colors.primary : colors.onSurfaceVariant),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: selected ? colors.primary : colors.onSurfaceVariant, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// NAVIGATION ITEM
// ============================================================

class _NavigationItem {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}


class _BusinessAvatar extends StatelessWidget {
  const _BusinessAvatar({
    required this.logoUrl,
    required this.size,
  });

  final String? logoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = logoUrl?.trim();

    return CircleAvatar(
      radius: size / 2,
      backgroundColor: AppColors.primaryLight,
      child: url == null || url.isEmpty
          ? Icon(
        Icons.storefront_rounded,
        size: size * 0.55,
        color: AppColors.primary,
      )
          : ClipOval(
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              Icons.storefront_rounded,
              size: size * 0.55,
              color: AppColors.primary,
            );
          },
        ),
      ),
    );
  }
}


// class _MobileSupportButton extends StatelessWidget {
//   const _MobileSupportButton({
//     required this.onPressed,
//   });
//
//   final VoidCallback onPressed;
//
//   @override
//   Widget build(BuildContext context) {
//     final colors = Theme.of(context).colorScheme;
//
//     return Material(
//       elevation: 6,
//       shadowColor: Colors.black.withValues(
//         alpha: 0.18,
//       ),
//       color: colors.primary,
//       borderRadius: BorderRadius.circular(18),
//       child: InkWell(
//         onTap: onPressed,
//         borderRadius: BorderRadius.circular(18),
//         child: Padding(
//           padding: const EdgeInsets.symmetric(
//             horizontal: 15,
//             vertical: 12,
//           ),
//           child: Row(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               const Icon(
//                 Icons.support_agent_rounded,
//                 size: 21,
//                 color: Colors.white,
//               ),
//               const SizedBox(width: 7),
//               const Text(
//                 'Support',
//                 style: TextStyle(
//                   color: Colors.white,
//                   fontSize: 13,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }