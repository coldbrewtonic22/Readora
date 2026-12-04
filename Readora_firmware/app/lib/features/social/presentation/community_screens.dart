import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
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
  Future<List<CommunityProfile>>? _results;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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
                  onSubmitted: (query) =>
                      setState(() => _results = repository.findProfiles(query)),
                  decoration: InputDecoration(
                    hintText: AppStrings.communitySearch,
                    prefixIcon: IconButton(
                      tooltip: AppStrings.communitySearch,
                      icon: const Icon(Symbols.search),
                      onPressed: () => setState(
                        () => _results = repository.findProfiles(_search.text),
                      ),
                    ),
                    suffixIcon: IconButton(
                      tooltip: AppStrings.v2Cancel,
                      icon: const Icon(Symbols.close),
                      onPressed: () => setState(() {
                        _search.clear();
                        _results = null;
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space16),
                if (_results case final results?)
                  FutureBuilder(
                    future: results,
                    builder: (context, snapshot) {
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
                        Text(
                          profile.name,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Text('@${profile.handle}'),
                        if (profile.bio.isNotEmpty) Text(profile.bio),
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
                        FilledButton.tonal(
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

class _CommunityShareScreenState extends ConsumerState<CommunityShareScreen> {
  late final _text = TextEditingController(text: widget.content.text);
  CommunityVisibility _access = CommunityVisibility.public;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _publish(CommunityRepository repository) async {
    setState(() => _busy = true);
    await _communityAction(context, () async {
      final profile = await ref.read(
        communityProfileProvider(repository.uid).future,
      );
      if (!mounted) return;
      if (profile == null) {
        await context.push('/community/u/${repository.uid}');
        return;
      }
      final id = await repository.publish(widget.content, _access, _text.text);
      if (mounted) context.pushReplacement('/community/p/$id');
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(communityRepositoryProvider);
    final content = widget.content;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.communityShare)),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          _ContentCard(content: content),
          const SizedBox(height: AppTokens.space12),
          TextField(
            controller: _text,
            enabled: !_busy,
            maxLength: 2000,
            minLines: 2,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: AppStrings.communityText,
            ),
          ),
          const SizedBox(height: AppTokens.space12),
          DropdownButtonFormField<CommunityVisibility>(
            initialValue: _access,
            onChanged: _busy
                ? null
                : (value) => setState(() => _access = value!),
            items: [
              for (final value in CommunityVisibility.values)
                DropdownMenuItem(value: value, child: Text(_visibility(value))),
            ],
          ),
          if (repository == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppTokens.space12),
              child: Text(AppStrings.communitySignIn),
            ),
          FilledButton(
            onPressed: _busy || repository == null
                ? null
                : () => _publish(repository),
            child: const Text(AppStrings.communityPost),
          ),
          FilledButton.tonal(
            onPressed: _busy
                ? null
                : () => context.push(
                    '/community/story',
                    extra: CommunityContent(
                      kind: content.kind,
                      title: content.title,
                      authors: content.authors,
                      text: _text.text,
                      book: content.book,
                    ),
                  ),
            child: const Text(AppStrings.storyCreate),
          ),
        ],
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
      appBar: AppBar(title: const Text(AppStrings.community)),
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
                return _PostDetail(post: post, repository: repository);
              },
            ),
    );
  }
}

class _PostDetail extends ConsumerWidget {
  const _PostDetail({required this.post, required this.repository});
  final CommunityPost post;
  final CommunityRepository repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(communityLikeProvider(post.id)).value ?? false;
    final comments = ref.watch(communityCommentsProvider(post.id));
    return ListView(
      padding: const EdgeInsets.all(AppTokens.space16),
      children: [
        _PostCard(post: post),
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
            onPressed: () => _communityAction(context, () async {
              final id = await repository.saveBook(post.id);
              if (context.mounted) {
                context.push('/books/${Uri.encodeComponent(id)}');
              }
            }),
            child: const Text(AppStrings.communityAddBook),
          ),
        if (repository.uid == post.authorId) ...[
          DropdownButton<CommunityVisibility>(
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
        const Divider(),
        const Text(AppStrings.communityComment),
        comments.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Text(_message(error)),
          data: (items) => Column(
            children: [
              for (final comment in items)
                ListTile(
                  title: Text(comment.author),
                  subtitle: Text(comment.text),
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

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post, this.open = false});
  final CommunityPost post;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: open ? () => context.push('/community/p/${post.id}') : null,
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => context.push('/community/u/${post.authorId}'),
                child: Text(
                  post.authorName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: AppTokens.space8),
              Chip(
                label: Text(_visibility(post.visibility)),
                backgroundColor: colors.primaryContainer,
                side: BorderSide.none,
              ),
              if (post.content.text.isNotEmpty) Text(post.content.text),
              const Divider(),
              _ContentCard(content: post.content, post: post),
            ],
          ),
        ),
      ),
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
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: draft != null
          ? BookCover(draft, width: 40, height: 60, readingLayout: true)
          : null,
      title: Text(content.title),
      subtitle: Text(content.authors.join(', ')),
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
