import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';

/// Yakalanan AR anı fotoğrafını önizleyen, PNG olarak cihaza kaydetmeye ve
/// paylaşım metnini kopyalamaya olanak tanıyan pencere.
class ArMemoryPreviewDialog extends StatefulWidget {
  const ArMemoryPreviewDialog({
    super.key,
    required this.imageBytes,
    this.place,
    this.timeWindowActive = false,
    this.archiveCaption,
    this.onSaveFile,
  });

  final Uint8List imageBytes;
  final HistoricalPlace? place;
  final bool timeWindowActive;
  final String? archiveCaption;

  /// Testlerde dosya kaydetme diyalogunu taklit etmek için isteğe bağlı enjeksiyon.
  final Future<bool> Function(String fileName, Uint8List bytes)? onSaveFile;

  @override
  State<ArMemoryPreviewDialog> createState() => _ArMemoryPreviewDialogState();
}

class _ArMemoryPreviewDialogState extends State<ArMemoryPreviewDialog> {
  bool _isSaving = false;
  String? _statusText;

  String _buildSuggestedFileName() {
    final rawSlug = widget.place?.id ?? 'canakkale';
    final safeSlug = rawSlug
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    return 'ar_ani_${safeSlug}_$stamp.png';
  }

  String _buildShareCaption() {
    final place = widget.place;
    final placeLabel = place == null
        ? 'Çanakkale Tarihî Mirası'
        : (place.yearLabel.isNotEmpty
            ? '${place.name} (${place.yearLabel})'
            : place.name);
    final modeNote = widget.timeWindowActive
        ? 'Zaman Penceresi ile geçmiş ve bugün bir arada!'
        : 'Canlı AR Rehber ile keşfedildi.';
    final archiveNote =
        (widget.archiveCaption != null && widget.archiveCaption!.isNotEmpty)
            ? '\nArşiv: ${widget.archiveCaption}'
            : '';
    return 'Adım Adım Çanakkale • $placeLabel — $modeNote$archiveNote';
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _statusText = null;
    });

    final fileName = _buildSuggestedFileName();
    try {
      bool saved;
      if (widget.onSaveFile != null) {
        saved = await widget.onSaveFile!(fileName, widget.imageBytes);
      } else {
        final uri = await FilePicker.saveFile(
          fileName: fileName,
          bytes: widget.imageBytes,
          mimeType: 'image/png',
          dialogTitle: 'AR Anısını Kaydet',
        );
        saved = uri != null;
      }

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _statusText = saved
            ? 'AR anısı "$fileName" olarak kaydedildi.'
            : 'Kaydetme iptal edildi.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _statusText = 'Görsel kaydedilirken bir hata oluştu.';
      });
    }
  }

  Future<void> _handleCopyShareNote() async {
    await Clipboard.setData(ClipboardData(text: _buildShareCaption()));
    if (!mounted) return;
    setState(() {
      _statusText = 'Paylaşım metni panoya kopyalandı.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final subtitle = place == null
        ? 'Adım Adım Çanakkale • AR Anısı'
        : [
            place.name,
            if (place.yearLabel.isNotEmpty) place.yearLabel,
            if (widget.timeWindowActive) 'Zaman Penceresi',
          ].join(' • ');

    return Dialog(
      key: const ValueKey('ar_memory_preview_dialog'),
      backgroundColor: AppColors.navy,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: AppColors.softSky.withValues(alpha: 0.4),
        ),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: AppColors.softSky,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'AR Anısı Yakalandı',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.white,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Image.memory(
                      widget.imageBytes,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.softSky,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_statusText != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.deepBlue.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _statusText!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF86EFAC),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('ar_memory_copy_caption_button'),
                      onPressed: _handleCopyShareNote,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.softSky,
                        side: BorderSide(
                          color: AppColors.softSky.withValues(alpha: 0.5),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text(
                        'Metni Kopyala',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('ar_memory_save_button'),
                      onPressed: _isSaving ? null : _handleSave,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: AppColors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Icon(Icons.download_rounded, size: 18),
                      label: Text(
                        _isSaving ? 'Kaydediliyor...' : 'Kaydet (PNG)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
