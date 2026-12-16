import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/payments.dart';
import '../../core/player/player_controller.dart';

/// Écran à rouvrir après une semence quand il n'y a plus rien derrière : au retour de Safari, le lien
/// profond `eclesify://app/seed-return/<id>` remplace toute la pile d'écrans.
String seedOriginRoute(SeedInfo seed) => switch (seed.targetType) {
      'TEACHING' => '/t/${seed.targetId}',
      'LIVE' => '/live/${seed.targetId}',
      _ => '/home',
    };

/// Quitte le parcours de semence : écran précédent s'il existe, sinon [fallback] (accueil par défaut).
void leaveSeedFlow(BuildContext context, {String fallback = '/home'}) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

/// « Reprendre l'écoute » : relance le message en pause s'il est chargé, puis revient au message
/// (ou au direct) pour lequel la semence a été faite.
void resumeListeningAfterSeed(BuildContext context, WidgetRef ref, SeedInfo seed) {
  final now = ref.read(playerProvider);
  if (now.teaching != null && !now.playing && !now.loading) {
    ref.read(playerProvider.notifier).toggle();
  }
  final player = ref.read(playerProvider).teaching;
  // Le message est déjà dans le lecteur : inutile de rouvrir sa page, l'accueil suffit
  final fallback = seed.targetType == 'TEACHING' && player?.id == seed.targetId ? '/home' : seedOriginRoute(seed);
  leaveSeedFlow(context, fallback: fallback);
}
