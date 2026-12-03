import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../../../core/providers/app_providers.dart';
import '../../data/model/referral_partner_response.dart';
import '../../data/model/business_summary_response.dart';
import '../providers/admin_notifier.dart';
import '../providers/admin_state.dart';
import '../providers/admin_subscription_notifier.dart';

class AdminBusinessesScreen extends ConsumerStatefulWidget {
  const AdminBusinessesScreen({
    super.key,
  });

  @override
  ConsumerState<AdminBusinessesScreen> createState() =>
      _AdminBusinessesScreenState();
}

class _AdminBusinessesScreenState
    extends ConsumerState<AdminBusinessesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _businessTypeFilter = TextEditingController();
  final TextEditingController _subscriptionStatusFilter = TextEditingController();
  final TextEditingController _partnerFilter = TextEditingController();
  final TextEditingController _pinFilter = TextEditingController();
  List<ReferralPartnerResponse> _referralPartners = [];

  @override
  void initState() {
    super.initState();

    Future.microtask(() async {
      await Future.wait([
        ref
            .read(adminNotifierProvider.notifier)
            .loadBusinesses(),
        ref
            .read(adminSubscriptionNotifierProvider.notifier)
            .loadActivePlans(),
        _loadReferralPartners(),
      ]);
    });
  }


  Future<void> _loadReferralPartners() async {
    try {
      final partners = await ref.read(adminRepositoryProvider).getReferralPartners();
      if (mounted) setState(() => _referralPartners = partners);
    } catch (_) {
      // Keep the page usable if partner lookup is unavailable; other filters still work.
    }
  }


  @override
  void dispose() {
    _searchController.dispose();
    _businessTypeFilter.dispose();
    _subscriptionStatusFilter.dispose();
    _partnerFilter.dispose();
    _pinFilter.dispose();
    super.dispose();
  }

  // ============================================================
  // SEARCH
  // ============================================================

  Future<void> _search() async {
    await ref
        .read(adminNotifierProvider.notifier)
        .searchBusinesses(
      _searchController.text,
    );
  }

  Future<void> _applyBusinessFilters() async {
    await ref.read(adminNotifierProvider.notifier).filterBusinesses(
      businessType: _businessTypeFilter.text,
      subscriptionStatus: _subscriptionStatusFilter.text,
      partner: _partnerFilter.text,
      pin: _pinFilter.text,
    );
  }

  // Login as Business
  Future<void> _loginAsBusiness(
      BusinessSummaryResponse business,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Login as Business?'),
        content: Text(
          'You will enter the business-owner dashboard for '
              '"${business.businessName}". '
              'You can return to the admin dashboard afterward.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final adminNotifier = ref.read(adminNotifierProvider.notifier);

    final token = await adminNotifier.loginAsBusiness(
      business.businessId,
    );

    if (!mounted) return;

    if (token == null) {
      final message = ref.read(adminNotifierProvider).errorMessage ??
          'Unable to open business session.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      return;
    }

    final entered = await ref
        .read(authNotifierProvider.notifier)
        .enterBusinessSupportSession(
      businessAccessToken: token,
    );

    if (!mounted) return;

    if (!entered) {
      final message =
          ref.read(authNotifierProvider).errorMessage ??
              'Unable to switch to the business account.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      return;
    }

    context.go('/dashboard');
  }

  // ============================================================
  // BUSINESS STATUS
  // ============================================================

  Future<void> _changeBusinessStatus(
      BusinessSummaryResponse business,
      ) async {
    final activate = !business.active;

    final confirmed = await _showConfirmation(
      context,
      business,
      activate,
    );

    if (!confirmed || !mounted) {
      return;
    }

    final notifier = ref.read(
      adminNotifierProvider.notifier,
    );

    final success = activate
        ? await notifier.activateBusiness(
      business.businessId,
    )
        : await notifier.deactivateBusiness(
      business.businessId,
    );

    if (!mounted) {
      return;
    }

    final state = ref.read(
      adminNotifierProvider,
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            success
                ? activate
                ? '${business.businessName} activated successfully.'
                : '${business.businessName} deactivated successfully.'
                : state.errorMessage ??
                'Unable to update business status.',
          ),
        ),
      );
  }

  Future<bool> _showConfirmation(
      BuildContext context,
      BusinessSummaryResponse business,
      bool activate,
      ) async {
    final action = activate ? 'Activate' : 'Deactivate';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            '$action Business?',
          ),
          content: Text(
            activate
                ? 'Are you sure you want to activate "${business.businessName}"?'
                : 'Are you sure you want to deactivate "${business.businessName}"?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text(
                'Cancel',
              ),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(
                action,
              ),
            ),
          ],
        );
      },
    );

    return result == true;
  }


  Future<void> _openChangePassword(
      BusinessSummaryResponse business,
      ) async {
    final passwordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    bool obscurePassword = true;
    bool obscureConfirmPassword = true;
    bool isSaving = false;

    try {
      final changed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('Change Business Password'),
                content: SizedBox(
                  width: 400,
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            business.businessName,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium,
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: passwordController,
                          obscureText: obscurePassword,
                          enabled: !isSaving,
                          decoration: InputDecoration(
                            labelText: 'New Password',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              onPressed: () {
                                setDialogState(() {
                                  obscurePassword = !obscurePassword;
                                });
                              },
                              icon: Icon(
                                obscurePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                            ),
                          ),
                          validator: (value) {
                            final password = value ?? '';
                            if (password.length < 8 ||
                                password.length > 72) {
                              return 'Password must be 8–72 characters.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: confirmPasswordController,
                          obscureText: obscureConfirmPassword,
                          enabled: !isSaving,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              onPressed: () {
                                setDialogState(() {
                                  obscureConfirmPassword =
                                  !obscureConfirmPassword;
                                });
                              },
                              icon: Icon(
                                obscureConfirmPassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value != passwordController.text) {
                              return 'Passwords do not match.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () => Navigator.of(dialogContext).pop(false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                      if (!formKey.currentState!.validate()) {
                        return;
                      }

                      setDialogState(() => isSaving = true);

                      final success = await ref
                          .read(adminNotifierProvider.notifier)
                          .changeBusinessPassword(
                        businessId: business.businessId,
                        newPassword: passwordController.text,
                      );

                      if (!dialogContext.mounted) return;

                      if (success) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        final message = ref
                            .read(adminNotifierProvider)
                            .errorMessage ??
                            'Unable to change password.';

                        setDialogState(() => isSaving = false);

                        ScaffoldMessenger.of(this.context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(content: Text(message)),
                          );
                      }
                    },
                    child: isSaving
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                        : const Text('Save Password'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!mounted || changed != true) return;

      ScaffoldMessenger.of(this.context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Password changed for ${business.businessName}.',
            ),
          ),
        );
    } finally {
      passwordController.dispose();
      confirmPasswordController.dispose();
    }
  }

  // ============================================================
  // GRANT SUBSCRIPTION
  // ============================================================

  Future<void> _grantSubscription(
      BusinessSummaryResponse business,
      ) async {
    var subscriptionState = ref.read(
      adminSubscriptionNotifierProvider,
    );

    if (subscriptionState.activePlans.isEmpty) {
      await ref
          .read(
        adminSubscriptionNotifierProvider.notifier,
      )
          .loadActivePlans();

      if (!mounted) {
        return;
      }

      subscriptionState = ref.read(
        adminSubscriptionNotifierProvider,
      );
    }

    if (subscriptionState.activePlans.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              subscriptionState.errorMessage ??
                  'No active subscription plans are available.',
            ),
          ),
        );

      return;
    }

    final result = await _showGrantSubscriptionDialog(
      context,
      business,
      subscriptionState.activePlans,
    );

    if (result == null || !mounted) {
      return;
    }

    final success = await ref
        .read(
      adminSubscriptionNotifierProvider.notifier,
    )
        .grantSubscription(
      businessId: business.businessId,
      planName: result.planName,
      billingCycle: result.billingCycle,
    );

    if (!mounted) {
      return;
    }

    final updatedSubscriptionState = ref.read(
      adminSubscriptionNotifierProvider,
    );

    if (success) {
      await ref
          .read(adminNotifierProvider.notifier)
          .loadBusinesses();
    }

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            success
                ? '${business.businessName} subscription granted successfully.'
                : updatedSubscriptionState.errorMessage ??
                'Unable to grant subscription.',
          ),
        ),
      );
  }

  Future<_GrantSubscriptionResult?>
  _showGrantSubscriptionDialog(
      BuildContext context,
      BusinessSummaryResponse business,
      List<Map<String, dynamic>> plans,
      ) async {
    final businessType = (business.businessType ?? 'OTHER').toUpperCase();
    final validPlans = plans.where((plan) {
      final name = plan['name'];
      if (name is! String || name.trim().isEmpty || name.trim().toLowerCase().contains('trial')) return false;
      final scope = (plan['businessTypeScope'] ?? '').toString().toUpperCase();
      final isHotelPro = name.trim().toUpperCase() == 'HOTEL PRO';
      if (businessType == 'HOTEL') return isHotelPro && scope == 'HOTEL';
      if (isHotelPro) return false;
      return scope.isEmpty || scope == 'ALL' || scope == businessType;
    }).toList();

    if (validPlans.isEmpty) {
      return null;
    }

    String selectedPlanName =
    validPlans.first['name'] as String;

    String selectedBillingCycle = businessType == 'HOTEL' ? 'YEARLY' : 'MONTHLY';

    return showDialog<_GrantSubscriptionResult>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
              dialogBuildContext,
              setDialogState,
              ) {
            Map<String, dynamic>? selectedPlan;

            for (final plan in validPlans) {
              if (plan['name'] == selectedPlanName) {
                selectedPlan = plan;
                break;
              }
            }

            final monthlyPrice =
            _formatPlanPrice(
              selectedPlan?['monthlyPrice'],
            );

            final halfYearlyPrice =
            _formatPlanPrice(
              selectedPlan?['halfYearlyPrice'],
            );

            final yearlyPrice =
            _formatPlanPrice(
              selectedPlan?['yearlyPrice'],
            );

            final hotelProPriceConfigured =
                selectedPlanName.toUpperCase() != 'HOTEL PRO' ||
                (selectedPlan?['yearlyPrice'] is num &&
                    (selectedPlan?['yearlyPrice'] as num) > 0);

            return AlertDialog(
              title: const Text(
                'Grant Subscription',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      business.businessName,
                      style: Theme.of(
                        dialogBuildContext,
                      ).textTheme.titleMedium?.copyWith(
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      'Select the plan and billing duration.',
                      style: Theme.of(
                        dialogBuildContext,
                      ).textTheme.bodySmall?.copyWith(
                        color: Theme.of(
                          dialogBuildContext,
                        )
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(
                      height: 20,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue:
                      selectedPlanName,
                      decoration:
                      const InputDecoration(
                        labelText: 'Plan Type',
                        border: OutlineInputBorder(),
                      ),
                      items: validPlans.map(
                            (plan) {
                          final name =
                          plan['name'] as String;

                          return DropdownMenuItem<
                              String>(
                            value: name,
                            child: Text(name),
                          );
                        },
                      ).toList(),
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }

                        setDialogState(() {
                          selectedPlanName = value;
                          if (value.toUpperCase() == 'HOTEL PRO') {
                            selectedBillingCycle = 'YEARLY';
                          }
                        });
                      },
                    ),
                    const SizedBox(
                      height: 16,
                    ),
                    DropdownButtonFormField<String>(
                      key: ValueKey('$selectedPlanName-$selectedBillingCycle'),
                      initialValue:
                      selectedBillingCycle,
                      decoration:
                      const InputDecoration(
                        labelText:
                        'Billing Duration',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        if (selectedPlanName.toUpperCase() != 'HOTEL PRO') DropdownMenuItem(
                          value: 'MONTHLY',
                          child: Text(
                            monthlyPrice == '—'
                                ? 'Monthly'
                                : 'Monthly • $monthlyPrice',
                          ),
                        ),
                        if (selectedPlanName.toUpperCase() != 'HOTEL PRO') DropdownMenuItem(
                          value: 'HALF_YEARLY',
                          child: Text(
                            halfYearlyPrice == '—'
                                ? '6 Months'
                                : '6 Months • $halfYearlyPrice',
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'YEARLY',
                          child: Text(
                            yearlyPrice == '—'
                                ? 'Yearly'
                                : 'Yearly • $yearlyPrice',
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }

                        setDialogState(() {
                          selectedBillingCycle =
                              value;
                        });
                      },
                    ),
                    if (!hotelProPriceConfigured)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Hotel Pro annual price must be configured before it can be granted.',
                          style: TextStyle(color: Colors.orange),
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(
                      dialogContext,
                    ).pop();
                  },
                  child: const Text(
                    'Cancel',
                  ),
                ),
                FilledButton(
                  onPressed: hotelProPriceConfigured ? () {
                    Navigator.of(
                      dialogContext,
                    ).pop(
                      _GrantSubscriptionResult(
                        planName:
                        selectedPlanName,
                        billingCycle:
                        selectedBillingCycle,
                      ),
                    );
                  } : null,
                  child: const Text(
                    'Grant Subscription',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatPlanPrice(
      dynamic value,
      ) {
    if (value == null) {
      return '—';
    }

    if (value is num) {
      if (value <= 0) return 'Not configured';
      return '₹${value.toStringAsFixed(0)}';
    }

    final parsed =
    double.tryParse(value.toString());

    if (parsed == null) {
      return '—';
    }
    if (parsed <= 0) return 'Not configured';

    return '₹${parsed.toStringAsFixed(0)}';
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final state = ref.watch(
      adminNotifierProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Businesses',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: _buildBody(
        context,
        state,
      ),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody(
      BuildContext context,
      AdminState state,
      ) {
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref
              .read(adminNotifierProvider.notifier)
              .loadBusinesses(),
          ref
              .read(
            adminSubscriptionNotifierProvider
                .notifier,
          )
              .loadActivePlans(),
        ]);
      },
      child: LayoutBuilder(
        builder: (
            context,
            constraints,
            ) {
          final width = constraints.maxWidth;

          final horizontalPadding =
          width < 360
              ? 12.0
              : width < 600
              ? 16.0
              : 20.0;

          final maxWidth =
          width >= 1400 ? 1250.0 : 1200.0;

          return SingleChildScrollView(
            physics:
            const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              16,
              horizontalPadding,
              32,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth,
                ),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.stretch,
                  children: [
                    _buildSearchBar(
                      context,
                      state,
                    ),
                    const SizedBox(height: 10),
                    _buildReferralFilters(context, state),
                    const SizedBox(height: 14),
                    _buildBusinessCount(
                      context,
                      state,
                    ),
                    const SizedBox(
                      height: 16,
                    ),
                    if (state.status ==
                        AdminStatus.error)
                      _buildError(
                        context,
                        state,
                      )
                    else if (state
                        .businesses
                        .isEmpty)
                      _buildEmptyState(
                        context,
                      )
                    else
                      _buildBusinessList(
                        context,
                        state,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildReferralFilters(BuildContext context, AdminState state) {
    final colorScheme = Theme.of(context).colorScheme;

    Widget dropdown({
      required TextEditingController controller,
      required String label,
      required List<DropdownMenuItem<String>> items,
    }) {
      final current = controller.text;
      return DropdownButtonFormField<String>(
        value: items.any((item) => item.value == current) ? current : '',
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          filled: true,
          fillColor: colorScheme.surface,
        ),
        items: items,
        onChanged: state.isLoading ? null : (value) {
          controller.text = value ?? '';
          setState(() {});
        },
      );
    }

    final businessTypes = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('All business types')),
      const DropdownMenuItem(value: 'FOOD', child: Text('Food / Restaurant / Cafe')),
      const DropdownMenuItem(value: 'HOTEL', child: Text('Hotel')),
      const DropdownMenuItem(value: 'RETAIL', child: Text('Retail')),
      const DropdownMenuItem(value: 'ECOMMERCE', child: Text('E-commerce')),
      const DropdownMenuItem(value: 'SERVICES', child: Text('Services / Salon')),
      const DropdownMenuItem(value: 'PERSONAL_BRAND', child: Text('Personal brand')),
      const DropdownMenuItem(value: 'OTHER', child: Text('Other')),
    ];
    final subscriptionStatuses = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('All subscription statuses')),
      const DropdownMenuItem(value: 'TRIAL', child: Text('Trial')),
      const DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
      const DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
      const DropdownMenuItem(value: 'EXPIRED', child: Text('Expired')),
      const DropdownMenuItem(value: 'CANCELLED', child: Text('Cancelled')),
      const DropdownMenuItem(value: 'REJECTED', child: Text('Rejected')),
    ];
    final partnerNames = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('All referral partners')),
      ..._referralPartners
          .map((partner) => partner.name.trim())
          .where((name) => name.isNotEmpty)
          .toSet()
          .map((name) => DropdownMenuItem(
            value: name,
            child: Text(name, overflow: TextOverflow.ellipsis),
          )),
    ];
    final partnerPins = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('All Admin PINs')),
      ..._referralPartners.map((partner) => DropdownMenuItem(
        value: partner.pin,
        child: Text('${partner.pin}  ·  ${partner.name}', overflow: TextOverflow.ellipsis),
      )),
    ];

    final fields = <Widget>[
      dropdown(controller: _businessTypeFilter, label: 'Business type', items: businessTypes),
      dropdown(controller: _subscriptionStatusFilter, label: 'Subscription status', items: subscriptionStatuses),
      dropdown(controller: _partnerFilter, label: 'Created by partner', items: partnerNames),
      dropdown(controller: _pinFilter, label: 'Admin PIN', items: partnerPins),
    ];

    void clearFilters() {
      _businessTypeFilter.clear();
      _subscriptionStatusFilter.clear();
      _partnerFilter.clear();
      _pinFilter.clear();
      _searchController.clear();
      ref.read(adminNotifierProvider.notifier).loadBusinesses();
      setState(() {});
    }

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.filter_alt_rounded, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('Filter businesses', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth < 520 ? 1 : 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final field in fields)
                    SizedBox(width: (constraints.maxWidth - (columns == 2 ? 12 : 0)) / columns, child: field),
                ],
              );
            }),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: state.isLoading ? null : clearFilters,
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Clear filters'),
                ),
                FilledButton.icon(
                  onPressed: state.isLoading ? null : _applyBusinessFilters,
                  icon: const Icon(Icons.filter_alt_rounded),
                  label: const Text('Apply filters'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SEARCH BAR
  // ============================================================

  Widget _buildSearchBar(
      BuildContext context,
      AdminState state,
      ) {
    return LayoutBuilder(
      builder: (
          context,
          constraints,
          ) {
        final compact =
            constraints.maxWidth < 520;

        final searchField = TextField(
          controller: _searchController,
          textInputAction:
          TextInputAction.search,
          onSubmitted: (_) {
            _search();
          },
          decoration: InputDecoration(
            hintText: 'Search business...',
            prefixIcon: const Icon(
              Icons.search,
            ),
            suffixIcon:
            _searchController.text.isEmpty
                ? null
                : IconButton(
              tooltip: 'Clear',
              onPressed: () {
                _searchController.clear();
                _search();
                setState(() {});
              },
              icon: const Icon(
                Icons.clear,
              ),
            ),
            border: OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(14),
            ),
          ),
          onChanged: (_) {
            setState(() {});
          },
        );

        final searchButton = SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed:
            state.isLoading
                ? null
                : _search,
            icon: const Icon(
              Icons.search_rounded,
            ),
            label: const Text(
              'Search',
            ),
          ),
        );

        if (compact) {
          return Column(
            crossAxisAlignment:
            CrossAxisAlignment.stretch,
            children: [
              searchField,
              const SizedBox(
                height: 10,
              ),
              searchButton,
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: searchField,
            ),
            const SizedBox(
              width: 10,
            ),
            searchButton,
          ],
        );
      },
    );
  }

  // ============================================================
  // COUNT
  // ============================================================

  Widget _buildBusinessCount(
      BuildContext context,
      AdminState state,
      ) {
    final theme = Theme.of(context);

    return Text(
      '${state.businesses.length} businesses',
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme
            .colorScheme
            .onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // ============================================================
  // LIST
  // ============================================================

  Widget _buildBusinessList(
      BuildContext context,
      AdminState state,
      ) {
    // Use the same business card on every platform. The old desktop-only
    // DataTable exposed a different set of fields and made row actions hard
    // to use in web layouts.
    if (state.businesses.isEmpty) {
      return const SizedBox.shrink();
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: state.businesses.map((business) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildBusinessCard(context, business, state),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ============================================================
  // DATA TABLE ROW
  // ============================================================

  DataRow _buildDataRow(
      BuildContext context,
      BusinessSummaryResponse business,
      AdminState state,
      ) {
    return DataRow(
      cells: [
        DataCell(
          SizedBox(
            width: 190,
            child: Text(
              business.businessName,
              maxLines: 2,
              overflow:
              TextOverflow.ellipsis,
              style:
              const TextStyle(
                fontWeight:
                FontWeight.w600,
              ),
            ),
          ),
        ),
        DataCell(
          SizedBox(
            width: 140,
            child: Text(
              business.ownerName,
              maxLines: 2,
              overflow:
              TextOverflow.ellipsis,
            ),
          ),
        ),
        DataCell(
          Text(
            business.city.isEmpty
                ? '—'
                : business.city,
          ),
        ),
        DataCell(Text(_formatBusinessType(business.businessType))),
        DataCell(
          SizedBox(
            width: 150,
            child: Text(
              business.referralPartnerName?.trim().isNotEmpty == true
                  ? business.referralPartnerName!
                  : 'Super Admin / legacy',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        DataCell(
          Text(
            business.referralPin?.trim().isNotEmpty == true
                ? business.referralPin!
                : 'Not recorded',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        DataCell(Text(business.currentPlan ?? '—')),
        DataCell(Text(business.subscriptionStatus.name.toUpperCase())),
        DataCell(_StatusChip(active: business.active)),
        DataCell(
          _ScanCountText(
            value: business.todayScans,
          ),
        ),
        DataCell(
          _ScanCountText(
            value:
            business.yesterdayScans,
          ),
        ),
        DataCell(
          _ScanCountText(
            value:
            business.last7DaysScans,
          ),
        ),
        DataCell(
          _ScanCountText(
            value: business.totalScans,
            emphasized: true,
          ),
        ),
        DataCell(
          Row(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: state.businessActionInProgress
                    ? null
                    : () => _loginAsBusiness(business),
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('Login as Business'),
              ),
              OutlinedButton.icon(
                onPressed: state.businessActionInProgress
                    ? null
                    : () => _openChangePassword(business),
                icon: const Icon(Icons.lock_reset, size: 18),
                label: const Text('Change Password'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed:
                state.businessActionInProgress
                    ? null
                    : () =>
                    _changeBusinessStatus(
                      business,
                    ),
                child: Text(
                  business.active
                      ? 'Deactivate'
                      : 'Activate',
                ),
              ),
              const SizedBox(
                width: 8,
              ),
              FilledButton.icon(
                onPressed: () =>
                    _grantSubscription(
                      business,
                    ),
                icon: const Icon(
                  Icons
                      .card_membership_outlined,
                  size: 18,
                ),
                label: const Text(
                  'Grant',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatBusinessType(String? value) {
    switch ((value ?? '').trim().toUpperCase()) {
      case 'FOOD': return 'Food / Restaurant / Cafe';
      case 'HOTEL': return 'Hotel';
      case 'RETAIL': return 'Retail';
      case 'ECOMMERCE': return 'E-commerce';
      case 'SERVICES': return 'Services / Salon';
      case 'PERSONAL_BRAND': return 'Personal brand';
      case 'OTHER': return 'Other';
      default: return (value?.trim().isNotEmpty == true) ? value! : '—';
    }
  }

  // ============================================================
  // MOBILE CARD
  // ============================================================

  Widget _buildBusinessCard(
      BuildContext context,
      BusinessSummaryResponse business,
      AdminState state,
      ) {
    final width =
        MediaQuery.sizeOf(context).width;

    final compact = width < 400;

    return Card(
      elevation: 0,
      child: Padding(
        padding:
        EdgeInsets.all(
          compact ? 12 : 16,
        ),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Container(
                  width:
                  compact ? 40 : 46,
                  height:
                  compact ? 40 : 46,
                  alignment:
                  Alignment.center,
                  decoration:
                  BoxDecoration(
                    color: Theme.of(
                      context,
                    )
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius:
                    BorderRadius.circular(
                      12,
                    ),
                  ),
                  child: Icon(
                    Icons
                        .storefront_outlined,
                    size:
                    compact ? 21 : 24,
                  ),
                ),
                const SizedBox(
                  width: 10,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Text(
                        business.businessName,
                        maxLines: 2,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          fontSize: 17,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                      const SizedBox(
                        height: 4,
                      ),
                      Text(
                        business.ownerName,
                        maxLines: 1,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style: TextStyle(
                          color: Theme.of(
                            context,
                          )
                              .colorScheme
                              .onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  width: 8,
                ),
                _StatusChip(
                  active:
                  business.active,
                ),
              ],
            ),
            const SizedBox(
              height: 14,
            ),
            _DetailRow(
              label: 'Email',
              value: business.email,
            ),
            _DetailRow(
              label: 'Phone',
              value: business.phone,
            ),
            _DetailRow(
              label: 'City',
              value: business.city.isEmpty
                  ? '—'
                  : business.city,
            ),
            _DetailRow(
              label: 'Business type',
              value: _formatBusinessType(business.businessType),
            ),
            _DetailRow(
              label: 'Created by',
              value: business.referralPartnerName?.trim().isNotEmpty == true
                  ? business.referralPartnerName!
                  : 'Super Admin / legacy account',
            ),
            _DetailRow(
              label: 'Admin PIN',
              value: business.referralPin?.trim().isNotEmpty == true
                  ? business.referralPin!
                  : 'Not recorded',
            ),
            _DetailRow(
              label: 'Plan',
              value:
              business.currentPlan ??
                  '—',
            ),
            if (business
                .subscriptionStatus !=
                AdminSubscriptionStatus
                    .unknown)
              _DetailRow(
                label:
                'Subscription',
                value: business
                    .subscriptionStatus
                    .name,
              ),

            const SizedBox(
              height: 8,
            ),

            // ==================================================
            // QR SCAN STATISTICS
            // ==================================================

            _ScanStatsCard(
              todayScans:
              business.todayScans,
              yesterdayScans:
              business.yesterdayScans,
              last7DaysScans:
              business.last7DaysScans,
              totalScans:
              business.totalScans,
            ),

            const SizedBox(
              height: 12,
            ),

            Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height:
                  compact ? 46 : 48,
                  child:
                  OutlinedButton(
                    onPressed:
                    state
                        .businessActionInProgress
                        ? null
                        : () =>
                        _changeBusinessStatus(
                          business,
                        ),
                    child: Text(
                      business.active
                          ? 'Deactivate Business'
                          : 'Activate Business',
                    ),
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                SizedBox(
                  width: double.infinity,
                  height:
                  compact ? 46 : 48,
                  child:
                  FilledButton.icon(
                    onPressed: () =>
                        _grantSubscription(
                          business,
                        ),
                    icon: const Icon(
                      Icons
                          .card_membership_outlined,
                    ),
                    label: const Text(
                      'Grant Subscription',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: compact ? 46 : 48,
                  child: OutlinedButton.icon(
                    onPressed: state.businessActionInProgress
                        ? null
                        : () => _loginAsBusiness(business),
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Login as Business'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: state.businessActionInProgress
                        ? null
                        : () => _openChangePassword(business),
                    icon: const Icon(Icons.lock_reset),
                    label: const Text('Change Password'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState(
      BuildContext context,
      ) {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 48,
      ),
      child: Column(
        children: [
          Icon(
            Icons
                .storefront_outlined,
            size: 52,
            color: Theme.of(
              context,
            )
                .colorScheme
                .onSurfaceVariant,
          ),
          const SizedBox(
            height: 12,
          ),
          const Text(
            'No businesses found.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight:
              FontWeight.w600,
            ),
          ),
          const SizedBox(
            height: 6,
          ),
          Text(
            'Try changing your search.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              color: Theme.of(
                context,
              )
                  .colorScheme
                  .onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  Widget _buildError(
      BuildContext context,
      AdminState state,
      ) {
    return Padding(
      padding:
      const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints:
          const BoxConstraints(
            maxWidth: 420,
          ),
          child: Column(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              Icon(
                Icons
                    .error_outline_rounded,
                size: 48,
                color: Theme.of(
                  context,
                )
                    .colorScheme
                    .error,
              ),
              const SizedBox(
                height: 12,
              ),
              Text(
                state.errorMessage ??
                    'Unable to load businesses.',
                textAlign:
                TextAlign.center,
              ),
              const SizedBox(
                height: 16,
              ),
              SizedBox(
                width: double.infinity,
                child:
                FilledButton.icon(
                  onPressed: () {
                    ref
                        .read(
                      adminNotifierProvider
                          .notifier,
                    )
                        .loadBusinesses();
                  },
                  icon:
                  const Icon(
                    Icons
                        .refresh_rounded,
                  ),
                  label:
                  const Text(
                    'Retry',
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

// ================================================================
// GRANT SUBSCRIPTION RESULT
// ================================================================

class _GrantSubscriptionResult {
  const _GrantSubscriptionResult({
    required this.planName,
    required this.billingCycle,
  });

  final String planName;
  final String billingCycle;
}

// ================================================================
// QR SCAN COUNT TEXT
// ================================================================

class _ScanCountText extends StatelessWidget {
  const _ScanCountText({
    required this.value,
    this.emphasized = false,
  });

  final int value;
  final bool emphasized;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Text(
      value.toString(),
      style: TextStyle(
        fontWeight: emphasized
            ? FontWeight.w700
            : FontWeight.w500,
      ),
    );
  }
}

// ================================================================
// QR SCAN STATS CARD
// ================================================================

class _ScanStatsCard extends StatelessWidget {
  const _ScanStatsCard({
    required this.todayScans,
    required this.yesterdayScans,
    required this.last7DaysScans,
    required this.totalScans,
  });

  final int todayScans;
  final int yesterdayScans;
  final int last7DaysScans;
  final int totalScans;

  @override
  Widget build(
      BuildContext context,
      ) {
    final theme =
    Theme.of(context);

    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.45),
        borderRadius:
        BorderRadius.circular(12),
        border: Border.all(
          color: theme
              .colorScheme
              .outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons
                    .qr_code_scanner_rounded,
                size: 19,
                color: theme
                    .colorScheme
                    .primary,
              ),
              const SizedBox(
                width: 7,
              ),
              Text(
                'QR Scan Statistics',
                style: theme
                    .textTheme
                    .bodyMedium
                    ?.copyWith(
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 12,
          ),
          Row(
            children: [
              Expanded(
                child:
                _ScanStatItem(
                  label: 'Today',
                  value:
                  todayScans,
                ),
              ),
              Expanded(
                child:
                _ScanStatItem(
                  label:
                  'Yesterday',
                  value:
                  yesterdayScans,
                ),
              ),
              Expanded(
                child:
                _ScanStatItem(
                  label: '7 Days',
                  value:
                  last7DaysScans,
                ),
              ),
              Expanded(
                child:
                _ScanStatItem(
                  label: 'Total',
                  value:
                  totalScans,
                  emphasized: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ================================================================
// QR SCAN STAT ITEM
// ================================================================

class _ScanStatItem extends StatelessWidget {
  const _ScanStatItem({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final int value;
  final bool emphasized;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Column(
      children: [
        Text(
          value.toString(),
          style: TextStyle(
            fontSize: 17,
            fontWeight:
            emphasized
                ? FontWeight.w800
                : FontWeight.w700,
          ),
        ),
        const SizedBox(
          height: 3,
        ),
        Text(
          label,
          textAlign:
          TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(
              context,
            )
                .colorScheme
                .onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ================================================================
// STATUS CHIP
// ================================================================

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.active,
  });

  final bool active;

  @override
  Widget build(
      BuildContext context,
      ) {
    final theme =
    Theme.of(context);

    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration:
      BoxDecoration(
        color: active
            ? theme
            .colorScheme
            .secondaryContainer
            : theme
            .colorScheme
            .errorContainer,
        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),
      child: Text(
        active
            ? 'Active'
            : 'Inactive',
        style: TextStyle(
          fontSize: 12,
          fontWeight:
          FontWeight.w700,
          color: active
              ? theme
              .colorScheme
              .onSecondaryContainer
              : theme
              .colorScheme
              .onErrorContainer,
        ),
      ),
    );
  }
}

// ================================================================
// DETAIL ROW
// ================================================================

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(
      BuildContext context,
      ) {
    final theme =
    Theme.of(context);

    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 8,
      ),
      child: LayoutBuilder(
        builder: (
            context,
            constraints,
            ) {
          if (constraints.maxWidth <
              330) {
            return Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme
                      .textTheme
                      .bodySmall
                      ?.copyWith(
                    color: theme
                        .colorScheme
                        .onSurfaceVariant,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
                const SizedBox(
                  height: 2,
                ),
                Text(
                  value.isEmpty
                      ? '—'
                      : value,
                  softWrap: true,
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 78,
                child: Text(
                  label,
                  style: theme
                      .textTheme
                      .bodySmall
                      ?.copyWith(
                    color: theme
                        .colorScheme
                        .onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(
                width: 8,
              ),
              Expanded(
                child: Text(
                  value.isEmpty
                      ? '—'
                      : value,
                  softWrap: true,
                  maxLines: 3,
                  overflow:
                  TextOverflow.ellipsis,
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }


}