import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import '../../theme/app_theme.dart';

/// Yönetim paneli Denetim Kayıtları (Audit Logs) sekmesi.
///
/// - Özet istatistik kartları (`/api/admin/logs/summary`)
/// - Kategori, seviye ve arama filtreli sayfalı log listesi (`/api/admin/logs`)
/// - Kayıt detay penceresi (`/api/admin/logs/{id}`)
/// - Filtrelenmiş CSV dışa aktarma (`/api/admin/logs/export`)
class AdminLogsTab extends StatefulWidget {
  const AdminLogsTab({
    super.key,
    required this.apiService,
    required this.onUnauthorized,
    this.onSaveCsvFile,
  });

  final AdminApiService apiService;
  final VoidCallback onUnauthorized;

  /// Testlerde dosya kaydetme diyalogunu taklit etmek için isteğe bağlı kanca.
  final Future<bool> Function(String fileName, Uint8List bytes)? onSaveCsvFile;

  @override
  State<AdminLogsTab> createState() => _AdminLogsTabState();
}

class _AdminLogsTabState extends State<AdminLogsTab> {
  static const List<String> _categories = [
    'Auth',
    'Place',
    'Photo',
    'User',
    'City',
    'System',
  ];

  static const List<String> _levels = ['Info', 'Warning', 'Error'];

  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  bool _isExporting = false;
  String? _errorMessage;

  AdminAuditLogSummary? _summary;
  PagedAuditLogsResult? _pagedLogs;

  int _page = 1;
  String? _selectedCategory;
  String? _selectedLevel;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData(includeSummary: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool includeSummary = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final logsFuture = widget.apiService.fetchAuditLogs(
        page: _page,
        pageSize: 25,
        category: _selectedCategory,
        level: _selectedLevel,
        search: _searchQuery.isEmpty ? null : _searchQuery,
      );

      AdminAuditLogSummary? summary = _summary;
      PagedAuditLogsResult paged;

      if (includeSummary || _summary == null) {
        final results = await Future.wait<dynamic>([
          logsFuture,
          widget.apiService.fetchAuditLogSummary(recentLimit: 5),
        ]);
        paged = results[0] as PagedAuditLogsResult;
        summary = results[1] as AdminAuditLogSummary;
      } else {
        paged = await logsFuture;
      }

      if (!mounted) return;
      setState(() {
        _pagedLogs = paged;
        _summary = summary;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Denetim kayıtları yüklenirken bir hata oluştu.';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleExportCsv() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    try {
      final bytes = await widget.apiService.exportAuditLogsCsv(
        category: _selectedCategory,
        level: _selectedLevel,
        search: _searchQuery.isEmpty ? null : _searchQuery,
      );
      final now = DateTime.now();
      final fileName =
          'denetim_kayitlari_${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}.csv';

      bool saved;
      if (widget.onSaveCsvFile != null) {
        saved = await widget.onSaveCsvFile!(fileName, bytes);
      } else {
        final uri = await FilePicker.saveFile(
          fileName: fileName,
          bytes: bytes,
          mimeType: 'text/csv',
          dialogTitle: 'Denetim Kayıtlarını CSV Olarak Kaydet',
        );
        saved = uri != null;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Denetim kayıtları "$fileName" olarak kaydedildi.'
                : 'CSV dışa aktarma iptal edildi.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('CSV dışa aktarma başarısız oldu.'),
          backgroundColor: AppColors.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _openLogDetail(AdminAuditLogItem item) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final detail = await widget.apiService.fetchAuditLogDetail(item.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      await showDialog<void>(
        context: context,
        builder: (_) => _AuditLogDetailDialog(detail: detail),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kayıt detayı alınamadı.'),
          backgroundColor: AppColors.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _applySearch() {
    setState(() {
      _searchQuery = _searchController.text.trim();
      _page = 1;
    });
    _loadData();
  }

  Color _levelColor(String level, AppPalette palette) {
    return switch (level.toLowerCase()) {
      'error' => palette.errorColor,
      'warning' => palette.warningColor,
      _ => palette.accentText,
    };
  }

  String _categoryLabel(String category) {
    return switch (category.toLowerCase()) {
      'auth' => 'Kimlik',
      'place' => 'Mekan',
      'photo' => 'Fotoğraf',
      'user' => 'Kullanıcı',
      'city' => 'Şehir',
      'system' => 'Sistem',
      _ => category,
    };
  }

  String _levelLabel(String level) {
    return switch (level.toLowerCase()) {
      'error' => 'Hata',
      'warning' => 'Uyarı',
      'info' => 'Bilgi',
      _ => level,
    };
  }

  String _formatDateTime(DateTime utc) {
    final local = utc.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    final second = local.second.toString().padLeft(2, '0');
    return '$day.$month.${local.year} $hour:$minute:$second';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final summary = _summary;
    final paged = _pagedLogs;
    final items = paged?.items ?? const [];

    return ListView(
      key: const ValueKey('admin_logs_tab'),
      padding: const EdgeInsets.all(20),
      children: [
        // Başlık + CSV Dışa Aktar + Yenile
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Denetim Kayıtları',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: palette.heading,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Giriş hareketleri, moderasyon işlemleri ve sistem olaylarını izleyin.',
                  style: TextStyle(fontSize: 13, color: palette.mutedInk),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('admin_logs_refresh_button'),
                  onPressed: _isLoading
                      ? null
                      : () => _loadData(includeSummary: true),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Yenile'),
                ),
                FilledButton.icon(
                  key: const ValueKey('admin_logs_export_csv_button'),
                  onPressed: _isExporting ? null : _handleExportCsv,
                  icon: _isExporting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download_rounded, size: 18),
                  label: Text(_isExporting ? 'Aktarılıyor...' : 'CSV İndir'),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 16),

        // 1. Özet Kartları
        if (summary != null) ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _LogMetricCard(
                label: 'Toplam Kayıt',
                value: '${summary.totalCount}',
                icon: Icons.receipt_long_rounded,
                color: palette.heading,
              ),
              _LogMetricCard(
                label: 'Son 24 Saat',
                value: '${summary.last24HoursCount}',
                icon: Icons.schedule_rounded,
                color: palette.accentText,
              ),
              _LogMetricCard(
                label: 'Başarısız Giriş (24s)',
                value: '${summary.failedLoginsLast24Hours}',
                icon: Icons.gpp_maybe_rounded,
                color: palette.warningColor,
              ),
              _LogMetricCard(
                label: 'Sistem Hatası (24s)',
                value: '${summary.errorsLast24Hours}',
                icon: Icons.error_outline_rounded,
                color: palette.errorColor,
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // 2. Filtre Çubuğu
        Card(
          elevation: 0,
          color: palette.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 280,
                      child: TextField(
                        key: const ValueKey('admin_logs_search_field'),
                        controller: _searchController,
                        onSubmitted: (_) => _applySearch(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Özet, e-posta, aksiyon veya IP ara...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 18),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    _applySearch();
                                  },
                                )
                              : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<String?>(
                        key: const ValueKey('admin_logs_category_dropdown'),
                        initialValue: _selectedCategory,
                        isExpanded: true,
                        isDense: true,
                        decoration: InputDecoration(
                          labelText: 'Kategori',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Tüm Kategoriler'),
                          ),
                          for (final cat in _categories)
                            DropdownMenuItem<String?>(
                              value: cat,
                              child: Text(_categoryLabel(cat)),
                            ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedCategory = value;
                            _page = 1;
                          });
                          _loadData();
                        },
                      ),
                    ),
                    FilledButton.tonal(
                      key: const ValueKey('admin_logs_search_button'),
                      onPressed: _applySearch,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.elevatedSurface,
                        foregroundColor: palette.heading,
                      ),
                      child: const Text('Ara'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Seviye:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.mutedInk,
                      ),
                    ),
                    ChoiceChip(
                      key: const ValueKey('admin_logs_level_all'),
                      label: const Text('Tümü'),
                      selected: _selectedLevel == null,
                      onSelected: (_) {
                        setState(() {
                          _selectedLevel = null;
                          _page = 1;
                        });
                        _loadData();
                      },
                    ),
                    for (final lvl in _levels)
                      ChoiceChip(
                        key: ValueKey('admin_logs_level_${lvl.toLowerCase()}'),
                        label: Text(_levelLabel(lvl)),
                        selected: _selectedLevel == lvl,
                        onSelected: (_) {
                          setState(() {
                            _selectedLevel = lvl;
                            _page = 1;
                          });
                          _loadData();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 3. Kayıt Listesi
        if (_isLoading && items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_errorMessage != null)
          Card(
            elevation: 0,
            color: palette.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: palette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: palette.errorColor,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.ink),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _loadData(includeSummary: true),
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Tekrar Dene'),
                  ),
                ],
              ),
            ),
          )
        else if (items.isEmpty)
          Card(
            elevation: 0,
            color: palette.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: palette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              child: Center(
                child: Text(
                  'Seçili filtrelere uygun denetim kaydı bulunamadı.',
                  style: TextStyle(color: palette.mutedInk),
                ),
              ),
            ),
          )
        else
          Card(
            elevation: 0,
            color: palette.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: palette.border),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final lvlColor = _levelColor(item.level, palette);
                    final actor = item.actorDisplayName?.isNotEmpty == true
                        ? item.actorDisplayName!
                        : (item.actorEmail ?? 'Sistem / Anonim');

                    return ListTile(
                      key: ValueKey('admin_log_row_${item.id}'),
                      onTap: () => _openLogDetail(item),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: lvlColor.withValues(
                            alpha: palette.isDark ? 0.20 : 0.14,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: lvlColor.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          _levelLabel(item.level),
                          style: TextStyle(
                            color: lvlColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(
                        item.summary,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: palette.heading,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            _MetaTag(
                              text:
                                  '${_categoryLabel(item.category)} • ${item.action}',
                            ),
                            _MetaTag(text: actor),
                            if (item.ipAddress != null &&
                                item.ipAddress!.isNotEmpty)
                              _MetaTag(text: 'IP: ${item.ipAddress}'),
                            if (item.statusCode != null)
                              _MetaTag(text: 'HTTP ${item.statusCode}'),
                          ],
                        ),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _formatDateTime(item.createdAtUtc),
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.mutedInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: palette.mutedInk,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                if (paged != null && paged.totalPages > 1) ...[
                  Divider(height: 1, color: palette.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Toplam ${paged.totalCount} kayıt • Sayfa ${paged.page}/${paged.totalPages}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.mutedInk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Row(
                          children: [
                            OutlinedButton(
                              key: const ValueKey('admin_logs_prev_page'),
                              onPressed: paged.page > 1 && !_isLoading
                                  ? () {
                                      setState(() => _page = paged.page - 1);
                                      _loadData();
                                    }
                                  : null,
                              child: const Text('Önceki'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              key: const ValueKey('admin_logs_next_page'),
                              onPressed:
                                  paged.page < paged.totalPages && !_isLoading
                                      ? () {
                                          setState(
                                              () => _page = paged.page + 1);
                                          _loadData();
                                        }
                                      : null,
                              child: const Text('Sonraki'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _LogMetricCard extends StatelessWidget {
  const _LogMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SizedBox(
      width: 196,
      child: Card(
        elevation: 0,
        color: palette.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: palette.isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: color,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  const _MetaTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.isDark ? palette.elevatedSurface : palette.pageBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: palette.mutedInk,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AuditLogDetailDialog extends StatelessWidget {
  const _AuditLogDetailDialog({required this.detail});

  final AdminAuditLogDetail detail;

  String? _prettyDetails() {
    final raw = detail.detailsJson;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final prettyJson = _prettyDetails();

    return AlertDialog(
      key: const ValueKey('admin_log_detail_dialog'),
      title: Text('Kayıt #${detail.id} • ${detail.action}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                detail.summary,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: palette.heading,
                ),
              ),
              const SizedBox(height: 12),
              _DetailRow(label: 'Seviye', value: detail.level),
              _DetailRow(label: 'Kategori', value: detail.category),
              _DetailRow(
                label: 'Tarih (UTC)',
                value: detail.createdAtUtc.toIso8601String(),
              ),
              if (detail.actorEmail != null)
                _DetailRow(
                  label: 'Kullanıcı',
                  value:
                      '${detail.actorDisplayName ?? '-'} (${detail.actorEmail})',
                ),
              if (detail.targetType != null || detail.targetId != null)
                _DetailRow(
                  label: 'Hedef',
                  value:
                      '${detail.targetType ?? ''} ${detail.targetDisplayName ?? detail.targetId ?? ''}'
                          .trim(),
                ),
              if (detail.httpMethod != null || detail.requestPath != null)
                _DetailRow(
                  label: 'İstek',
                  value:
                      '${detail.httpMethod ?? ''} ${detail.requestPath ?? ''} (${detail.statusCode ?? '-'})'
                          .trim(),
                ),
              if (detail.ipAddress != null)
                _DetailRow(label: 'IP Adresi', value: detail.ipAddress!),
              if (detail.userAgent != null && detail.userAgent!.isNotEmpty)
                _DetailRow(label: 'User-Agent', value: detail.userAgent!),
              if (prettyJson != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Ek Detaylar (JSON)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: palette.mutedInk,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.isDark
                        ? palette.elevatedSurface
                        : palette.pageBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: SelectableText(
                    prettyJson,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: palette.ink,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kapat'),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: palette.mutedInk,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(fontSize: 12.5, color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}
