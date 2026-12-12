import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Colour roles Material's [ColorScheme] has no slot for: swipe actions,
/// boost, verification, and the text greys. Read with `context.patra`.
@immutable
class PatraColors extends ThemeExtension<PatraColors> {
  final Color like;
  final Color pass;
  final Color superLike;
  final Color boost;
  final Color onBoost;

  /// Boost-coloured text or icons on a normal surface.
  final Color boostText;
  final Color verified;
  final Color online;
  final Color success;
  final Color warning;

  /// Secondary text: subtitles and metadata.
  final Color textSecondary;

  /// Tertiary text: timestamps and hints.
  final Color textTertiary;

  /// Bottom gradient behind text on photos.
  final Color photoScrim;

  const PatraColors({
    required this.like,
    required this.pass,
    required this.superLike,
    required this.boost,
    required this.onBoost,
    required this.boostText,
    required this.verified,
    required this.online,
    required this.success,
    required this.warning,
    required this.textSecondary,
    required this.textTertiary,
    required this.photoScrim,
  });

  static const light = PatraColors(
    like: AppColors.like,
    pass: AppColors.pass,
    superLike: AppColors.superLike,
    boost: AppColors.boost,
    onBoost: AppColors.onBoost,
    boostText: AppColors.boostText,
    verified: AppColors.verified,
    online: AppColors.online,
    success: AppColors.success,
    warning: AppColors.warning,
    textSecondary: AppColors.inkSecondary,
    textTertiary: AppColors.inkTertiary,
    photoScrim: AppColors.photoScrim,
  );

  static const dark = PatraColors(
    like: AppColors.brandOnDark,
    pass: AppColors.inkSecondaryDark,
    superLike: Color(0xFF64B5F6),
    boost: AppColors.boost,
    onBoost: AppColors.onBoost,
    boostText: Color(0xFFFFCA28),
    verified: Color(0xFF64B5F6),
    online: Color(0xFF66BB6A),
    success: Color(0xFF66BB6A),
    warning: Color(0xFFFFCA28),
    textSecondary: AppColors.inkSecondaryDark,
    textTertiary: AppColors.inkTertiaryDark,
    photoScrim: AppColors.photoScrim,
  );

  @override
  PatraColors copyWith({
    Color? like,
    Color? pass,
    Color? superLike,
    Color? boost,
    Color? onBoost,
    Color? boostText,
    Color? verified,
    Color? online,
    Color? success,
    Color? warning,
    Color? textSecondary,
    Color? textTertiary,
    Color? photoScrim,
  }) {
    return PatraColors(
      like: like ?? this.like,
      pass: pass ?? this.pass,
      superLike: superLike ?? this.superLike,
      boost: boost ?? this.boost,
      onBoost: onBoost ?? this.onBoost,
      boostText: boostText ?? this.boostText,
      verified: verified ?? this.verified,
      online: online ?? this.online,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      photoScrim: photoScrim ?? this.photoScrim,
    );
  }

  @override
  PatraColors lerp(ThemeExtension<PatraColors>? other, double t) {
    if (other is! PatraColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return PatraColors(
      like: mix(like, other.like),
      pass: mix(pass, other.pass),
      superLike: mix(superLike, other.superLike),
      boost: mix(boost, other.boost),
      onBoost: mix(onBoost, other.onBoost),
      boostText: mix(boostText, other.boostText),
      verified: mix(verified, other.verified),
      online: mix(online, other.online),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      textSecondary: mix(textSecondary, other.textSecondary),
      textTertiary: mix(textTertiary, other.textTertiary),
      photoScrim: mix(photoScrim, other.photoScrim),
    );
  }
}
