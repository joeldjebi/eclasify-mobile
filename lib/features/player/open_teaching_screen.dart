import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/video_controller.dart';
import '../../ui/banner.dart' show rootNavigatorKey;
import '../../ui/tokens.dart';
import '../comments/comments_sheet.dart';
import '../common/page_skeletons.dart';
import '../../ui/widgets.dart';
import '../../core/i18n/i18n.dart';

/// Lien partagé vers un enseignement (eclesify://app/t/ID) : lance la lecture et ouvre le lecteur.
class OpenTeachingScreen extends ConsumerStatefulWidget {
  const OpenTeachingScreen({super.key, required this.id, this.openComments = false});
  final String id;

  /// Ouvre aussi la feuille des commentaires (route de développement).
  final bool openComments;
  @override
  ConsumerState<OpenTeachingScreen> createState() => _OpenTeachingScreenState();
}

class _OpenTeachingScreenState extends ConsumerState<OpenTeachingScreen> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final t = await ref.read(catalogProvider).teaching(widget.id);
      if (t.isVideo) {
        ref.read(videoProvider.notifier).open(t);
        if (mounted) context.pushReplacement('/video');
      } else {
        ref.read(playerProvider.notifier).play(t);
        if (mounted) context.pushReplacement('/player');
      }
      if (widget.openComments) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
        final root = rootNavigatorKey.currentContext;
        if (root != null && root.mounted) await showCommentsSheet(root, t);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: SafeArea(
          child: _error == null
              ? const SingleChildScrollView(physics: NeverScrollableScrollPhysics(), child: PlayerSkeleton())
              : Column(children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CupertinoButton(
                      onPressed: () => context.go('/home'),
                      child: Icon(CupertinoIcons.xmark, color: context.colors.label, semanticLabel: context.l10n.commonClose),
                    ),
                  ),
                  Expanded(child: ErrorView(error: context.l10n.playerUnavailable)),
                ]),
        ),
      );
}
