import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_setup.dart';
import '../data/user_repository.dart';
import '../domain/app_user.dart';
import 'preview_session.dart';

final userRepositoryProvider = Provider<UserRepository>(
  (_) => UserRepository(FirebaseFirestore.instance),
);

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(firebaseEnabledProvider)
      ? FirebaseAuth.instance.authStateChanges()
      : Stream.value(null),
);

final adminSignInPendingProvider = NotifierProvider<AdminSignInGate, bool>(
  AdminSignInGate.new,
);

class AdminSignInGate extends Notifier<bool> {
  @override
  bool build() => false;

  void setPending(bool pending) => state = pending;
}

final currentUidProvider = Provider<String?>((ref) {
  if (ref.watch(adminSignInPendingProvider)) return null;
  return ref.watch(authStateProvider).asData?.value?.uid;
});

final currentUserProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(currentUidProvider);
  return uid == null
      ? Stream.value(null)
      : ref.watch(userRepositoryProvider).watch(uid);
});

final isAdminProvider = Provider<bool>((ref) {
  final profile = ref.watch(currentUserProvider).asData?.value;
  return profile != null &&
      profile.uid == ref.watch(currentUidProvider) &&
      profile.role == UserRole.admin &&
      profile.status == UserStatus.active;
});

enum AppAccess { loading, signedOut, reader, admin, locked, unavailable }

final appAccessProvider = Provider<AppAccess>((ref) {
  if (!ref.watch(firebaseEnabledProvider)) {
    return switch (ref.watch(previewSessionProvider)) {
      PreviewSession.signedOut => AppAccess.signedOut,
      PreviewSession.reader => AppAccess.reader,
      PreviewSession.admin => AppAccess.admin,
      PreviewSession.locked => AppAccess.locked,
    };
  }
  if (ref.watch(adminSignInPendingProvider)) return AppAccess.loading;
  final auth = ref.watch(authStateProvider);
  if (auth.hasError) return AppAccess.unavailable;
  if (auth.isLoading) return AppAccess.loading;
  final user = auth.asData?.value;
  if (user == null) return AppAccess.signedOut;
  final profile = ref.watch(currentUserProvider);
  if (profile.hasError) return AppAccess.unavailable;
  final account = profile.asData?.value;
  if (profile.isLoading || account == null || account.uid != user.uid) {
    return AppAccess.loading;
  }
  if (account.status == UserStatus.locked) return AppAccess.locked;
  return account.role == UserRole.admin ? AppAccess.admin : AppAccess.reader;
});

// The empty ID represents the local preview account.
final activeAccountIdProvider = Provider<String?>((ref) {
  final access = ref.watch(appAccessProvider);
  if (access != AppAccess.reader && access != AppAccess.admin) return null;
  return ref.watch(currentUidProvider) ?? '';
});
