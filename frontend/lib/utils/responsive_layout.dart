import 'package:flutter/widgets.dart';

/// Telefon ve dar ekranlar için merkezi kırılım noktası (mantıksal piksel).
const double kMobileBreakpoint = 720.0;

/// Ekran genişliği telefon/mobil kırılım noktasının altındaysa `true` döner.
bool isMobileViewport(BuildContext context) {
  return MediaQuery.sizeOf(context).width < kMobileBreakpoint;
}
