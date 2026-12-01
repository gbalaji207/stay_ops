import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// One entry in the desktop sidebar / mobile drawer nav list.
class AppNavDestination {
  const AppNavDestination({
    required this.label,
    required this.icon,
    required this.path,
  });

  final String label;
  final IconData icon;
  final String path;
}

/// Permanent sidebar for wide screens (>= [AppSpacing.mobileBreakpoint]).
/// Expanded (icon + label) or collapsed to an icon rail; [onToggleCollapsed]
/// flips between the two and is persisted by the caller.
class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.destinations,
    required this.location,
    required this.onNavigate,
    this.collapsed = false,
    this.onToggleCollapsed,
  });

  final List<AppNavDestination> destinations;
  final String location;
  final ValueChanged<String> onNavigate;
  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final width =
        collapsed ? AppSpacing.sidebarRailWidth : AppSpacing.sidebarWidth;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: width,
      clipBehavior: Clip.hardEdge,
      padding: EdgeInsets.symmetric(
        vertical: AppSpacing.s24,
        horizontal: collapsed ? AppSpacing.s12 : AppSpacing.s16,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(right: BorderSide(color: colors.border)),
      ),
      // Content is laid out for the final width so labels never wrap
      // mid-animation; the container clips the overflow.
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: 0,
        maxWidth: collapsed
            ? AppSpacing.sidebarRailWidth - AppSpacing.s12 * 2
            : AppSpacing.sidebarWidth - AppSpacing.s16 * 2,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SidebarHeader(
                collapsed: collapsed,
                onToggleCollapsed: onToggleCollapsed,
                colors: colors,
              ),
              for (final d in destinations)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                  child: NavItem(
                    label: d.label,
                    icon: d.icon,
                    active: location.startsWith(d.path),
                    collapsed: collapsed,
                    onTap: () => onNavigate(d.path),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader({
    required this.collapsed,
    required this.onToggleCollapsed,
    required this.colors,
  });

  final bool collapsed;
  final VoidCallback? onToggleCollapsed;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final toggle = onToggleCollapsed == null
        ? null
        : IconButton(
            tooltip: collapsed ? 'Expand menu' : 'Collapse menu',
            onPressed: onToggleCollapsed,
            icon: Icon(
              collapsed ? Icons.chevron_right : Icons.chevron_left,
              color: colors.textSecondary,
            ),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
      child: collapsed
          ? Center(child: toggle)
          : Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.s12),
                    child: Text(
                      'StayOps',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                ?toggle,
              ],
            ),
    );
  }
}

/// One row in the sidebar. Generic: used for both the expanded and the
/// collapsed (icon-only, tooltip) rail states.
class NavItem extends StatelessWidget {
  const NavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.collapsed = false,
  });

  final String label;
  final IconData icon;
  final bool active;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final radius = BorderRadius.circular(AppSpacing.radiusControl);
    final fg = active ? colors.accent : colors.textSecondary;

    final item = Semantics(
      selected: active,
      button: true,
      label: label,
      child: Material(
        color: active ? colors.accentSubtle : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          mouseCursor: SystemMouseCursors.click,
          hoverColor: active ? Colors.transparent : colors.border,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.controlHeight,
            ),
            padding: const EdgeInsets.all(AppSpacing.s12),
            alignment: Alignment.centerLeft,
            child: collapsed
                ? Center(child: Icon(icon, size: 20, color: fg))
                : Row(
                    children: [
                      Icon(icon, size: 20, color: fg),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.w500,
                            color: fg,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    return collapsed ? Tooltip(message: label, child: item) : item;
  }
}
