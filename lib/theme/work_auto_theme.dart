import 'package:material_ui/material_ui.dart';

/// WorkAuto 语义状态色板（Material You 柔和色调 + 严格 WCAG AA 对比度：正文/按钮字 ≥ 4.5:1，图标 ≥ 3:1）。
@immutable
class WorkAutoSemanticColors extends ThemeExtension<WorkAutoSemanticColors> {
  const WorkAutoSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.danger,
    required this.onDanger,
    required this.dangerContainer,
    required this.onDangerContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.cardBorder,
    required this.subtleSurface,
  });

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color danger;
  final Color onDanger;
  final Color dangerContainer;
  final Color onDangerContainer;
  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;
  final Color cardBorder;
  final Color subtleSurface;

  static const light = WorkAutoSemanticColors(
    success: Color(0xFF15803D),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFFDCFCE7),
    onSuccessContainer: Color(0xFF14532D),
    warning: Color(0xFFB45309),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF78350F),
    danger: Color(0xFFB91C1C),
    onDanger: Color(0xFFFFFFFF),
    dangerContainer: Color(0xFFFEE2E2),
    onDangerContainer: Color(0xFF7F1D1D),
    info: Color(0xFF1D4ED8),
    onInfo: Color(0xFFFFFFFF),
    infoContainer: Color(0xFFDBEAFE),
    onInfoContainer: Color(0xFF1E3A8A),
    cardBorder: Color(0xFFE1E8EE),
    subtleSurface: Color(0xFFF0F4F8),
  );

  static const dark = WorkAutoSemanticColors(
    success: Color(0xFF4ADE80),
    onSuccess: Color(0xFF052E16),
    successContainer: Color(0xFF113224),
    onSuccessContainer: Color(0xFFBBF7D0),
    warning: Color(0xFFFBBF24),
    onWarning: Color(0xFF422006),
    warningContainer: Color(0xFF38270D),
    onWarningContainer: Color(0xFFFDE68A),
    danger: Color(0xFFF87171),
    onDanger: Color(0xFF450A0A),
    dangerContainer: Color(0xFF3D161C),
    onDangerContainer: Color(0xFFFECACA),
    info: Color(0xFF60A5FA),
    onInfo: Color(0xFF08203E),
    infoContainer: Color(0xFF162C4E),
    onInfoContainer: Color(0xFFBFDBFE),
    cardBorder: Color(0xFF263447),
    subtleSurface: Color(0xFF182231),
  );

  static WorkAutoSemanticColors of(BuildContext context) {
    final ext = Theme.of(context).extension<WorkAutoSemanticColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  WorkAutoSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? danger,
    Color? onDanger,
    Color? dangerContainer,
    Color? onDangerContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? cardBorder,
    Color? subtleSurface,
  }) {
    return WorkAutoSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      onDangerContainer: onDangerContainer ?? this.onDangerContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      cardBorder: cardBorder ?? this.cardBorder,
      subtleSurface: subtleSurface ?? this.subtleSurface,
    );
  }

  @override
  WorkAutoSemanticColors lerp(
    ThemeExtension<WorkAutoSemanticColors>? other,
    double t,
  ) {
    if (other is! WorkAutoSemanticColors) return this;
    return WorkAutoSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
      onDangerContainer:
          Color.lerp(onDangerContainer, other.onDangerContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      onInfo: Color.lerp(onInfo, other.onInfo, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      subtleSurface: Color.lerp(subtleSurface, other.subtleSurface, t)!,
    );
  }
}

/// 等宽数字样式辅助，确保倒计时、窗口时间与日志耗时对齐且不抖动。
const List<FontFeature> kTabularFigures = [FontFeature.tabularFigures()];

/// 柔和现代的 Material You 轻卡片主题系统（以柔和青蓝为种子，强调 tonal surface 分层与 48dp Android 触控标准）。
class WorkAutoTheme {
  WorkAutoTheme._();

  static const Color _brandSeed = Color(0xFF1F6F78);

  static ThemeData light() {
    final base = ColorScheme.fromSeed(
      seedColor: _brandSeed,
      brightness: Brightness.light,
    );
    final cs = base.copyWith(
      primary: const Color(0xFF1A5E68),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD5EFF2),
      onPrimaryContainer: const Color(0xFF0A3238),
      secondary: const Color(0xFF456268),
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFDCEBEE),
      onSecondaryContainer: const Color(0xFF1A343A),
      surface: const Color(0xFFFFFFFF),
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFF7FAFC),
      surfaceContainer: const Color(0xFFF0F4F8),
      surfaceContainerHigh: const Color(0xFFE5EDF3),
      onSurface: const Color(0xFF102028),
      onSurfaceVariant: const Color(0xFF4B5D67),
      outline: const Color(0xFF8C9EA8),
      outlineVariant: const Color(0xFFDCE5EC),
      error: WorkAutoSemanticColors.light.danger,
      onError: WorkAutoSemanticColors.light.onDanger,
      errorContainer: WorkAutoSemanticColors.light.dangerContainer,
      onErrorContainer: WorkAutoSemanticColors.light.onDangerContainer,
    );
    return _buildTheme(
      cs,
      scaffoldBg: const Color(0xFFF3F6F9),
      semantics: WorkAutoSemanticColors.light,
    );
  }

  static ThemeData dark() {
    final base = ColorScheme.fromSeed(
      seedColor: _brandSeed,
      brightness: Brightness.dark,
    );
    final cs = base.copyWith(
      primary: const Color(0xFF72D0DC),
      onPrimary: const Color(0xFF062C33),
      primaryContainer: const Color(0xFF163D45),
      onPrimaryContainer: const Color(0xFFC5F0F5),
      secondary: const Color(0xFFAECBD0),
      onSecondary: const Color(0xFF163338),
      secondaryContainer: const Color(0xFF223B42),
      onSecondaryContainer: const Color(0xFFD5EAEE),
      surface: const Color(0xFF131D29),
      surfaceContainerLowest: const Color(0xFF0C131C),
      surfaceContainerLow: const Color(0xFF111A26),
      surfaceContainer: const Color(0xFF182433),
      surfaceContainerHigh: const Color(0xFF213042),
      onSurface: const Color(0xFFEAF1F6),
      onSurfaceVariant: const Color(0xFF9EB0BE),
      outline: const Color(0xFF566A7B),
      outlineVariant: const Color(0xFF263447),
      error: WorkAutoSemanticColors.dark.danger,
      onError: WorkAutoSemanticColors.dark.onDanger,
      errorContainer: WorkAutoSemanticColors.dark.dangerContainer,
      onErrorContainer: WorkAutoSemanticColors.dark.onDangerContainer,
    );
    return _buildTheme(
      cs,
      scaffoldBg: const Color(0xFF0C131C),
      semantics: WorkAutoSemanticColors.dark,
    );
  }

  static ThemeData _buildTheme(
    ColorScheme cs, {
    required Color scaffoldBg,
    required WorkAutoSemanticColors semantics,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: scaffoldBg,
      extensions: [semantics],
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: cs.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: cs.primaryContainer,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: cs.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.25,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: semantics.cardBorder),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: semantics.cardBorder,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: cs.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? cs.primary : cs.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
            size: 22,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cs.surface,
        indicatorColor: cs.primaryContainer,
        selectedIconTheme: IconThemeData(color: cs.onPrimaryContainer, size: 22),
        unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant, size: 22),
        selectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: cs.primary,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: cs.onSurfaceVariant,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainerLow,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semantics.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semantics.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: semantics.cardBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(const Size(48, 48)),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: semantics.cardBorder),
      ),
    );
  }
}
