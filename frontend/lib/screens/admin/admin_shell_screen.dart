import 'package:flutter/material.dart';

import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import '../../services/theme_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive_layout.dart';
import 'admin_ar_studio_tab.dart';
import 'admin_cities_tab.dart';
import 'admin_logs_tab.dart';
import 'admin_map_tab.dart';
import 'admin_places_tab.dart';
import 'admin_users_tab.dart';

class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({
    super.key,
    required this.session,
    required this.onLogout,
    required this.onBackToMenu,
  });

  final AuthSession session;
  final VoidCallback onLogout;
  final VoidCallback onBackToMenu;

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  late final AdminApiService _apiService;

  int _selectedIndex = 0;
  String? _initialPlaceStatusFilter;
  String? _arStudioPlaceId;

  bool _isLoadingSummary = true;
  String? _summaryError;
  List<AdminPlaceItem> _places = const [];
  List<AdminUserItem> _users = const [];
  List<CityItem> _cities = const [];

  @override
  void initState() {
    super.initState();
    _apiService = AdminApiService(token: widget.session.token);
    _loadAllData();
  }

  @override
  void dispose() {
    _apiService.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoadingSummary = true;
      _summaryError = null;
    });

    try {
      final results = await Future.wait<dynamic>([
        _apiService.fetchSubmissions(),
        _apiService.fetchUsers(),
        _apiService.fetchCities(),
      ]);
      if (!mounted) return;
      setState(() {
        _places = results[0] as List<AdminPlaceItem>;
        _users = results[1] as List<AdminUserItem>;
        _cities = results[2] as List<CityItem>;
        _isLoadingSummary = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onLogout();
        return;
      }
      setState(() {
        _summaryError = e.message;
        _isLoadingSummary = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _summaryError = 'Veriler yüklenirken beklenmeyen bir hata oluştu.';
        _isLoadingSummary = false;
      });
    }
  }

  void _openPlacesWithStatus(String? status) {
    setState(() {
      _initialPlaceStatusFilter = status;
      _selectedIndex = 2;
    });
  }

  void _openArStudioForPlace(String? placeId) {
    setState(() {
      _arStudioPlaceId = placeId;
      _selectedIndex = 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    final body = switch (_selectedIndex) {
      0 => _buildDashboard(),
      1 => AdminMapTab(
          apiService: _apiService,
          cities: _cities,
          places: _places,
          isLoading: _isLoadingSummary,
          onDataChanged: _loadAllData,
          onUnauthorized: widget.onLogout,
        ),
      2 => AdminPlacesTab(
          apiService: _apiService,
          cities: _cities,
          places: _places,
          isLoading: _isLoadingSummary,
          initialStatusFilter: _initialPlaceStatusFilter,
          onOpenArStudio: _openArStudioForPlace,
          onDataChanged: _loadAllData,
          onUnauthorized: widget.onLogout,
        ),
      3 => AdminArStudioTab(
          apiService: _apiService,
          places: _places,
          initialPlaceId: _arStudioPlaceId,
          onDataChanged: _loadAllData,
          onUnauthorized: widget.onLogout,
        ),
      4 => AdminUsersTab(
          apiService: _apiService,
          currentUserId: widget.session.user.id,
          users: _users,
          isLoading: _isLoadingSummary,
          onDataChanged: _loadAllData,
          onUnauthorized: widget.onLogout,
        ),
      5 => AdminCitiesTab(
          apiService: _apiService,
          cities: _cities,
          isLoading: _isLoadingSummary,
          onDataChanged: _loadAllData,
          onUnauthorized: widget.onLogout,
        ),
      _ => AdminLogsTab(
          apiService: _apiService,
          onUnauthorized: widget.onLogout,
        ),
    };

    return Scaffold(
      backgroundColor: palette.pageBg,
      appBar: AppBar(
        backgroundColor: palette.cardSurface,
        foregroundColor: palette.heading,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.skyBlue, AppColors.primaryBlue],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.admin_panel_settings_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Yönetim Paneli',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: palette.heading,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (isWide)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Chip(
                avatar: Icon(
                  Icons.verified_user_rounded,
                  size: 16,
                  color: palette.accentText,
                ),
                label: Text(
                  '${widget.session.user.displayName} (${widget.session.user.email})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          if (themeController != null)
            IconButton(
              key: const ValueKey('admin_theme_toggle'),
              tooltip: palette.isDark
                  ? 'Gündüz Moduna Geç'
                  : 'Karanlık Moduna Geç',
              onPressed: themeController.toggleTheme,
              icon: Icon(
                palette.isDark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                color: palette.heading,
              ),
            ),
          IconButton(
            tooltip: 'Tüm Verileri Yenile',
            onPressed: _isLoadingSummary ? null : _loadAllData,
            icon: Icon(Icons.refresh_rounded, color: palette.heading),
          ),
          if (isMobileViewport(context)) ...[
            IconButton(
              tooltip: 'Haritaya Dön',
              onPressed: widget.onBackToMenu,
              icon: Icon(Icons.map_outlined, color: palette.heading),
            ),
            IconButton(
              tooltip: 'Çıkış',
              onPressed: widget.onLogout,
              icon: Icon(Icons.logout_rounded, color: palette.errorColor),
            ),
            const SizedBox(width: 4),
          ] else ...[
            TextButton.icon(
              onPressed: widget.onBackToMenu,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Haritaya Dön'),
            ),
            const SizedBox(width: 4),
            TextButton.icon(
              onPressed: widget.onLogout,
              style: TextButton.styleFrom(foregroundColor: palette.errorColor),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Çıkış'),
            ),
            const SizedBox(width: 12),
          ],
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: palette.cardSurface,
                  selectedIndex: _selectedIndex,
                  extended: MediaQuery.sizeOf(context).width >= 1180,
                  onDestinationSelected: (idx) => setState(() {
                    _initialPlaceStatusFilter = null;
                    _selectedIndex = idx;
                  }),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: Text('Özet'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.map_outlined),
                      selectedIcon: Icon(Icons.map_rounded),
                      label: Text('Harita'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.place_outlined),
                      selectedIcon: Icon(Icons.place_rounded),
                      label: Text('Mekanlar'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.spatial_audio_off_outlined),
                      selectedIcon: Icon(Icons.spatial_audio_off_rounded),
                      label: Text('AR Rehber'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.people_outline_rounded),
                      selectedIcon: Icon(Icons.people_rounded),
                      label: Text('Kullanıcılar'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.location_city_outlined),
                      selectedIcon: Icon(Icons.location_city_rounded),
                      label: Text('Şehirler'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long_rounded),
                      label: Text('Kayıtlar'),
                    ),
                  ],
                ),
                VerticalDivider(width: 1, color: palette.border),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              backgroundColor: palette.cardSurface,
              onDestinationSelected: (idx) => setState(() {
                _initialPlaceStatusFilter = null;
                _selectedIndex = idx;
              }),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Özet',
                ),
                NavigationDestination(
                  icon: Icon(Icons.map_outlined),
                  selectedIcon: Icon(Icons.map_rounded),
                  label: 'Harita',
                ),
                NavigationDestination(
                  icon: Icon(Icons.place_outlined),
                  selectedIcon: Icon(Icons.place_rounded),
                  label: 'Mekanlar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.spatial_audio_off_outlined),
                  selectedIcon: Icon(Icons.spatial_audio_off_rounded),
                  label: 'AR Rehber',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_outline_rounded),
                  selectedIcon: Icon(Icons.people_rounded),
                  label: 'Kullanıcılar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.location_city_outlined),
                  selectedIcon: Icon(Icons.location_city_rounded),
                  label: 'Şehirler',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long_rounded),
                  label: 'Kayıtlar',
                ),
              ],
            ),
    );
  }

  Widget _buildDashboard() {
    final palette = context.palette;

    if (_isLoadingSummary && _places.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_summaryError != null) {
      return Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 40,
                  color: palette.errorColor,
                ),
                const SizedBox(height: 12),
                Text(
                  _summaryError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.ink),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _loadAllData,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tekrar Dene'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final pendingCount =
        _places.where((p) => p.status.toLowerCase() == 'pending').length;
    final approvedCount =
        _places.where((p) => p.status.toLowerCase() == 'approved').length;
    final rejectedCount =
        _places.where((p) => p.status.toLowerCase() == 'rejected').length;
    final activeCitiesCount =
        _cities.where((c) => c.approvedPlaceCount > 0).length;

    final isMobile = isMobileViewport(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final statCardWidth = isMobile ? ((screenW - 40) / 2).clamp(140.0, 220.0) : 220.0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 14 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sistem Özeti',
            style: TextStyle(
              fontSize: isMobile ? 20 : 24,
              fontWeight: FontWeight.w800,
              color: palette.heading,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Sunucudaki tüm mekanlar, bekleyen öneriler, kullanıcılar ve şehir kayıtlarını tek yerden yönetin.',
            style: TextStyle(color: palette.mutedInk, fontSize: 13.5),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: isMobile ? 12 : 16,
            runSpacing: isMobile ? 12 : 16,
            children: [
              _StatCard(
                width: statCardWidth,
                title: 'Onaylı Mekanlar',
                value: '$approvedCount',
                icon: Icons.check_circle_rounded,
                color: palette.successColor,
                onTap: () => _openPlacesWithStatus('Approved'),
              ),
              _StatCard(
                width: statCardWidth,
                title: 'Onay Bekleyenler',
                value: '$pendingCount',
                icon: Icons.hourglass_top_rounded,
                color: palette.warningColor,
                onTap: () => _openPlacesWithStatus('Pending'),
              ),
              _StatCard(
                width: statCardWidth,
                title: 'Reddedilenler',
                value: '$rejectedCount',
                icon: Icons.cancel_rounded,
                color: palette.errorColor,
                onTap: () => _openPlacesWithStatus('Rejected'),
              ),
              _StatCard(
                width: statCardWidth,
                title: 'Kayıtlı Kullanıcılar',
                value: '${_users.length}',
                icon: Icons.people_rounded,
                color: palette.accentText,
                onTap: () => setState(() => _selectedIndex = 4),
              ),
              _StatCard(
                width: statCardWidth,
                title: 'Mekanlı İller / Toplam',
                value: '$activeCitiesCount / ${_cities.length}',
                icon: Icons.location_city_rounded,
                color: palette.infoColor,
                onTap: () => setState(() => _selectedIndex = 5),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        color: palette.accentText,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Hızlı İşlemler',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: () => setState(() => _selectedIndex = 1),
                        icon: const Icon(Icons.map_rounded, size: 18),
                        label: const Text('Harita Üzerinden Düzenle'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openPlacesWithStatus(null),
                        icon: const Icon(Icons.place_rounded, size: 18),
                        label: const Text('Mekanları Listele'),
                      ),
                      if (pendingCount > 0)
                        OutlinedButton.icon(
                          onPressed: () => _openPlacesWithStatus('Pending'),
                          icon: const Icon(Icons.pending_actions_rounded, size: 18),
                          label: Text('Bekleyenleri İncele ($pendingCount)'),
                        ),
                      FilledButton.icon(
                        onPressed: () => _openArStudioForPlace(null),
                        icon: const Icon(Icons.spatial_audio_off_rounded, size: 18),
                        label: const Text('AR Ses & Odak Stüdyosu'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _selectedIndex = 4),
                        icon: const Icon(Icons.manage_accounts_rounded, size: 18),
                        label: const Text('Kullanıcıları Yönet'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _selectedIndex = 5),
                        icon: const Icon(Icons.edit_location_alt_rounded, size: 18),
                        label: const Text('Şehirleri Düzenle'),
                      ),
                    ],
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

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.width = 220,
    this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final double width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: palette.isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.mutedInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
