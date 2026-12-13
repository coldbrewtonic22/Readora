import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';

final onboardingProvider = NotifierProvider<OnboardingController, bool?>(
  OnboardingController.new,
);

class OnboardingController extends Notifier<bool?> {
  static const _key = 'onboarding_done';
  @override
  bool? build() {
    SharedPreferencesAsync()
        .getBool(_key)
        .then((value) {
          if (ref.mounted && state == null) state = value ?? false;
        })
        .catchError((Object _) {
          if (ref.mounted && state == null) state = false;
        });
    return null;
  }

  Future<void> complete() async {
    await SharedPreferencesAsync().setBool(_key, true);
    if (ref.mounted) state = true;
  }
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.replay = false});

  static const replayPath = '/introduction';
  final bool replay;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _page = 0;
  static const pages = [
    (
      Symbols.menu_book_rounded,
      AppStrings.onboardingLibrary,
      AppStrings.onboardingLibraryDetail,
    ),
    (
      Symbols.nfc_rounded,
      AppStrings.onboardingNfc,
      AppStrings.onboardingNfcDetail,
    ),
    (
      Symbols.monitoring_rounded,
      AppStrings.onboardingStats,
      AppStrings.onboardingStatsDetail,
    ),
  ];
  final _controller = PageController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (widget.replay) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/splash');
      }
      return;
    }
    await ref.read(onboardingProvider.notifier).complete();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final finishLabel = widget.replay
        ? AppStrings.onboardingClose
        : AppStrings.onboardingStart;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: _finish,
            child: Text(
              widget.replay
                  ? AppStrings.onboardingClose
                  : AppStrings.onboardingSkip,
            ),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _controller,
        onPageChanged: (index) => setState(() => _page = index),
        itemCount: pages.length,
        itemBuilder: (context, index) {
          final page = pages[index];
          return ListView(
            padding: const EdgeInsets.all(AppTokens.space24),
            children: [
              Container(
                height: AppTokens.space48 * 5,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                alignment: Alignment.center,
                child: Icon(
                  page.$1,
                  size: AppTokens.space48 * 2,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: AppTokens.space24),
              Text(page.$2, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppTokens.space12),
              Text(page.$3, style: Theme.of(context).textTheme.bodyLarge),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space24),
          child: Row(
            children: [
              for (var i = 0; i < pages.length; i++)
                Container(
                  width: i == _page ? AppTokens.space16 : AppTokens.space8,
                  height: AppTokens.space8,
                  margin: const EdgeInsets.only(right: AppTokens.space4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                    color: i == _page ? colors.primary : colors.outlineVariant,
                  ),
                ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _page == pages.length - 1
                    ? _finish
                    : () => _controller.nextPage(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                icon: const Icon(Symbols.chevron_right_rounded),
                label: Text(
                  _page == pages.length - 1 ? finishLabel : AppStrings.ocrNext,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
