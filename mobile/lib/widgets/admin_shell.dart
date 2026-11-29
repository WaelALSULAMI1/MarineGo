import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'centered_content.dart';
import 'language_button.dart';

/// The administration frame. Phones and tablets get an app bar with the navigation as actions; from
/// [Breakpoints.wide] a side navigation appears on the start side (the right in Arabic).
class AdminShell extends StatelessWidget {
  const AdminShell({
    super.key,
    required this.title,
    required this.body,
    required this.onToggleLanguage,
    required this.onBrowseTrips,
    required this.onOpenAccount,
  });

  final String title;
  final Widget body;
  final VoidCallback onToggleLanguage;
  final VoidCallback onBrowseTrips;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= Breakpoints.wide) {
          return Scaffold(
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Sidebar(
                  onToggleLanguage: onToggleLanguage,
                  onBrowseTrips: onBrowseTrips,
                  onOpenAccount: onOpenAccount,
                ),
                Expanded(child: SafeArea(child: body)),
              ],
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            titleSpacing: AppSpacing.md,
            // On the narrowest phones the actions need the room, so the decorative icon is left out.
            title: Row(
              children: [
                if (constraints.maxWidth >= 400) ...[
                  const Icon(Icons.sailing, color: AppColors.cyan),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
              ],
            ),
            actions: [
              IconButton(
                tooltip: l10n.navBrowseTrips,
                color: Colors.white,
                icon: const Icon(Icons.explore_outlined),
                onPressed: onBrowseTrips,
              ),
              IconButton(
                tooltip: l10n.account,
                color: Colors.white,
                icon: const Icon(Icons.account_circle_outlined),
                onPressed: onOpenAccount,
              ),
              LanguageButton(onPressed: onToggleLanguage),
            ],
          ),
          body: body,
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.onToggleLanguage, required this.onBrowseTrips, required this.onOpenAccount});

  final VoidCallback onToggleLanguage;
  final VoidCallback onBrowseTrips;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.navy,
      child: SafeArea(
        child: SizedBox(
          width: 264,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  child: Row(
                    children: [
                      const Icon(Icons.sailing, color: AppColors.cyan, size: 28),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.appTitle,
                              style: textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                            Text(l10n.adminConsoleLabel, style: textTheme.bodySmall?.copyWith(color: Colors.white70)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                _NavItem(icon: Icons.fact_check_outlined, label: l10n.adminDashboardTitle, selected: true),
                _NavItem(icon: Icons.explore_outlined, label: l10n.navBrowseTrips, onTap: onBrowseTrips),
                _NavItem(icon: Icons.account_circle_outlined, label: l10n.account, onTap: onOpenAccount),
                const Spacer(),
                const Divider(color: Colors.white24),
                const SizedBox(height: AppSpacing.sm),
                Align(alignment: AlignmentDirectional.centerStart, child: LanguageButton(onPressed: onToggleLanguage)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, this.onTap, this.selected = false});

  final IconData icon;
  final String label;
  /// Null for the current page, which is shown as selected and is not a button.
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : Colors.white70;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Semantics(
        selected: selected,
        button: onTap != null,
        child: Material(
          color: selected ? Colors.white.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: Colors.white.withValues(alpha: 0.06),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md - 4, vertical: AppSpacing.sm + 2),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: selected ? AppColors.cyan : Colors.transparent, width: 3),
                ),
              ),
              child: Row(
                children: [
                  Icon(icon, color: selected ? AppColors.cyan : color, size: 22),
                  const SizedBox(width: AppSpacing.md - 4),
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: color,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
