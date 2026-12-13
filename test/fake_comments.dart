import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/friendly_errors.dart';
import 'package:eclesify/core/api/comments.dart';

/// Commentaires sans réseau, pour les tests : une page fixe, des envois réussis (ou en échec).
class FakeComments extends CommentsRepository {
  FakeComments({this.page, this.replyPage, this.failSend = false}) : super(ApiClient(TokenStore()));

  /// null : la fonctionnalité n'existe pas sur le serveur (404).
  final CommentPage? page;
  final CommentPage? replyPage;
  final bool failSend;
  final sent = <({String body, String? parentId})>[];
  final reports = <(String, CommentReportReason)>[];
  final deleted = <String>[];
  final liked = <(String, bool)>[];

  @override
  bool get available => page != null;

  @override
  Future<CommentPage?> list(String teachingId, {CommentSort sort = CommentSort.top, int page = 1, int limit = 20}) async {
    final p = this.page;
    if (p == null) return null;
    final items = sort == CommentSort.recent ? ([...p.items]..sort((a, b) => b.createdAt.compareTo(a.createdAt))) : p.items;
    return CommentPage(items: items.take(limit).toList(), total: p.total, page: 1, limit: limit, commentsEnabled: p.commentsEnabled);
  }

  @override
  Future<CommentPage> replies(String commentId, {int page = 1, int limit = 20}) async => replyPage ?? const CommentPage(items: [], total: 0);

  @override
  Future<Comment> create(String teachingId, String body, {String? parentId}) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (failSend) throw ApiException(FriendlyMessages.offline);
    sent.add((body: body, parentId: parentId));
    return Comment(
      id: 'srv-${sent.length}',
      body: body,
      createdAt: DateTime.now(),
      author: const CommentAuthor(id: 'me', name: 'Awa Koné'),
      isMine: true,
      canDelete: true,
      parentId: parentId,
    );
  }

  @override
  Future<Comment?> edit(String commentId, String body) async => null;

  @override
  Future<void> delete(String commentId) async => deleted.add(commentId);

  @override
  Future<int?> setLiked(String commentId, bool liked) async {
    this.liked.add((commentId, liked));
    return null;
  }

  @override
  Future<void> report(String commentId, CommentReportReason reason, {String? note}) async => reports.add((commentId, reason));
}

const _long = 'Amen ! Ce message m’a profondément touché. La grâce de Dieu relève vraiment ceux qui tombent, '
    'et cette prédication arrive au bon moment pour notre famille. Merci pasteur pour cette parole si claire et si juste. '
    'Que Dieu vous bénisse abondamment, vous et toute l’équipe de l’église.';

/// Page type : un commentaire épinglé du pasteur, un de l'équipe, un long, un du fidèle connecté.
CommentPage sampleComments({bool enabled = true}) {
  final now = DateTime.now();
  return CommentPage(
    total: 12,
    commentsEnabled: enabled,
    items: [
      Comment(
        id: 'c-1',
        body: 'Merci à tous pour vos messages. Rendez-vous dimanche pour la suite de la série !',
        createdAt: now.subtract(const Duration(days: 2)),
        author: const CommentAuthor(id: 'p-1', name: 'Jean-Baptiste Kouassi-N’Guessan', badge: CommentBadge.preacher),
        isPinned: true,
        likeCount: 48,
        replyCount: 3,
      ),
      Comment(
        id: 'c-2',
        body: _long,
        createdAt: now.subtract(const Duration(hours: 5)),
        author: const CommentAuthor(id: 'u-2', name: 'Koffi A.'),
        likeCount: 12,
        likedByMe: true,
      ),
      Comment(
        id: 'c-3',
        body: 'Les notes du culte sont disponibles à l’accueil.',
        createdAt: now.subtract(const Duration(hours: 20)),
        editedAt: now.subtract(const Duration(hours: 19)),
        author: const CommentAuthor(id: 'u-3', name: 'Marie-Laure Yao-Bamba', badge: CommentBadge.churchStaff),
      ),
      Comment(
        id: 'c-4',
        body: 'Gloire à Dieu !',
        createdAt: now.subtract(const Duration(minutes: 3)),
        author: const CommentAuthor(id: 'me', name: 'Awa Koné'),
        isMine: true,
        canDelete: true,
      ),
    ],
  );
}

CommentPage sampleReplies() {
  final now = DateTime.now();
  return CommentPage(total: 3, items: [
    for (var i = 1; i <= 3; i++)
      Comment(
        id: 'r-$i',
        parentId: 'c-1',
        body: 'Amen, réponse $i',
        createdAt: now.subtract(Duration(hours: 10 - i)),
        author: CommentAuthor(id: 'u-r$i', name: 'Fidèle $i'),
      ),
  ]);
}
