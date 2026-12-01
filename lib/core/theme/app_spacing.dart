/// Layout constants shared by responsive/desktop widgets (sidebar, shell).
/// Colors and text styles stay on the existing `AppColors` theme extension —
/// this only holds sizes, so dark mode keeps working unmodified.
abstract final class AppSpacing {
  static const double mobileBreakpoint = 600;

  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;

  static const double radiusControl = 8;
  static const double controlHeight = 44;

  static const double sidebarWidth = 232;
  static const double sidebarRailWidth = 72;
}
