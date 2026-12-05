import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/widgets/readora_panel.dart';
import '../../books/application/books_providers.dart';
import '../../books/presentation/book_visuals.dart';
import '../data/community_repository.dart';
import '../domain/community.dart';

final _authorPostsProvider = StreamProvider.autoDispose
    .family<List<CommunityPost>, ({String uid, bool followers})>((ref, key) {
      return ref
              .watch(communityRepositoryProvider)
              ?.watchPosts(authorId: key.uid, followers: key.followers) ??
          Stream.value([]);
    });

String _message(Object? error) => switch (error) {
  AppException(:final message) => message,
  FirebaseException(code: 'permission-denied') => AppStrings.communityDenied,
  _ => AppStrings.communityError,
};

Future<void> _communityAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on Exception catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_message(error))));
    }
  }
}

String _visibility(CommunityVisibility value) => switch (value) {
  CommunityVisibility.public => AppStrings.communityPublic,
  CommunityVisibility.followers => AppStrings.communityFollowers,
};

class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  final _search = TextEditingController();
  Timer? _searchDelay;
  Future<List<CommunityProfile>>? _results;

  @override
  void dispose() {
    _searchDelay?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _findProfiles(String input, {bool immediate = false}) {
    _searchDelay?.cancel();
    final query = input.trim();
    setState(() => _results = null);
    if (query.isEmpty) return;

    void find() {
      final repository = ref.read(communityRepositoryProvider);
      if (repository == null) return;
      final results = repository.findProfiles(query);
      setState(() {
        _results = results;
      });
    }

    if (immediate) {
      find();
    } else {
      _searchDelay = Timer(const Duration(milliseconds: 350), find);
    }
  }

  Future<void> _openLink() async {
    final link = await _textDialog(
      context,
      AppStrings.communityOpenLink,
      AppStrings.communityLink,
      300,
    );
    if (link == null || !mounted) return;
    final uri = Uri.tryParse(link.trim());
    final id =
        uri?.scheme == 'readora' &&
            uri?.host == 'post' &&
            uri?.pathSegments.length == 1
        ? uri!.pathSegments.single
        : link.trim();
    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.communityInvalidPost)),
      );
      return;
    }
    context.push('/community/p/$id');
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(communityRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.community),
        actions: repository == null
            ? null
            : [
                IconButton(
                  tooltip: AppStrings.communityOpenLink,
                  onPressed: _openLink,
                  icon: const Icon(Symbols.link),
                ),
                IconButton(
                  tooltip: AppStrings.communityProfile,
                  onPressed: () =>
                      context.push('/community/u/${repository.uid}'),
                  icon: const Icon(Symbols.person),
                ),
              ],
      ),
      body: repository == null
          ? const Center(child: Text(AppStrings.communitySignIn))
          : ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: _findProfiles,
                  onSubmitted: (query) => _findProfiles(query, immediate: true),
                  decoration: InputDecoration(
                    hintText: AppStrings.communitySearch,
                    filled: true,
                    fillColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: IconButton(
                      tooltip: AppStrings.communitySearch,
                      icon: const Icon(Symbols.search),
                      onPressed: () =>
                          _findProfiles(_search.text, immediate: true),
                    ),
                    suffixIcon: IconButton(
                      tooltip: AppStrings.v2Cancel,
                      icon: const Icon(Symbols.close),
                      onPressed: () {
                        _search.clear();
                        _findProfiles('');
                      },
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space16),
                if (_results case final results?)
                  FutureBuilder(
                    future: results,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const LinearProgressIndicator();
                      }
                      if (snapshot.hasError) {
                        return Text(_message(snapshot.error));
                      }
                      final profiles = snapshot.data;
                      if (profiles == null) {
                        return const LinearProgressIndicator();
                      }
                      if (profiles.isEmpty) {
                        return const Text(AppStrings.communityNoProfiles);
                      }
                      return Column(
                        children: [
                          for (final profile in profiles)
                            ListTile(
                              title: Text(profile.name),
                              subtitle: Text('@${profile.handle}'),
                              onTap: () =>
                                  context.push('/community/u/${profile.uid}'),
                            ),
                        ],
                      );
                    },
                  )
                else if (_search.text.trim().isNotEmpty)
                  const LinearProgressIndicator()
                else
                  _Posts(value: ref.watch(publicCommunityPostsProvider)),
              ],
            ),
    );
  }
}

class CommunityProfileScreen extends ConsumerWidget {
  const CommunityProfileScreen({super.key, required this.uid});
  final String uid;

  Future<void> _edit(
    BuildContext context,
    CommunityRepository repo,
    CommunityProfile? profile,
  ) async {
    final saved = await showDialog<({String name, String handle, String bio})>(
      context: context,
      builder: (context) => _ProfileDialog(profile: profile),
    );
    if (saved != null && context.mounted) {
      await _communityAction(
        context,
        () => repo.saveProfile(saved.name, saved.handle, saved.bio),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(communityRepositoryProvider);
    final own = repository?.uid == uid;
    final follows = own
        ? true
        : ref.watch(communityFollowsProvider(uid)).value ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.communityProfile)),
      body: repository == null
          ? const Center(child: Text(AppStrings.communitySignIn))
          : ref
                .watch(communityProfileProvider(uid))
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => Center(child: Text(_message(error))),
                  data: (profile) => ListView(
                    padding: const EdgeInsets.all(AppTokens.space16),
                    children: [
                      if (profile != null) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: CircleAvatar(
                            radius: AppTokens.space32 + AppTokens.space4,
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .primary,
                            child: Text(
                              profile.name
                                  .trim()
                                  .split(RegExp(r'\s+'))
                                  .where((part) => part.isNotEmpty)
                                  .take(2)
                                  .map(
                                    (part) =>
                                        part.characters.first.toUpperCase(),
                                  )
                                  .join(),
                              style: AppTokens.barTitle,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTokens.space16),
                        Text(profile.name, style: AppTokens.screenTitle),
                        const SizedBox(height: AppTokens.space16),
                        Text(
                          '@${profile.handle}',
                          style: AppTokens.bodySmall.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        if (profile.bio.isNotEmpty) ...[
                          const SizedBox(height: AppTokens.space16),
                          Text(profile.bio),
                        ],
                      ] else
                        Text(
                          own
                              ? AppStrings.communityNeedProfile
                              : AppStrings.communityNoProfiles,
                        ),
                      const SizedBox(height: AppTokens.space12),
                      if (own)
                        FilledButton.tonal(
                          onPressed: () => _edit(context, repository, profile),
                          child: const Text(AppStrings.communityProfile),
                        )
                      else if (profile != null)
                        FilledButton(
                          onPressed: () => _communityAction(
                            context,
                            () => repository.setFollow(uid, !follows),
                          ),
                          child: Text(
                            follows
                                ? AppStrings.communityUnfollow
                                : AppStrings.communityFollow,
                          ),
                        ),
                      if (profile != null) ...[
                        const SizedBox(height: AppTokens.space16),
                        const Text(AppStrings.communityPublic),
                        _Posts(
                          value: ref.watch(
                            _authorPostsProvider((uid: uid, followers: false)),
                          ),
                        ),
                        if (follows) ...[
                          const SizedBox(height: AppTokens.space16),
                          const Text(AppStrings.communityFollowers),
                          _Posts(
                            value: ref.watch(
                              _authorPostsProvider((uid: uid, followers: true)),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
    );
  }
}

class CommunityShareScreen extends ConsumerStatefulWidget {
  const CommunityShareScreen({super.key, required this.content});
  final CommunityContent content;

  @override
  ConsumerState<CommunityShareScreen> createState() =>
      _CommunityShareScreenState();
}

enum _ShareStep { share, compose, audience }

class _CommunityShareScreenState extends ConsumerState<CommunityShareScreen> {
  late final _text = TextEditingController(text: widget.content.text);
  CommunityVisibility _access = CommunityVisibility.public;
  _ShareStep _step = _ShareStep.share;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _publish(CommunityRepository repository) async {
    setState(() => _busy = true);
    try {
      await _communityAction(context, () async {
        String id;
        try {
          id = await repository.publish(widget.content, _access, _text.text);
        } on AppException catch (error) {
          if (error.code != CommunityRepository.profileRequiredCode) rethrow;
          if (mounted) await context.push('/community/u/${repository.uid}');
          return;
        } on FirebaseException catch (error) {
          if (error.code != 'permission-denied') rethrow;
          throw const AppException(AppStrings.communityPublishDenied);
        }
        if (mounted) context.pushReplacement('/community/p/$id');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(communityRepositoryProvider);
    final content = widget.content;
    final colors = Theme.of(context).colorScheme;
    final (heading, kind) = switch (content.kind) {
      CommunityPostKind.book => (
        AppStrings.communityShareBook,
        AppStrings.communityBook,
      ),
      CommunityPostKind.quote => (
        AppStrings.communityShareQuote,
        AppStrings.communityQuotes,
      ),
      CommunityPostKind.reflection => (
        AppStrings.communityShareReflection,
        AppStrings.communityReflection,
      ),
    };
    final source = content.kind == CommunityPostKind.book
        ? [content.title, ...content.authors].join(' · ')
        : content.text;
    final canPublish = !_busy && repository != null;
    void open(_ShareStep step) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _step = step);
    }

    void back() => open(
      _step == _ShareStep.audience ? _ShareStep.compose : _ShareStep.share,
    );

    return PopScope(
      canPop: _step == _ShareStep.share,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _step == _ShareStep.share
              ? null
              : BackButton(onPressed: _busy ? () {} : back),
          title: Text(switch (_step) {
            _ShareStep.share => AppStrings.communityShare,
            _ShareStep.compose => AppStrings.communityPost,
            _ShareStep.audience => AppStrings.communityAudience,
          }),
        ),
        body: ListView(
          key: ValueKey(_step),
          padding: const EdgeInsets.all(AppTokens.space16),
          children: [
            if (_step == _ShareStep.share) ...[
              Text(heading, style: AppTokens.screenTitle),
              const SizedBox(height: AppTokens.space16),
            ],
            if (_step == _ShareStep.compose && repository != null)
              ref
                  .watch(communityProfileProvider(repository.uid))
                  .maybeWhen(
                    data: (profile) => profile == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppTokens.space16,
                            ),
                            child: ReadoraPanelItem(
                              title: profile.name,
                              description: '@${profile.handle}',
                            ),
                          ),
                    orElse: () => const SizedBox.shrink(),
                  ),
            if (_step == _ShareStep.audience) ...[
              const Text(
                AppStrings.communityAudienceQuestion,
                style: AppTokens.screenTitle,
              ),
              const SizedBox(height: AppTokens.space16),
              ReadoraPanel(
                children: [
                  for (final value in CommunityVisibility.values) ...[
                    if (value != CommunityVisibility.values.first)
                      const Divider(height: AppTokens.space24),
                    Row(
                      children: [
                        Expanded(
                          child: ReadoraPanelItem(
                            title: _visibility(value),
                            description: value == CommunityVisibility.public
                                ? AppStrings.communityPublicDescription
                                : AppStrings.communityFollowersDescription,
                            onTap: _busy
                                ? null
                                : () => setState(() => _access = value),
                          ),
                        ),
                        const SizedBox(width: AppTokens.space8),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() => _access = value),
                          style: TextButton.styleFrom(
                            backgroundColor: _access == value
                                ? colors.primaryContainer
                                : colors.surfaceContainerHighest,
                          ),
                          child: Text(
                            _access == value
                                ? AppStrings.communitySelectedAudience
                                : AppStrings.communitySelectAudience,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppTokens.space16),
            ],
            ReadoraPanel(
              children: [
                Text(
                  _step == _ShareStep.audience
                      ? AppStrings.communityPreview
                      : kind,
                  style: AppTokens.panelTitle,
                ),
                const SizedBox(height: AppTokens.space8),
                Text(
                  _step == _ShareStep.audience &&
                          content.kind != CommunityPostKind.book
                      ? _text.text
                      : source,
                  style: AppTokens.bodySmall,
                ),
                if (_step == _ShareStep.audience &&
                    content.kind == CommunityPostKind.book &&
                    _text.text.trim().isNotEmpty) ...[
                  const SizedBox(height: AppTokens.space8),
                  Text(_text.text, style: AppTokens.bodySmall),
                ],
              ],
            ),
            const SizedBox(height: AppTokens.space16),
            if (_step == _ShareStep.share)
              ReadoraPanel(
                children: [
                  ReadoraPanelItem(
                    title: AppStrings.communityPost,
                    description: AppStrings.communityPostDescription,
                    onTap: canPublish ? () => open(_ShareStep.compose) : null,
                  ),
                  const Divider(height: AppTokens.space24),
                  ReadoraPanelItem(
                    title: AppStrings.storyCreate,
                    description: AppStrings.storyCreateDescription,
                    onTap: () =>
                        context.push('/community/story', extra: content),
                  ),
                ],
              ),
            if (_step == _ShareStep.compose) ...[
              const Text(
                AppStrings.communityMessage,
                style: AppTokens.buttonLabel,
              ),
              const SizedBox(height: AppTokens.space8),
              TextField(
                controller: _text,
                enabled: !_busy,
                maxLength: 2000,
                minLines: 1,
                maxLines: 8,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: colors.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              ReadoraPanel(
                children: [
                  ReadoraPanelItem(
                    title: AppStrings.communityAudience,
                    description: _visibility(_access),
                  ),
                ],
              ),
            ],
            if (repository == null) ...[
              const SizedBox(height: AppTokens.space16),
              const Text(AppStrings.communitySignIn),
            ],
          ],
        ),
        bottomNavigationBar: ReadoraFooter(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: !canPublish
                    ? null
                    : switch (_step) {
                        _ShareStep.share => () => open(_ShareStep.compose),
                        _ShareStep.compose => () => open(_ShareStep.audience),
                        _ShareStep.audience => () => _publish(repository),
                      },
                child: Text(switch (_step) {
                  _ShareStep.share => AppStrings.communityPost,
                  _ShareStep.compose => AppStrings.communityChooseAudience,
                  _ShareStep.audience =>
                    _access == CommunityVisibility.public
                        ? AppStrings.communityPostPublic
                        : AppStrings.communityPostFollowers,
                }),
              ),
              if (_step == _ShareStep.compose) ...[
                const SizedBox(height: AppTokens.space12),
                OutlinedButton(
                  onPressed: canPublish
                      ? () {
                          setState(() => _access = CommunityVisibility.public);
                          open(_ShareStep.audience);
                        }
                      : null,
                  child: const Text(AppStrings.communityPreviewPublic),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CommunityPostScreen extends ConsumerWidget {
  const CommunityPostScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(communityRepositoryProvider);
    final state = ref.watch(communityPostProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.communityPostTitle)),
      body: repository == null
          ? const Center(child: Text(AppStrings.communitySignIn))
          : state.when(
              skipLoadingOnReload: false,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Text(_message(error), textAlign: TextAlign.center),
              ),
              data: (post) {
                if (post == null) {
                  return const Center(child: Text(AppStrings.communityRemoved));
                }
                if (post.visibility == CommunityVisibility.followers &&
                    repository.uid != post.authorId) {
                  final follows = ref.watch(
                    communityFollowsProvider(post.authorId),
                  );
                  if (follows.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (follows.asData?.value != true) {
                    return const Center(
                      child: Text(AppStrings.communityDenied),
                    );
                  }
                }
                return _PostDetail(
                  key: ValueKey((repository.uid, post.id)),
                  post: post,
                  repository: repository,
                );
              },
            ),
    );
  }
}

class _PostDetail extends ConsumerStatefulWidget {
  const _PostDetail({super.key, required this.post, required this.repository});
  final CommunityPost post;
  final CommunityRepository repository;

  @override
  ConsumerState<_PostDetail> createState() => _PostDetailState();
}

class _PostDetailState extends ConsumerState<_PostDetail> {
  bool _saving = false;
  bool _saved = false;

  Future<void> _saveBook() async {
    if (_saving || _saved) return;
    setState(() => _saving = true);
    try {
      await _communityAction(context, () async {
        await widget.repository.saveBook(widget.post.id);
        if (!mounted) return;
        setState(() => _saved = true);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text(AppStrings.communityBookSaved)),
          );
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final repository = widget.repository;
    final isbn = post.bookDraft?.isbn13;
    final saved =
        _saved ||
        (post.bookDraft != null &&
            (ref
                    .watch(booksStreamProvider)
                    .value
                    ?.any(
                      (book) =>
                          !book.deleting &&
                          !book.pendingSync &&
                          (isbn == null
                              ? book.id == post.sharedLibraryId
                              : book.draft.isbn13 == isbn),
                    ) ??
                false));
    final liked = ref.watch(communityLikeProvider(post.id)).value ?? false;
    final comments = ref.watch(communityCommentsProvider(post.id));
    return ListView(
      padding: const EdgeInsets.all(AppTokens.space16),
      children: [
        _PostCard(post: post),
        const SizedBox(height: AppTokens.space12),
        Wrap(
          spacing: AppTokens.space8,
          children: [
            TextButton(
              onPressed: () => _communityAction(
                context,
                () => repository.setLike(post.id, !liked),
              ),
              child: Text(
                liked ? AppStrings.communityUnlike : AppStrings.communityLike,
              ),
            ),
            TextButton(
              onPressed: () => _communityAction(context, () async {
                final text = await _textDialog(
                  context,
                  AppStrings.communityComment,
                  AppStrings.communityText,
                  1000,
                );
                if (text != null) await repository.comment(post.id, text);
              }),
              child: const Text(AppStrings.communityComment),
            ),
            TextButton(
              onPressed: () => _communityAction(
                context,
                () => repository.shareLink(post.id),
              ),
              child: const Text(AppStrings.communityShare),
            ),
          ],
        ),
        if (post.bookDraft != null)
          FilledButton.tonal(
            onPressed: saved || _saving ? null : _saveBook,
            child: Text(
              saved
                  ? AppStrings.communityBookInLibrary
                  : _saving
                  ? AppStrings.communityBookSaving
                  : AppStrings.communityAddBook,
            ),
          ),
        if (repository.uid == post.authorId) ...[
          const SizedBox(height: AppTokens.space12),
          DropdownButton<CommunityVisibility>(
            isExpanded: true,
            value: post.visibility,
            onChanged: (value) {
              if (value != null) {
                _communityAction(
                  context,
                  () => repository.setVisibility(post.id, value),
                );
              }
            },
            items: [
              for (final value in CommunityVisibility.values)
                DropdownMenuItem(value: value, child: Text(_visibility(value))),
            ],
          ),
          const SizedBox(height: AppTokens.space12),
          OutlinedButton(
            onPressed: () => _communityAction(context, () async {
              final text = await _textDialog(
                context,
                AppStrings.communityEdit,
                AppStrings.communityText,
                2000,
                initial: post.content.text,
              );
              if (text != null) await repository.editPost(post.id, text);
            }),
            child: const Text(AppStrings.communityEdit),
          ),
          const SizedBox(height: AppTokens.space8),
          TextButton(
            onPressed: () => _communityAction(context, () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text(AppStrings.communityRemoveConfirm),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text(AppStrings.v2Cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(AppStrings.communityRemove),
                    ),
                  ],
                ),
              );
              if (confirmed == true) await repository.remove(post.id);
            }),
            child: const Text(AppStrings.communityRemove),
          ),
        ],
        const SizedBox(height: AppTokens.space16),
        Text(
          comments.value == null
              ? AppStrings.communityComment
              : AppStrings.communityComments(comments.value!.length),
          style: AppTokens.barTitle,
        ),
        const SizedBox(height: AppTokens.space12),
        comments.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Text(_message(error)),
          data: (items) => Column(
            children: [
              for (final comment in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space12),
                  child: ReadoraPanel(
                    children: [
                      ReadoraPanelItem(
                        title: comment.author,
                        description: comment.text,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Posts extends StatelessWidget {
  const _Posts({required this.value});
  final AsyncValue<List<CommunityPost>> value;

  @override
  Widget build(BuildContext context) => value.when(
    loading: () => const LinearProgressIndicator(),
    error: (error, _) => Text(_message(error)),
    data: (posts) => posts.isEmpty
        ? const Text(AppStrings.communityEmpty)
        : Column(
            children: [
              for (final post in posts)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space12),
                  child: _PostCard(post: post, open: true),
                ),
            ],
          ),
  );
}

class _PostCard extends ConsumerWidget {
  const _PostCard({required this.post, this.open = false});
  final CommunityPost post;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    // The post keeps its original snapshot for compatibility. The profile is
    // the current identity and is shared by all cards by author UID.
    final authorName =
        ref.watch(communityProfileProvider(post.authorId)).value?.name ??
        post.authorName;
    final initials = authorName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return ReadoraPanel(
      children: [
        InkWell(
          onTap: () => context.push('/community/u/${post.authorId}'),
          child: Row(
            children: [
              CircleAvatar(
                radius: AppTokens.space16,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.primary,
                child: Text(initials, style: AppTokens.bodySmall),
              ),
              const SizedBox(width: AppTokens.space8),
              Expanded(child: Text(authorName, style: AppTokens.panelTitle)),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space8),
        InkWell(
          onTap: open ? () => context.push('/community/p/${post.id}') : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Chip(
                label: Text(
                  _visibility(post.visibility),
                  style: AppTokens.bodySmall,
                ),
                backgroundColor: colors.primaryContainer,
                side: BorderSide.none,
              ),
              if (post.content.text.isNotEmpty) ...[
                const SizedBox(height: AppTokens.space4),
                Text(post.content.text, style: AppTokens.bodySmall),
              ],
              const Divider(height: AppTokens.space24),
              _ContentCard(content: post.content, post: post),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({required this.content, this.post});
  final CommunityContent content;
  final CommunityPost? post;

  @override
  Widget build(BuildContext context) {
    final draft = content.book?.draft ?? post?.bookDraft;
    return Row(
      children: [
        if (draft != null) ...[
          BookCover(draft, width: 40, height: 60, readingLayout: true),
          const SizedBox(width: AppTokens.space8),
        ],
        Expanded(
          child: ReadoraPanelItem(
            title: content.title,
            description: content.authors.join(', '),
          ),
        ),
      ],
    );
  }
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog({this.profile});
  final CommunityProfile? profile;

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late final _name = TextEditingController(text: widget.profile?.name);
  late final _handle = TextEditingController(text: widget.profile?.handle);
  late final _bio = TextEditingController(text: widget.profile?.bio);

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(AppStrings.communityProfile),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            maxLength: 50,
            decoration: const InputDecoration(
              labelText: AppStrings.communityName,
            ),
          ),
          TextField(
            controller: _handle,
            maxLength: 24,
            decoration: const InputDecoration(
              labelText: AppStrings.communityHandle,
            ),
          ),
          TextField(
            controller: _bio,
            maxLength: 160,
            decoration: const InputDecoration(
              labelText: AppStrings.communityBio,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(AppStrings.v2Cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (
          name: _name.text,
          handle: _handle.text,
          bio: _bio.text,
        )),
        child: const Text(AppStrings.v2Save),
      ),
    ],
  );
}

Future<String?> _textDialog(
  BuildContext context,
  String title,
  String label,
  int limit, {
  String? initial,
}) async {
  final input = TextEditingController(text: initial);
  try {
    return await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: input,
          maxLength: limit,
          maxLines: 4,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(AppStrings.v2Cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text),
            child: const Text(AppStrings.v2Confirm),
          ),
        ],
      ),
    );
  } finally {
    WidgetsBinding.instance.addPostFrameCallback((_) => input.dispose());
  }
}
