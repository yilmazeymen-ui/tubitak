import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../config/api_config.dart';
import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import '../utils/external_link.dart';
import 'guided_route_map_preview.dart';
import 'home_stats_and_showcase.dart';
import 'nearby_discovery_map_graphic.dart';
import 'smooth_scroll_view.dart';

/// Masaüstü ve mobil ana sayfalarda ortak kullanılan "Proje Hakkında" penceresi.
void showAboutProjectDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final palette = dialogContext.palette;
      return AlertDialog(
        backgroundColor: palette.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.border),
        ),
        title: Row(
          children: [
            SizedBox(
              width: 42,
              height: 42,
              child: Image.asset(
                'assets/images/app_icon.png',
                fit: BoxFit.contain,
                color: palette.isDark
                    ? AppColors.skyBlue
                    : AppColors.primaryBlue,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) => Icon(
                  Icons.location_on_rounded,
                  size: 28,
                  color: palette.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Adım Adım Çanakkale',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: palette.heading,
                    ),
                  ),
                  Text(
                    'TÜBİTAK 2204 • Tarih ve Sosyal Kültür',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.accentText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Projenin Amacı',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.heading,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Çanakkale\'nin tarihî ve kültürel mirasını kuş bakışı etkileşimli harita '
                'üzerinde görseller, tarihçe metinleri ve adım adım yürüyüş rotalarıyla '
                'herkes için erişilebilir ve akılda kalıcı biçimde sunmak.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Nasıl Kullanılır?',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.heading,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '• Haritada kuş bakışı (uydu) veya sokak görünümü arasında geçiş yapabilirsiniz.\n'
                '• Her tarihî yapının kendine özgü sembolüne tıklayarak fotoğraf galerisi ve tarihçesini açabilirsiniz.\n'
                '• Kategori filtreleri ve "Önceki / Sonraki Durak" butonlarıyla Çanakkale\'yi adım adım gezebilirsiniz.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: palette.mutedInk,
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Kapat'),
          ),
        ],
      );
    },
  );
}

/// Ana sayfanın (masaüstü ve mobil) ortak editöryal içerik bölümleri.
class HomeEditorialContent extends StatelessWidget {
  const HomeEditorialContent({
    super.key,
    required this.isWide,
    required this.scrollController,
    required this.entranceController,
    required this.places,
    required this.isLoadingPlaces,
    required this.placesError,
    required this.allowNetworkPhotos,
    required this.savedCustomRouteIds,
    required this.onRetryLoadPlaces,
    required this.onOpenMap,
    required this.onExploreNearby,
    required this.onStartGuidedRoute,
    required this.onCreateRoute,
    required this.onOpenSavedRoute,
    required this.onOpenDirectory,
    required this.onSelectPlace,
    required this.onAboutTap,
    this.heroViewportHeight,
    this.snapSectionsToViewport = false,
  });

  final bool isWide;
  final ScrollController scrollController;
  final AnimationController entranceController;
  final List<HistoricalPlace> places;
  final bool isLoadingPlaces;
  final String? placesError;
  final bool allowNetworkPhotos;
  final List<String> savedCustomRouteIds;
  final VoidCallback onRetryLoadPlaces;
  final VoidCallback onOpenMap;
  final VoidCallback onExploreNearby;
  final VoidCallback onStartGuidedRoute;
  final VoidCallback onCreateRoute;
  final ValueChanged<List<String>> onOpenSavedRoute;
  final VoidCallback onOpenDirectory;
  final ValueChanged<HistoricalPlace> onSelectPlace;
  final VoidCallback onAboutTap;
  final double? heroViewportHeight;
  final bool snapSectionsToViewport;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final double? sectionHeight = snapSectionsToViewport &&
            heroViewportHeight != null &&
            heroViewportHeight!.isFinite &&
            heroViewportHeight! > 0
        ? heroViewportHeight
        : null;
    final fillViewport = sectionHeight != null;

    Widget wrapSection(
      Widget child, {
      bool reveal = true,
      double offsetY = 26.0,
    }) {
      final wrapped = reveal
          ? ScrollRevealSection(
              scrollController: scrollController,
              offsetY: offsetY,
              child: child,
            )
          : RepaintBoundary(child: child);
      if (sectionHeight != null) {
        return SizedBox(
          height: sectionHeight,
          width: double.infinity,
          child: ClipRect(child: wrapped),
        );
      }
      return wrapped;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tam genişlik, ortasında otomatik değişen konum görselli Hero
        wrapSection(
          _EditorialRotatingHero(
            isWide: isWide,
            viewportHeight: heroViewportHeight,
            exactViewportHeight: fillViewport,
            places: places,
            allowNetworkPhotos: allowNetworkPhotos,
            entranceController: entranceController,
            onStartExploring: onOpenMap,
            onExploreNearby: onExploreNearby,
          ),
          reveal: false,
        ),

        // 1. Harita + güncel fotoğraf kolajı bölümü
        wrapSection(
          _EditorialFeaturePlaceholderBand(
            bandKey: const ValueKey('main_menu_map_placeholder_band'),
            buttonKey: const ValueKey('main_menu_map_placeholder_button'),
            isWide: isWide,
            fillViewportHeight: fillViewport,
            tintedBackground: false,
            visualOnLeft: true,
            fullBleedVisual: true,
            eyebrow: 'ETKİLEŞİMLİ HARİTA',
            title: 'Çanakkale\'yi Keşfedin',
            description:
                'Uydu ve sokak görünümü arasında geçiş yapın, her tarihî yapının özgün sembolüne tıklayarak fotoğraf galerisi ve tarihçe bilgilerine harita üzerinden anında ulaşın.',
            buttonLabel: 'Haritayı Aç',
            icon: Icons.map_outlined,
            placeholderBadge: 'HARİTA ÖNİZLEME ALANI',
            placeholderCaption:
                'Etkileşimli harita tanıtım görseli bu alana eklenecektir.',
            customVisual: _CurrentPhotosStaggeredGrid(
              isWide: isWide,
              places: places,
              allowNetworkPhotos: allowNetworkPhotos,
              onSelectPlace: onSelectPlace,
            ),
            useFilledButton: false,
            onAction: onOpenMap,
          ),
        ),

        // 2. Çevreyi Keşfet bölümü
        wrapSection(
          _EditorialFeaturePlaceholderBand(
            bandKey: const ValueKey('main_menu_nearby_placeholder_band'),
            buttonKey: const ValueKey('main_menu_nearby_placeholder_button'),
            isWide: isWide,
            fillViewportHeight: fillViewport,
            tintedBackground: true,
            visualOnLeft: false,
            eyebrow: 'KONUM TABANLI KEŞİF',
            title: 'Çevrenizi Keşfedin',
            description:
                'Bulunduğunuz konuma en yakın tarihî yapıları mesafesine göre sıralayın, seçtiğiniz noktaya yürüyüş rotası oluşturarak çevrenizdeki mirası zahmetsizce gezin.',
            buttonLabel: 'Yakınındakileri Keşfet',
            icon: Icons.my_location_rounded,
            placeholderBadge: 'ÇEVRE KEŞFİ ÖNİZLEME ALANI',
            placeholderCaption:
                'Konum tabanlı keşif tanıtım görseli bu alana eklenecektir.',
            customVisual: NearbyDiscoveryMapGraphic(isWide: isWide),
            useFilledButton: true,
            onAction: onExploreNearby,
          ),
        ),

        // 3. Adım Adım Rota bölümü
        wrapSection(
          _EditorialFeaturePlaceholderBand(
            bandKey: const ValueKey('main_menu_guided_route_placeholder_band'),
            buttonKey: const ValueKey(
              'main_menu_guided_route_placeholder_button',
            ),
            isWide: isWide,
            fillViewportHeight: fillViewport,
            tintedBackground: false,
            visualOnLeft: true,
            eyebrow: 'REHBERLİ YÜRÜYÜŞ ROTASI',
            title: 'Favori Rotanızı Seçin',
            description:
                'Özenle sıralanmış tarihî durakları önceki ve sonraki durak yönlendirmeleriyle sırasıyla takip edin, Çanakkale\'nin merkezindeki kültürel mirası eksiksiz deneyimleyin.',
            buttonLabel: 'Rotaya Başla',
            icon: Icons.directions_walk_rounded,
            placeholderBadge: 'REHBERLİ ROTA ÖNİZLEME ALANI',
            placeholderCaption:
                'Adım adım yürüyüş rotası tanıtım görseli bu alana eklenecektir.',
            customVisual: GuidedRouteMapPreview(isWide: isWide),
            useFilledButton: false,
            onAction: onStartGuidedRoute,
          ),
        ),

        // 4. Kişisel Rota Oluşturucu bandı ("Nereleri Görmek İstiyorsun? Rota Oluştur!")
        wrapSection(
          _EditorialCustomRouteBand(
            isWide: isWide,
            fillViewportHeight: fillViewport,
            places: places,
            savedRouteIds: savedCustomRouteIds,
            onCreateRoute: onCreateRoute,
            onOpenSavedRoute: onOpenSavedRoute,
          ),
        ),

        // 5. Duraklar — 50/50 görsel + sade metin editöryal bant
        wrapSection(
          _EditorialHeritageSplitBand(
            isWide: isWide,
            fillViewportHeight: fillViewport,
            places: places,
            allowNetworkPhotos: allowNetworkPhotos,
            onOpenDirectory: onOpenDirectory,
            onSelectPlace: onSelectPlace,
          ),
        ),

        // Geniş yatay yelpaze tarihî yerler vitrini
        wrapSection(
          Container(
            width: double.infinity,
            color: palette.isDark
                ? palette.pageBg
                : AppColors.softSky.withValues(alpha: 0.55),
            alignment: fillViewport ? Alignment.center : null,
            padding: EdgeInsets.symmetric(
              vertical: fillViewport ? 12 : (isWide ? 56 : 36),
            ),
            child: fillViewport
                ? LayoutBuilder(
                    builder: (context, constraints) {
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: SizedBox(
                          width: constraints.maxWidth,
                          child: HomePlacesShowcase(
                            places: places,
                            isLoading: isLoadingPlaces,
                            errorMessage: placesError,
                            onRetry: onRetryLoadPlaces,
                            onSelectPlace: onSelectPlace,
                            onOpenAllOnMap: onOpenMap,
                          ),
                        ),
                      );
                    },
                  )
                : HomePlacesShowcase(
                    places: places,
                    isLoading: isLoadingPlaces,
                    errorMessage: placesError,
                    onRetry: onRetryLoadPlaces,
                    onSelectPlace: onSelectPlace,
                    onOpenAllOnMap: onOpenMap,
                  ),
          ),
        ),

        // Kurumumuz (mobilde tam-ekran son bölüm; alt bilgi şeridi yalnızca masaüstünde)
        if (fillViewport)
          wrapSection(
            _EditorialSchoolSection(
              isWide: isWide,
              fillAvailableHeight: true,
              onAboutTap: onAboutTap,
            ),
            offsetY: 18,
          )
        else ...[
          // Kurumumuz — Çanakkale Anadolu İmam Hatip Lisesi bölümü
          ScrollRevealSection(
            scrollController: scrollController,
            child: _EditorialSchoolSection(
              isWide: isWide,
              onAboutTap: onAboutTap,
            ),
          ),

          // Minimalist alt bilgi şeridi
          ScrollRevealSection(
            scrollController: scrollController,
            offsetY: 18,
            child: _EditorialFooter(
              isWide: isWide,
              onOpenMap: onOpenMap,
              onOpenDirectory: onOpenDirectory,
              onAboutTap: onAboutTap,
            ),
          ),
        ],
      ],
    );
  }
}

/// Elemanların sayfa yüklendikten sonra belirgin ve akıcı bir şekilde
/// aşağıdan yukarıya (piksel tabanlı) yükselerek gelmesini sağlar.
class _SlideUpReveal extends StatelessWidget {
  const _SlideUpReveal({
    required this.controller,
    required this.beginInterval,
    required this.endInterval,
    required this.child,
    this.distancePx = 84,
  });

  final AnimationController controller;
  final double beginInterval;
  final double endInterval;
  final double distancePx;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: controller,
      curve: Interval(beginInterval, endInterval, curve: Curves.easeOutQuart),
    );

    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;
        // Animasyon tamamlandığında GPU Opacity saveLayer yükünü tamamen kaldır.
        if (t >= 0.999) return child!;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, distancePx * (1.0 - t)),
            child: child,
          ),
        );
      },
    );
  }
}


class _HeroSlideData {
  const _HeroSlideData({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.imagePath,
    this.photo,
    this.place,
  });

  final String key;
  final String title;
  final String subtitle;
  final String imagePath;
  final PlacePhoto? photo;
  final HistoricalPlace? place;
}

class _EditorialRotatingHero extends StatefulWidget {
  const _EditorialRotatingHero({
    required this.isWide,
    required this.places,
    required this.allowNetworkPhotos,
    required this.entranceController,
    required this.onStartExploring,
    required this.onExploreNearby,
    this.viewportHeight,
    this.exactViewportHeight = false,
  });

  final bool isWide;
  final double? viewportHeight;
  final bool exactViewportHeight;
  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final AnimationController entranceController;
  final VoidCallback onStartExploring;
  final VoidCallback onExploreNearby;

  @override
  State<_EditorialRotatingHero> createState() => _EditorialRotatingHeroState();
}

class _EditorialRotatingHeroState extends State<_EditorialRotatingHero> {
  static const _rotationDuration = Duration(milliseconds: 4200);

  static const List<_HeroSlideData> _fallbackSlides = [
    _HeroSlideData(
      key: 'fallback_saat_kulesi',
      title: 'Çanakkale Saat Kulesi',
      subtitle: 'Anıt & Meydan',
      imagePath: 'assets/images/saat_kulesi/1.jpg',
    ),
    _HeroSlideData(
      key: 'fallback_cimenlik_kalesi',
      title: 'Çimenlik Kalesi',
      subtitle: 'Kale & Müze',
      imagePath: 'assets/images/cimenlik_kalesi/1.jpg',
    ),
    _HeroSlideData(
      key: 'fallback_yali_camii',
      title: 'Yalı Camii',
      subtitle: 'Cami & İbadethane',
      imagePath: 'assets/images/yali_camii/1.jpg',
    ),
    _HeroSlideData(
      key: 'fallback_aynali_carsi',
      title: 'Aynalı Çarşı',
      subtitle: 'Çarşı & Ticaret',
      imagePath: 'assets/images/aynali_carsi/1.jpg',
    ),
  ];

  Timer? _timer;
  int _currentIndex = 0;

  List<_HeroSlideData> _buildSlides() {
    final slides = <_HeroSlideData>[];
    for (final place in widget.places) {
      if (place.photos.isEmpty) continue;
      PlacePhoto? chosen;
      for (final photo in place.photos) {
        if (photo.assetPath.isEmpty) continue;
        if (!widget.allowNetworkPhotos && photo.isNetworkImage) continue;
        chosen = photo;
        break;
      }
      if (chosen == null) continue;
      slides.add(
        _HeroSlideData(
          key: 'place_${place.id}_${chosen.assetPath}',
          title: place.name,
          subtitle: place.category.label,
          imagePath: chosen.assetPath,
          photo: chosen,
          place: place,
        ),
      );
      if (slides.length >= 8) break;
    }
    return slides.isNotEmpty ? slides : _fallbackSlides;
  }

  void _startRotation() {
    _timer?.cancel();
    _timer = Timer.periodic(_rotationDuration, (_) {
      if (!mounted) return;
      final slides = _buildSlides();
      if (slides.length <= 1) return;
      setState(() {
        _currentIndex = (_currentIndex + 1) % slides.length;
      });
    });
  }

  void _selectSlide(int index) {
    setState(() {
      _currentIndex = index;
    });
    _startRotation();
  }

  void _stepSlide(int delta) {
    final slides = _buildSlides();
    if (slides.length <= 1) return;
    final nextIndex = (_currentIndex + delta) % slides.length;
    _selectSlide(nextIndex < 0 ? nextIndex + slides.length : nextIndex);
  }

  Widget _buildSlideArrowButton({
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(4),
        hoverColor: Colors.white.withValues(alpha: 0.10),
        splashColor: AppColors.skyBlue.withValues(alpha: 0.16),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: Icon(
              icon,
              size: 18,
              color: onPressed != null
                  ? AppColors.softSky
                  : Colors.white.withValues(alpha: 0.28),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _startRotation();
  }

  @override
  void didUpdateWidget(covariant _EditorialRotatingHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    final slides = _buildSlides();
    if (_currentIndex >= slides.length) {
      _currentIndex = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _buildSlidePhoto(_HeroSlideData slide) {
    Widget fallback() {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.deepSea, AppColors.navy, AppColors.deepBlue],
          ),
        ),
      );
    }

    final photo = slide.photo;
    if (photo != null) {
      if (photo.isDataUri) {
        final bytes = photo.decodeDataUri();
        if (bytes != null) {
          return Image.memory(
            bytes,
            key: ValueKey(slide.key),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback(),
          );
        }
      }
      if (photo.isNetworkImage && widget.allowNetworkPhotos) {
        return Image.network(
          ApiConfig.resolveMediaUrl(photo.assetPath),
          key: ValueKey(slide.key),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback(),
        );
      }
    }

    return Image.asset(
      slide.imagePath,
      key: ValueKey(slide.key),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => fallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = widget.isWide;
    final slides = _buildSlides();
    final safeIndex = _currentIndex % slides.length;
    final activeSlide = slides[safeIndex];
    final fallbackMinHeight = isWide ? 540.0 : 450.0;
    final viewportHeight = widget.viewportHeight;
    final useExactHeight = widget.exactViewportHeight &&
        viewportHeight != null &&
        viewportHeight.isFinite &&
        viewportHeight > 0;
    final minHeight = viewportHeight != null && viewportHeight.isFinite
        ? math.max(fallbackMinHeight, viewportHeight.ceilToDouble() + 2)
        : fallbackMinHeight;

    final palette = context.palette;

    return Container(
      width: double.infinity,
      height: useExactHeight ? viewportHeight : null,
      constraints: useExactHeight ? null : BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        color: AppColors.deepSea,
        border: useExactHeight
            ? null
            : Border(
                bottom: BorderSide(color: palette.border, width: 1),
              ),
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Arka planda kısa aralıklarla otomatik değişen Çanakkale konum fotoğrafı
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 900),
              switchInCurve: Curves.easeInOut,
              switchOutCurve: Curves.easeInOut,
              layoutBuilder: (currentChild, previousChildren) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ...previousChildren,
                    ?currentChild,
                  ],
                );
              },
              child: _buildSlidePhoto(activeSlide),
            ),
          ),

          // Marka laciverti atmosferik örtü (görseli yumuşatır, tipografiyi öne çıkarır)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.45, 0.85, 1.0],
                    colors: [
                      AppColors.deepSea.withValues(alpha: 0.84),
                      AppColors.navy.withValues(alpha: 0.64),
                      AppColors.deepSea.withValues(alpha: 0.80),
                      AppColors.deepSea.withValues(alpha: 0.94),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Editöryal merkez içerik sütunu
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isWide ? 36 : 20,
                  isWide ? 56 : (useExactHeight ? 24 : 40),
                  isWide ? 36 : 20,
                  isWide ? 104 : (useExactHeight ? 74 : 92),
                ),
                child: useExactHeight
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: SizedBox(
                          width: MediaQuery.sizeOf(context).width -
                              (isWide ? 72 : 40),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Playfair Display serif başlık
                              if (!isWide)
                                const Text(
                                  'Adım Adım Çanakkale',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'PlayfairDisplay',
                                    color: AppColors.white,
                                    fontSize: 33,
                                    fontWeight: FontWeight.w500,
                                    height: 1.15,
                                    letterSpacing: -0.4,
                                  ),
                                )
                              else
                                Text.rich(
                                  TextSpan(
                                    style: const TextStyle(
                                      fontFamily: 'PlayfairDisplay',
                                      color: AppColors.white,
                                      fontSize: 52,
                                      fontWeight: FontWeight.w500,
                                      height: 1.15,
                                      letterSpacing: -0.4,
                                    ),
                                    children: [
                                      const TextSpan(
                                        text: 'Adım Adım Çanakkale,\n',
                                      ),
                                      const TextSpan(text: 'Tarihimizi '),
                                      TextSpan(
                                        text: 'Adım Adım',
                                        style: TextStyle(
                                          fontFamily: 'PlayfairDisplay',
                                          fontStyle: FontStyle.italic,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.skyBlue,
                                          fontSize: 53,
                                        ),
                                      ),
                                      const TextSpan(text: ' öğrenmeye'),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              const SizedBox(height: 28),
                              Wrap(
                                spacing: 14,
                                runSpacing: 12,
                                alignment: WrapAlignment.center,
                                children: [
                                  _SlideUpReveal(
                                    controller: widget.entranceController,
                                    beginInterval: 0.10,
                                    endInterval: 0.52,
                                    distancePx: 32,
                                    child: FilledButton.icon(
                                      onPressed: widget.onStartExploring,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.primaryBlue,
                                        foregroundColor: AppColors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(3),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 28,
                                          vertical: 18,
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.map_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Haritayı aç'),
                                    ),
                                  ),
                                  _SlideUpReveal(
                                    controller: widget.entranceController,
                                    beginInterval: 0.16,
                                    endInterval: 0.58,
                                    distancePx: 32,
                                    child: OutlinedButton.icon(
                                      key: const ValueKey(
                                        'menu_explore_nearby_button',
                                      ),
                                      onPressed: widget.onExploreNearby,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.white,
                                        backgroundColor: AppColors.deepSea
                                            .withValues(alpha: 0.32),
                                        side: BorderSide(
                                          color: AppColors.skyBlue
                                              .withValues(alpha: 0.65),
                                          width: 1,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(3),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 26,
                                          vertical: 18,
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.my_location_rounded,
                                        size: 17,
                                        color: AppColors.skyBlue,
                                      ),
                                      label: const Text('Çevreni keşfet'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Playfair Display serif başlık
                          Text.rich(
                            TextSpan(
                              style: TextStyle(
                                fontFamily: 'PlayfairDisplay',
                                color: AppColors.white,
                                fontSize: isWide ? 52 : 33,
                                fontWeight: FontWeight.w500,
                                height: 1.15,
                                letterSpacing: -0.4,
                              ),
                              children: [
                                const TextSpan(text: 'Adım Adım Çanakkale,\n'),
                                const TextSpan(text: 'Tarihimizi '),
                                TextSpan(
                                  text: 'Adım Adım',
                                  style: TextStyle(
                                    fontFamily: 'PlayfairDisplay',
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.skyBlue,
                                    fontSize: isWide ? 53 : 34,
                                  ),
                                ),
                                const TextSpan(text: ' öğrenmeye'),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 32),

                          // Sade, keskin köşeli iki ana aksiyon butonu
                          Wrap(
                            spacing: 14,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              _SlideUpReveal(
                                controller: widget.entranceController,
                                beginInterval: 0.10,
                                endInterval: 0.52,
                                distancePx: 32,
                                child: FilledButton.icon(
                                  onPressed: widget.onStartExploring,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: AppColors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 28,
                                      vertical: 18,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  icon:
                                      const Icon(Icons.map_outlined, size: 18),
                                  label: const Text('Haritayı aç'),
                                ),
                              ),
                              _SlideUpReveal(
                                controller: widget.entranceController,
                                beginInterval: 0.16,
                                endInterval: 0.58,
                                distancePx: 32,
                                child: OutlinedButton.icon(
                                  key: const ValueKey(
                                    'menu_explore_nearby_button',
                                  ),
                                  onPressed: widget.onExploreNearby,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.white,
                                    backgroundColor: AppColors.deepSea
                                        .withValues(alpha: 0.32),
                                    side: BorderSide(
                                      color: AppColors.skyBlue
                                          .withValues(alpha: 0.65),
                                      width: 1,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 26,
                                      vertical: 18,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.my_location_rounded,
                                    size: 17,
                                    color: AppColors.skyBlue,
                                  ),
                                  label: const Text('Çevreni keşfet'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ),
          ),

          // Görselin en altına hizalı ilerleme çizgileri ve sağ/sol ok butonları
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    isWide ? 36 : 20,
                    0,
                    isWide ? 36 : 20,
                    isWide ? 22 : 18,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: Colors.white.withValues(alpha: 0.14),
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (isWide || !useExactHeight) ...[
                          _buildSlideArrowButton(
                            icon: Icons.chevron_left_rounded,
                            onPressed:
                                slides.length > 1 ? () => _stepSlide(-1) : null,
                          ),
                          SizedBox(width: isWide ? 18 : 12),
                        ],
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(slides.length, (index) {
                            final active = index == safeIndex;
                            return MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () => _selectSlide(index),
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                    vertical: 6,
                                  ),
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 280),
                                    width: active ? 26 : 10,
                                    height: 2,
                                    color: active
                                        ? AppColors.skyBlue
                                        : Colors.white
                                            .withValues(alpha: 0.28),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                        if (isWide || !useExactHeight) ...[
                          SizedBox(width: isWide ? 18 : 12),
                          _buildSlideArrowButton(
                            icon: Icons.chevron_right_rounded,
                            onPressed:
                                slides.length > 1 ? () => _stepSlide(1) : null,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 50/50 altıgen petek fotoğraf galerisi + sade metin editöryal bant.
class _EditorialHeritageSplitBand extends StatefulWidget {
  const _EditorialHeritageSplitBand({
    required this.isWide,
    required this.places,
    required this.allowNetworkPhotos,
    required this.onOpenDirectory,
    required this.onSelectPlace,
    this.fillViewportHeight = false,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final VoidCallback onOpenDirectory;
  final ValueChanged<HistoricalPlace> onSelectPlace;
  final bool fillViewportHeight;

  @override
  State<_EditorialHeritageSplitBand> createState() =>
      _EditorialHeritageSplitBandState();
}

class _HexPhotoEntry {
  const _HexPhotoEntry({
    required this.place,
    required this.photo,
  });

  final HistoricalPlace place;
  final PlacePhoto photo;
}

class _EditorialHeritageSplitBandState
    extends State<_EditorialHeritageSplitBand>
    with SingleTickerProviderStateMixin {
  static const List<String> _fallbackAssets = [
    'assets/images/saat_kulesi/1.jpg',
    'assets/images/cimenlik_kalesi/1.jpg',
    'assets/images/yali_camii/1.jpg',
    'assets/images/aynali_carsi/1.jpg',
  ];

  static const double _mobileMarqueeSpeedPxPerSec = 22.0;

  final ValueNotifier<double> _scrollPx = ValueNotifier<double>(0.0);
  Ticker? _ticker;
  Duration? _lastTickElapsed;
  bool _isPaused = false;

  List<_HexPhotoEntry?> _selectedEntries = const [null, null, null, null];
  List<_HexPhotoEntry?> _topRowEntries = const [null, null];
  List<_HexPhotoEntry?> _bottomRowEntries = const [null, null];
  String _lastPlacesSignature = '';

  @override
  void initState() {
    super.initState();
    _resolveArchiveEntries();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _EditorialHeritageSplitBand oldWidget) {
    super.didUpdateWidget(oldWidget);
    final signature = _computePlacesSignature(widget.places);
    if (signature != _lastPlacesSignature ||
        oldWidget.allowNetworkPhotos != widget.allowNetworkPhotos) {
      _resolveArchiveEntries();
    }
    if (oldWidget.allowNetworkPhotos != widget.allowNetworkPhotos ||
        oldWidget.isWide != widget.isWide) {
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _scrollPx.dispose();
    super.dispose();
  }

  void _syncTicker() {
    if (widget.isWide || !widget.allowNetworkPhotos) {
      _ticker?.stop();
      _lastTickElapsed = null;
      return;
    }
    _ticker ??= createTicker(_handleTick);
    if (!_ticker!.isActive) {
      _lastTickElapsed = null;
      _ticker!.start();
    }
  }

  void _handleTick(Duration elapsed) {
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null || _isPaused) return;

    final dtSeconds = (elapsed - prev).inMicroseconds / 1000000.0;
    if (dtSeconds <= 0 || dtSeconds > 0.25) return;

    _scrollPx.value += dtSeconds * _mobileMarqueeSpeedPxPerSec;
  }

  String _computePlacesSignature(List<HistoricalPlace> places) {
    if (places.isEmpty) return '';
    return places.map((p) => '${p.id}:${p.photos.length}').join('|');
  }

  bool _isUsablePhoto(PlacePhoto photo) {
    return photo.assetPath.isNotEmpty &&
        (widget.allowNetworkPhotos || !photo.isNetworkImage);
  }

  void _resolveArchiveEntries() {
    _lastPlacesSignature = _computePlacesSignature(widget.places);

    final seenPaths = <String>{};
    final pool = <_HexPhotoEntry>[];
    for (final place in widget.places) {
      for (final photo in place.photos) {
        if (!_isUsablePhoto(photo)) continue;
        if (photo.period != PhotoPeriod.old) continue;
        final key = photo.assetPath.trim();
        if (!seenPaths.add(key)) continue;
        pool.add(_HexPhotoEntry(place: place, photo: photo));
      }
    }

    if (pool.length > 1) {
      pool.shuffle(math.Random());
    }

    // Masaüstü 4 altıgen slotu
    _selectedEntries = List<_HexPhotoEntry?>.generate(
      4,
      (i) => i < pool.length ? pool[i] : null,
    );

    // Mobil hareketli mozaik: üst ve alt şeritlere rastgele arşiv görsellerini dağıt
    if (pool.length >= 2) {
      final top = <_HexPhotoEntry?>[];
      final bottom = <_HexPhotoEntry?>[];
      for (var i = 0; i < pool.length; i++) {
        if (i.isEven) {
          top.add(pool[i]);
        } else {
          bottom.add(pool[i]);
        }
      }
      _topRowEntries = top;
      _bottomRowEntries = bottom;
    } else if (pool.length == 1) {
      _topRowEntries = [pool.first];
      _bottomRowEntries = [pool.first];
    } else {
      _topRowEntries = const [null, null];
      _bottomRowEntries = const [null, null];
    }
  }

  Widget _buildPhotoImage(_HexPhotoEntry? entry, int slotIndex) {
    final fallbackAsset = _fallbackAssets[slotIndex % _fallbackAssets.length];

    Widget fallback() {
      return Image.asset(
        fallbackAsset,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.deepSea, AppColors.navy],
            ),
          ),
        ),
      );
    }

    final photo = entry?.photo;
    if (photo != null && photo.assetPath.isNotEmpty) {
      if (photo.isDataUri) {
        final bytes = photo.decodeDataUri();
        if (bytes != null) {
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback(),
          );
        }
      }
      if (photo.isNetworkImage && widget.allowNetworkPhotos) {
        return Image.network(
          ApiConfig.resolveMediaUrl(photo.assetPath),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback(),
        );
      }
      if (!photo.isNetworkImage) {
        return Image.asset(
          photo.assetPath,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback(),
        );
      }
    }

    return fallback();
  }

  Widget _buildHexPhotoTileForSlot({
    required int slotIndex,
    required Color accent,
    required bool isDark,
    required double labelHorizontalInset,
  }) {
    final entry =
        slotIndex < _selectedEntries.length ? _selectedEntries[slotIndex] : null;
    return _HexPhotoTile(
      key: ValueKey('heritage_hex_tile_$slotIndex'),
      entry: entry,
      image: _buildPhotoImage(entry, slotIndex),
      accent: accent,
      isDark: isDark,
      labelHorizontalInset: labelHorizontalInset,
      onTap: entry != null ? () => widget.onSelectPlace(entry.place) : null,
    );
  }

  Widget _buildHoneycombPane(AppPalette palette, Color accent) {
    final isWide = widget.isWide;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
        final gap = isWide ? 14.0 : 10.0;
        final sqrt3 = math.sqrt(3);

        // Görsel altıgenler kesilmeyecek, üst/alt boş altıgenler tam ortadan
        // kesilecek (paneHeight == 2.5 * dy) şekilde ölçekle.
        final sidePad = isWide ? 22.0 : 14.0;
        final availableW = math.max(180.0, maxW - sidePad * 2);
        final boundedH =
            constraints.hasBoundedHeight ? constraints.maxHeight : null;
        final maxPaneH = boundedH ?? (isWide ? 680.0 : 420.0);

        final rByWidth = (availableW - gap) / 3.5;
        final rByHeight = (maxPaneH / 2.5 - gap) / sqrt3;
        final radius = math.min(rByWidth, rByHeight).clamp(
          isWide ? 90.0 : 28.0,
          isWide ? 152.0 : 104.0,
        );
        final hexW = 2.0 * radius;
        final hexH = sqrt3 * radius;
        final dx = 1.5 * radius + gap;
        final dy = hexH + gap;

        final totalW = hexW + dx;
        final paneHeight = boundedH ?? (2.5 * dy);

        // Altıgen grubunu sol bölümün tam ortasına hizala
        final originX = (maxW - totalW) / 2;
        final centerY = paneHeight / 2;

        final col0X = originX + radius;
        final col1X = originX + radius + dx;

        // Dekoratif yarım/soluk arka plan altıgenleri (üst ve alt kenarlar)
        final decorativeCenters = <Offset>[
          Offset(col0X, centerY - 1.25 * dy),
          Offset(col0X, centerY + 1.75 * dy),
          Offset(col1X, centerY - 1.75 * dy),
          Offset(col1X, centerY + 1.25 * dy),
        ];

        // 4 ana fotoğraflı altıgen (2 kademeli sütun)
        final photoCenters = <Offset>[
          Offset(col1X, centerY - 0.75 * dy),
          Offset(col0X, centerY - 0.25 * dy),
          Offset(col1X, centerY + 0.25 * dy),
          Offset(col0X, centerY + 0.75 * dy),
        ];

        final decoFill = palette.isDark
            ? accent.withValues(alpha: 0.08)
            : AppColors.primaryBlue.withValues(alpha: 0.07);

        return SizedBox(
          height: paneHeight,
          width: double.infinity,
          child: ClipRect(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final center in decorativeCenters)
                  Positioned(
                    left: center.dx - radius,
                    top: center.dy - hexH / 2,
                    width: hexW,
                    height: hexH,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _HexagonShapePainter(
                          fillColor: decoFill,
                        ),
                      ),
                    ),
                  ),
                for (var i = 0; i < photoCenters.length; i++)
                  Positioned(
                    left: photoCenters[i].dx - radius,
                    top: photoCenters[i].dy - hexH / 2,
                    width: hexW,
                    height: hexH,
                    child: _buildHexPhotoTileForSlot(
                      slotIndex: i,
                      accent: accent,
                      isDark: palette.isDark,
                      labelHorizontalInset: radius * 0.54,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileChevronMosaicPane(AppPalette palette, Color accent) {
    final compactMobile = widget.fillViewportHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 390.0;
        final boundedH =
            constraints.hasBoundedHeight ? constraints.maxHeight : null;

        final topPad = compactMobile ? 14.0 : 18.0;
        final bottomPad = compactMobile ? 6.0 : 8.0;

        final double mosaicH;
        if (boundedH != null) {
          final availH = math.max(0.0, boundedH - topPad - bottomPad);
          // Çok uzun ekranlarda görsellerin aşırı dikey uzamasını önle
          mosaicH = math.min(availH, maxW * 0.92);
        } else {
          mosaicH = (maxW * 0.76).clamp(240.0, 380.0);
        }

        if (mosaicH < 8.0) {
          return const SizedBox.shrink();
        }

        final gap = math.min(
          (maxW * 0.028).clamp(9.0, 13.0),
          mosaicH * 0.18,
        );
        final rowH = math.max(1.0, (mosaicH - gap) / 2.0);
        // Chevron eğimini her ekran oranında tutarlı (~19°) tut
        final delta = math.min(
          (mosaicH * 0.085).clamp(4.0, 34.0),
          maxW * 0.08,
        );
        final slope = delta / (rowH / 2.0);
        final gx = gap * math.sqrt(1.0 + slope * slope);

        // Her bir şerit kartının yatay ana genişliği ve tekrarlama adımı
        final tileSpan = (maxW * 0.56).clamp(160.0, 280.0);
        final tileBoxW = tileSpan + delta;
        final stride = tileSpan + gx;

        final topPoints = <Offset>[
          Offset(delta, 0),
          Offset(tileSpan + delta, 0),
          Offset(tileSpan, rowH / 2.0),
          Offset(tileSpan + delta, rowH),
          Offset(delta, rowH),
          Offset(0, rowH / 2.0),
        ];

        final bottomPoints = <Offset>[
          const Offset(0, 0),
          Offset(tileSpan, 0),
          Offset(tileSpan + delta, rowH / 2.0),
          Offset(tileSpan, rowH),
          Offset(0, rowH),
          Offset(delta, rowH / 2.0),
        ];

        final mosaicWidget = MouseRegion(
          onEnter: (_) => _isPaused = true,
          onExit: (_) => _isPaused = false,
          child: Listener(
            onPointerDown: (_) => _isPaused = true,
            onPointerUp: (_) => _isPaused = false,
            onPointerCancel: (_) => _isPaused = false,
            child: SizedBox(
              width: maxW,
              height: mosaicH,
              child: ValueListenableBuilder<double>(
                valueListenable: _scrollPx,
                builder: (context, scrollPx, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Üst şerit: sola doğru (<) akan eski/arşiv görselleri
                      _buildChevronMarqueeRow(
                        rowId: 'top',
                        entries: _topRowEntries,
                        fallbackOffset: 0,
                        viewportWidth: maxW,
                        rowHeight: rowH,
                        tileBoxW: tileBoxW,
                        stride: stride,
                        delta: delta,
                        scrollPx: scrollPx,
                        moveLeft: true,
                        polygonPoints: topPoints,
                        accent: accent,
                        isDark: palette.isDark,
                      ),
                      SizedBox(height: gap),
                      // Alt şerit: sağa doğru (>) akan eski/arşiv görselleri
                      _buildChevronMarqueeRow(
                        rowId: 'bot',
                        entries: _bottomRowEntries,
                        fallbackOffset: 2,
                        viewportWidth: maxW,
                        rowHeight: rowH,
                        tileBoxW: tileBoxW,
                        stride: stride,
                        delta: delta,
                        scrollPx: scrollPx,
                        moveLeft: false,
                        polygonPoints: bottomPoints,
                        accent: accent,
                        isDark: palette.isDark,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        if (boundedH != null) {
          return Padding(
            padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
            child: Align(
              alignment: Alignment.center,
              child: mosaicWidget,
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
          child: mosaicWidget,
        );
      },
    );
  }

  Widget _buildChevronMarqueeRow({
    required String rowId,
    required List<_HexPhotoEntry?> entries,
    required int fallbackOffset,
    required double viewportWidth,
    required double rowHeight,
    required double tileBoxW,
    required double stride,
    required double delta,
    required double scrollPx,
    required bool moveLeft,
    required List<Offset> polygonPoints,
    required Color accent,
    required bool isDark,
  }) {
    final count = entries.isEmpty ? 1 : entries.length;
    // İlk karede (scrollPx == 0) chevron ayracı ekranın tam ortasında dursun
    final baseOrigin = viewportWidth * 0.5 - stride - delta * 0.5;
    final shift = moveLeft ? -scrollPx : scrollPx;

    final kMin = ((-baseOrigin - shift - tileBoxW) / stride).floor();
    final kMax = ((viewportWidth - baseOrigin - shift) / stride).ceil();

    final clipper = _PolygonClipper(polygonPoints);

    final tiles = <Widget>[];
    for (var k = kMin; k <= kMax; k++) {
      final idx = ((k % count) + count) % count;
      final entry = entries.isNotEmpty ? entries[idx] : null;
      final fallbackIdx =
          ((k + fallbackOffset) % _fallbackAssets.length +
                  _fallbackAssets.length) %
              _fallbackAssets.length;
      final left = baseOrigin + k * stride + shift;

      tiles.add(
        Positioned(
          key: ValueKey('heritage_mosaic_${rowId}_$k'),
          left: left,
          top: 0,
          width: tileBoxW,
          height: rowHeight,
          child: _MosaicPhotoTile(
            entry: entry,
            image: _buildPhotoImage(entry, fallbackIdx),
            clipper: clipper,
            accent: accent,
            isDark: isDark,
            onTap: entry != null
                ? () => widget.onSelectPlace(entry.place)
                : null,
          ),
        ),
      );
    }

    return SizedBox(
      width: viewportWidth,
      height: rowHeight,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: tiles,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = widget.isWide;
    final accent = palette.isDark ? palette.skyAccent : AppColors.primaryBlue;
    final bandBg = palette.scaffoldBg;

    final photoPane = isWide
        ? _buildHoneycombPane(palette, accent)
        : _buildMobileChevronMosaicPane(palette, accent);

    final verticalDivider = Container(
      width: 1.2,
      height: 360,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: palette.isDark ? 0.55 : 0.42),
            accent.withValues(alpha: palette.isDark ? 0.55 : 0.42),
            accent.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.18, 0.82, 1.0],
        ),
      ),
    );

    final compactMobile = !isWide && widget.fillViewportHeight;

    final textPane = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 44 : 20,
        vertical: isWide ? 42 : (compactMobile ? 18 : 28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 3 dikey ince marka çizgisi (artehukuk tarzı sade vurgu)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                Container(
                  width: 1.5,
                  height: 22,
                  color: accent.withValues(alpha: i == 1 ? 0.95 : 0.48),
                ),
                if (i < 2) const SizedBox(width: 4),
              ],
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  'ARŞİV VE YÜRÜYÜŞ REHBERİ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compactMobile ? 12 : 20),
          Text(
            'Geçmişin İzlerini Bugünün Haritasında Buluşturuyoruz',
            style: TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: isWide ? 32 : (compactMobile ? 22 : 24),
              fontWeight: FontWeight.w500,
              color: palette.heading,
              height: 1.22,
            ),
          ),
          SizedBox(height: compactMobile ? 10 : 16),
          Text(
            'Eski ve yeni arşiv fotoğrafları, özgün tarihçe notları ve sokak bazlı yürüyüş rotalarıyla Çanakkale\'nin tarihî belleğini sade bir deneyimde keşfedin.',
            style: TextStyle(
              fontSize: compactMobile ? 13.5 : 14,
              height: compactMobile ? 1.55 : 1.7,
              color: palette.mutedInk,
            ),
          ),
          SizedBox(height: compactMobile ? 16 : 26),
          OutlinedButton.icon(
            onPressed: widget.onOpenDirectory,
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.heading,
              side: BorderSide(
                color: accent.withValues(alpha: 0.72),
                width: 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(3),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 15,
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            icon: Icon(
              Icons.location_city_outlined,
              size: 17,
              color: accent,
            ),
            label: const Text('Durakları Listele'),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bandBg,
        border: widget.fillViewportHeight
            ? null
            : Border(
                top: BorderSide(color: palette.border, width: 1),
                bottom: BorderSide(color: palette.border, width: 1),
              ),
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 1, child: photoPane),
                verticalDivider,
                Expanded(
                  flex: 1,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: textPane,
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.fillViewportHeight)
                  Expanded(child: photoPane)
                else
                  photoPane,
                textPane,
              ],
            ),
    );
  }
}

Path _buildFlatTopHexagonPath(Size size) {
  final cx = size.width / 2;
  final cy = size.height / 2;
  final rx = size.width / 2;
  final ry = size.height / 2;
  final path = Path();
  for (var i = 0; i < 6; i++) {
    final angle = (math.pi / 3) * i;
    final x = cx + rx * math.cos(angle);
    final y = cy + ry * (math.sin(angle) / (math.sqrt(3) / 2));
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  path.close();
  return path;
}

class _HexagonClipper extends CustomClipper<Path> {
  const _HexagonClipper();

  @override
  Path getClip(Size size) => _buildFlatTopHexagonPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _HexagonShapePainter extends CustomPainter {
  const _HexagonShapePainter({
    required this.fillColor,
  });

  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildFlatTopHexagonPath(size);
    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _HexagonShapePainter oldDelegate) {
    return oldDelegate.fillColor != fillColor;
  }
}

class _HexPhotoTile extends StatefulWidget {
  const _HexPhotoTile({
    super.key,
    required this.entry,
    required this.image,
    required this.accent,
    required this.isDark,
    required this.labelHorizontalInset,
    required this.onTap,
  });

  final _HexPhotoEntry? entry;
  final Widget image;
  final Color accent;
  final bool isDark;
  final double labelHorizontalInset;
  final VoidCallback? onTap;

  @override
  State<_HexPhotoTile> createState() => _HexPhotoTileState();
}

class _HexPhotoTileState extends State<_HexPhotoTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final placeName = widget.entry?.place.name;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isHovered ? 1.04 : 1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: ClipPath(
            clipper: const _HexagonClipper(),
            child: Stack(
              fit: StackFit.expand,
              children: [
                widget.image,
                AnimatedOpacity(
                  opacity: _isHovered ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.deepSea.withValues(alpha: 0.06),
                          AppColors.deepSea.withValues(alpha: 0.68),
                        ],
                      ),
                    ),
                  ),
                ),
                if (placeName != null && placeName.isNotEmpty)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _isHovered ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            widget.labelHorizontalInset,
                            0,
                            widget.labelHorizontalInset,
                            14,
                          ),
                          child: Text(
                            placeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                              shadows: [
                                Shadow(
                                  color: Color(0xAA000000),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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

class _PolygonClipper extends CustomClipper<Path> {
  const _PolygonClipper(this.points);

  final List<Offset> points;

  @override
  Path getClip(Size size) {
    final path = Path();
    if (points.isEmpty) return path;
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _PolygonClipper oldClipper) {
    if (oldClipper.points.length != points.length) return true;
    for (var i = 0; i < points.length; i++) {
      if (oldClipper.points[i] != points[i]) return true;
    }
    return false;
  }
}

class _MosaicPhotoTile extends StatefulWidget {
  const _MosaicPhotoTile({
    required this.entry,
    required this.image,
    required this.clipper,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  final _HexPhotoEntry? entry;
  final Widget image;
  final CustomClipper<Path> clipper;
  final Color accent;
  final bool isDark;
  final VoidCallback? onTap;

  @override
  State<_MosaicPhotoTile> createState() => _MosaicPhotoTileState();
}

class _MosaicPhotoTileState extends State<_MosaicPhotoTile> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final placeName = widget.entry?.place.name;
    final active = _isHovered || _isPressed;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: ClipPath(
        clipper: widget.clipper,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown:
              widget.onTap != null ? (_) => setState(() => _isPressed = true) : null,
          onTapUp:
              widget.onTap != null ? (_) => setState(() => _isPressed = false) : null,
          onTapCancel:
              widget.onTap != null ? () => setState(() => _isPressed = false) : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(
                scale: active ? 1.05 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: widget.image,
              ),
              AnimatedOpacity(
                opacity: active ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.deepSea.withValues(alpha: 0.06),
                        AppColors.deepSea.withValues(alpha: 0.68),
                      ],
                    ),
                  ),
                ),
              ),
              if (placeName != null && placeName.isNotEmpty)
                Align(
                  alignment: Alignment.bottomLeft,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: active ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Text(
                          placeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            shadows: [
                              Shadow(
                                color: Color(0xAA000000),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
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

/// Ana menüde Arşiv bandı ile Tarihî Yerler vitrini arasında yer alan
/// "Nereleri Görmek İstiyorsun? Rota Oluştur!" kişisel rota planlayıcı bölümü.
class _EditorialCustomRouteBand extends StatelessWidget {
  const _EditorialCustomRouteBand({
    required this.isWide,
    required this.places,
    required this.savedRouteIds,
    required this.onCreateRoute,
    required this.onOpenSavedRoute,
    this.fillViewportHeight = false,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final List<String> savedRouteIds;
  final VoidCallback onCreateRoute;
  final ValueChanged<List<String>> onOpenSavedRoute;
  final bool fillViewportHeight;

  List<HistoricalPlace> _resolveSavedStops() {
    if (savedRouteIds.isEmpty || places.isEmpty) return const [];
    final byId = {for (final p in places) p.id: p};
    return [
      for (final id in savedRouteIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.isDark ? palette.skyAccent : AppColors.primaryBlue;
    final savedStops = _resolveSavedStops();

    final alignLeft = !isWide && fillViewportHeight;

    final leftColumn = Column(
      crossAxisAlignment:
          alignLeft ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              Container(
                width: 1.5,
                height: 20,
                color: accent.withValues(alpha: i == 1 ? 0.95 : 0.45),
              ),
              if (i < 2) const SizedBox(width: 4),
            ],
            const SizedBox(width: 14),
            Flexible(
              child: Text(
                'KİŞİSEL GEZİ PLANLAYICI',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.0,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Nereleri Görmek İstiyorsun?',
          textAlign: alignLeft ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            fontSize: isWide ? 36 : 26,
            fontWeight: FontWeight.w500,
            color: palette.heading,
            height: 1.18,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'İlgini çeken tarihî durakları kendin seç, gezi sıranı belirle ve sana özel Çanakkale turunun tadına bak!',
          textAlign: alignLeft ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.68,
            color: palette.mutedInk,
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: alignLeft ? WrapAlignment.start : WrapAlignment.center,
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              key: const ValueKey('main_menu_create_route_button'),
              onPressed: onCreateRoute,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              icon: const Icon(Icons.alt_route_rounded, size: 18),
              label: Text(
                savedStops.isNotEmpty ? 'Rotanı Düzenle' : 'Rota Oluştur!',
              ),
            ),
            if (savedStops.isNotEmpty)
              OutlinedButton.icon(
                key: const ValueKey('main_menu_open_saved_route_button'),
                onPressed: () => onOpenSavedRoute(
                  savedStops.map((p) => p.id).toList(growable: false),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.heading,
                  side: BorderSide(
                    color: accent.withValues(alpha: 0.72),
                    width: 1,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
                icon: Icon(Icons.map_outlined, size: 17, color: accent),
                label: Text('Kayıtlı Rotayı Aç (${savedStops.length} Durak)'),
              ),
          ],
        ),
      ],
    );

    const rightCard = _CustomRouteMapGraphic();

    final bandBg = palette.isDark
        ? palette.pageBg
        : AppColors.softSky.withValues(alpha: 0.55);

    return Container(
      key: const ValueKey('main_menu_custom_route_band'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: bandBg,
        border: fillViewportHeight
            ? null
            : Border(
                bottom: BorderSide(color: palette.border, width: 1),
              ),
      ),
      child: isWide
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 52,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: leftColumn,
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: rightCard,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 20,
                vertical: fillViewportHeight ? 20 : 34,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (fillViewportHeight)
                    const Expanded(child: rightCard)
                  else
                    rightCard,
                  SizedBox(height: fillViewportHeight ? 14 : 28),
                  leftColumn,
                ],
              ),
            ),
    );
  }
}

class _CustomRouteMapGraphic extends StatelessWidget {
  const _CustomRouteMapGraphic();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final graphicColor =
        palette.isDark ? palette.skyAccent : AppColors.primaryBlue;
    final numberColor = palette.isDark ? palette.scaffoldBg : AppColors.white;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.hasBoundedHeight ? constraints.maxHeight : 430.0;
        final scale = (h / 430.0).clamp(0.58, 1.0);
        final dotRadius = 23.0 * scale;

        final p1 = Offset(w * 0.80, h * 0.14);
        final p2 = Offset(w * 0.54, h * 0.48);
        final p3 = Offset(w * 0.20, h * 0.86);

        final labelStyle = TextStyle(
          fontSize: 26.0 * scale,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: graphicColor,
        );

        Widget buildDot(Offset center, String number) {
          return Positioned(
            left: center.dx - dotRadius,
            top: center.dy - dotRadius,
            width: dotRadius * 2,
            height: dotRadius * 2,
            child: Container(
              decoration: BoxDecoration(
                color: graphicColor,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                number,
                style: TextStyle(
                  fontSize: 20.0 * scale,
                  fontWeight: FontWeight.w800,
                  color: numberColor,
                ),
              ),
            ),
          );
        }

        return SizedBox(
          height: h,
          width: double.infinity,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _CustomRouteMapPainter(
                    color: graphicColor,
                    p1: p1,
                    p2: p2,
                    p3: p3,
                  ),
                ),
              ),
              buildDot(p1, '1'),
              buildDot(p2, '2'),
              buildDot(p3, '3'),
              // 1. Durak: Seç (sağ üst noktanın solunda)
              Positioned(
                right: (w - p1.dx) + dotRadius + (14.0 * scale),
                top: p1.dy - (19.0 * scale),
                child: Text('Seç', style: labelStyle),
              ),
              // 2. Durak: Sırala (orta noktanın üzerinde)
              Positioned(
                left: p2.dx - 70,
                width: 140,
                top: p2.dy - dotRadius - (42.0 * scale),
                child: Text(
                  'Sırala',
                  textAlign: TextAlign.center,
                  style: labelStyle,
                ),
              ),
              // 3. Durak: Gez! (sol alt noktanın sağında)
              Positioned(
                left: p3.dx + dotRadius + (14.0 * scale),
                top: p3.dy - (19.0 * scale),
                child: Text('Gez!', style: labelStyle),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CustomRouteMapPainter extends CustomPainter {
  const _CustomRouteMapPainter({
    required this.color,
    required this.p1,
    required this.p2,
    required this.p3,
  });

  final Color color;
  final Offset p1;
  final Offset p2;
  final Offset p3;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final leftBend = Offset(w * 0.30, h * 0.31);
    final rightBend = Offset(w * 0.79, h * 0.59);

    final routePath = Path()
      ..moveTo(p1.dx, p1.dy)
      ..cubicTo(
        w * 0.62,
        h * 0.24,
        leftBend.dx,
        h * 0.17,
        leftBend.dx,
        leftBend.dy,
      )
      ..cubicTo(
        leftBend.dx,
        h * 0.45,
        w * 0.42,
        p2.dy,
        p2.dx,
        p2.dy,
      )
      ..cubicTo(
        w * 0.68,
        p2.dy,
        rightBend.dx,
        h * 0.47,
        rightBend.dx,
        rightBend.dy,
      )
      ..cubicTo(
        rightBend.dx,
        h * 0.74,
        w * 0.24,
        h * 0.65,
        p3.dx,
        p3.dy,
      );

    final dashPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;

    const dashLength = 17.0;
    const dashGap = 13.5;
    for (final metric in routePath.computeMetrics()) {
      var distance = 30.0;
      final endLimit = math.max(30.0, metric.length - 30.0);
      while (distance < endLimit) {
        final next = math.min(distance + dashLength, endLimit);
        canvas.drawPath(metric.extractPath(distance, next), dashPaint);
        distance += dashLength + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CustomRouteMapPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.p1 != p1 ||
        oldDelegate.p2 != p2 ||
        oldDelegate.p3 != p3;
  }
}

/// Üst menüdeki seçenekler için diğer editöryal bantlarla aynı görsel dilde
/// hazırlanmış, 50/50 metin + görsel yer tutucu (placeholder) bölümü.
class _EditorialFeaturePlaceholderBand extends StatelessWidget {
  const _EditorialFeaturePlaceholderBand({
    required this.bandKey,
    required this.buttonKey,
    required this.isWide,
    required this.tintedBackground,
    required this.visualOnLeft,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.icon,
    required this.placeholderBadge,
    required this.placeholderCaption,
    required this.useFilledButton,
    required this.onAction,
    this.customVisual,
    this.fullBleedVisual = false,
    this.fillViewportHeight = false,
  });

  final Key bandKey;
  final Key buttonKey;
  final bool isWide;
  final bool tintedBackground;
  final bool visualOnLeft;
  final String eyebrow;
  final String title;
  final String description;
  final String buttonLabel;
  final IconData icon;
  final String placeholderBadge;
  final String placeholderCaption;
  final bool useFilledButton;
  final VoidCallback onAction;
  final Widget? customVisual;
  final bool fullBleedVisual;
  final bool fillViewportHeight;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.isDark ? palette.skyAccent : AppColors.primaryBlue;
    final bandBg = tintedBackground
        ? (palette.isDark
            ? palette.pageBg
            : AppColors.softSky.withValues(alpha: 0.55))
        : palette.scaffoldBg;

    final actionButton = useFilledButton
        ? FilledButton.icon(
            key: buttonKey,
            onPressed: onAction,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(3),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 16,
              ),
              textStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            icon: Icon(icon, size: 18),
            label: Text(buttonLabel),
          )
        : OutlinedButton.icon(
            key: buttonKey,
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.heading,
              side: BorderSide(
                color: accent.withValues(alpha: 0.72),
                width: 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(3),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 15,
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            icon: Icon(icon, size: 17, color: accent),
            label: Text(buttonLabel),
          );

    final compactMobile = !isWide && fillViewportHeight;
    final alignLeft = visualOnLeft || compactMobile;
    final textAlign = alignLeft ? TextAlign.left : TextAlign.center;
    final crossAlign =
        alignLeft ? CrossAxisAlignment.start : CrossAxisAlignment.center;

    final textColumn = Column(
      crossAxisAlignment: crossAlign,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              Container(
                width: 1.5,
                height: 20,
                color: accent.withValues(alpha: i == 1 ? 0.95 : 0.45),
              ),
              if (i < 2) const SizedBox(width: 4),
            ],
            const SizedBox(width: 14),
            Flexible(
              child: Text(
                eyebrow,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.0,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: compactMobile ? 12 : 18),
        Text(
          title,
          textAlign: textAlign,
          style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            fontSize: isWide ? 34 : (compactMobile ? 24 : 25),
            fontWeight: FontWeight.w500,
            color: palette.heading,
            height: 1.18,
            letterSpacing: -0.2,
          ),
        ),
        SizedBox(height: compactMobile ? 10 : 14),
        Text(
          description,
          textAlign: textAlign,
          style: TextStyle(
            fontSize: compactMobile ? 13.5 : 14,
            height: compactMobile ? 1.56 : 1.68,
            color: palette.mutedInk,
          ),
        ),
        SizedBox(height: compactMobile ? 18 : 24),
        actionButton,
      ],
    );

    final visualPane = customVisual ??
        _EditorialPlaceholderVisual(
          isWide: isWide,
          icon: icon,
          badge: placeholderBadge,
          caption: placeholderCaption,
          accent: accent,
        );

    final verticalDivider = Container(
      width: 1.2,
      height: 280,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: palette.isDark ? 0.48 : 0.36),
            accent.withValues(alpha: palette.isDark ? 0.48 : 0.36),
            accent.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.18, 0.82, 1.0],
        ),
      ),
    );

    return Container(
      key: bandKey,
      width: double.infinity,
      decoration: BoxDecoration(
        color: bandBg,
        border: fillViewportHeight
            ? null
            : Border(
                bottom: BorderSide(color: palette.border, width: 1),
              ),
      ),
      child: isWide
          ? (fullBleedVisual
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1260),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: visualOnLeft
                            ? [
                                Expanded(
                                  flex: 6,
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 640),
                                      child: visualPane,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 24),
                                verticalDivider,
                                const SizedBox(width: 32),
                                Expanded(
                                  flex: 5,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 48,
                                      ),
                                      child: ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 500),
                                        child: textColumn,
                                      ),
                                    ),
                                  ),
                                ),
                              ]
                            : [
                                Expanded(
                                  flex: 5,
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 48,
                                      ),
                                      child: ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 480),
                                        child: textColumn,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 32),
                                verticalDivider,
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 6,
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 640),
                                      child: visualPane,
                                    ),
                                  ),
                                ),
                              ],
                      ),
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1260),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 48,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: visualOnLeft
                            ? [
                                Expanded(
                                  flex: 6,
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 640),
                                      child: visualPane,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 24),
                                verticalDivider,
                                const SizedBox(width: 32),
                                Expanded(
                                  flex: 5,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 500),
                                      child: textColumn,
                                    ),
                                  ),
                                ),
                              ]
                            : [
                                Expanded(
                                  flex: 5,
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 480),
                                      child: textColumn,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 32),
                                verticalDivider,
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 6,
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 640),
                                      child: visualPane,
                                    ),
                                  ),
                                ),
                              ],
                      ),
                    ),
                  ),
                ))
          : (fullBleedVisual
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (fillViewportHeight)
                      Expanded(child: visualPane)
                    else
                      visualPane,
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        fillViewportHeight ? 18 : 26,
                        20,
                        fillViewportHeight ? 22 : 34,
                      ),
                      child: textColumn,
                    ),
                  ],
                )
              : Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    fillViewportHeight ? 16 : 34,
                    20,
                    fillViewportHeight ? 22 : 34,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (fillViewportHeight)
                        Expanded(child: visualPane)
                      else
                        visualPane,
                      SizedBox(height: fillViewportHeight ? 16 : 26),
                      textColumn,
                    ],
                  ),
                )),
    );
  }
}

class _CurrentPhotoEntry {
  const _CurrentPhotoEntry({
    required this.place,
    required this.photo,
  });

  final HistoricalPlace place;
  final PlacePhoto photo;
}

/// Veritabanındaki güncel / yeni (`PhotoPeriod.current`) işaretli fotoğrafları
/// iki sütunlu, kaydırılmış (staggered) tam yükseklik kolaj düzeninde gösterir.
class _CurrentPhotosStaggeredGrid extends StatefulWidget {
  const _CurrentPhotosStaggeredGrid({
    required this.isWide,
    required this.places,
    required this.allowNetworkPhotos,
    required this.onSelectPlace,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final ValueChanged<HistoricalPlace> onSelectPlace;

  @override
  State<_CurrentPhotosStaggeredGrid> createState() =>
      _CurrentPhotosStaggeredGridState();
}

class _CurrentPhotosStaggeredGridState
    extends State<_CurrentPhotosStaggeredGrid>
    with SingleTickerProviderStateMixin {
  static const List<String> _fallbackAssets = [
    'assets/images/cimenlik_kalesi/2.jpg',
    'assets/images/truva_ati/1.jpg',
    'assets/images/truva_ati/2.jpg',
    'assets/images/saat_kulesi/1.jpg',
    'assets/images/yali_camii/1.jpg',
  ];

  static const double _desktopScrollSpeedPxPerSec = 26.0;
  static const double _mobileScrollSpeedPxPerSec = 20.0;

  final ValueNotifier<double> _scrollPx = ValueNotifier<double>(0.0);
  Ticker? _ticker;
  Duration? _lastTickElapsed;
  bool _isPausedByHover = false;

  List<_CurrentPhotoEntry?> _col1Entries = const [];
  List<_CurrentPhotoEntry?> _col2Entries = const [];
  String _lastPlacesSignature = '';

  @override
  void initState() {
    super.initState();
    _resolveCurrentPhotoColumns();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _CurrentPhotosStaggeredGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    final signature = _computePlacesSignature(widget.places);
    if (signature != _lastPlacesSignature ||
        oldWidget.allowNetworkPhotos != widget.allowNetworkPhotos) {
      _resolveCurrentPhotoColumns();
    }
    if (oldWidget.allowNetworkPhotos != widget.allowNetworkPhotos) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    if (!widget.allowNetworkPhotos) {
      _ticker?.stop();
      _lastTickElapsed = null;
      return;
    }
    _ticker ??= createTicker(_handleTick);
    if (!_ticker!.isActive) {
      _lastTickElapsed = null;
      _ticker!.start();
    }
  }

  void _handleTick(Duration elapsed) {
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null || _isPausedByHover) return;

    final dtSeconds = (elapsed - prev).inMicroseconds / 1000000.0;
    if (dtSeconds <= 0 || dtSeconds > 0.25) return;

    final speed = widget.isWide
        ? _desktopScrollSpeedPxPerSec
        : _mobileScrollSpeedPxPerSec;
    _scrollPx.value += dtSeconds * speed;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _scrollPx.dispose();
    super.dispose();
  }

  String _computePlacesSignature(List<HistoricalPlace> places) {
    if (places.isEmpty) return '';
    return places
        .map(
          (p) =>
              '${p.id}:${p.photos.map((photo) => '${photo.assetPath}|${photo.caption}').join(',')}',
        )
        .join('||');
  }

  bool _isUsablePhoto(PlacePhoto photo) {
    return photo.assetPath.isNotEmpty &&
        (widget.allowNetworkPhotos || !photo.isNetworkImage);
  }

  void _resolveCurrentPhotoColumns() {
    _lastPlacesSignature = _computePlacesSignature(widget.places);

    // Her mekanın güncel/yeni (PhotoPeriod.current) işaretli tüm fotoğraflarını topla.
    final perPlaceQueues = <List<_CurrentPhotoEntry>>[];
    for (final place in widget.places) {
      final currentPhotos = place.photos
          .where((photo) =>
              _isUsablePhoto(photo) && photo.period == PhotoPeriod.current)
          .map((photo) => _CurrentPhotoEntry(place: place, photo: photo))
          .toList();
      if (currentPhotos.isNotEmpty) {
        perPlaceQueues.add(currentPhotos);
      }
    }

    // Mekanlar arasında sırayla (round-robin) dizerek veritabanındaki tüm güncel
    // fotoğrafları dengeli çeşitlilikle sıraya al.
    final ordered = <_CurrentPhotoEntry>[];
    var depth = 0;
    while (true) {
      var addedAny = false;
      for (final queue in perPlaceQueues) {
        if (depth < queue.length) {
          ordered.add(queue[depth]);
          addedAny = true;
        }
      }
      if (!addedAny) break;
      depth++;
    }

    if (ordered.isEmpty) {
      _col1Entries = const [null, null, null];
      _col2Entries = const [null, null, null];
      return;
    }

    if (ordered.length == 1) {
      _col1Entries = [ordered.first];
      _col2Entries = [ordered.first];
      return;
    }

    final col1 = <_CurrentPhotoEntry?>[];
    final col2 = <_CurrentPhotoEntry?>[];
    for (var i = 0; i < ordered.length; i++) {
      if (i.isEven) {
        col1.add(ordered[i]);
      } else {
        col2.add(ordered[i]);
      }
    }
    _col1Entries = col1;
    _col2Entries = col2;
  }

  Widget _buildPhotoImage(_CurrentPhotoEntry? entry, int fallbackIndex) {
    final fallbackAsset =
        _fallbackAssets[fallbackIndex % _fallbackAssets.length];

    Widget fallback() {
      return Image.asset(
        fallbackAsset,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.deepSea, AppColors.navy],
            ),
          ),
        ),
      );
    }

    final photo = entry?.photo;
    if (photo != null && photo.assetPath.isNotEmpty) {
      if (photo.isDataUri) {
        final bytes = photo.decodeDataUri();
        if (bytes != null) {
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback(),
          );
        }
      }
      if (photo.isNetworkImage && widget.allowNetworkPhotos) {
        return Image.network(
          ApiConfig.resolveMediaUrl(photo.assetPath),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback(),
        );
      }
      if (!photo.isNetworkImage) {
        return Image.asset(
          photo.assetPath,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback(),
        );
      }
    }

    return fallback();
  }

  List<Widget> _buildVisibleColumnTiles({
    required int columnIndex,
    required List<_CurrentPhotoEntry?> entries,
    required double left,
    required double initialOffset,
    required double scrollPx,
    required double colWidth,
    required double tileHeight,
    required double gap,
    required double paneHeight,
    required Color borderColor,
  }) {
    if (entries.isEmpty) return const [];

    final step = tileHeight + gap;
    final firstK = ((scrollPx - initialOffset - tileHeight) / step).floor() + 1;
    final lastK = ((paneHeight + scrollPx - initialOffset) / step).ceil() - 1;
    final count = entries.length;

    final tiles = <Widget>[];
    for (var k = firstK; k <= lastK; k++) {
      final entryIndex = ((k % count) + count) % count;
      final entry = entries[entryIndex];
      final top = initialOffset + k * step - scrollPx;
      final fallbackIndex = (entryIndex * 2) + columnIndex;
      final labelAlignment = (top + tileHeight <= paneHeight - 16)
          ? Alignment.bottomLeft
          : Alignment.topLeft;

      tiles.add(
        Positioned(
          key: ValueKey('map_current_photo_col_${columnIndex}_k_$k'),
          left: left,
          top: top,
          width: colWidth,
          height: tileHeight,
          child: _StaggeredPhotoTile(
            entry: entry,
            image: _buildPhotoImage(entry, fallbackIndex),
            borderColor: borderColor,
            labelAlignment: labelAlignment,
            onTap: entry != null
                ? () => widget.onSelectPlace(entry.place)
                : null,
          ),
        ),
      );
    }
    return tiles;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = widget.isWide;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 580.0;
        final gap = isWide ? 14.0 : 10.0;
        final leftInset = isWide ? 0.0 : 10.0;
        final rightInset = isWide ? 0.0 : 10.0;
        final colWidth =
            ((maxW - leftInset - rightInset - gap) / 2).clamp(110.0, 360.0);

        final paneHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : (isWide
                ? (colWidth * 2.18).clamp(430.0, 520.0)
                : (colWidth * 1.92).clamp(280.0, 340.0));
        final tileHeight = math.max(96.0, paneHeight * 0.48);

        final col1Left = leftInset;
        final col2Left = leftInset + colWidth + gap;

        // Sol sütun üstte küçük boşlukla, sağ sütun üstten kırpılmış kaydırılmış düzende başlar.
        final col1InitialOffset = gap;
        final col2InitialOffset = -tileHeight * 0.44;

        final borderColor = palette.isDark
            ? Colors.white.withValues(alpha: 0.08)
            : palette.border.withValues(alpha: 0.55);

        return MouseRegion(
          onEnter: (_) => _isPausedByHover = true,
          onExit: (_) => _isPausedByHover = false,
          child: RepaintBoundary(
            child: SizedBox(
              width: double.infinity,
              height: paneHeight,
              child: ClipRect(
                child: ValueListenableBuilder<double>(
                  valueListenable: _scrollPx,
                  builder: (context, scrollPx, _) {
                    return Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        ..._buildVisibleColumnTiles(
                          columnIndex: 0,
                          entries: _col1Entries,
                          left: col1Left,
                          initialOffset: col1InitialOffset,
                          scrollPx: scrollPx,
                          colWidth: colWidth,
                          tileHeight: tileHeight,
                          gap: gap,
                          paneHeight: paneHeight,
                          borderColor: borderColor,
                        ),
                        ..._buildVisibleColumnTiles(
                          columnIndex: 1,
                          entries: _col2Entries,
                          left: col2Left,
                          initialOffset: col2InitialOffset,
                          scrollPx: scrollPx,
                          colWidth: colWidth,
                          tileHeight: tileHeight,
                          gap: gap,
                          paneHeight: paneHeight,
                          borderColor: borderColor,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StaggeredPhotoTile extends StatefulWidget {
  const _StaggeredPhotoTile({
    required this.entry,
    required this.image,
    required this.borderColor,
    required this.labelAlignment,
    required this.onTap,
  });

  final _CurrentPhotoEntry? entry;
  final Widget image;
  final Color borderColor;
  final Alignment labelAlignment;
  final VoidCallback? onTap;

  @override
  State<_StaggeredPhotoTile> createState() => _StaggeredPhotoTileState();
}

class _StaggeredPhotoTileState extends State<_StaggeredPhotoTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final placeName = widget.entry?.place.name;
    final isTopLabel = widget.labelAlignment == Alignment.topLeft;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: AnimatedScale(
                  scale: _isHovered ? 1.04 : 1.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: widget.image,
                ),
              ),
              Positioned(
                left: -1,
                right: -1,
                top: -1,
                bottom: -1,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _isHovered ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: isTopLabel
                              ? Alignment.topCenter
                              : Alignment.bottomCenter,
                          end: isTopLabel
                              ? Alignment.bottomCenter
                              : Alignment.topCenter,
                          colors: [
                            AppColors.deepSea.withValues(alpha: 0.74),
                            AppColors.deepSea.withValues(alpha: 0.54),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: widget.borderColor, width: 1),
                    ),
                  ),
                ),
              ),
              if (placeName != null && placeName.isNotEmpty)
                Align(
                  alignment: widget.labelAlignment,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _isHovered ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Text(
                          placeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.25,
                            shadows: [
                              Shadow(
                                color: Color(0xAA000000),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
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

class _EditorialPlaceholderVisual extends StatelessWidget {
  const _EditorialPlaceholderVisual({
    required this.isWide,
    required this.icon,
    required this.badge,
    required this.caption,
    required this.accent,
  });

  final bool isWide;
  final IconData icon;
  final String badge;
  final String caption;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final surfaceColor = palette.isDark
        ? palette.elevatedSurface.withValues(alpha: 0.45)
        : AppColors.white.withValues(alpha: 0.72);
    final dashColor = accent.withValues(alpha: palette.isDark ? 0.40 : 0.34);

    return SizedBox(
      height: isWide ? 320 : 230,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashedFramePainter(
          color: dashColor,
          radius: 8,
        ),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(6),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: isWide ? 68 : 56,
                height: isWide ? 68 : 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: palette.isDark ? 0.16 : 0.10),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: isWide ? 30 : 26,
                  color: accent,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                badge,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                  color: accent,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.55,
                    color: palette.mutedInk,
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

class _DashedFramePainter extends CustomPainter {
  const _DashedFramePainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    const dashLength = 8.0;
    const dashGap = 6.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedFramePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

/// Sayfanın alt kısmında yer alan "Kurumumuz — Çanakkale Anadolu İmam Hatip Lisesi" bölümü.
class _EditorialSchoolSection extends StatefulWidget {
  const _EditorialSchoolSection({
    required this.isWide,
    required this.onAboutTap,
    this.fillAvailableHeight = false,
  });

  final bool isWide;
  final VoidCallback onAboutTap;
  final bool fillAvailableHeight;

  @override
  State<_EditorialSchoolSection> createState() =>
      _EditorialSchoolSectionState();
}

class _EditorialSchoolSectionState extends State<_EditorialSchoolSection> {
  static const String _schoolWebsiteUrl = 'https://canakkaleihl.meb.k12.tr/';
  bool _isButtonHovered = false;
  bool _isAboutHovered = false;

  Future<void> _visitSchoolSite() async {
    final opened = await openExternalUrl(_schoolWebsiteUrl);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Resmî site: $_schoolWebsiteUrl'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = widget.isWide;
    final accent = palette.isDark ? AppColors.skyBlue : palette.primary;
    final cardBg = palette.scaffoldBg;
    final titleColor = palette.isDark ? AppColors.white : palette.heading;
    final bodyColor =
        palette.isDark ? const Color(0xFFCDE6DC) : palette.mutedInk;
    final dividerBaseColor =
        palette.isDark ? Colors.white : palette.heading;

    Widget buildSchoolPhoto() {
      return Image.asset(
        'assets/images/canakkale_aihl.jpg',
        fit: BoxFit.cover,
        alignment: Alignment.center,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => Container(
          color: palette.elevatedSurface,
          alignment: Alignment.center,
          child: Icon(
            Icons.school_outlined,
            size: 52,
            color: accent,
          ),
        ),
      );
    }

    final compactMobile = !isWide && widget.fillAvailableHeight;

    final infoWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 2,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'KURUMUMUZ',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.6,
                color: accent,
              ),
            ),
          ],
        ),
        SizedBox(height: compactMobile ? 10 : 18),
        Text(
          'Çanakkale Anadolu\nİmam Hatip Lisesi',
          textAlign: TextAlign.left,
          style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            fontSize: isWide ? 44 : (compactMobile ? 24 : 28),
            fontWeight: FontWeight.w600,
            color: titleColor,
            height: 1.15,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: compactMobile ? 10 : 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Text(
            'Köklerinden aldığı güçle geleceği inşa eden, araştıran, sorgulayan '
            've üreten nesillerin merkezi. Okulumuz, akademik ve kültürel '
            'başarılarının yanı sıra TÜBİTAK projeleriyle bölgesinde öne çıkmaktadır.',
            textAlign: TextAlign.left,
            maxLines: compactMobile ? 4 : null,
            overflow: compactMobile ? TextOverflow.ellipsis : null,
            style: TextStyle(
              fontSize: isWide ? 15.5 : (compactMobile ? 13 : 14),
              height: compactMobile ? 1.48 : 1.75,
              color: bodyColor,
            ),
          ),
        ),
        SizedBox(height: compactMobile ? 12 : 34),
        Wrap(
          alignment: WrapAlignment.start,
          spacing: 12,
          runSpacing: 12,
          children: [
            MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _isButtonHovered = true),
              onExit: (_) => setState(() => _isButtonHovered = false),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: _isButtonHovered
                      ? const Color(0xFF10B981)
                      : AppColors.primaryBlue,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBlue.withValues(
                        alpha: _isButtonHovered ? 0.42 : 0.22,
                      ),
                      blurRadius: _isButtonHovered ? 22 : 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    key: const ValueKey('school_official_site_button'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: _visitSchoolSite,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: compactMobile ? 16 : 24,
                        vertical: compactMobile ? 10 : 14,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Resmî siteyi ziyaret et',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                                color: AppColors.white,
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppColors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _isAboutHovered = true),
              onExit: (_) => setState(() => _isAboutHovered = false),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: _isAboutHovered
                      ? accent.withValues(alpha: palette.isDark ? 0.14 : 0.10)
                      : (palette.isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.transparent),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _isAboutHovered
                        ? accent
                        : (palette.isDark
                            ? Colors.white.withValues(alpha: 0.24)
                            : palette.border),
                    width: 1.2,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    key: const ValueKey('school_about_project_button'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: widget.onAboutTap,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: compactMobile ? 16 : 22,
                        vertical: compactMobile ? 10 : 14,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: _isAboutHovered ? accent : titleColor,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Proje Hakkında',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                                color: _isAboutHovered ? accent : titleColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final cardContent = isWide
        ? Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1480),
              child: Padding(
                padding: const EdgeInsets.only(left: 36),
                child: Stack(
                  children: [
                    // Sol tarafta 16:9 okul görselinin tamamı kırpılmadan görünür
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: 0.56,
                        heightFactor: 1.0,
                        child: buildSchoolPhoto(),
                      ),
                    ),
                    // Hem soldan hem sağdan koyu zemine yumuşak geçiş
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              cardBg,
                              cardBg.withValues(alpha: 0.50),
                              cardBg.withValues(alpha: 0.0),
                              cardBg.withValues(alpha: 0.0),
                              cardBg.withValues(alpha: 0.55),
                              cardBg,
                              cardBg,
                            ],
                            stops: const [
                              0.0,
                              0.04,
                              0.10,
                              0.45,
                              0.51,
                              0.56,
                              1.0,
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Sağ tarafta dikey ayırıcı çizgi + sola hizalı içerik sütunu
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 460),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Expanded(flex: 15, child: SizedBox()),
                          Expanded(
                            flex: 10,
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(28, 52, 36, 52),
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    top: 4,
                                    bottom: 4,
                                    width: 2,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(2),
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            dividerBaseColor.withValues(
                                              alpha: palette.isDark
                                                  ? 0.25
                                                  : 0.14,
                                            ),
                                            dividerBaseColor.withValues(
                                              alpha: palette.isDark
                                                  ? 0.85
                                                  : 0.45,
                                            ),
                                            dividerBaseColor.withValues(
                                              alpha: palette.isDark
                                                  ? 0.25
                                                  : 0.14,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 34),
                                    child: infoWidget,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize:
                compactMobile ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (compactMobile)
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      buildSchoolPhoto(),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              cardBg.withValues(alpha: 0.0),
                              cardBg.withValues(alpha: 0.0),
                              cardBg,
                            ],
                            stops: const [0.0, 0.65, 1.0],
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 250,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      buildSchoolPhoto(),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              cardBg.withValues(alpha: 0.0),
                              cardBg.withValues(alpha: 0.0),
                              cardBg,
                            ],
                            stops: const [0.0, 0.65, 1.0],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: compactMobile
                    ? const EdgeInsets.fromLTRB(20, 6, 20, 16)
                    : const EdgeInsets.fromLTRB(24, 10, 24, 40),
                child: infoWidget,
              ),
            ],
          );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBg,
        border: widget.fillAvailableHeight
            ? null
            : Border(
                top: BorderSide(color: palette.border, width: 1),
              ),
      ),
      clipBehavior: Clip.antiAlias,
      child: cardContent,
    );
  }
}

/// Minimalist ince çizgili alt bilgi şeridi.
class _EditorialFooter extends StatelessWidget {
  const _EditorialFooter({
    required this.isWide,
    required this.onOpenMap,
    required this.onOpenDirectory,
    required this.onAboutTap,
  });

  final bool isWide;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenDirectory;
  final VoidCallback onAboutTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    Widget footerLink(String label, VoidCallback onTap) {
      return TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: palette.mutedInk,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        child: Text(label),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.isDark
            ? palette.pageBg
            : AppColors.softSky.withValues(alpha: 0.45),
        border: Border(
          top: BorderSide(color: palette.border, width: 1),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 36 : 20,
        vertical: 28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Wrap(
            spacing: 20,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    palette.isDark
                        ? 'assets/images/adim_adim_canakkale_logo_dark.png'
                        : 'assets/images/adim_adim_canakkale_logo.png',
                    height: 40,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => Text(
                      'Çanakkale Tarih Rehberi',
                      style: TextStyle(
                        fontFamily: 'PlayfairDisplay',
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: palette.heading,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'TÜBİTAK 2204 · Tarih ve Sosyal Kültür Projesi',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 4,
                children: [
                  footerLink('Harita', onOpenMap),
                  footerLink('Duraklar', onOpenDirectory),
                  footerLink('Hakkında', onAboutTap),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

