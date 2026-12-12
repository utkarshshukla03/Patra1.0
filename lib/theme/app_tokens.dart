import 'package:flutter/material.dart';

/// Spacing scale. Use these instead of literal paddings so screens line up.
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Horizontal padding of every full-width screen.
  static const double screen = 20;
  static const EdgeInsets screenPadding =
      EdgeInsets.symmetric(horizontal: screen);

  /// Space to leave at the end of a scrolling tab so the floating nav bar
  /// doesn't cover the last item.
  static const double navBarClearance = 130;
}

/// Corner radii.
abstract final class AppRadius {
  /// Small elements: progress segments, small thumbnails.
  static const double sm = 8;

  /// Inputs, list cards, menus, snackbars.
  static const double md = 12;

  /// Cards, photo tiles, dialogs.
  static const double lg = 20;

  /// Bottom sheets, full-height photo cards.
  static const double xl = 28;

  /// Buttons, chips, badges.
  static const double pill = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));

  static const BorderRadius sheetTop =
      BorderRadius.vertical(top: Radius.circular(xl));
}

/// Component sizes.
abstract final class AppSizes {
  /// Smallest touch target allowed (Material and WCAG guidance).
  static const double minTapTarget = 48;

  static const double buttonHeight = 52;
  static const double buttonHeightSmall = 40;

  static const double iconSm = 16;
  static const double icon = 24;
  static const double iconLg = 32;

  /// Avatar radii.
  static const double avatarSm = 16;
  static const double avatarMd = 24;
  static const double avatarLg = 32;
}

/// Animation durations. Check `MediaQuery.disableAnimationsOf(context)`
/// before running anything decorative.
abstract final class AppDurations {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
}

/// Elevation shadows. Light mode only: in dark mode, use a lighter surface
/// instead of a shadow.
abstract final class AppShadows {
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(color: Color(0x26000000), blurRadius: 20, offset: Offset(0, 8)),
  ];
}
