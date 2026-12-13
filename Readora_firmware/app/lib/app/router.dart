import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/nfc_service.dart';
import '../features/auth/application/preview_session.dart';
import '../core/firebase/firebase_setup.dart';
import '../features/auth/application/auth_providers.dart';
import '../features/auth/presentation/auth_screens.dart';
import '../features/auth/presentation/admin_users_screen.dart';
import '../features/books/domain/book.dart';
import '../features/books/presentation/add_book_screen.dart';
import '../features/ebook/presentation/ebook_import_screen.dart';
import '../features/ebook/presentation/ebook_reader_screen.dart';
import '../features/family/presentation/family_screens.dart';
import '../features/social/domain/community.dart';
import '../features/social/data/community_repository.dart';
import '../features/social/presentation/community_screens.dart';
import '../features/social/presentation/story_screen.dart';

import 'package:readora/features/lookup/presentation/admin_catalog_screen.dart';

import '../features/books/presentation/book_form_screen.dart';
import '../features/books/presentation/book_overview_screen.dart';

import 'package:readora/features/lookup/presentation/isbn_scan_screen.dart';

import '../features/books/presentation/library_screen.dart';
import '../features/nfc/presentation/admin_orders_screen.dart';
import '../features/nfc/presentation/bind_bookmark_screen.dart';
import '../features/nfc/presentation/bookmark_sheet.dart';
import '../features/nfc/presentation/owned_bookmarks_screen.dart';
import '../features/nfc/presentation/write_bookmark_screen.dart';
import '../features/nfc/presentation/tag_orders_screen.dart';
import '../features/nfc/presentation/create_tag_order_screen.dart';
import '../features/sessions/presentation/reading_screens.dart';
import '../features/entries/data/entries_repository.dart';
import '../features/entries/presentation/entries_screens.dart';

import 'package:readora/features/checkin/presentation/checkin_screen.dart';
import 'package:readora/features/stats/presentation/reading_stats_screen.dart';

import '../features/stats/presentation/progress_demo_screen.dart';

import 'package:readora/features/profile/presentation/reader_profile_screen.dart';
import 'package:readora/features/profile/presentation/reader_settings_screen.dart';

import '../features/entries/presentation/quote_capture_screen.dart';
import '../features/audio/application/audio_controller.dart';
import '../features/audio/presentation/audio_screens.dart';
import '../features/devices/presentation/devices_screens.dart';

import 'package:readora/features/stats/presentation/admin_overview_screen.dart';
import 'package:readora/features/books/presentation/admin_genres_screen.dart';
import 'package:readora/features/home/presentation/reader_home_screen.dart';

import '../features/auth/presentation/onboarding_screen.dart';
import '../features/books/presentation/authors_screen.dart';
import '../features/books/presentation/finish_book_screen.dart';
import 'reader_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  String? pendingTagId;
  String? pendingPostId;
  final rootNavigator = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: '/splash',
    redirect: (_, state) {
      final access = ref.read(appAccessProvider);
      final current = state.matchedLocation;
      final publicForm = const {
        '/login',
        '/login/admin',
        '/register',
        '/forgot',
      }.contains(current);
      final allowedPreview =
          current == '/preview' && previewEnabled && !FirebaseSetup.requested;
      if (access == AppAccess.loading) {
        return current == '/splash' || publicForm ? null : '/splash';
      }
      if (access == AppAccess.unavailable) {
        return current == '/splash' ? null : '/splash';
      }
      if (access == AppAccess.locked) {
        pendingTagId = null;
        pendingPostId = null;
        return current == '/locked' ? null : '/locked';
      }
      if (access == AppAccess.signedOut) {
        if (FirebaseSetup.requested &&
            current == '/login' &&
            ref.read(onboardingProvider) == false) {
          return '/onboarding';
        }
        return publicForm ||
                allowedPreview ||
                current == '/onboarding' ||
                current == OnboardingScreen.replayPath
            ? null
            : '/login';
      }
      if (publicForm ||
          current == '/locked' ||
          current == '/preview' ||
          current == '/splash') {
        return access == AppAccess.admin ? '/admin' : '/home';
      }
      if (current.startsWith('/admin') && access != AppAccess.admin) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: OnboardingScreen.replayPath,
        builder: (_, _) => const OnboardingScreen(replay: true),
      ),

      GoRoute(path: '/splash', builder: (_, _) => const AuthLoadingScreen()),
      GoRoute(
        path: '/login',
        builder: (_, _) => const AuthFormScreen(mode: AuthFormMode.signIn),
      ),
      GoRoute(
        path: '/login/admin',
        builder: (_, _) => const AuthFormScreen(mode: AuthFormMode.admin),
      ),
      GoRoute(
        path: '/register',
        builder: (_, _) => const AuthFormScreen(mode: AuthFormMode.register),
      ),
      GoRoute(
        path: '/forgot',
        builder: (_, state) => AuthFormScreen(
          mode: AuthFormMode.reset,
          returnToAdmin: state.uri.queryParameters['from'] == 'admin',
        ),
      ),
      GoRoute(path: '/locked', builder: (_, _) => const LockedAccountScreen()),
      GoRoute(path: '/preview', builder: (_, _) => const PreviewRolesScreen()),
      GoRoute(
        path: '/nfc/tag/:tagId',
        redirect: (_, state) =>
            NfcService.isValidTagId(state.pathParameters['tagId']!)
            ? null
            : '/home',
        pageBuilder: (_, state) => BookmarkSheetPage(
          key: state.pageKey,
          tagId: state.pathParameters['tagId']!,
        ),
      ),
      GoRoute(
        path: '/bookmarks',
        builder: (_, _) => const OwnedBookmarksScreen(),
      ),
      GoRoute(
        path: '/bookmarks/write',
        builder: (_, _) => const WriteBookmarkScreen(),
      ),
      GoRoute(
        path: '/bookmarks/orders',
        builder: (_, _) => const TagOrdersScreen(),
      ),
      GoRoute(
        path: '/bookmarks/orders/new',
        builder: (_, _) => const CreateTagOrderScreen(),
      ),
      GoRoute(
        path: '/bookmarks/orders/:orderId',
        builder: (_, state) =>
            TagOrderDetailsScreen(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
        path: '/bookmarks/:tagId/bind',
        redirect: (_, state) =>
            NfcService.isValidTagId(state.pathParameters['tagId']!)
            ? null
            : '/home',
        builder: (_, state) =>
            BindBookmarkScreen(tagId: state.pathParameters['tagId']!),
      ),
      GoRoute(
        path: '/books/edit',
        builder: (_, state) => BookFormScreen(previous: state.extra as Book),
      ),
      GoRoute(path: '/books/add', builder: (_, _) => const AddBookScreen()),
      GoRoute(
        path: '/ebook/import',
        builder: (_, _) => const EbookImportScreen(),
      ),
      GoRoute(
        path: '/ebook/:bookId',
        builder: (_, state) => EbookReaderScreen(
          bookId: state.pathParameters['bookId']!,
          listen: state.uri.queryParameters['listen'] == '1',
        ),
      ),
      GoRoute(path: '/community', builder: (_, _) => const CommunityScreen()),
      GoRoute(path: '/family', builder: (_, _) => const FamilyScreen()),
      GoRoute(
        path: '/family/report/:child',
        builder: (_, state) =>
            FamilyReportScreen(child: state.pathParameters['child']!),
      ),
      GoRoute(
        path: '/family/reminders/:child',
        builder: (_, state) =>
            FamilyRemindersScreen(child: state.pathParameters['child']!),
      ),
      GoRoute(
        path: '/community/u/:uid',
        builder: (_, state) =>
            CommunityProfileScreen(uid: state.pathParameters['uid']!),
      ),
      GoRoute(
        path: '/community/p/:id',
        builder: (_, state) =>
            CommunityPostScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/community/share',
        redirect: (_, state) =>
            state.extra is CommunityContent ? null : '/community',
        builder: (_, state) =>
            CommunityShareScreen(content: state.extra! as CommunityContent),
      ),
      GoRoute(
        path: '/community/story',
        redirect: (_, state) =>
            state.extra is CommunityContent ? null : '/community',
        builder: (_, state) =>
            StoryScreen(content: state.extra! as CommunityContent),
      ),
      GoRoute(path: '/books/scan', builder: (_, _) => const IsbnScanScreen()),
      GoRoute(
        path: '/books/form',
        builder: (_, state) => BookFormScreen(draft: state.extra as BookDraft?),
      ),
      GoRoute(
        path: '/books/:id/finish',
        builder: (_, state) =>
            FinishBookScreen(id: state.pathParameters['id']!),
      ),

      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => ReaderShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const ReaderHomeScreen(),
              ),
              GoRoute(
                path: '/checkin',
                builder: (_, state) => CheckinScreen(
                  demo: kDebugMode && state.uri.queryParameters['demo'] == '1',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (_, _) => const LibraryScreen(),
              ),
              GoRoute(
                path: '/authors',
                builder: (_, _) => const AuthorsScreen(),
              ),
              GoRoute(
                path: '/authors/books',
                builder: (_, state) =>
                    AuthorsScreen(author: state.uri.queryParameters['author']),
              ),
              GoRoute(
                path: '/books/:id',
                builder: (_, state) =>
                    BookOverviewScreen(bookId: state.pathParameters['id']!),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/entries',
                builder: (_, _) => const EntriesScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) =>
                        EntryDetailsScreen(id: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/stats',
                builder: (_, state) => ReadingStatsScreen(
                  demo: kDebugMode && state.uri.queryParameters['demo'] == '1',
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/audio/discover',
        builder: (_, _) => const DiscoverAudioScreen(),
      ),
      GoRoute(
        path: '/audio/local',
        builder: (_, state) =>
            LocalAudioScreen(existingBookId: state.uri.queryParameters['book']),
      ),
      GoRoute(
        path: '/audio/play/:bookId',
        builder: (_, state) => AudioPlayerScreen(
          bookId: state.pathParameters['bookId']!,
          track: int.tryParse(state.uri.queryParameters['track'] ?? ''),
          positionSec: int.tryParse(state.uri.queryParameters['at'] ?? ''),
          autoplay: state.uri.queryParameters['play'] == '1',
        ),
      ),
      GoRoute(path: '/devices', builder: (_, _) => const DevicesScreen()),
      GoRoute(path: '/devices/scan', builder: (_, _) => const DeviceQrScreen()),
      GoRoute(
        path: '/devices/:id',
        builder: (_, state) =>
            DeviceDetailsScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/admin/devices',
        builder: (_, _) => const DevicesScreen(admin: true),
      ),
      GoRoute(
        path: '/admin/devices/:id',
        builder: (_, state) => DeviceDetailsScreen(
          id: state.pathParameters['id']!,
          admin: true,
          registered: state.uri.queryParameters['registered'] == '1',
        ),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ReaderProfileScreen()),
      GoRoute(
        path: '/settings',
        builder: (_, _) => const ReaderSettingsScreen(),
      ),
      if (kDebugMode)
        GoRoute(
          path: '/settings/debug',
          builder: (_, _) => const ProgressDemoScreen(),
        ),
      GoRoute(
        path: '/search',
        builder: (_, _) => const EntriesScreen(search: true),
      ),
      GoRoute(
        path: '/entry/capture',
        builder: (_, state) =>
            QuoteCaptureScreen(bookId: state.uri.queryParameters['book']),
      ),
      GoRoute(
        path: '/entry/new',
        builder: (_, state) => EntryComposeScreen(
          previous: state.extra is Entry ? state.extra! as Entry : null,
          ocrText: state.extra is String ? state.extra! as String : null,
          audioRef: state.extra is EntryAudioRef
              ? state.extra! as EntryAudioRef
              : null,
          bookId: state.uri.queryParameters['book'],
          note: state.uri.queryParameters['note'] == '1',
        ),
      ),
      GoRoute(
        path: '/entry/:id',
        redirect: (_, state) =>
            '/entries/${Uri.encodeComponent(state.pathParameters['id']!)}',
      ),
      GoRoute(
        path: '/read',
        parentNavigatorKey: rootNavigator,
        builder: (_, state) => ReadingScreen(
          book: state.extra as Book?,
          tagId: state.uri.queryParameters['tag'],
          autoConfirm: state.uri.queryParameters['confirm'] == '1',
          chooseBook: state.uri.queryParameters['choose'] == '1',
        ),
      ),
      GoRoute(
        path: '/read/finish',
        builder: (_, state) => FinishReadingScreen(
          returnAfterSave: state.uri.queryParameters['switch'] == '1',
          expectedSessionId: state.uri.queryParameters['session'],
        ),
      ),
      GoRoute(
        path: '/read/history',
        builder: (_, _) => const SessionHistoryScreen(),
      ),
      GoRoute(
        path: '/admin/users',
        builder: (_, _) => const AdminUsersScreen(),
      ),
      GoRoute(
        path: '/admin/users/:uid',
        builder: (_, state) =>
            AdminUserDetailsScreen(uid: state.pathParameters['uid']!),
      ),
      GoRoute(
        path: '/admin/catalog',
        builder: (_, _) => const AdminCatalogScreen(),
      ),
      GoRoute(
        path: '/admin/catalog/:isbn',
        builder: (_, state) =>
            AdminCatalogEditScreen(isbn: state.pathParameters['isbn']!),
      ),
      GoRoute(
        path: '/admin/bookmark-stock',
        builder: (_, _) => const AdminBookmarkStockScreen(),
      ),
      GoRoute(
        path: '/admin/orders',
        builder: (_, _) => const AdminOrdersScreen(),
      ),
      GoRoute(
        path: '/admin/orders/:id',
        builder: (_, state) =>
            AdminOrderDetailsScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(path: '/admin', builder: (_, _) => const AdminOverviewScreen()),
      GoRoute(
        path: '/admin/genres',
        builder: (_, _) => const AdminGenresScreen(),
      ),
    ],
  );
  var checkingTag = false;
  void openPendingTag() {
    if (checkingTag || pendingTagId == null) return;
    checkingTag = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      checkingTag = false;
      if (!ref.mounted || rootNavigator.currentState == null) return;
      final access = ref.read(appAccessProvider);
      if (access != AppAccess.reader && access != AppAccess.admin) return;
      final current = router.state.matchedLocation;
      if (const {
        '/splash',
        '/login',
        '/login/admin',
        '/register',
        '/forgot',
        '/locked',
        '/preview',
      }.contains(current)) {
        return;
      }
      final tagId = pendingTagId;
      if (tagId == null) return;
      pendingTagId = null;
      final location = '/nfc/tag/$tagId';
      if (location == current) return;
      if (current.startsWith('/nfc/tag/')) {
        unawaited(router.pushReplacement<void>(location));
      } else {
        unawaited(router.push<void>(location));
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  ref.listen(finishedAudioBookProvider, (_, current) {
    if (current == null) return;
    final owner = ref.read(activeAccountIdProvider);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!ref.mounted ||
          owner == null ||
          ref.read(activeAccountIdProvider) != owner) {
        return;
      }
      if (rootNavigator.currentContext case final context?) {
        unawaited(promptAudioCompletion(context, ref, current, owner));
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  });
  router.routerDelegate.addListener(openPendingTag);
  var checkingPost = false;
  void openPendingPost() {
    if (checkingPost || pendingPostId == null) return;
    checkingPost = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      checkingPost = false;
      if (!ref.mounted || rootNavigator.currentState == null) return;
      final access = ref.read(appAccessProvider);
      if (access != AppAccess.reader && access != AppAccess.admin) return;
      final current = router.state.matchedLocation;
      if (const {
        '/splash',
        '/onboarding',
        '/login',
        '/login/admin',
        '/register',
        '/forgot',
        '/locked',
        '/preview',
      }.contains(current)) {
        return;
      }
      final id = pendingPostId;
      if (id == null) return;
      pendingPostId = null;
      final destination = '/community/p/$id';
      if (current == destination) return;
      if (current.startsWith('/community/p/')) {
        unawaited(router.pushReplacement<void>(destination));
      } else {
        unawaited(router.push<void>(destination));
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  router.routerDelegate.addListener(openPendingPost);
  ref.listen(appAccessProvider, (_, _) {
    router.refresh();
    openPendingTag();
    openPendingPost();
  });
  final communityLinks = launchCommunityLinks().listen(
    (id) {
      if (ref.read(appAccessProvider) == AppAccess.locked) return;
      pendingPostId = id;
      openPendingPost();
    },
    onError: (Object error) =>
        debugPrint('Community link unavailable: ${error.runtimeType}'),
  );
  final nfcSubscription = ref.read(nfcServiceProvider).launchTagIds().listen(
    (tagId) {
      if (!NfcService.isValidTagId(tagId)) return;
      if (ref.read(appAccessProvider) == AppAccess.locked) return;
      pendingTagId = tagId;
      openPendingTag();
    },
    onError: (Object error) =>
        debugPrint('NFC intent unavailable: ${error.runtimeType}'),
  );
  ref.onDispose(() {
    unawaited(nfcSubscription.cancel());
    unawaited(communityLinks.cancel());
    router.routerDelegate.removeListener(openPendingTag);
    router.routerDelegate.removeListener(openPendingPost);
    router.dispose();
  });
  if (FirebaseSetup.requested) {
    ref.listen(onboardingProvider, (_, _) => router.refresh());
  }
  return router;
});
