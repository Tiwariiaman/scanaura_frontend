import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/api_constants.dart';
import '../../features/activity/loyalty/presentation/pages/business_loyalty_management_page.dart';
import '../../features/activity/loyalty/presentation/pages/business_loyalty_scanner_page.dart';
import '../../features/activity/loyalty/presentation/pages/business_loyalty_verify_page.dart';
import '../../features/activity/scratch/presentation/pages/business_scratch_card_page.dart';

import '../../features/activity/loyalty/presentation/pages/customer_visit_verification_result_page.dart';
import '../../features/activity/presentation/page/activity_page.dart';
import '../../features/admin/presentation/admin_shell.dart';
import '../../features/admin/presentation/screens/admin_businesses_screen.dart';
import '../../features/admin/presentation/screens/admin_dashboard_screen.dart';
import '../../features/admin/presentation/screens/admin_qr_details_screen.dart';
import '../../features/admin/presentation/screens/admin_qr_inventory_screen.dart';
import '../../features/admin/presentation/screens/admin_qr_scanner_screen.dart';
import '../../features/admin/presentation/screens/admin_referral_partners_screen.dart';
import '../../features/admin/presentation/screens/admin_subscriptions_screen.dart';

import '../../features/ai/presentation/ai_import_screen.dart';

import '../../features/auth/presentation/providers/auth_notifier.dart';
import '../../features/auth/presentation/providers/auth_state.dart';
import '../../features/auth/presentation/screens/email_verification_page.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/verify_email_screen.dart';

import '../../features/business/presentation/business_onboarding_screen.dart';
import '../../features/business/presentation/business_review_screen.dart';
import '../../features/business/presentation/business_screen.dart';

import '../../features/common/presentation/screens/contact_us_screen.dart';

import '../../features/dashboard/presentation/dashboard_screen.dart';

import '../../features/landing/presentation/ScanAuraNotFoundScreen.dart';
import '../../features/landing/presentation/landing_gate.dart';

import '../../features/menu/presentation/add_menu_item_screen.dart';
import '../../features/menu/presentation/category_management_screen.dart';
import '../../features/menu/presentation/menu_edit_loader_screen.dart';
import '../../features/menu/presentation/menu_screen.dart';

import '../../features/public_menu/presentation/public_landing_screen.dart';
import '../../features/public_menu/presentation/public_menu_screen.dart';
import '../../features/public_menu/presentation/public_payment_screen.dart';

import '../../features/qr/presentation/qr_screen.dart';

import '../../features/subscription/presentation/subscription_screen.dart';

import '../shell/app_shell.dart';
import 'auth_router_refresh.dart';

class AppRouter {
  AppRouter._();

  static GoRouter createRouter(
      ProviderContainer container, {
        required String initialLocation,
      }) {
    final authRefresh = AuthRouterRefresh(container);

    return GoRouter(
      initialLocation: initialLocation,
      refreshListenable: authRefresh,

      // ============================================================
      // REDIRECT / AUTH GUARD
      // ============================================================

      redirect: (context, state) {
        final authState =
        container.read(authNotifierProvider);

        final isAuthenticated =
            authState.status ==
                AuthStatus.authenticated;

        final path = state.matchedLocation;

        final isPublicRoute =
            path == '/q' ||
                path.startsWith('/q/') ||
                path == '/contact-us' ||
                path == '/terms-and-conditions' ||
                path == '/privacy-policy' ||
                path == '/refund-policy';

        final isAuthRoute =
            path == '/login' ||
                path == '/register' ||
                path == '/verify-email' ||
                path == '/forgot-password' ||
                path == '/reset-password';

        final isLandingRoute =
            path == '/landing';

        // ------------------------------------------------------------
        // PUBLIC CUSTOMER ROUTES
        // ------------------------------------------------------------

        if (isPublicRoute) {
          return null;
        }

        // ------------------------------------------------------------
        // LANDING
        // ------------------------------------------------------------

        if (isLandingRoute) {
          if (isAuthenticated) {
            return authState.isAdmin
                ? '/admin'
                : '/dashboard';
          }

          return null;
        }

        // ------------------------------------------------------------
        // NOT AUTHENTICATED
        // ------------------------------------------------------------

        if (!isAuthenticated) {
          if (isAuthRoute) {
            return null;
          }

          return '/login';
        }

        // ------------------------------------------------------------
        // ADMIN
        // ------------------------------------------------------------

        if (authState.isAdmin) {
          if (isAuthRoute ||
              path == '/dashboard' ||
              path.startsWith('/dashboard/')) {
            return '/admin';
          }

          return null;
        }

        // ------------------------------------------------------------
        // BUSINESS OWNER
        // ------------------------------------------------------------

        if (authState.isBusinessOwner) {
          if (isAuthRoute ||
              path == '/admin' ||
              path.startsWith('/admin/')) {
            return '/dashboard';
          }

          return null;
        }

        // ------------------------------------------------------------
        // UNKNOWN ROLE
        // ------------------------------------------------------------

        return '/login';
      },

      // ============================================================
      // ROUTES
      // ============================================================

      routes: [

        // ==========================================================
        // AUTH
        // ==========================================================

        GoRoute(
          path: '/login',
          builder: (context, state) {
            return const LoginScreen();
          },
        ),

        GoRoute(
          path: '/register',
          builder: (context, state) {
            return const RegisterScreen();
          },
        ),

        GoRoute(
          path: '/verify-email',
          builder: (
              context,
              state,
              ) {
            final token =
            state.uri.queryParameters['token'];

            final email =
            state.uri.queryParameters['email'];

            if (token != null &&
                token.trim().isNotEmpty) {
              return EmailVerificationPage(
                token: token,
              );
            }

            if (email != null &&
                email.trim().isNotEmpty) {
              return VerifyEmailScreen(
                email: email,
              );
            }

            return const Scaffold(
              body: Center(
                child: Text(
                  'Verification information is missing.',
                ),
              ),
            );
          },
        ),

        GoRoute(
          path: '/forgot-password',
          builder: (
              context,
              state,
              ) {
            return const ForgotPasswordScreen();
          },
        ),

        GoRoute(
          path: '/reset-password',
          builder: (
              context,
              state,
              ) {
            final token =
            state.uri.queryParameters['token'];

            if (token == null ||
                token.trim().isEmpty) {
              return const Scaffold(
                body: Center(
                  child: Text(
                    'Password reset token is missing.',
                  ),
                ),
              );
            }

            return ResetPasswordScreen(
              token: token,
            );
          },
        ),

        // ==========================================================
        // LANDING
        // ==========================================================

        GoRoute(
          path: '/landing',
          builder: (
              context,
              state,
              ) {
            return LandingGate();
          },
        ),
// ==========================================================
// PUBLIC SUPPORT & LEGAL
// ==========================================================

        GoRoute(
          path: '/contact-us',
          builder: (
              context,
              state,
              ) {
            return const ContactUsScreen();
          },
        ),

        GoRoute(
          path: '/terms-and-conditions',
          builder: (
              context,
              state,
              ) {
            return const ContactUsScreen();
          },
        ),

        GoRoute(
          path: '/privacy-policy',
          builder: (
              context,
              state,
              ) {
            return const ContactUsScreen();
          },
        ),

        GoRoute(
          path: '/refund-policy',
          builder: (
              context,
              state,
              ) {
            return const ContactUsScreen();
          },
        ),

// ==========================================================
// PUBLIC QR
// ==========================================================

        GoRoute(
          path: '/q/:qrCode',
          builder: (
              context,
              state,
              ) {
            final qrCode =
            state.pathParameters['qrCode'];

            if (qrCode == null ||
                qrCode.isEmpty) {
              return const Scaffold(
                body: Center(
                  child: Text(
                    'Invalid QR code.',
                  ),
                ),
              );
            }

            return PublicLandingScreen(
              qrCode: qrCode,
              onOpenMenu: () {
                context.push(
                  '/q/$qrCode/menu',
                );
              },
              onOpenPayment: () {
                context.push(
                  '/q/$qrCode/payment',
                );
            },
            );
          },
        ),

        GoRoute(
          path: '/q/:qrCode/menu',
          builder: (
              context,
              state,
              ) {
            final qrCode =
            state.pathParameters['qrCode'];

            if (qrCode == null ||
                qrCode.isEmpty) {
              return const Scaffold(
                body: Center(
                  child: Text(
                    'Invalid QR code.',
                  ),
                ),
              );
            }

            return PublicMenuScreen(
              qrCode: qrCode,
              sharedItemId: state.uri.queryParameters['itemId'],
            );
          },
        ),

        GoRoute(
          path: '/q/:qrCode/payment',
          builder: (
              context,
              state,
              ) {
            final qrCode =
            state.pathParameters['qrCode'];

            if (qrCode == null ||
                qrCode.isEmpty) {
              return const Scaffold(
                body: Center(
                  child: Text(
                    'Invalid QR code.',
                  ),
                ),
              );
            }

            return PublicPaymentScreen(
              qrCode: qrCode,
            );
          },
        ),

        // ==========================================================
        // ADMIN SHELL
        // ==========================================================

        ShellRoute(
          builder: (
              context,
              state,
              child,
              ) {
            return AdminShell(
              child: child,
            );
          },

          routes: [

            GoRoute(
              path: '/admin',
              builder: (
                  context,
                  state,
                  ) {
                return const AdminDashboardScreen();
              },
            ),

            GoRoute(
              path: '/admin/businesses',
              builder: (
                  context,
                  state,
                  ) {
                return const AdminBusinessesScreen();
              },
            ),

            GoRoute(
              path: '/admin/referral-partners',
              builder: (context, state) => const AdminReferralPartnersScreen(),
            ),

            GoRoute(
              path: '/admin/qr',
              builder: (
                  context,
                  state,
                  ) {
                return const AdminQrInventoryScreen();
              },
            ),

            GoRoute(
              path: '/admin/subscriptions',
              builder: (
                  context,
                  state,
                  ) {
                return const AdminSubscriptionsScreen();
              },
            ),

            GoRoute(
              path: '/admin/qr/scan',
              builder: (
                  context,
                  state,
                  ) {
                return const AdminQrScannerScreen();
              },
            ),

            GoRoute(
              path: '/admin/qr/details',
              builder: (
                  context,
                  state,
                  ) {
                final qrCode =
                state.extra as String?;

                if (qrCode == null ||
                    qrCode.isEmpty) {
                  return const Scaffold(
                    body: Center(
                      child: Text(
                        'Invalid QR code.',
                      ),
                    ),
                  );
                }

                return AdminQrDetailsScreen(
                  qrCode: qrCode,
                );
              },
            ),
          ],
        ),

        // ==========================================================
        // BUSINESS OWNER SHELL
        // ==========================================================

        ShellRoute(
          builder: (
              context,
              state,
              child,
              ) {
            return AppShell(
              child: child,
            );
          },

          routes: [

            // ------------------------------------------------------
            // DASHBOARD
            // ------------------------------------------------------

            GoRoute(
              path: '/dashboard',
              builder: (
                  context,
                  state,
                  ) {
                return const DashboardScreen();
              },
            ),

            // ------------------------------------------------------
            // ACTIVITY
            // ------------------------------------------------------

            GoRoute(
              path: '/activity',
              builder: (
                  context,
                  state,
                  ) {
                return const ActivityScreen();
              },
            ),

            // ------------------------------------------------------
            GoRoute(
              path: '/activity/scratch',
              builder: (context, state) => const BusinessScratchCardPage(),
            ),

            // BUSINESS LOYALTY MANAGEMENT / VERIFY
            // ------------------------------------------------------

            GoRoute(
              path: '/activity/loyalty',
              builder: (context, state) {
                return const BusinessLoyaltyManagementPage();
              },
            ),

            GoRoute(
              path: '/activity/loyalty/verify',
              builder: (context, state) {
                debugPrint(
                  'LOYALTY ROUTER: VERIFY BUILDER CALLED',
                );

                return const BusinessLoyaltyVerifyPage();
              },
            ),

            GoRoute(
              path: '/activity/loyalty/scan',
              builder: (context, state) =>
              const BusinessLoyaltyScannerPage(),
            ),


            GoRoute(
              path: '/activity/loyalty/verification-result',
              builder: (context, state) {
                final extra = state.extra;

                if (extra is! Map<String, dynamic>) {
                  return const Scaffold(
                    body: Center(
                      child: Text('Invalid verification result.'),
                    ),
                  );
                }

                final customerName = extra['customerName'];
                final pointsAwarded = extra['pointsAwarded'];
                final pointsBalance = extra['pointsBalance'];

                if (customerName is! String ||
                    pointsAwarded is! int ||
                    pointsBalance is! int) {
                  return const Scaffold(
                    body: Center(
                      child: Text('Invalid verification result data.'),
                    ),
                  );
                }

                return CustomerVisitVerificationResultPage(
                  customerName: customerName,
                  pointsAwarded: pointsAwarded,
                  pointsBalance: pointsBalance,
                );
              },
            ),

            // ------------------------------------------------------
            // BUSINESS
            // ------------------------------------------------------

            GoRoute(
              path: '/business',
              builder: (
                  context,
                  state,
                  ) {
                return const BusinessScreen();
              },
            ),

            GoRoute(
              path: '/business-onboarding',
              builder: (
                  context,
                  state,
                  ) {
                final isEditMode =
                    state.uri.queryParameters['edit'] ==
                        'true';

                return BusinessOnboardingScreen(
                  isEditMode: isEditMode,
                );
              },
            ),

            GoRoute(
              path: '/business/review',
              builder: (
                  context,
                  state,
                  ) {
                final reviewScreen =
                state.extra as BusinessReviewScreen?;

                if (reviewScreen == null) {
                  return const Scaffold(
                    body: Center(
                      child: Text('Review data is missing.'),
                    ),
                  );
                }

                return reviewScreen;
              },
            ),

            // ------------------------------------------------------
            // MENU / CATALOG
            // ------------------------------------------------------

            GoRoute(
              path: '/menu',
              builder: (
                  context,
                  state,
                  ) {
                return const MenuScreen();
              },
            ),

            GoRoute(
              path: '/menu/add',
              builder: (
                  context,
                  state,
                  ) {
                return const AddMenuItemScreen();
              },
            ),

            GoRoute(
              path: '/menu/edit/:id',
              builder: (
                  context,
                  state,
                  ) {
                final id =
                state.pathParameters['id'];

                if (id == null ||
                    id.isEmpty) {
                  return const Scaffold(
                    body: Center(
                      child: Text(
                        'Invalid menu item.',
                      ),
                    ),
                  );
                }

                return MenuEditLoaderScreen(
                  catalogId: id,
                );
              },
            ),

            GoRoute(
              path: '/menu/categories',
              builder: (
                  context,
                  state,
                  ) {
                return const CategoryManagementScreen();
              },
            ),

            // ------------------------------------------------------
            // AI IMPORT
            // ------------------------------------------------------

            GoRoute(
              path: '/ai-import',
              builder: (
                  context,
                  state,
                  ) {
                return const AiImportScreen();
              },
            ),

            // ------------------------------------------------------
            // QR
            // ------------------------------------------------------

            GoRoute(
              path: '/qr',
              builder: (
                  context,
                  state,
                  ) {
                return const QrScreen();
              },
            ),

            // ------------------------------------------------------
            // SUBSCRIPTION
            // ------------------------------------------------------

            GoRoute(
              path: '/subscription',
              builder: (
                  context,
                  state,
                  ) {
                return const SubscriptionScreen();
              },
            ),

            // ------------------------------------------------------
            // CONTACT
            // ------------------------------------------------------

            GoRoute(
              path: '/contact-us',
              builder: (
                  context,
                  state,
                  ) {
                return const ContactUsScreen();
              },
            ),
          ],
        ),
      ],

      // ============================================================
      // ERROR
      // ============================================================

      errorBuilder: (
          context,
          state,
          ) {
        return const ScanAuraNotFoundScreen();
      },
    );
  }
}