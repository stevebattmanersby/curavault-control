import 'package:curavault_admin/admin/pages/admin_shell.dart';
import 'package:curavault_admin/admin/pages/ai_usage_page.dart';
import 'package:curavault_admin/admin/pages/audit_logs_page.dart';
import 'package:curavault_admin/admin/pages/billing_page.dart';
import 'package:curavault_admin/admin/pages/approved_qa_grant_page.dart';
import 'package:curavault_admin/admin/state/approved_qa_grant_operation.dart';
import 'package:curavault_admin/admin/pages/compliance_page.dart';
import 'package:curavault_admin/admin/pages/dashboard_page.dart';
import 'package:curavault_admin/admin/pages/development_control_page.dart';
import 'package:curavault_admin/admin/pages/loading_page.dart';
import 'package:curavault_admin/admin/pages/login_page.dart';
import 'package:curavault_admin/admin/pages/mfa_page.dart';
import 'package:curavault_admin/admin/pages/plans_permissions_page.dart';
import 'package:curavault_admin/admin/pages/settings_page.dart';
import 'package:curavault_admin/admin/pages/security_checklist_page.dart';
import 'package:curavault_admin/admin/pages/storage_page.dart';
import 'package:curavault_admin/admin/pages/support_queue_page.dart';
import 'package:curavault_admin/admin/pages/support_session_detail_page.dart';
import 'package:curavault_admin/admin/pages/diagnostics_checker_page.dart';
import 'package:curavault_admin/admin/pages/system_health_page.dart';
import 'package:curavault_admin/admin/pages/website_cms_status_page.dart';
import 'package:curavault_admin/admin/pages/production_readiness_page.dart';
import 'package:curavault_admin/admin/pages/unauthorized_page.dart';
import 'package:curavault_admin/admin/pages/usage_analytics_page.dart';
import 'package:curavault_admin/admin/pages/users_page.dart';
import 'package:curavault_admin/admin/pages/user_detail_page.dart';
import 'package:curavault_admin/admin/pages/admin_test_page.dart';
import 'package:curavault_admin/admin/pages/admin_data_test_page.dart';
import 'package:curavault_admin/admin/pages/reset_password_page.dart';
import 'package:curavault_admin/admin/pages/set_password_page.dart';
import 'package:curavault_admin/admin/pages/supabase_connectivity_test_page.dart';
import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:curavault_admin/services/usage_event_service.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

class AppRouter {
  static GoRouter createRouter(AdminAuthStore auth) {
    final enableDevRoutes = kDebugMode;
    return GoRouter(
      initialLocation: AppRoutes.loading,
      refreshListenable: auth,
      observers: [UsageNavigationObserver()],
      redirect: (context, state) {
        // IMPORTANT: Supabase recovery links often include query/fragment params.
        // We must decide auth-free routes based on the matched path, not the full
        // URI string, otherwise GoRouter will incorrectly redirect reset links to
        // /login.
        final location = state.uri.toString();
        final matched = state.matchedLocation;
        // Use the parsed path for auth-free checks instead of matchedLocation.
        // In some web/share scenarios, matchedLocation can briefly be `/` or include
        // trailing slashes, which can incorrectly trigger auth redirects.
        final path = state.uri.path;

        void trace(String message) {
          if (!kDebugMode) return;
          debugPrint(
            '[router.redirect] matched=$matched location=$location '
            'bootstrapping=${auth.isBootstrapping} signedIn=${auth.isSignedIn} gate=${auth.gateState.name} authorized=${auth.isAuthorized} role=${auth.role} :: $message',
          );
        }

        bool isAuthFreePath(String p) {
          final normalized = p.endsWith('/') && p.length > 1
              ? p.substring(0, p.length - 1)
              : p;
          return normalized == AppRoutes.login ||
              normalized == AppRoutes.resetPassword ||
              normalized == AppRoutes.setPassword ||
              (enableDevRoutes &&
                  normalized == AppRoutes.supabaseConnectivityTest);
        }

        final isAuthFree = isAuthFreePath(path) || isAuthFreePath(matched);
        final isPasswordSetupPath = matched == AppRoutes.resetPassword ||
            matched == AppRoutes.setPassword ||
            path == AppRoutes.resetPassword ||
            path == AppRoutes.setPassword;

        // While bootstrapping, keep the user on the loading screen unless they're
        // on an explicitly auth-free route.
        if (auth.isBootstrapping) {
          final target = isAuthFree ? null : AppRoutes.loading;
          trace('bootstrapping => ${target ?? 'allow'}');
          return target;
        }

        // Once bootstrapping completes, never allow the app to remain on /loading.
        // Decide the next page deterministically based on auth + allow-list.
        if (matched == AppRoutes.loading) {
          final target = !auth.isSignedIn
              ? AppRoutes.login
              : (auth.isMfaRequired
                  ? AppRoutes.mfa
                  : !auth.isAuthorized
                      ? AppRoutes.unauthorized
                      : AppRoutes.dashboard);
          trace('leaving /loading => $target');
          return target;
        }

        if (!auth.isSignedIn) {
          // IMPORTANT: Auth-free routes must remain reachable when signed out.
          // This includes password setup/recovery and the dev connectivity test page.
          final target = isAuthFree ? null : AppRoutes.login;
          trace('signed out => ${target ?? 'allow'}');
          return target;
        }

        if (auth.isMfaRequired) {
          final target = matched == AppRoutes.mfa || isPasswordSetupPath
              ? null
              : AppRoutes.mfa;
          trace('MFA required => ${target ?? 'allow'}');
          return target;
        }

        if (!auth.isAuthorized) {
          // Signed in but not allow-listed / inactive / unknown role.
          // Still allow auth-free routes (e.g. dev connectivity test, password flows)
          // to be reachable even if the current session isn't allow-listed.
          final target = isAuthFree
              ? null
              : (matched == AppRoutes.unauthorized
                  ? null
                  : AppRoutes.unauthorized);
          trace('signed in but not authorized => ${target ?? 'allow'}');
          return target;
        }

        // Authorized admins should never land on login/loading/unauthorized.
        if (matched == AppRoutes.login ||
            matched == AppRoutes.loading ||
            matched == AppRoutes.mfa ||
            matched == AppRoutes.unauthorized) {
          trace('authorized but on auth gate page => ${AppRoutes.dashboard}');
          return AppRoutes.dashboard;
        }

        if (!enableDevRoutes &&
            (matched == AppRoutes.supabaseConnectivityTest ||
                matched == AppRoutes.adminTest ||
                matched == AppRoutes.adminDataTest)) {
          trace('dev route blocked in release => ${AppRoutes.unauthorized}');
          return AppRoutes.unauthorized;
        }

        // Dev-only route: keep reachable regardless of RBAC.
        if (enableDevRoutes && matched == AppRoutes.supabaseConnectivityTest) {
          trace('connectivity test => allow');
          return null;
        }

        // RBAC: route-level enforcement.
        final role = auth.role;
        if (role == null) {
          trace('authorized=true but role=null => ${AppRoutes.unauthorized}');
          return AppRoutes.unauthorized;
        }
        if (!AdminRbac.canAccessRoute(role, location)) {
          trace('RBAC deny => ${AppRoutes.unauthorized}');
          return AppRoutes.unauthorized;
        }

        trace('allow');
        return null;
      },
      routes: [
        GoRoute(
            path: AppRoutes.loading,
            name: 'loading',
            builder: (context, state) => const LoadingPage()),
        GoRoute(
            path: AppRoutes.login,
            name: 'login',
            builder: (context, state) => const LoginPage()),
        GoRoute(
            path: AppRoutes.mfa,
            name: 'mfa',
            builder: (context, state) => const MfaPage()),
        GoRoute(
            path: AppRoutes.resetPassword,
            name: 'resetPassword',
            builder: (context, state) => const ResetPasswordPage()),
        GoRoute(
            path: AppRoutes.setPassword,
            name: 'setPassword',
            builder: (context, state) => const SetPasswordPage()),
        GoRoute(
          path: AppRoutes.supabaseConnectivityTest,
          name: 'supabaseConnectivityTest',
          builder: (context, state) => enableDevRoutes
              ? const SupabaseConnectivityTestPage()
              : const UnauthorizedPage(),
        ),
        GoRoute(
            path: AppRoutes.unauthorized,
            name: 'unauthorized',
            builder: (context, state) => const UnauthorizedPage()),
        ShellRoute(
          builder: (context, state, child) =>
              AdminShell(currentLocation: state.uri.toString(), child: child),
          routes: [
            GoRoute(
                path: AppRoutes.dashboard,
                name: 'dashboard',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: DashboardPage())),
            GoRoute(
              path: AppRoutes.adminTest,
              name: 'adminTest',
              pageBuilder: (context, state) => NoTransitionPage(
                  child: enableDevRoutes
                      ? const AdminTestPage()
                      : const UnauthorizedPage()),
            ),
            GoRoute(
              path: AppRoutes.adminDataTest,
              name: 'adminDataTest',
              pageBuilder: (context, state) => NoTransitionPage(
                  child: enableDevRoutes
                      ? const AdminDataTestPage()
                      : const UnauthorizedPage()),
            ),
            GoRoute(
              path: AppRoutes.users,
              name: 'users',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: UsersPage()),
              routes: [
                GoRoute(
                  path: ':userId',
                  name: 'userDetail',
                  pageBuilder: (context, state) => NoTransitionPage(
                      child: UserDetailPage(
                          userId: state.pathParameters['userId'] ?? '')),
                ),
              ],
            ),
            GoRoute(
              path: AppRoutes.support,
              name: 'support',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: SupportQueuePage()),
              routes: [
                GoRoute(
                  path: 'diagnostics',
                  name: 'diagnostics',
                  pageBuilder: (context, state) {
                    final userId = state.uri.queryParameters['userId'];
                    return NoTransitionPage(
                        child: DiagnosticsCheckerPage(initialUserId: userId));
                  },
                ),
                GoRoute(
                  path: ':supportSessionId',
                  name: 'supportSessionDetail',
                  pageBuilder: (context, state) => NoTransitionPage(
                      child: SupportSessionDetailPage(
                          supportSessionId:
                              state.pathParameters['supportSessionId'] ?? '')),
                ),
              ],
            ),
            GoRoute(
                path: AppRoutes.plansPermissions,
                name: 'plansPermissions',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: PlansPermissionsPage())),
            GoRoute(
                path: AppRoutes.usageAnalytics,
                name: 'usageAnalytics',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: UsageAnalyticsPage())),
            GoRoute(
                path: AppRoutes.storage,
                name: 'storage',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: StoragePage())),
            GoRoute(
                path: AppRoutes.aiUsage,
                name: 'aiUsage',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: AiUsagePage())),
            GoRoute(
                path: AppRoutes.billing,
                name: 'billing',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: BillingPage())),
            if (ApprovedQaGrantOperation.localBuildAllowed)
              GoRoute(
                  path: '${AppRoutes.billing}/approved-qa-grant',
                  name: 'approvedQaGrant',
                  pageBuilder: (context, state) =>
                      const NoTransitionPage(child: ApprovedQaGrantPage())),
            GoRoute(
                path: AppRoutes.compliance,
                name: 'compliance',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: CompliancePage())),
            GoRoute(
                path: AppRoutes.systemHealth,
                name: 'systemHealth',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SystemHealthPage())),
            GoRoute(
                path: AppRoutes.developmentOverview,
                name: 'developmentOverview',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: DevelopmentControlPage(
                        section: DevelopmentSection.overview))),
            GoRoute(
                path: AppRoutes.developmentPrompts,
                name: 'developmentPrompts',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: DevelopmentControlPage(
                        section: DevelopmentSection.prompts))),
            GoRoute(
                path: AppRoutes.developmentReviews,
                name: 'developmentReviews',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: DevelopmentControlPage(
                        section: DevelopmentSection.reviews))),
            GoRoute(
                path: AppRoutes.developmentReleases,
                name: 'developmentReleases',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: DevelopmentControlPage(
                        section: DevelopmentSection.releases))),
            GoRoute(
                path: AppRoutes.developmentEvidence,
                name: 'developmentEvidence',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: DevelopmentEvidencePage())),
            GoRoute(
                path: AppRoutes.developmentRuns,
                name: 'developmentRuns',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: DevelopmentRunsPage()),
                routes: [
                  GoRoute(
                      path: ':runId',
                      name: 'developmentRunDetail',
                      pageBuilder: (context, state) => NoTransitionPage(
                          child: DevelopmentRunDetailPage(
                              runId: state.pathParameters['runId'] ?? ''))),
                ]),
            GoRoute(
                path: AppRoutes.developmentTasks,
                name: 'developmentTasks',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: DevelopmentControlPage(
                        section: DevelopmentSection.tasks)),
                routes: [
                  GoRoute(
                      path: ':taskId',
                      name: 'developmentTaskDetail',
                      pageBuilder: (context, state) => NoTransitionPage(
                          child: DevelopmentTaskDetailPage(
                              taskId: state.pathParameters['taskId'] ?? ''))),
                ]),
            GoRoute(
                path: AppRoutes.websiteStatus,
                name: 'websiteStatus',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: WebsiteCmsStatusPage(
                        section: WebsiteCmsSection.status))),
            GoRoute(
                path: AppRoutes.websitePages,
                name: 'websitePages',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: WebsiteCmsStatusPage(
                        section: WebsiteCmsSection.pages))),
            GoRoute(
                path: AppRoutes.websiteBlog,
                name: 'websiteBlog',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child:
                        WebsiteCmsStatusPage(section: WebsiteCmsSection.blog))),
            GoRoute(
                path: AppRoutes.websiteSeo,
                name: 'websiteSeo',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child:
                        WebsiteCmsStatusPage(section: WebsiteCmsSection.seo))),
            GoRoute(
                path: AppRoutes.websitePricing,
                name: 'websitePricing',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: WebsiteCmsStatusPage(
                        section: WebsiteCmsSection.pricing))),
            GoRoute(
                path: AppRoutes.websiteFaqs,
                name: 'websiteFaqs',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child:
                        WebsiteCmsStatusPage(section: WebsiteCmsSection.faqs))),
            GoRoute(
                path: AppRoutes.websiteTestimonials,
                name: 'websiteTestimonials',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: WebsiteCmsStatusPage(
                        section: WebsiteCmsSection.testimonials))),
            GoRoute(
                path: AppRoutes.websiteCampaigns,
                name: 'websiteCampaigns',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: WebsiteCmsStatusPage(
                        section: WebsiteCmsSection.campaigns))),
            GoRoute(
                path: AppRoutes.websiteAssets,
                name: 'websiteAssets',
                pageBuilder: (context, state) => const NoTransitionPage(
                    child: WebsiteCmsStatusPage(
                        section: WebsiteCmsSection.assets))),
            GoRoute(
                path: AppRoutes.productionReadiness,
                name: 'productionReadiness',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: ProductionReadinessPage())),
            GoRoute(
                path: AppRoutes.auditLogs,
                name: 'auditLogs',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: AuditLogsPage())),
            GoRoute(
                path: AppRoutes.securityChecklist,
                name: 'securityChecklist',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SecurityChecklistPage())),
            GoRoute(
                path: AppRoutes.settings,
                name: 'settings',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SettingsPage())),
          ],
        ),
        GoRoute(path: '/', redirect: (_, __) => AppRoutes.dashboard),
      ],
    );
  }
}

class AppRoutes {
  static const String loading = '/loading';
  static const String login = '/login';
  static const String mfa = '/mfa';
  static const String resetPassword = '/reset-password';
  static const String setPassword = '/set-password';
  static const String supabaseConnectivityTest = '/supabase-connectivity-test';
  static const String unauthorized = '/unauthorized';
  static const String dashboard = '/dashboard';
  static const String adminTest = '/admin-test';
  static const String adminDataTest = '/admin-data-test';
  static const String users = '/users';
  static const String support = '/support';
  static const String plansPermissions = '/plans-permissions';
  static const String usageAnalytics = '/usage-analytics';
  static const String storage = '/storage';
  static const String aiUsage = '/ai-usage';
  static const String billing = '/billing';
  static const String compliance = '/compliance';
  static const String systemHealth = '/system-health';
  static const String developmentOverview = '/development';
  static const String developmentTasks = '/development/tasks';
  static const String developmentPrompts = '/development/prompts';
  static const String developmentReviews = '/development/reviews';
  static const String developmentReleases = '/development/releases';
  static const String developmentEvidence = '/development/evidence';
  static const String developmentRuns = '/development/runs';
  static const String websiteStatus = '/website/status';
  static const String websitePages = '/website/pages';
  static const String websiteBlog = '/website/blog';
  static const String websiteSeo = '/website/seo';
  static const String websitePricing = '/website/pricing';
  static const String websiteFaqs = '/website/faqs';
  static const String websiteTestimonials = '/website/testimonials';
  static const String websiteCampaigns = '/website/campaigns';
  static const String websiteAssets = '/website/assets';
  static const String productionReadiness = '/production-readiness';
  static const String auditLogs = '/audit-logs';
  static const String securityChecklist = '/security-checklist';
  static const String settings = '/settings';
}
