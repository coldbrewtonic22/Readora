import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../domain/app_user.dart';
import 'auth_providers.dart';
import 'preview_session.dart';

final authActionsProvider = Provider<AuthActions>(AuthActions.new);

class AuthActions {
  AuthActions(this._ref);
  final Ref _ref;
  Future<void>? _googleInitialization;
  bool get googleEnabled =>
      _ref.read(firebaseEnabledProvider) &&
      FirebaseSetup.googleClientId.isNotEmpty &&
      !FirebaseSetup.emulator;

  Future<void> signIn(String email, String password) => _request(
    () => _finishSignIn(
      () => FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      ),
    ),
    signingIn: true,
  );

  Future<void> signInAsAdmin(String email, String password) => _request(
    () => _finishSignIn(
      () => FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      ),
      adminOnly: true,
    ),
    signingIn: true,
  );

  Future<void> register(String name, String email, String password) =>
      _request(() async {
        final result = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        try {
          await result.user!.updateDisplayName(toNfc(name.trim()));
          await _ref
              .read(userRepositoryProvider)
              .ensureProfile(FirebaseAuth.instance.currentUser!);
        } on Exception {
          await FirebaseAuth.instance.signOut();
          rethrow;
        }
      });

  Future<void> signInWithGoogle() => _request(() async {
    if (!googleEnabled) throw const AppException(AppStrings.googleUnavailable);
    final google = GoogleSignIn.instance;
    _googleInitialization ??= google.initialize(
      serverClientId: FirebaseSetup.googleClientId,
    );
    await _googleInitialization;
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw const AppException(AppStrings.authUnavailable);
    await _finishSignIn(
      () => FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: token),
      ),
    );
  }, signingIn: true);

  Future<void> resetPassword(String email) => _request(() async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  });

  Future<void> recoverProfile() => _request(() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) await _ensureOrSignOut(user);
    _ref.invalidate(currentUserProvider);
  });

  Future<void> signOut() async {
    if (!_ref.read(firebaseEnabledProvider)) {
      _ref.read(previewSessionProvider.notifier).signOut();
      return;
    }
    await FirebaseAuth.instance.signOut();
    if (_googleInitialization != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } on Exception {
        /* Firebase is signed out. */
      }
    }
  }

  Future<void> _finishSignIn(
    Future<UserCredential> Function() authenticate, {
    bool adminOnly = false,
  }) async {
    final gate = _ref.read(signInPendingProvider.notifier);
    gate.setPending(true);
    try {
      final user = (await authenticate()).user!;
      final repository = _ref.read(userRepositoryProvider);
      try {
        final profile = adminOnly
            ? await repository.readFromServer(user.uid)
            : await repository.ensureProfile(user);
        if (adminOnly && profile?.role != UserRole.admin) {
          throw const AppException(AppStrings.adminAccessRequired);
        }
        if (profile != null) repository.primeVerifiedProfile(profile);
      } catch (_) {
        await FirebaseAuth.instance.signOut();
        _ref.invalidate(authStateProvider);
        rethrow;
      }
    } finally {
      gate.setPending(false);
    }
  }

  Future<void> _ensureOrSignOut(User user) async {
    try {
      await _ref.read(userRepositoryProvider).ensureProfile(user);
    } on Exception {
      await FirebaseAuth.instance.signOut();
      rethrow;
    }
  }

  Future<void> _request(
    Future<void> Function() action, {
    bool signingIn = false,
  }) async {
    if (!_ref.read(firebaseEnabledProvider)) {
      throw const AppException(AppStrings.setupPending);
    }
    try {
      await action();
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) {
        throw AppException(AppStrings.googleUnavailable, cause: error);
      }
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'network-request-failed' => AppStrings.authOffline,
        'email-already-in-use' => AppStrings.emailInUse,
        'weak-password' => AppStrings.passwordRule,
        'invalid-email' => AppStrings.emailInvalid,
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' when signingIn => AppStrings.badCredentials,
        'user-disabled' => AppStrings.authAccountDisabled,
        _ => AppStrings.authUnavailable,
      };
      throw AppException(message, code: error.code, cause: error);
    } on TimeoutException catch (error) {
      throw AppException(AppStrings.authTimeout, cause: error);
    } on FirebaseException catch (error) {
      final message = switch (error.code) {
        'unavailable' => AppStrings.authOffline,
        'deadline-exceeded' => AppStrings.authTimeout,
        _ => AppStrings.authUnavailable,
      };
      throw AppException(message, code: error.code, cause: error);
    }
  }
}
