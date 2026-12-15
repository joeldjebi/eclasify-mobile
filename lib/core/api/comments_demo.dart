import 'api_client.dart';
import 'comments.dart';
import '../i18n/i18n.dart';

/// Commentaires de démonstration, en mémoire (développement uniquement : captures d'écran sur le
/// simulateur tant que l'API des commentaires n'est pas en production).
/// Activés par `--dart-define=DEMO_COMMENTS=true` en mode debug.
class DemoComments extends CommentsRepository {
  DemoComments(super.api);

  final _items = <Comment>[];
  final _replies = <String, List<Comment>>{};
  var _n = 0;

  void _seed() {
    if (_items.isNotEmpty) return;
    final now = DateTime.now();
    _items.addAll([
      Comment(
        id: 'd-1',
        body: 'Merci à tous pour vos messages. Rendez-vous dimanche pour la suite de la série !',
        createdAt: now.subtract(const Duration(days: 2)),
        author: const CommentAuthor(id: 'p', name: 'Grâce Bamba', badge: CommentBadge.preacher),
        isPinned: true,
        likeCount: 48,
        replyCount: 3,
      ),
      Comment(
        id: 'd-2',
        body:
            'Amen ! Ce message m’a profondément touché. La grâce de Dieu relève vraiment ceux qui tombent, et cette '
            'prédication arrive au bon moment pour notre famille. Merci pasteur pour cette parole si claire.',
        createdAt: now.subtract(const Duration(hours: 5)),
        author: const CommentAuthor(id: 'u2', name: 'Koffi A.'),
        likeCount: 12,
        likedByMe: true,
      ),
      Comment(
        id: 'd-3',
        body: 'Les notes du culte sont disponibles à l’accueil de l’église.',
        createdAt: now.subtract(const Duration(hours: 20)),
        editedAt: now.subtract(const Duration(hours: 19)),
        author: const CommentAuthor(id: 'u3', name: 'Marie-Laure Yao', badge: CommentBadge.churchStaff),
        likeCount: 5,
      ),
      Comment(
        id: 'd-4',
        body: 'Gloire à Dieu 🙏',
        createdAt: now.subtract(const Duration(days: 1)),
        author: const CommentAuthor(id: 'u4', name: 'Awa K.'),
        likeCount: 3,
      ),
    ]);
    _replies['d-1'] = [
      for (var i = 1; i <= 3; i++)
        Comment(
          id: 'd-1-$i',
          parentId: 'd-1',
          body: ['Amen !', 'Nous serons là.', 'Merci pasteur.'][i - 1],
          createdAt: now.subtract(Duration(hours: 30 - i)),
          author: CommentAuthor(id: 'r$i', name: ['Jean K.', 'Esther T.', 'Paul D.'][i - 1]),
        ),
    ];
  }

  @override
  bool get available => true;

  @override
  Future<CommentPage?> list(String teachingId, {CommentSort sort = CommentSort.top, int page = 1, int limit = 20}) async {
    _seed();
    final items = sort == CommentSort.recent ? ([..._items]..sort((a, b) => b.createdAt.compareTo(a.createdAt))) : _items;
    return CommentPage(items: items.take(limit).toList(), total: _items.length + 8, limit: limit);
  }

  @override
  Future<CommentPage> replies(String commentId, {int page = 1, int limit = 20}) async {
    final r = _replies[commentId] ?? const [];
    return CommentPage(items: r, total: r.length);
  }

  @override
  Future<Comment> create(String teachingId, String body, {String? parentId}) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final c = Comment(
      id: 'n-${_n++}',
      body: body,
      createdAt: DateTime.now(),
      author: CommentAuthor(id: 'me', name: AppLanguage.l10n.commentsMe),
      isMine: true,
      canDelete: true,
      parentId: parentId,
    );
    parentId == null ? _items.insert(0, c) : (_replies[parentId] ??= []).add(c);
    return c;
  }

  @override
  Future<Comment?> edit(String commentId, String body) async => null;
  @override
  Future<void> delete(String commentId) async => _items.removeWhere((c) => c.id == commentId);
  @override
  Future<int?> setLiked(String commentId, bool liked) async => null;
  @override
  Future<void> report(String commentId, CommentReportReason reason, {String? note}) async {}
}

/// Remplace l'API par la démo si demandé (mode debug uniquement).
CommentsRepository demoCommentsOr(ApiClient api, {required bool debug}) =>
    debug && const bool.fromEnvironment('DEMO_COMMENTS') ? DemoComments(api) : CommentsRepository(api);
