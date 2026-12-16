import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/spinner.dart';
import '../../core/api/api_client.dart' show ApiException;
import '../../core/api/comments.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';

// Commentaires d'un enseignement, dans l'esprit de YouTube avec les finitions d'Apple :
// feuille déplaçable (tri Top / Récents), réponses repliées, J'aime, menu Modifier / Supprimer /
// Signaler, champ de saisie collé au clavier. Les envois sont optimistes ; une bannière en haut
// confirme ou signale l'erreur.

/// Ouvre la feuille des commentaires de [teaching].
Future<void> showCommentsSheet(BuildContext context, Teaching teaching) {
  Haptics.light();
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.barrier,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 1,
      snap: true,
      snapSizes: const [0.72],
      builder: (context, scroll) => CommentsSheet(teaching: teaching, scrollController: scroll),
    ),
  );
}

/// Contenu de la feuille (utilisable seul dans les tests).
class CommentsSheet extends ConsumerStatefulWidget {
  const CommentsSheet({super.key, required this.teaching, this.scrollController});
  final Teaching teaching;
  final ScrollController? scrollController;

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  CommentSort _sort = CommentSort.top;
  List<Comment> _items = [];
  int _total = 0;
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  bool _enabled = true;
  bool _unsupported = false;

  /// Réponses chargées (commentaire principal → réponses), affichées si dépliées.
  final _replies = <String, List<Comment>>{};
  final _openReplies = <String>{};
  final _loadingReplies = <String>{};

  Comment? _replyTo;
  Comment? _editing;
  bool _sending = false;
  int _tmp = 0;

  CommentsRepository get _repo => ref.read(commentsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await _repo.list(widget.teaching.id, sort: _sort, page: more ? _page + 1 : 1);
      if (!mounted) return;
      setState(() {
        if (page == null) {
          _unsupported = true;
          _items = [];
        } else {
          _enabled = page.commentsEnabled;
          _total = page.total;
          _page = page.page;
          _hasMore = page.hasMore;
          _items = more ? [..._items, ...page.items.where((c) => !_items.any((x) => x.id == c.id))] : page.items;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _setSort(CommentSort s) {
    if (s == _sort) return;
    setState(() {
      _sort = s;
      _replies.clear();
      _openReplies.clear();
    });
    _load();
  }

  // ── Réponses ──

  Future<void> _toggleReplies(Comment c) async {
    if (_openReplies.contains(c.id)) {
      setState(() => _openReplies.remove(c.id));
      return;
    }
    setState(() => _openReplies.add(c.id));
    if (_replies.containsKey(c.id) && (_replies[c.id]!.length >= c.replyCount)) return;
    setState(() => _loadingReplies.add(c.id));
    try {
      final page = await _repo.replies(c.id, limit: 50);
      if (mounted) setState(() => _replies[c.id] = [...page.items, ...?_replies[c.id]?.where((r) => r.pending)]);
    } catch (e) {
      if (mounted) {
        setState(() => _openReplies.remove(c.id));
        showBanner(context, commentErrorText(e), kind: BannerKind.notice);
      }
    } finally {
      if (mounted) setState(() => _loadingReplies.remove(c.id));
    }
  }

  // ── Écriture ──

  void _startReply(Comment c) {
    // Un seul niveau de réponses : répondre à une réponse répond au commentaire principal
    final parent = c.parentId == null ? c : _items.firstWhere((x) => x.id == c.parentId, orElse: () => c);
    setState(() {
      _editing = null;
      _replyTo = parent;
      if (c.parentId != null && _input.text.isEmpty) _input.text = '@${c.author.name} ';
    });
    _focus.requestFocus();
  }

  void _startEdit(Comment c) {
    setState(() {
      _replyTo = null;
      _editing = c;
      _input.text = c.body;
    });
    _focus.requestFocus();
  }

  void _cancelTarget() => setState(() {
    if (_editing != null) _input.clear();
    _editing = null;
    _replyTo = null;
  });

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || body.length > commentMaxLength || _sending) return;
    if (!await requireLogin(context, ref, reason: context.l10n.commentsLoginReason)) return;
    if (!mounted) return;
    // Le clavier se ferme dès l'envoi
    _focus.unfocus();
    final editing = _editing;
    if (editing != null) return _sendEdit(editing, body);

    final me = ref.read(meProvider);
    final parent = _replyTo;
    final temp = Comment(
      id: 'tmp-${_tmp++}',
      body: body,
      createdAt: DateTime.now(),
      author: CommentAuthor(id: me?.id ?? '', name: me?.displayName ?? context.l10n.commentsMe, avatarUrl: me?.avatarUrl),
      isMine: true,
      canDelete: true,
      parentId: parent?.id,
      pending: true,
    );
    // Ajout optimiste : en tête de liste, ou à la fin des réponses (dépliées)
    setState(() {
      _sending = true;
      _input.clear();
      _replyTo = null;
      if (parent == null) {
        _items = [temp, ..._items];
        _total++;
      } else {
        _replies[parent.id] = [...?_replies[parent.id], temp];
        _openReplies.add(parent.id);
        _items = [for (final c in _items) c.id == parent.id ? c.copyWith(replyCount: c.replyCount + 1) : c];
      }
    });
    Haptics.light();
    try {
      final saved = await _repo.create(widget.teaching.id, body, parentId: parent?.id);
      if (!mounted) return;
      setState(() {
        if (parent == null) {
          _items = [for (final c in _items) c.id == temp.id ? saved : c];
        } else {
          _replies[parent.id] = [for (final c in _replies[parent.id]!) c.id == temp.id ? saved : c];
        }
      });
      ref.invalidate(commentsPreviewProvider(widget.teaching.id));
      showBanner(context, parent == null ? context.l10n.commentsPosted : context.l10n.commentsReplyPosted, kind: BannerKind.success);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (parent == null) {
          _items = _items.where((c) => c.id != temp.id).toList();
          _total--;
        } else {
          _replies[parent.id] = _replies[parent.id]!.where((c) => c.id != temp.id).toList();
          _items = [for (final c in _items) c.id == parent.id ? c.copyWith(replyCount: c.replyCount - 1) : c];
        }
        // Le texte est rendu pour pouvoir réessayer
        if (_input.text.isEmpty) _input.text = body;
        _replyTo = parent;
      });
      // Commentaires désactivés entre-temps par l'église
      if (e is ApiException && e.status == 403 && (e.message.contains('désactivés') || e.message.contains('disabled'))) setState(() => _enabled = false);
      showBanner(context, commentErrorText(e), kind: BannerKind.notice);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendEdit(Comment c, String body) async {
    final before = c.body;
    setState(() {
      _sending = true;
      _editing = null;
      _input.clear();
    });
    _replace(c.id, (x) => x.copyWith(body: body, editedAt: DateTime.now()));
    try {
      final saved = await _repo.edit(c.id, body);
      if (saved != null) _replace(c.id, (_) => saved);
      if (mounted) showBanner(context, context.l10n.commentsEdited, kind: BannerKind.success);
    } catch (e) {
      _replace(c.id, (x) => x.copyWith(body: before));
      if (mounted) showBanner(context, commentErrorText(e), kind: BannerKind.notice);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Remplace un commentaire (principal ou réponse) partout où il apparaît.
  void _replace(String id, Comment Function(Comment) f) {
    if (!mounted) return;
    setState(() {
      _items = [for (final c in _items) c.id == id ? f(c) : c];
      for (final k in _replies.keys.toList()) {
        _replies[k] = [for (final c in _replies[k]!) c.id == id ? f(c) : c];
      }
    });
  }

  Future<void> _toggleLike(Comment c) async {
    if (c.pending || c.isDeleted) return;
    if (!await requireLogin(context, ref, reason: context.l10n.commentsLikeLoginReason)) return;
    final liked = !c.likedByMe;
    Haptics.selection();
    _replace(c.id, (x) => x.copyWith(likedByMe: liked, likeCount: (x.likeCount + (liked ? 1 : -1)).clamp(0, 1 << 31)));
    try {
      final count = await _repo.setLiked(c.id, liked);
      if (count != null) _replace(c.id, (x) => x.copyWith(likeCount: count));
    } catch (e) {
      _replace(c.id, (x) => x.copyWith(likedByMe: !liked, likeCount: c.likeCount));
      if (mounted) showBanner(context, commentErrorText(e), kind: BannerKind.notice);
    }
  }

  Future<void> _delete(Comment c) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(context.l10n.commentsDeleteTitle),
        content: Text(
          c.isMine ? context.l10n.commentsDeleteMine : context.l10n.commentsDeleteOther(c.author.name),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(context.l10n.commonCancel)),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(context.l10n.commonDelete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final items = _items;
    final replies = {for (final e in _replies.entries) e.key: e.value};
    final total = _total;
    setState(() {
      if (c.parentId == null) {
        _items = _items.where((x) => x.id != c.id).toList();
        _total = (_total - 1).clamp(0, 1 << 31);
      } else {
        _replies[c.parentId!] = _replies[c.parentId!]!.where((x) => x.id != c.id).toList();
        _items = [for (final x in _items) x.id == c.parentId ? x.copyWith(replyCount: (x.replyCount - 1).clamp(0, 1 << 31)) : x];
      }
    });
    try {
      await _repo.delete(c.id);
      ref.invalidate(commentsPreviewProvider(widget.teaching.id));
      if (mounted) showBanner(context, context.l10n.commentsDeleted, kind: BannerKind.success);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _items = items;
        _replies
          ..clear()
          ..addAll(replies);
        _total = total;
      });
      showBanner(context, commentErrorText(e), kind: BannerKind.notice);
    }
  }

  Future<void> _report(Comment c) async {
    if (!await requireLogin(context, ref, reason: context.l10n.commentsReportLoginReason)) return;
    if (!mounted) return;
    final reason = await showCupertinoModalPopup<CommentReportReason>(
      context: context,
      builder: (s) => CupertinoActionSheet(
        title: Text(context.l10n.commentsReportTitle),
        message: Text(context.l10n.commentsReportMessage),
        actions: [
          for (final r in CommentReportReason.values)
            CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, r), child: Text(r.label)),
        ],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s), child: Text(context.l10n.commonCancel)),
      ),
    );
    if (reason == null || !mounted) return;
    try {
      await _repo.report(c.id, reason);
      if (mounted) showBanner(context, context.l10n.commentsReported, kind: BannerKind.success);
    } catch (e) {
      if (mounted) showBanner(context, commentErrorText(e), kind: BannerKind.notice);
    }
  }

  Future<void> _menu(Comment c) async {
    if (c.pending || c.isDeleted) return;
    Haptics.medium();
    final edit = c.canEdit();
    final delete = c.isMine || c.canDelete;
    final report = !c.isMine;
    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (s) => CupertinoActionSheet(
        actions: [
          if (edit) CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, 'edit'), child: Text(context.l10n.commentsEdit)),
          if (delete)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(s, 'delete'),
              child: Text(context.l10n.commonDelete),
            ),
          if (report) CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, 'report'), child: Text(context.l10n.commentsReport)),
        ],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s), child: Text(context.l10n.commonCancel)),
      ),
    );
    switch (action) {
      case 'edit':
        _startEdit(c);
      case 'delete':
        await _delete(c);
      case 'report':
        await _report(c);
    }
  }

  // ── Affichage ──

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Material(
      color: c.secondaryBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: Column(
          children: [
            _header(context),
            Expanded(child: _body(context)),
            if (!_unsupported && _enabled) _composer(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        const SizedBox(height: 8),
        Container(
          width: 36,
          height: 5,
          decoration: BoxDecoration(color: c.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: context.l10n.commentsTitle),
                        if (_total > 0)
                          TextSpan(
                            text: '  ${formatCount(_total)}',
                            style: TextStyle(color: c.tertiaryLabel, fontWeight: FontWeight.w500),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.headline.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                onPressed: () => Navigator.of(context).maybePop(),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: c.fill, shape: BoxShape.circle),
                  child: Icon(CupertinoIcons.xmark, size: 14, color: c.secondaryLabel, semanticLabel: context.l10n.commentsCloseSemantics),
                ),
              ),
            ],
          ),
        ),
        if (!_unsupported && _enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: Segmented<CommentSort>(value: _sort, segments: {for (final s in CommentSort.values) s: s.label}, onChanged: _setSort),
            ),
          ),
        const Hairline(),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final scroll = widget.scrollController;
    Widget message(IconData icon, String title, String? text, {String? action, VoidCallback? onAction}) => ListView(
      controller: scroll,
      padding: const EdgeInsets.only(bottom: 24),
      children: [EmptyState(icon: icon, title: title, message: text, action: action, onAction: onAction)],
    );
    if (_unsupported) {
      return message(CupertinoIcons.chat_bubble_2, context.l10n.commentsSoonTitle, context.l10n.commentsSoonMessage);
    }
    if (_loading && _items.isEmpty) {
      return ListView(controller: scroll, children: const [SizedBox(height: 60), AppSpinner()]);
    }
    if (_error != null && _items.isEmpty) {
      return message(
        CupertinoIcons.chat_bubble_2,
        context.l10n.commentsLoadingTitle,
        commentErrorText(_error!),
        action: context.l10n.commonRetry,
        onAction: _load,
      );
    }
    if (!_enabled) {
      return message(
        CupertinoIcons.chat_bubble_2,
        context.l10n.commentsDisabledTitle,
        context.l10n.commentsDisabledMessage,
      );
    }
    if (_items.isEmpty) {
      return message(CupertinoIcons.chat_bubble_text, context.l10n.commentsEmptyTitle, context.l10n.commentsEmptyMessage);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 300) _load(more: true);
        return false;
      },
      child: ListView.builder(
        controller: scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 6, bottom: 12),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            return const Padding(padding: EdgeInsets.all(16), child: AppSpinner());
          }
          final item = _items[i];
          final replies = _replies[item.id] ?? const <Comment>[];
          final open = _openReplies.contains(item.id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommentTile(comment: item, onLike: () => _toggleLike(item), onReply: () => _startReply(item), onMenu: () => _menu(item)),
              if (item.replyCount > 0 || replies.isNotEmpty) _repliesToggle(context, item, open),
              if (open)
                for (final r in replies)
                  Padding(
                    padding: const EdgeInsets.only(left: 44),
                    child: CommentTile(
                      comment: r,
                      reply: true,
                      onLike: () => _toggleLike(r),
                      onReply: () => _startReply(r),
                      onMenu: () => _menu(r),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _repliesToggle(BuildContext context, Comment item, bool open) {
    final c = context.colors;
    final n = item.replyCount;
    final label = open ? context.l10n.commentsHideReplies : context.l10n.commentsShowReplies(n <= 1 ? 1 : n);
    return Padding(
      padding: const EdgeInsets.only(left: 56),
      child: Align(
        alignment: Alignment.centerLeft,
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(44, 36),
          onPressed: () => _toggleReplies(item),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_loadingReplies.contains(item.id))
                const AppSpinner(radius: 7)
              else
                Icon(open ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down, size: 13, color: c.accentText),
              const SizedBox(width: 6),
              Flexible(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.accentText)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _composer(BuildContext context) {
    final c = context.colors;
    final me = ref.watch(meProvider);
    final length = _input.text.characters.length;
    final over = length > commentMaxLength;
    final canSend = _input.text.trim().isNotEmpty && !over && !_sending;
    final target = _editing != null
        ? context.l10n.commentsEditing
        : (_replyTo != null ? context.l10n.commentsReplyingTo(_replyTo!.author.name) : null);
    final bottom = MediaQuery.viewInsetsOf(context).bottom > 0 ? 8.0 : MediaQuery.paddingOf(context).bottom + 8;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.secondaryBackground,
        border: Border(top: BorderSide(color: c.separator, width: 0.5)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 8, 12, bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (target != null)
              Padding(
                padding: const EdgeInsets.only(left: 44, bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        target,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption1Emphasized.tint(c.secondaryLabel),
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(32, 24),
                      onPressed: _cancelTarget,
                      child: Text(context.l10n.commonCancel, style: AppText.caption1Emphasized.tint(c.accentText)),
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Avatar(seed: me?.id ?? 'invite', name: me?.displayName ?? context.l10n.commentsGuest, imageUrl: me?.avatarUrl, size: 32),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 2, 6, 2),
                    decoration: ShapeDecoration(
                      color: c.tertiaryBackground,
                      shape: AppRadius.shape(20, side: BorderSide(color: c.separator)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: CupertinoTextField.borderless(
                            key: const ValueKey('comment-input'),
                            controller: _input,
                            focusNode: _focus,
                            placeholder: me == null ? context.l10n.commentsInputGuest : context.l10n.commentsInputPlaceholder,
                            placeholderStyle: AppText.subheadline.tint(c.tertiaryLabel),
                            style: AppText.subheadline.tint(c.label),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            minLines: 1,
                            maxLines: 5,
                            textCapitalization: TextCapitalization.sentences,
                            keyboardType: TextInputType.multiline,
                            onTap: () async {
                              if (me == null) {
                                _focus.unfocus();
                                await requireLogin(context, ref, reason: context.l10n.commentsLoginReason);
                              }
                            },
                          ),
                        ),
                        // Compteur discret quand on approche de la limite
                        if (length > commentMaxLength - 100)
                          Padding(
                            padding: const EdgeInsets.only(left: 6, bottom: 10),
                            child: Text(
                              '${commentMaxLength - length}',
                              key: const ValueKey('comment-counter'),
                              style: AppText.caption1Emphasized.tint(over ? c.accentText : c.tertiaryLabel).tabular,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 2),
                          child: Semantics(
                            button: true,
                            enabled: canSend,
                            label: _editing != null ? context.l10n.commentsSaveEdit : context.l10n.commentsPublish,
                            excludeSemantics: true,
                            child: CupertinoButton(
                              key: const ValueKey('comment-send'),
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(36, 36),
                              onPressed: canSend ? _send : null,
                              child: AnimatedContainer(
                                duration: AppMotion.fade(context, AppMotion.fast),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(color: canSend ? c.accent : c.fill, shape: BoxShape.circle),
                                child: _sending
                                    ? AppSpinner(radius: 7, color: c.onAccent)
                                    : Icon(
                                        _editing != null ? CupertinoIcons.checkmark : CupertinoIcons.arrow_up,
                                        size: 17,
                                        color: canSend ? c.onAccent : c.tertiaryLabel,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Un commentaire : avatar, nom (badge), date, texte repliable, J'aime, Répondre, menu « … ».
class CommentTile extends StatefulWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.onLike,
    required this.onReply,
    required this.onMenu,
    this.reply = false,
  });
  final Comment comment;
  final VoidCallback onLike;
  final VoidCallback onReply;
  final VoidCallback onMenu;
  final bool reply;

  @override
  State<CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<CommentTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = widget.comment;
    final when = [formatAgo(m.createdAt), if (m.editedAt != null) context.l10n.commentsEditedTag].join(' · ');
    final body = m.isDeleted ? context.l10n.commentsDeletedBody : m.body;
    return Opacity(
      opacity: m.pending ? 0.55 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: widget.onMenu,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, widget.reply ? 6 : 10, 4, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (m.isDeleted)
                // Supprimé (gardé pour ses réponses) : pas d'auteur, pastille grise
                Container(
                  width: widget.reply ? 26 : 32,
                  height: widget.reply ? 26 : 32,
                  decoration: BoxDecoration(color: c.fill, shape: BoxShape.circle),
                  child: Icon(CupertinoIcons.trash, size: 14, color: c.tertiaryLabel),
                )
              else
                Avatar(
                  seed: m.author.id.isEmpty ? m.author.name : m.author.id,
                  name: m.author.name,
                  imageUrl: m.author.avatarUrl,
                  size: widget.reply ? 26 : 32,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (m.isPinned)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.pin_fill, size: 11, color: c.secondaryLabel),
                            const SizedBox(width: 4),
                            Text(context.l10n.commentsPinned, style: AppText.caption2Emphasized.tint(c.secondaryLabel)),
                          ],
                        ),
                      ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        if (!m.isDeleted)
                          Text(
                            m.author.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.footnoteEmphasized.copyWith(fontWeight: FontWeight.w600),
                          ),
                        if (m.author.badge != null) CommentBadgeChip(badge: m.author.badge!),
                        Text(m.pending ? context.l10n.commentsSending : when, style: AppText.caption1.tint(c.tertiaryLabel)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    // Texte replié sur 4 lignes ; « Lire la suite » seulement s'il dépasse vraiment
                    LayoutBuilder(
                      builder: (context, box) {
                        final style = AppText.subheadline.copyWith(
                          color: m.isDeleted ? c.tertiaryLabel : c.label,
                          fontStyle: m.isDeleted ? FontStyle.italic : null,
                          height: 1.35,
                        );
                        final long = (TextPainter(
                          text: TextSpan(text: body, style: style),
                          maxLines: 4,
                          textDirection: Directionality.of(context),
                          textScaler: MediaQuery.textScalerOf(context),
                        )..layout(maxWidth: box.maxWidth)).didExceedMaxLines;
                        void toggle() => setState(() => _expanded = !_expanded);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: long ? toggle : null,
                              child: Text(
                                body,
                                maxLines: _expanded ? null : 4,
                                overflow: _expanded ? null : TextOverflow.ellipsis,
                                style: style,
                              ),
                            ),
                            if (long)
                              GestureDetector(
                                onTap: toggle,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    _expanded ? context.l10n.commentsLess : context.l10n.commentsReadMore,
                                    style: AppText.footnoteEmphasized.tint(c.secondaryLabel),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (m.isDeleted)
                      const SizedBox(height: 8)
                    else
                      Row(
                        children: [
                          Semantics(
                            button: true,
                            toggled: m.likedByMe,
                            label: m.likedByMe ? context.l10n.commentsUnlike : context.l10n.commentsLike,
                            value: m.likeCount > 0 ? '${m.likeCount}' : null,
                            excludeSemantics: true,
                            child: CupertinoButton(
                              padding: const EdgeInsets.only(right: 10),
                              minimumSize: const Size(44, 36),
                              onPressed: m.isDeleted ? null : widget.onLike,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    m.likedByMe ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                                    size: 16,
                                    color: m.likedByMe ? c.accentText : c.secondaryLabel,
                                  ),
                                  if (m.likeCount > 0) ...[
                                    const SizedBox(width: 4),
                                    Text(formatCount(m.likeCount), style: AppText.caption1Emphasized.tint(c.secondaryLabel).tabular),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (!m.isDeleted && !m.pending)
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              minimumSize: const Size(44, 36),
                              onPressed: widget.onReply,
                              child: Text(context.l10n.commentsReply, style: AppText.caption1Emphasized.tint(c.secondaryLabel)),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              if (!m.isDeleted && !m.pending)
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(40, 40),
                  onPressed: widget.onMenu,
                  child: Icon(CupertinoIcons.ellipsis, size: 18, color: c.tertiaryLabel, semanticLabel: context.l10n.commentsActions),
                )
              else
                const SizedBox(width: 40),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge d'auteur : « Pasteur » (or) ou « Équipe de l'église » (neutre).
class CommentBadgeChip extends StatelessWidget {
  const CommentBadgeChip({super.key, required this.badge});
  final CommentBadge badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = badge == CommentBadge.preacher;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: ShapeDecoration(color: gold ? c.accent : c.fill, shape: AppRadius.shape(5)),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Text(
          badge.label,
          style: AppText.caption2.copyWith(fontWeight: FontWeight.w700, color: gold ? c.onAccent : c.secondaryLabel),
        ),
      ),
    );
  }
}

/// Ligne « Commentaires · 12 » du lecteur vidéo, avec l'aperçu du premier commentaire (maquette).
/// Masquée tant que la fonctionnalité n'existe pas sur le serveur.
class CommentsPreviewRow extends ConsumerWidget {
  const CommentsPreviewRow({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final page = ref.watch(commentsPreviewProvider(teaching.id)).value;
    if (page == null) return const SizedBox.shrink();
    final total = page.total;
    final first = page.items.firstOrNull;
    final preview = !page.commentsEnabled
        ? Text(
            context.l10n.commentsDisabledTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.footnote.tint(c.secondaryLabel),
          )
        : first == null
        ? Text(context.l10n.commentsEmptyTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel))
        : Row(
            children: [
              Avatar(
                seed: first.author.id.isEmpty ? first.author.name : first.author.id,
                name: first.author.name,
                imageUrl: first.author.avatarUrl,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(first.body, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.label)),
              ),
            ],
          );
    return Semantics(
      button: true,
      label: total > 0 ? context.l10n.commentsCountSemantics(total) : context.l10n.commentsTitle,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: () => showCommentsSheet(context, teaching),
        child: Container(
          key: const ValueKey('comments-preview'),
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 9),
          decoration: ShapeDecoration(
            color: c.secondaryBackground,
            shape: AppRadius.shape(AppRadius.md, side: BorderSide(color: c.separator)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: context.l10n.commentsTitle),
                          if (total > 0)
                            TextSpan(
                              text: '  ${formatCount(total)}',
                              style: TextStyle(color: c.tertiaryLabel, fontWeight: FontWeight.w500),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      style: AppText.footnoteEmphasized.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    preview,
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(CupertinoIcons.chevron_up_chevron_down, size: 14, color: c.tertiaryLabel),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton « Commentaires » du lecteur audio (bulle + nombre), masqué si la fonctionnalité manque.
class CommentsButton extends ConsumerWidget {
  const CommentsButton({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final page = ref.watch(commentsPreviewProvider(teaching.id)).value;
    if (page == null) return const SizedBox.shrink();
    final total = page.total;
    return Semantics(
      button: true,
      label: context.l10n.commentsTitle,
      value: total > 0 ? '$total' : null,
      excludeSemantics: true,
      child: CupertinoButton(
        key: const ValueKey('comments-button'),
        padding: const EdgeInsets.only(left: 4),
        minimumSize: const Size(44, 44),
        onPressed: () => showCommentsSheet(context, teaching),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.chat_bubble, size: 25, color: c.label),
            if (total > 0)
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(formatCount(total), style: AppText.caption2Emphasized.tint(c.secondaryLabel).tabular),
              ),
          ],
        ),
      ),
    );
  }
}
