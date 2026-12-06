import 'package:flutter/material.dart';

import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive_layout.dart';

class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({
    super.key,
    required this.apiService,
    required this.currentUserId,
    required this.users,
    required this.isLoading,
    required this.onDataChanged,
    required this.onUnauthorized,
  });

  final AdminApiService apiService;
  final String currentUserId;
  final List<AdminUserItem> users;
  final bool isLoading;
  final Future<void> Function() onDataChanged;
  final VoidCallback onUnauthorized;

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  String _searchQuery = '';
  String? _roleFilter;
  bool _isMutating = false;

  List<AdminUserItem> get _filteredUsers {
    final q = _searchQuery.trim().toLowerCase();
    return widget.users.where((u) {
      if (_roleFilter != null &&
          u.role.toLowerCase() != _roleFilter!.toLowerCase()) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = u.displayName.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    final palette = context.palette;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.errorRed : palette.snackBarBg,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _changeRole(AdminUserItem user, String newRole) async {
    if (user.role == newRole) return;
    setState(() => _isMutating = true);
    try {
      await widget.apiService.updateUserRole(user.id, newRole);
      await widget.onDataChanged();
      _showSnack('${user.displayName} rolü "$newRole" olarak güncellendi.');
    } on AdminApiException catch (e) {
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      _showSnack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmAndDeleteUser(AdminUserItem user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kullanıcıyı Kalıcı Olarak Sil'),
        content: Text(
          '"${user.displayName}" (${user.email}) hesabı kalıcı olarak silinecek.\n\n'
          'Kullanıcının daha önce eklediği mekanlar ve geçmiş kayıtlar sistemde korunmaya devam eder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.errorRed,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hesabı Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await widget.apiService.deleteUser(user.id);
      await widget.onDataChanged();
      _showSnack('${user.displayName} hesabı kalıcı olarak silindi.');
    } on AdminApiException catch (e) {
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      _showSnack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final filtered = _filteredUsers;
    final isMobile = isMobileViewport(context);

    return Padding(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Kullanıcı Yönetimi',
                style: TextStyle(
                  fontSize: isMobile ? 19 : 22,
                  fontWeight: FontWeight.w800,
                  color: palette.heading,
                ),
              ),
              Chip(label: Text('${filtered.length} kullanıcı')),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: isMobile ? double.infinity : 280,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Ad veya e-posta ara...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              ChoiceChip(
                label: const Text('Tümü'),
                selected: _roleFilter == null,
                onSelected: (_) => setState(() => _roleFilter = null),
              ),
              ChoiceChip(
                label: const Text('Admin'),
                selected: _roleFilter == 'Admin',
                onSelected: (_) => setState(() => _roleFilter = 'Admin'),
              ),
              ChoiceChip(
                label: const Text('User'),
                selected: _roleFilter == 'User',
                onSelected: (_) => setState(() => _roleFilter = 'User'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (widget.isLoading && widget.users.isEmpty)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (filtered.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  'Kriterlere uyan kullanıcı bulunamadı.',
                  style: TextStyle(color: palette.mutedInk),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final user = filtered[index];
                  final isSelf = user.id == widget.currentUserId;
                  return Card(
                    child: Padding(
                      padding: EdgeInsets.all(isMobile ? 12 : 16),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: isMobile ? double.infinity : 360,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      user.displayName,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: palette.heading,
                                      ),
                                    ),
                                    if (isSelf) ...[
                                      const SizedBox(width: 8),
                                      const Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text('Siz'),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user.email,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.mutedInk,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Gönderi: ${user.submissionCount} • Kayıt: ${user.createdAtUtc.toLocal().toString().substring(0, 16)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 135,
                                child: DropdownButtonFormField<String>(
                                  initialValue: user.isAdmin ? 'Admin' : 'User',
                                  decoration: const InputDecoration(
                                    labelText: 'Rol',
                                    isDense: true,
                                  ),
                                  items: const [
                                    DropdownMenuItem(value: 'User', child: Text('User')),
                                    DropdownMenuItem(value: 'Admin', child: Text('Admin')),
                                  ],
                                  onChanged: (_isMutating || isSelf)
                                      ? null
                                      : (val) {
                                          if (val != null) {
                                            _changeRole(user, val);
                                          }
                                        },
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: palette.errorColor,
                                  side: BorderSide(
                                    color: (_isMutating || isSelf)
                                        ? palette.border
                                        : palette.errorColor,
                                  ),
                                ),
                                onPressed: (_isMutating || isSelf)
                                    ? null
                                    : () => _confirmAndDeleteUser(user),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Sil'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
