import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/video_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Lien partagé vers un enseignement (eclesify://app/t/ID) : lance la lecture et ouvre le lecteur.
class OpenTeachingScreen extends ConsumerStatefulWidget {
  const OpenTeachingScreen({super.key, required this.id});
  final String id;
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
    } catch (e) {
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: SafeArea(
          child: _error == null
              ? const LoadingView()
              : Column(children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CupertinoButton(
                      onPressed: () => context.go('/home'),
                      child: Icon(CupertinoIcons.xmark, color: context.colors.label, semanticLabel: 'Fermer'),
                    ),
                  ),
                  Expanded(child: ErrorView(error: 'Ce message n’est plus disponible.')),
                ]),
        ),
      );
}
