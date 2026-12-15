// Commentaires des fidèles sur les enseignements (module « comments » d'eclasify-back).
//
// Contrat de l'API :
//   GET    /catalog/teachings/:id/comments?sort=top|recent&page&limit  (connexion facultative)
//          → {items, total, page, limit, commentsEnabled}
//   GET    /catalog/comments/:id/replies?page&limit                    → {items, total, page, limit}
//   POST   /teachings/:id/comments {body, parentId?}                   → commentaire créé
//   PATCH  /comments/:id {body}                                        (auteur, 15 min)
//   DELETE /comments/:id                                               (auteur ou modération)
//   PUT/DELETE /comments/:id/like                                      → {likeCount?, likedByMe?}
//   POST   /comments/:id/report {reason, note?}
//
// Commentaire : {id, teachingId, parentId, body, createdAt, editedAt, likeCount, likedByMe,
// replyCount, isPinned, isDeleted, author {id, name, avatarUrl, badge: PREACHER|CHURCH_STAFF|null}
// | null, isMine, canEdit, canDelete}. Un commentaire principal supprimé qui a des réponses revient
// avec isDeleted = true, body « Commentaire supprimé » et author = null (grisé, sans actions).
// Les noms sont déjà mis en forme par l'API (« Prénom N. », nom complet pour l'équipe, « Fidèle »).
// Erreurs : 400 (texte, liens), 403 (désactivés, modification après 15 min), 404, 409 (doublon),
// 429 (trop de commentaires) : voir [commentErrorText].
//
// Tant que les routes ne sont pas en production (404), [CommentsRepository.list] renvoie null :
// l'app masque alors l'entrée « Commentaires » des lecteurs.

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'comments_demo.dart';

import 'api_client.dart';
import 'friendly_errors.dart';
import '../i18n/i18n.dart';

/// Longueur maximale d'un commentaire (même règle que le serveur).
const commentMaxLength = 1000;

/// Délai pendant lequel l'auteur peut modifier son commentaire.
const commentEditWindow = Duration(minutes: 15);

/// Badge de l'auteur : pasteur de l'enseignement ou équipe de l'église.
enum CommentBadge {
  preacher,
  churchStaff;

  String get label => switch (this) {
        preacher => AppLanguage.l10n.commentsBadgePreacher,
        churchStaff => AppLanguage.l10n.commentsBadgeChurchStaff,
      };

  static CommentBadge? parse(Object? v) => switch (v) {
    'PREACHER' => CommentBadge.preacher,
    'CHURCH_STAFF' => CommentBadge.churchStaff,
    _ => null,
  };
}

/// Tri de la liste : « Top » (épinglé, puis les plus aimés) ou « Récents ».
enum CommentSort {
  top('top'),
  recent('recent');

  const CommentSort(this.api);
  final String api;

  String get label => switch (this) {
        top => AppLanguage.l10n.commentsSortTop,
        recent => AppLanguage.l10n.commentsSortRecent,
      };
}

/// Motif d'un signalement.
enum CommentReportReason {
  spam('SPAM'),
  abuse('ABUSE'),
  hate('HATE'),
  offTopic('OFF_TOPIC'),
  other('OTHER');

  const CommentReportReason(this.api);
  final String api;

  String get label {
    final l = AppLanguage.l10n;
    return switch (this) {
      spam => l.commentsReportSpam,
      abuse => l.commentsReportAbuse,
      hate => l.commentsReportHate,
      offTopic => l.commentsReportOffTopic,
      other => l.commentsReportOther,
    };
  }
}

class CommentAuthor {
  const CommentAuthor({required this.id, required this.name, this.avatarUrl, this.badge});
  final String id;
  final String name;
  final String? avatarUrl;
  final CommentBadge? badge;

  factory CommentAuthor.fromJson(Map<String, dynamic> j) {
    final full = [j['firstName'], j['lastName']].whereType<String>().where((s) => s.trim().isNotEmpty).join(' ');
    return CommentAuthor(
      id: (j['id'] as String?) ?? '',
      name: (j['name'] as String?) ?? (full.isEmpty ? AppLanguage.l10n.commentsAuthorFallback : full),
      avatarUrl: j['avatarUrl'] as String?,
      badge: CommentBadge.parse(j['badge']),
    );
  }
}

class Comment {
  const Comment({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.author,
    this.editedAt,
    this.likeCount = 0,
    this.likedByMe = false,
    this.replyCount = 0,
    this.isPinned = false,
    this.isMine = false,
    this.canEditFlag,
    this.canDelete = false,
    this.isDeleted = false,
    this.parentId,
    this.pending = false,
  });

  final String id;
  final String body;
  final DateTime createdAt;
  final DateTime? editedAt;
  final int likeCount;
  final bool likedByMe;
  final int replyCount;
  final bool isPinned;
  final CommentAuthor author;

  /// Écrit par le fidèle connecté.
  final bool isMine;

  /// Modification permise, selon le serveur (auteur, dans les 15 min) ; null : ancien serveur.
  final bool? canEditFlag;

  /// Suppression permise (auteur ou modération de l'église).
  final bool canDelete;

  /// Commentaire supprimé gardé pour ses réponses (« Commentaire supprimé »).
  final bool isDeleted;
  final String? parentId;

  /// Envoi en cours (ajout optimiste, pas encore confirmé par le serveur).
  final bool pending;

  /// « Modifier » proposé : décision du serveur (`canEdit`) ; à défaut, auteur et moins de 15 min.
  bool canEdit([DateTime? now]) {
    if (isDeleted || pending) return false;
    return canEditFlag ?? (isMine && (now ?? DateTime.now()).difference(createdAt) < commentEditWindow);
  }

  Comment copyWith({String? body, DateTime? editedAt, int? likeCount, bool? likedByMe, int? replyCount, bool? pending}) => Comment(
    id: id,
    body: body ?? this.body,
    createdAt: createdAt,
    editedAt: editedAt ?? this.editedAt,
    likeCount: likeCount ?? this.likeCount,
    likedByMe: likedByMe ?? this.likedByMe,
    replyCount: replyCount ?? this.replyCount,
    isPinned: isPinned,
    author: author,
    isMine: isMine,
    canEditFlag: canEditFlag,
    canDelete: canDelete,
    isDeleted: isDeleted,
    parentId: parentId,
    pending: pending ?? this.pending,
  );

  factory Comment.fromJson(Map<String, dynamic> j) {
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    DateTime? d(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
    final author = j['author'] as Map<String, dynamic>?;
    final deleted = (j['isDeleted'] as bool?) ?? (j['status'] == 'DELETED') || (author == null && j['userId'] == null);
    return Comment(
      id: j['id'] as String,
      body: (j['body'] as String?) ?? '',
      createdAt: d(j['createdAt']) ?? DateTime.now(),
      editedAt: d(j['editedAt']),
      likeCount: n(j['likeCount']),
      likedByMe: (j['likedByMe'] as bool?) ?? false,
      replyCount: n(j['replyCount']),
      isPinned: (j['isPinned'] as bool?) ?? false,
      // Auteur absent : commentaire supprimé (gardé pour ses réponses)
      author: author == null ? const CommentAuthor(id: '', name: '') : CommentAuthor.fromJson(author),
      isMine: (j['isMine'] as bool?) ?? false,
      canEditFlag: j['canEdit'] as bool?,
      canDelete: (j['canDelete'] as bool?) ?? false,
      isDeleted: deleted,
      parentId: j['parentId'] as String?,
    );
  }
}

/// Page de commentaires (ou de réponses).
class CommentPage {
  const CommentPage({required this.items, required this.total, this.page = 1, this.limit = 20, this.commentsEnabled = true});
  final List<Comment> items;
  final int total;
  final int page;
  final int limit;
  final bool commentsEnabled;

  bool get hasMore => page * limit < total;

  factory CommentPage.fromJson(Object? data) {
    if (data is List) {
      final items = data.map((e) => Comment.fromJson(e as Map<String, dynamic>)).toList();
      return CommentPage(items: items, total: items.length);
    }
    final m = (data as Map<String, dynamic>?) ?? const {};
    final items = ((m['items'] as List?) ?? const []).map((e) => Comment.fromJson(e as Map<String, dynamic>)).toList();
    return CommentPage(
      items: items,
      total: (m['total'] as num?)?.toInt() ?? items.length,
      page: (m['page'] as num?)?.toInt() ?? 1,
      limit: (m['limit'] as num?)?.toInt() ?? 20,
      commentsEnabled: (m['commentsEnabled'] as bool?) ?? true,
    );
  }
}

/// Message rassurant pour une bannière des commentaires : celui du serveur (déjà rédigé pour
/// les fidèles) s'il est précis, sinon une phrase adaptée aux commentaires selon le statut.
String commentErrorText(Object e) {
  if (e is ApiException) {
    final specific = !looksTechnical(e.message) && e.message != messageForStatus(e.status);
    if (specific) return e.message;
    final l = AppLanguage.l10n;
    return switch (e.status) {
      400 => l.commentsErrorTooLong(commentMaxLength),
      403 => l.commentsErrorClosed,
      404 => l.commentsErrorGone,
      409 => l.commentsErrorDuplicate,
      429 => l.commentsErrorRateLimited,
      _ => friendlyMessage(e),
    };
  }
  return friendlyMessage(e);
}

class CommentsRepository {
  CommentsRepository(this.api);
  final ApiClient api;

  /// Les routes ont répondu 404 / 405 (pas encore en production) : on ne les rappelle plus.
  bool _missing = false;
  bool get available => !_missing;

  static bool _isMissing(Object e) => e is ApiException && (e.status == 404 || e.status == 405);

  /// Commentaires d'un enseignement ; null si la fonctionnalité n'existe pas sur ce serveur.
  Future<CommentPage?> list(String teachingId, {CommentSort sort = CommentSort.top, int page = 1, int limit = 20}) async {
    if (_missing) return null;
    try {
      final data = await api.get<dynamic>(
        '/catalog/teachings/$teachingId/comments',
        query: {'sort': sort.api, 'page': page, 'limit': limit},
      );
      return CommentPage.fromJson(data);
    } catch (e) {
      if (_isMissing(e)) {
        _missing = true;
        return null;
      }
      rethrow;
    }
  }

  Future<CommentPage> replies(String commentId, {int page = 1, int limit = 20}) async =>
      CommentPage.fromJson(await api.get<dynamic>('/catalog/comments/$commentId/replies', query: {'page': page, 'limit': limit}));

  Future<Comment> create(String teachingId, String body, {String? parentId}) async {
    final data = await api.post<Map<String, dynamic>>('/teachings/$teachingId/comments', {'body': body, 'parentId': ?parentId});
    return Comment.fromJson((data['comment'] as Map<String, dynamic>?) ?? data);
  }

  Future<Comment?> edit(String commentId, String body) async {
    final data = await api.patch<dynamic>('/comments/$commentId', {'body': body});
    return data is Map<String, dynamic> && data['id'] != null ? Comment.fromJson(data) : null;
  }

  Future<void> delete(String commentId) => api.delete<dynamic>('/comments/$commentId');

  /// Renvoie le nombre de J'aime à jour si l'API le donne.
  Future<int?> setLiked(String commentId, bool liked) async {
    final data = liked ? await api.put<dynamic>('/comments/$commentId/like') : await api.delete<dynamic>('/comments/$commentId/like');
    return data is Map<String, dynamic> ? (data['likeCount'] as num?)?.toInt() : null;
  }

  Future<void> report(String commentId, CommentReportReason reason, {String? note}) => api.post<dynamic>('/comments/$commentId/report', {
    'reason': reason.api,
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
  });
}

/// (En mode debug, `--dart-define=DEMO_COMMENTS=true` affiche des commentaires de démonstration.)
final commentsRepositoryProvider = Provider<CommentsRepository>((ref) => demoCommentsOr(ref.read(apiProvider), debug: kDebugMode));

/// Aperçu des commentaires d'un enseignement (nombre et premier commentaire « Top »), pour la
/// ligne « Commentaires » des lecteurs. null : fonctionnalité absente du serveur (ligne masquée).
final commentsPreviewProvider = FutureProvider.autoDispose.family<CommentPage?, String>((ref, teachingId) async {
  try {
    return await ref.read(commentsRepositoryProvider).list(teachingId, limit: 1);
  } catch (_) {
    // Réseau indisponible : la ligne est masquée plutôt que d'afficher une erreur dans le lecteur
    return null;
  }
});
