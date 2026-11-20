import 'package:material_ui/material_ui.dart';

import 'package:readora/app/theme/tokens.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';

class ProgressSegments<T> extends StatelessWidget {
  const ProgressSegments({
    super.key,
    required this.selected,
    required this.options,
    required this.onSelected,
  });
  final T selected;
  final List<(T, String)> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerHighest,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.space4),
        child: Row(
          children: [
            for (final (value, label) in options)
              Expanded(
                child: Semantics(
                  selected: selected == value,
                  button: true,
                  child: Material(
                    shape: const StadiumBorder(),
                    color: selected == value
                        ? colors.surface
                        : Colors.transparent,
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => onSelected(value),
                      child: SizedBox(
                        height: AppTokens.space32,
                        child: Center(
                          child: Text(label, style: theme.textTheme.labelLarge),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ProgressPanel extends StatelessWidget {
  const ProgressPanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppTokens.space16),
      child: child,
    ),
  );
}

Color progressHeatColor(ThemeData theme, int minutes) {
  final level = checkinHeat(minutes);
  if (level == 0) return theme.colorScheme.surfaceContainerHighest;
  final palette = theme.brightness == Brightness.dark
      ? AppTokens.checkinHeatDark
      : AppTokens.checkinHeatLight;
  return palette[level - 1];
}
