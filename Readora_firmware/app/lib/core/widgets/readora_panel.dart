import 'package:material_ui/material_ui.dart';

import '../../app/theme/tokens.dart';

class ReadoraPanel extends StatelessWidget {
  const ReadoraPanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class ReadoraPanelItem extends StatelessWidget {
  const ReadoraPanelItem({
    super.key,
    required this.title,
    required this.description,
    this.onTap,
  });

  final String title;
  final String description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTokens.panelTitle),
        const SizedBox(height: AppTokens.space4),
        Text(
          description,
          style: AppTokens.bodySmall.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
    return onTap == null ? content : InkWell(onTap: onTap, child: content);
  }
}

class ReadoraSegments<T> extends StatelessWidget {
  const ReadoraSegments({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.disabled = const {},
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T>? onSelected;
  final Set<T> disabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final option in options.entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.space4),
              child: Semantics(
                selected: selected == option.key,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space4,
                    ),
                    minimumSize: const Size(0, AppTokens.space32),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    backgroundColor: selected == option.key
                        ? colors.surface
                        : null,
                    foregroundColor: selected == option.key
                        ? colors.onSurface
                        : colors.onSurfaceVariant,
                  ),
                  onPressed: onSelected == null || disabled.contains(option.key)
                      ? null
                      : () => onSelected!(option.key),
                  child: Text(option.value, textAlign: TextAlign.center),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class ReadoraFooter extends StatelessWidget {
  const ReadoraFooter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(AppTokens.space16),
      child: child,
    ),
  );
}
