import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../core/strings/app_strings.dart';
import '../features/audio/application/audio_controller.dart';
import '../features/audio/presentation/audio_screens.dart';
import '../features/sessions/data/sessions_repository.dart';
import '../features/sessions/domain/reading_session.dart';

import 'package:readora/features/home/presentation/reader_home_screen.dart';

import 'theme/tokens.dart';

class ReaderShell extends ConsumerWidget {
  const ReaderShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = GoRouter.of(context);
    final colors = Theme.of(context).colorScheme;
    final isReading =
        ref.watch(activeSessionProvider).value?.kind == SessionKind.read;
    final listening = ref.watch(openedAudioBookProvider);
    final audioBook = isReading ? null : listening;
    final systemBottom = MediaQuery.viewPaddingOf(context).bottom;
    final navigationHeight = 88 - systemBottom.clamp(16, 32).toDouble();
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: navigationShell),
          if (isReading)
            const ReadingMiniBar()
          else if (audioBook != null)
            AudioMiniBar(book: audioBook),
        ],
      ),
      bottomNavigationBar: Material(
        color: Theme.of(context).colorScheme.surface,
        child: ListenableBuilder(
          listenable: router.routerDelegate,
          builder: (context, _) {
            final matches = router.routerDelegate.currentConfiguration;
            final path = matches.isEmpty ? '' : router.state.uri.path;
            final active = path.startsWith('/entries/')
                ? 2
                : path.startsWith('/books/') || path.startsWith('/authors')
                ? 1
                : path == '/checkin'
                ? 0
                : path == '/stats'
                ? 3
                : navigationShell.currentIndex;
            return DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: SizedBox(
                  height: navigationHeight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _tab(
                          context,
                          0,
                          Symbols.home_rounded,
                          AppStrings.home,
                          active,
                        ),
                        _tab(
                          context,
                          1,
                          Symbols.auto_stories_rounded,
                          AppStrings.library,
                          active,
                        ),
                        Expanded(
                          child: Center(
                            child: IconButton.filled(
                              tooltip: audioBook != null
                                  ? AppStrings.audioListening
                                  : AppStrings.read,
                              onPressed: () => context.push(
                                audioBook == null
                                    ? '/read'
                                    : '/audio/play/${Uri.encodeComponent(audioBook.id)}',
                              ),
                              style: IconButton.styleFrom(
                                fixedSize: const Size.square(
                                  AppTokens.readingQuickSize,
                                ),
                                backgroundColor: isReading || audioBook != null
                                    ? AppTokens.readingNight
                                    : colors.primary,
                                foregroundColor: isReading || audioBook != null
                                    ? AppTokens.lamp
                                    : colors.onPrimary,
                                side: isReading || audioBook != null
                                    ? const BorderSide(
                                        color: AppTokens.lamp,
                                        width: 2,
                                      )
                                    : BorderSide.none,
                              ),
                              icon: Icon(
                                audioBook == null
                                    ? Symbols.menu_book_rounded
                                    : Symbols.headphones_rounded,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                        _tab(
                          context,
                          2,
                          Symbols.edit_note_rounded,
                          AppStrings.notebook,
                          active,
                        ),
                        _tab(
                          context,
                          3,
                          Symbols.insights_rounded,
                          AppStrings.stats,
                          active,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    int index,
    IconData icon,
    String label,
    int active,
  ) {
    final colors = Theme.of(context).colorScheme;
    final selected = active == index;
    final ink = selected ? colors.primary : colors.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () =>
              navigationShell.goBranch(index, initialLocation: selected),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                Positioned(
                  top: 0,
                  child: SvgPicture.asset('assets/figma/tab-ribbon.svg'),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 24, color: ink, fill: selected ? 1 : 0),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 16 / 12,
                        letterSpacing: 0,
                        color: ink,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FoundationScreen extends StatelessWidget {
  const FoundationScreen({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    this.actions = const [],
    this.bodyAction,
  });

  final String title;
  final String description;
  final IconData icon;
  final List<Widget> actions;
  final Widget? bodyAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: AppTokens.tapTarget,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              if (bodyAction case final action?) ...[
                const SizedBox(height: AppTokens.space16),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
