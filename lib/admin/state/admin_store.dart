import 'dart:async';

import 'package:curavault_admin/admin/data/admin_repository.dart';
import 'package:curavault_admin/admin/data/data_source_status.dart';
import 'package:curavault_admin/admin/data/mock_admin_repository.dart';
import 'package:curavault_admin/admin/data/supabase/supabase_admin_repository.dart';
import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/data/models/cms_models.dart';
import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/utils/formatters.dart';
import 'package:flutter/foundation.dart';

class AdminStore extends ChangeNotifier {
  AdminStore({required AdminAuthStore auth, AdminRepository? repository})
      : _auth = auth,
        _repository = repository ?? _buildRepository() {
    _auth.addListener(_onAuthChanged);
    if (_auth.isAuthorized) {
      scheduleMicrotask(_startBootstrapIfReady);
    }
  }

  static const bool _allowMockRepository = bool.fromEnvironment(
    'CURAVAULT_ALLOW_MOCK_FALLBACK',
    defaultValue: false,
  );

  static AdminRepository _buildRepository() {
    // Default to real Supabase data in every environment. Mock data is only for
    // explicitly opted-in demo/test builds.
    if (!kReleaseMode && _allowMockRepository) return MockAdminRepository();
    return SupabaseAdminRepository();
  }

  final AdminAuthStore _auth;

  final AdminRepository _repository;

  final Map<AdminDataSourceKey, AdminDataSourceStatus> _dataSources =
      <AdminDataSourceKey, AdminDataSourceStatus>{
    AdminDataSourceKey.dashboard:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.users:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.auditLogs:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.support:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.plansPermissions:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.usageAnalytics:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.storage:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.aiUsage:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.billing:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.compliance:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.systemHealth:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
    AdminDataSourceKey.websiteCms:
        const AdminDataSourceStatus(kind: AdminDataSourceKind.live),
  };

  AdminDataSourceStatus dataSource(AdminDataSourceKey key) =>
      _dataSources[key] ??
      const AdminDataSourceStatus(kind: AdminDataSourceKind.live);

  void _setDataSource(AdminDataSourceKey key, AdminDataSourceStatus status) {
    _dataSources[key] = status;
  }

  void _syncDataSourceFromRepository(AdminDataSourceKey key) {
    final repo = _repository;
    if (repo is SupabaseAdminRepository) {
      _setDataSource(key, repo.getSource(key));
      return;
    }
    if (repo is MockAdminRepository) {
      if (kReleaseMode) {
        _setDataSource(
            key,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            key,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.mock,
                message: 'Using mock repository (debug only).'));
      }
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    // When an admin becomes authorized, load data.
    _startBootstrapIfReady();

    // On sign out, clear sensitive state.
    if (!_auth.isSignedIn) {
      _currentAdmin = null;
      _users = const [];
      _userSummaryLoad = const AdminDataLoadStatus();
      _supportSessions = const [];
      _supportSummary = null;
      _auditLogs = const [];
      _auditSummary = null;
      _dashboard = null;
      _dashboardLoad = const AdminDataLoadStatus();
      _usageAnalytics = null;
      _usageEventsLoad = const AdminDataLoadStatus();
      _storage = null;
      _aiUsage = null;
      _billing = null;
      _billingLoad = const AdminDataLoadStatus();
      _compliance = null;
      _systemHealth = null;
      _securityChecklist = null;
      _securityChecklistFailure = null;
      _websiteCms = null;
      _marketingCms = null;

      for (final k in _dataSources.keys) {
        _dataSources[k] =
            const AdminDataSourceStatus(kind: AdminDataSourceKind.live);
      }
      notifyListeners();
    }
  }

  void _startBootstrapIfReady() {
    if (_auth.isAuthorized && !_isLoading && _currentAdmin == null) {
      unawaited(bootstrap());
    }
  }

  // --- Data source load/status tracking (used by Dashboard “Data source status”) ---
  AdminDataLoadStatus _dashboardLoad = const AdminDataLoadStatus();
  AdminDataLoadStatus get dashboardLoad => _dashboardLoad;

  AdminDataLoadStatus _userSummaryLoad = const AdminDataLoadStatus();
  AdminDataLoadStatus get userSummaryLoad => _userSummaryLoad;

  AdminDataLoadStatus _usageEventsLoad = const AdminDataLoadStatus();
  AdminDataLoadStatus get usageEventsLoad => _usageEventsLoad;

  AdminDataLoadStatus _billingLoad = const AdminDataLoadStatus();
  AdminDataLoadStatus get billingLoad => _billingLoad;

  AdminUser? _currentAdmin;
  AdminUser? get currentAdmin => _currentAdmin;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String _userSearch = '';
  String get userQuery => _userSearch;

  UserListFilters _userFilters = const UserListFilters();
  UserListFilters get userFilters => _userFilters;

  List<UserAccountSummary> _users = const [];
  List<UserAccountSummary> get users => _users;

  List<AuditLogEntry> _auditLogs = const [];
  List<AuditLogEntry> get auditLogs => _auditLogs;

  AuditSummarySnapshot? _auditSummary;
  AuditSummarySnapshot? get auditSummary => _auditSummary;

  AuditLogQuery _auditLogQuery = const AuditLogQuery();
  AuditLogQuery get auditLogQuery => _auditLogQuery;
  AuditLogQuery? _loadedAuditLogQuery;
  bool get auditLogsMatchQuery =>
      identical(_loadedAuditLogQuery, _auditLogQuery);

  bool _isAuditLogsLoading = false;
  bool get isAuditLogsLoading => _isAuditLogsLoading;

  String _supportSearch = '';
  String get supportQuery => _supportSearch;

  SupportQueueFilters _supportFilters = const SupportQueueFilters();
  SupportQueueFilters get supportFilters => _supportFilters;

  List<SupportSessionSummary> _supportSessions = const [];
  List<SupportSessionSummary> get supportSessions => _supportSessions;

  SupportSummarySnapshot? _supportSummary;
  SupportSummarySnapshot? get supportSummary => _supportSummary;

  // Plans & permissions
  List<PlanOverviewRow> _plansOverview = const [];
  List<PlanOverviewRow> get plansOverview => _plansOverview;

  List<FeatureFlagDefinition> _featureFlags = const [];
  List<FeatureFlagDefinition> get featureFlags => _featureFlags;

  List<LimitOverrideRow> _limitOverrides = const [];
  List<LimitOverrideRow> get limitOverrides => _limitOverrides;

  DashboardQuery _dashboardQuery =
      const DashboardQuery(range: AdminDateRangePreset.days30);
  DashboardQuery get dashboardQuery => _dashboardQuery;

  DashboardSnapshot? _dashboard;
  DashboardSnapshot? get dashboard => _dashboard;

  bool _isDashboardLoading = false;
  bool get isDashboardLoading => _isDashboardLoading;

  // Usage analytics
  UsageAnalyticsQuery _usageAnalyticsQuery =
      const UsageAnalyticsQuery(range: AdminDateRangePreset.days30);
  UsageAnalyticsQuery get usageAnalyticsQuery => _usageAnalyticsQuery;

  UsageAnalyticsSnapshot? _usageAnalytics;
  UsageAnalyticsSnapshot? get usageAnalytics => _usageAnalytics;

  bool _isUsageAnalyticsLoading = false;
  bool get isUsageAnalyticsLoading => _isUsageAnalyticsLoading;

  // Storage
  StorageQuery _storageQuery =
      const StorageQuery(range: AdminDateRangePreset.days30);
  StorageQuery get storageQuery => _storageQuery;

  StorageSnapshot? _storage;
  StorageSnapshot? get storage => _storage;

  bool _isStorageLoading = false;
  bool get isStorageLoading => _isStorageLoading;

  // AI usage
  AiUsageQuery _aiUsageQuery =
      const AiUsageQuery(range: AdminDateRangePreset.days30);
  AiUsageQuery get aiUsageQuery => _aiUsageQuery;

  AiUsageSnapshot? _aiUsage;
  AiUsageSnapshot? get aiUsage => _aiUsage;

  bool _isAiUsageLoading = false;
  bool get isAiUsageLoading => _isAiUsageLoading;

  // Billing
  BillingQuery _billingQuery =
      const BillingQuery(range: AdminDateRangePreset.days30);
  BillingQuery get billingQuery => _billingQuery;

  // Website / CMS status
  WebsiteCmsStatusSnapshot? _websiteCms;
  WebsiteCmsStatusSnapshot? get websiteCms => _websiteCms;

  MarketingCmsSnapshot? _marketingCms;
  MarketingCmsSnapshot? get marketingCms => _marketingCms;

  bool _isWebsiteCmsLoading = false;
  bool get isWebsiteCmsLoading => _isWebsiteCmsLoading;

  BillingSnapshot? _billing;
  BillingSnapshot? get billing => _billing;

  bool _isBillingLoading = false;
  bool get isBillingLoading => _isBillingLoading;

  // Compliance
  ComplianceQuery _complianceQuery =
      const ComplianceQuery(range: AdminDateRangePreset.days30);
  ComplianceQuery get complianceQuery => _complianceQuery;

  ComplianceSnapshot? _compliance;
  ComplianceSnapshot? get compliance => _compliance;

  bool _isComplianceLoading = false;
  bool get isComplianceLoading => _isComplianceLoading;

  // System health
  SystemHealthQuery _systemHealthQuery =
      const SystemHealthQuery(range: AdminDateRangePreset.days30);
  SystemHealthQuery get systemHealthQuery => _systemHealthQuery;

  SystemHealthSnapshot? _systemHealth;
  SystemHealthSnapshot? get systemHealth => _systemHealth;

  bool _isSystemHealthLoading = false;
  bool get isSystemHealthLoading => _isSystemHealthLoading;

  // Security checklist
  SecurityChecklistSnapshot? _securityChecklist;
  SecurityChecklistSnapshot? get securityChecklist => _securityChecklist;
  AdminDataSourceKind? _securityChecklistFailure;
  AdminDataSourceKind? get securityChecklistFailure =>
      _securityChecklistFailure;

  bool _isSecurityChecklistLoading = false;
  bool get isSecurityChecklistLoading => _isSecurityChecklistLoading;

  Future<void> bootstrap() async {
    // Never load admin data unless auth gate is satisfied.
    if (!_auth.isAuthorized) return;
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();
    try {
      try {
        _currentAdmin = await _repository.getCurrentAdmin();
      } catch (e) {
        final message = formatAdminSafeError(e);
        _dashboardLoad = _dashboardLoad.markFailure(
          queryName: 'admin bootstrap',
          error: message,
        );
        _userSummaryLoad = _userSummaryLoad.markFailure(
          queryName: 'admin bootstrap',
          error: message,
        );
        _usageEventsLoad = _usageEventsLoad.markFailure(
          queryName: 'admin bootstrap',
          error: message,
        );
        _billingLoad = _billingLoad.markFailure(
          queryName: 'admin bootstrap',
          error: message,
        );
        _setDataSource(
          AdminDataSourceKey.dashboard,
          AdminDataSourceStatus(
            kind: AdminDataSourceKind.error,
            message: message,
          ),
        );
        debugPrint('AdminStore.bootstrap getCurrentAdmin failed: $e');
        return;
      }
      await Future.wait([
        refreshUsers(),
        refreshSupportQueue(),
        refreshAuditLogs(),
        refreshDashboard(),
        refreshPlansOverview(),
        refreshUsageAnalytics(),
        refreshStorage(),
        refreshAiUsage(),
        refreshBilling(),
        refreshCompliance(),
        refreshSystemHealth(),
        refreshWebsiteCmsStatus(),
        refreshSecurityChecklist(),
      ]);
    } catch (e) {
      debugPrint('AdminStore.bootstrap failed: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshSecurityChecklist() async {
    if (_isSecurityChecklistLoading) return;
    _isSecurityChecklistLoading = true;
    notifyListeners();
    try {
      _securityChecklist = await _repository.getSecurityChecklistSnapshot();
      _securityChecklistFailure = null;
    } on AdminNotInstrumentedException {
      _securityChecklist = null;
      _securityChecklistFailure = AdminDataSourceKind.notInstrumented;
    } catch (_) {
      _securityChecklist = null;
      _securityChecklistFailure = AdminDataSourceKind.error;
    } finally {
      _isSecurityChecklistLoading = false;
      notifyListeners();
    }
  }

  Future<void> setSystemHealthQuery(SystemHealthQuery query) async {
    _systemHealthQuery = query;
    notifyListeners();
    await refreshSystemHealth();
  }

  Future<void> refreshSystemHealth() async {
    if (_isSystemHealthLoading) return;
    _isSystemHealthLoading = true;
    notifyListeners();
    try {
      _systemHealth =
          await _repository.getSystemHealthSnapshot(query: _systemHealthQuery);
      _syncDataSourceFromRepository(AdminDataSourceKey.systemHealth);
    } catch (e) {
      debugPrint('AdminStore.refreshSystemHealth failed: $e');
      if (e is AdminNotInstrumentedException) {
        _systemHealth = null;
        _setDataSource(
            AdminDataSourceKey.systemHealth,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.systemHealth,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
    } finally {
      _isSystemHealthLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshWebsiteCmsStatus() async {
    if (_isWebsiteCmsLoading) return;
    _isWebsiteCmsLoading = true;
    notifyListeners();
    try {
      _websiteCms = await _repository.getWebsiteCmsStatus();
      _marketingCms = await _repository.getMarketingCmsSnapshot();
      _syncDataSourceFromRepository(AdminDataSourceKey.websiteCms);
    } catch (e) {
      debugPrint('AdminStore.refreshWebsiteCmsStatus failed: $e');
      if (e is AdminNotInstrumentedException) {
        _websiteCms = null;
        _marketingCms = null;
        _setDataSource(
            AdminDataSourceKey.websiteCms,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.websiteCms,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
    } finally {
      _isWebsiteCmsLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveMarketingPage(MarketingPageDraft draft) async {
    await _repository.saveMarketingPage(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> saveMarketingSection(MarketingSectionDraft draft) async {
    await _repository.saveMarketingSection(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> saveMarketingBlogPost(MarketingBlogPostDraft draft) async {
    await _repository.saveMarketingBlogPost(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> saveMarketingSeoSettings(MarketingSeoSettingsDraft draft) async {
    await _repository.saveMarketingSeoSettings(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> saveMarketingPricingPlan(MarketingPricingPlanDraft draft) async {
    await _repository.saveMarketingPricingPlan(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> saveMarketingFaq(MarketingFaqDraft draft) async {
    await _repository.saveMarketingFaq(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> saveMarketingTestimonial(MarketingTestimonialDraft draft) async {
    await _repository.saveMarketingTestimonial(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> saveMarketingCampaign(MarketingCampaignDraft draft) async {
    await _repository.saveMarketingCampaign(draft: draft);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> updateMarketingContentStatus(
      {required String resourceType,
      required String resourceId,
      required MarketingContentStatus status}) async {
    await _repository.updateMarketingContentStatus(
        resourceType: resourceType, resourceId: resourceId, status: status);
    await refreshWebsiteCmsStatus();
    await refreshAuditLogs();
  }

  Future<void> setComplianceQuery(ComplianceQuery query) async {
    _complianceQuery = query;
    notifyListeners();
    await refreshCompliance();
  }

  Future<void> refreshCompliance() async {
    if (_isComplianceLoading) return;
    _isComplianceLoading = true;
    notifyListeners();
    try {
      _compliance =
          await _repository.getComplianceSnapshot(query: _complianceQuery);
      _syncDataSourceFromRepository(AdminDataSourceKey.compliance);
    } catch (e) {
      debugPrint('AdminStore.refreshCompliance failed: $e');
      if (e is AdminNotInstrumentedException) {
        _compliance = null;
        _setDataSource(
            AdminDataSourceKey.compliance,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.compliance,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
    } finally {
      _isComplianceLoading = false;
      notifyListeners();
    }
  }

  Future<void> performComplianceAction(ComplianceActionRequest request) async {
    try {
      await _repository.performComplianceAction(request: request);
      await refreshAuditLogs();
      await refreshCompliance();
    } catch (e) {
      debugPrint('AdminStore.performComplianceAction failed: $e');
      rethrow;
    }
  }

  Future<void> setBillingQuery(BillingQuery query) async {
    _billingQuery = query;
    notifyListeners();
    await refreshBilling();
  }

  Future<void> refreshBilling() async {
    if (_isBillingLoading) return;
    _isBillingLoading = true;
    _billingLoad = _billingLoad.markAttempted();
    notifyListeners();
    try {
      _billing = await _repository.getBillingSnapshot(query: _billingQuery);
      _billingLoad = _billingLoad.markSuccess();
      _syncDataSourceFromRepository(AdminDataSourceKey.billing);
    } catch (e) {
      debugPrint('AdminStore.refreshBilling failed: $e');
      if (e is AdminNotInstrumentedException) {
        _billing = null;
        _setDataSource(
            AdminDataSourceKey.billing,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
        _billingLoad = _billingLoad.markFailure(
            queryName: 'admin_get_billing_summary', error: e.message);
      } else {
        _setDataSource(
            AdminDataSourceKey.billing,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
        _billingLoad = _billingLoad.markFailure(
            queryName: 'admin_get_billing_summary',
            error: formatAdminSafeError(e));
      }
    } finally {
      _isBillingLoading = false;
      notifyListeners();
    }
  }

  Future<void> setAiUsageQuery(AiUsageQuery query) async {
    _aiUsageQuery = query;
    notifyListeners();
    await refreshAiUsage();
  }

  Future<void> refreshAiUsage() async {
    if (_isAiUsageLoading) return;
    _isAiUsageLoading = true;
    notifyListeners();
    try {
      _aiUsage = await _repository.getAiUsageSnapshot(query: _aiUsageQuery);
      _syncDataSourceFromRepository(AdminDataSourceKey.aiUsage);
    } catch (e) {
      debugPrint('AdminStore.refreshAiUsage failed: $e');
      if (e is AdminNotInstrumentedException) {
        _aiUsage = null;
        _setDataSource(
            AdminDataSourceKey.aiUsage,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.aiUsage,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
    } finally {
      _isAiUsageLoading = false;
      notifyListeners();
    }
  }

  Future<void> setUserQuery(String query) async {
    _userSearch = query;
    notifyListeners();
    await refreshUsers();
  }

  Future<void> setUserFilters(UserListFilters filters) async {
    _userFilters = filters;
    notifyListeners();
    await refreshUsers();
  }

  Future<void> refreshUsers() async {
    _userSummaryLoad = _userSummaryLoad.markAttempted();
    try {
      _users = await _repository.listUsers(
          query: UserListQuery(search: _userSearch, filters: _userFilters),
          limit: 50);
      _userSummaryLoad = _userSummaryLoad.markSuccess();
      _syncDataSourceFromRepository(AdminDataSourceKey.users);
      notifyListeners();
    } catch (e, st) {
      debugPrint('AdminStore.refreshUsers failed: $e');
      if (kDebugMode) debugPrintStack(stackTrace: st);
      if (e is AdminNotInstrumentedException) {
        _users = const [];
        _setDataSource(
            AdminDataSourceKey.users,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
        _userSummaryLoad = _userSummaryLoad.markFailure(
            queryName: 'users_list', error: e.message);
      } else {
        _setDataSource(
            AdminDataSourceKey.users,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
        _userSummaryLoad = _userSummaryLoad.markFailure(
            queryName: 'users_list', error: formatAdminSafeError(e));
      }
      notifyListeners();
    }
  }

  Future<UserAccountDetail?> getUserDetail(String userId) async {
    try {
      final detail = await _repository.getUserDetail(userId: userId);

      final actorId = _currentAdmin?.id;
      if (actorId != null && actorId.isNotEmpty) {
        await _repository.createAuditLog(
          entry: AdminAuditLogCreate(
            adminUserId: actorId,
            targetUserId: userId,
            actionType: 'user_viewed',
            newValue: const {'view': 'user_detail'},
            result: 'success',
          ),
        );
      }

      return detail;
    } catch (e) {
      debugPrint('AdminStore.getUserDetail failed: $e');
      return null;
    }
  }

  Future<void> performUserAdminAction(AdminActionRequest request) async {
    try {
      await _repository.performUserAdminAction(request: request);
      await refreshAuditLogs();
    } catch (e) {
      debugPrint('AdminStore.performUserAdminAction failed: $e');
      rethrow;
    }
  }

  Future<void> refreshAuditLogs() async {
    if (_isAuditLogsLoading) return;
    final query = _auditLogQuery;
    _isAuditLogsLoading = true;
    notifyListeners();
    try {
      _auditLogs = await _repository.listAuditLogs(query: query, limit: 80);
      _auditSummary = await _repository.getAuditSummary();
      _loadedAuditLogQuery = query;
      _syncDataSourceFromRepository(AdminDataSourceKey.auditLogs);
    } catch (e) {
      _loadedAuditLogQuery = null;
      debugPrint('AdminStore.refreshAuditLogs failed: $e');
      if (e is AdminNotInstrumentedException) {
        _auditLogs = const [];
        _auditSummary = null;
        _setDataSource(
            AdminDataSourceKey.auditLogs,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.auditLogs,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
    } finally {
      _isAuditLogsLoading = false;
      notifyListeners();
    }
  }

  Future<void> setAuditLogQuery(AuditLogQuery query) async {
    _auditLogQuery = query;
    notifyListeners();
    await refreshAuditLogs();
  }

  Future<void> setDashboardQuery(DashboardQuery query) async {
    _dashboardQuery = query;
    notifyListeners();
    await refreshDashboard();
  }

  Future<void> refreshDashboard() async {
    if (_isDashboardLoading) return;
    _isDashboardLoading = true;
    _dashboardLoad = _dashboardLoad.markAttempted();
    notifyListeners();
    try {
      _dashboard =
          await _repository.getDashboardSnapshot(query: _dashboardQuery);
      _dashboardLoad = _dashboardLoad.markSuccess();
      _syncDataSourceFromRepository(AdminDataSourceKey.dashboard);
    } catch (e, st) {
      debugPrint('AdminStore.refreshDashboard failed: $e');
      if (kDebugMode) debugPrintStack(stackTrace: st);
      if (e is AdminNotInstrumentedException) {
        _dashboard = null;
        _setDataSource(
            AdminDataSourceKey.dashboard,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
        _dashboardLoad = _dashboardLoad.markFailure(
            queryName: 'admin_get_dashboard_metrics', error: e.message);
      } else {
        _setDataSource(
            AdminDataSourceKey.dashboard,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
        _dashboardLoad = _dashboardLoad.markFailure(
            queryName: 'admin_get_dashboard_metrics',
            error: formatAdminSafeError(e));
      }
    } finally {
      _isDashboardLoading = false;
      notifyListeners();
    }
  }

  Future<void> setUsageAnalyticsQuery(UsageAnalyticsQuery query) async {
    _usageAnalyticsQuery = query;
    notifyListeners();
    await refreshUsageAnalytics();
  }

  Future<void> refreshUsageAnalytics() async {
    if (_isUsageAnalyticsLoading) return;
    _isUsageAnalyticsLoading = true;
    _usageEventsLoad = _usageEventsLoad.markAttempted();
    notifyListeners();
    try {
      _usageAnalytics = await _repository.getUsageAnalyticsSnapshot(
          query: _usageAnalyticsQuery);
      _usageEventsLoad = _usageEventsLoad.markSuccess();
      _syncDataSourceFromRepository(AdminDataSourceKey.usageAnalytics);
    } catch (e, st) {
      debugPrint('AdminStore.refreshUsageAnalytics failed: $e');
      if (kDebugMode) debugPrintStack(stackTrace: st);
      if (e is AdminNotInstrumentedException) {
        _usageAnalytics = null;
        _setDataSource(
            AdminDataSourceKey.usageAnalytics,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
        _usageEventsLoad = _usageEventsLoad.markFailure(
            queryName: 'admin_get_usage_events_summary', error: e.message);
      } else {
        _setDataSource(
            AdminDataSourceKey.usageAnalytics,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
        _usageEventsLoad = _usageEventsLoad.markFailure(
            queryName: 'admin_get_usage_events_summary',
            error: formatAdminSafeError(e));
      }
    } finally {
      _isUsageAnalyticsLoading = false;
      notifyListeners();
    }
  }

  Future<void> setStorageQuery(StorageQuery query) async {
    _storageQuery = query;
    notifyListeners();
    await refreshStorage();
  }

  Future<void> refreshStorage() async {
    if (_isStorageLoading) return;
    _isStorageLoading = true;
    notifyListeners();
    try {
      _storage = await _repository.getStorageSnapshot(query: _storageQuery);
      _syncDataSourceFromRepository(AdminDataSourceKey.storage);
    } catch (e, st) {
      debugPrint('AdminStore.refreshStorage failed: $e');
      if (kDebugMode) debugPrintStack(stackTrace: st);
      if (e is AdminNotInstrumentedException) {
        _storage = null;
        _setDataSource(
            AdminDataSourceKey.storage,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.storage,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
    } finally {
      _isStorageLoading = false;
      notifyListeners();
    }
  }

  Future<void> setSupportQuery(String query) async {
    _supportSearch = query;
    notifyListeners();
    await refreshSupportQueue();
  }

  Future<void> setSupportFilters(SupportQueueFilters filters) async {
    _supportFilters = filters;
    notifyListeners();
    await refreshSupportQueue();
  }

  Future<void> refreshSupportQueue() async {
    try {
      _supportSessions = await _repository.listSupportSessions(
          query: SupportQueueQuery(
              search: _supportSearch, filters: _supportFilters),
          limit: 60);
      _supportSummary = await _repository.getSupportSummary();
      _syncDataSourceFromRepository(AdminDataSourceKey.support);
      notifyListeners();
    } catch (e) {
      debugPrint('AdminStore.refreshSupportQueue failed: $e');
      if (e is AdminNotInstrumentedException) {
        _supportSessions = const [];
        _supportSummary = null;
        _setDataSource(
            AdminDataSourceKey.support,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.support,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
      notifyListeners();
    }
  }

  Future<SupportSessionDetail?> getSupportSessionDetail(
      String supportSessionId) async {
    try {
      final detail = await _repository.getSupportSessionDetail(
          supportSessionId: supportSessionId);

      final actorId = _currentAdmin?.id;
      if (actorId != null && actorId.isNotEmpty) {
        await _repository.createAuditLog(
          entry: AdminAuditLogCreate(
            adminUserId: actorId,
            targetUserId: detail.userId,
            actionType: 'support_session_opened',
            newValue: {'support_session_id': supportSessionId},
            result: 'success',
          ),
        );
      }

      return detail;
    } catch (e) {
      debugPrint('AdminStore.getSupportSessionDetail failed: $e');
      return null;
    }
  }

  Future<DiagnosticsReport?> runDiagnostics(String userId) async {
    try {
      return await _repository.runDiagnostics(userId: userId);
    } catch (e) {
      debugPrint('AdminStore.runDiagnostics failed: $e');
      return null;
    }
  }

  Future<void> performSupportAction(SupportActionRequest request) async {
    try {
      await _repository.performSupportAction(request: request);
      await refreshAuditLogs();
      await refreshSupportQueue();
    } catch (e) {
      debugPrint('AdminStore.performSupportAction failed: $e');
      rethrow;
    }
  }

  Future<void> refreshPlansOverview() async {
    try {
      _plansOverview = await _repository.listPlansOverview(limit: 50);
      _syncDataSourceFromRepository(AdminDataSourceKey.plansPermissions);
      notifyListeners();
    } catch (e) {
      debugPrint('AdminStore.refreshPlansOverview failed: $e');
      if (e is AdminNotInstrumentedException) {
        _plansOverview = const [];
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
      notifyListeners();
    }
  }

  Future<UserEntitlements?> getUserEntitlements(String userId) async {
    try {
      final res = await _repository.getUserEntitlements(userId: userId);
      _syncDataSourceFromRepository(AdminDataSourceKey.plansPermissions);
      return res;
    } catch (e) {
      debugPrint('AdminStore.getUserEntitlements failed: $e');
      if (e is AdminNotInstrumentedException) {
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
      return null;
    }
  }

  Future<void> refreshFeatureFlags() async {
    try {
      _featureFlags = await _repository.listFeatureFlags(limit: 50);
      _syncDataSourceFromRepository(AdminDataSourceKey.plansPermissions);
      notifyListeners();
    } catch (e) {
      debugPrint('AdminStore.refreshFeatureFlags failed: $e');
      if (e is AdminNotInstrumentedException) {
        _featureFlags = const [];
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
      notifyListeners();
    }
  }

  Future<void> refreshLimitOverrides() async {
    try {
      _limitOverrides = await _repository.listLimitOverrides(limit: 100);
      _syncDataSourceFromRepository(AdminDataSourceKey.plansPermissions);
      notifyListeners();
    } catch (e) {
      debugPrint('AdminStore.refreshLimitOverrides failed: $e');
      if (e is AdminNotInstrumentedException) {
        _limitOverrides = const [];
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            const AdminDataSourceStatus(
                kind: AdminDataSourceKind.notInstrumented,
                message: 'This data source is not instrumented yet.'));
      } else {
        _setDataSource(
            AdminDataSourceKey.plansPermissions,
            AdminDataSourceStatus(
                kind: AdminDataSourceKind.error,
                message: formatAdminSafeError(e)));
      }
      notifyListeners();
    }
  }
}

@immutable
class AdminDataLoadStatus {
  const AdminDataLoadStatus(
      {this.attempted = false,
      this.loaded = false,
      this.queryName,
      this.error});

  final bool attempted;
  final bool loaded;
  final String? queryName;
  final String? error;

  bool get isOk => loaded && error == null;
  bool get hasError => attempted && error != null;

  AdminDataLoadStatus markAttempted() => AdminDataLoadStatus(
      attempted: true, loaded: loaded, queryName: queryName, error: error);

  AdminDataLoadStatus markSuccess() =>
      const AdminDataLoadStatus(attempted: true, loaded: true);

  AdminDataLoadStatus markFailure(
          {required String queryName, required String error}) =>
      AdminDataLoadStatus(
          attempted: true, loaded: false, queryName: queryName, error: error);
}
