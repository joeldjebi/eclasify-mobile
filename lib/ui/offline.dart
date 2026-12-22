import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/connection.dart';
import '../core/i18n/i18n.dart';
import '../core/player/downloads.dart';
import '../features/library/library_screen.dart' show libraryTabProvider;
import 'motion.dart';
import 'tokens.dart';
import 'widgets.dart';

/// Illustration du mode hors connexion : nuage barré au centre d'anneaux concentriques, aux
/// couleurs de l'app (claires et sombres).
class OfflineIllustration extends StatelessWidget {
  const OfflineIllustration({super.key, this.size = 168});
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget ring(double f, double alpha) => Container(
      width: size * f,
      height: size * f,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.accent.withValues(alpha: alpha),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ring(1, 0.06),
            ring(0.76, 0.10),
            Container(
              width: size * 0.54,
              height: size * 0.54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c.accent, Color.lerp(c.accent, c.accentText, 0.55)!],
                ),
              ),
              child: Icon(
                CupertinoIcons.cloud,
                size: size * 0.27,
                color: c.onAccent,
              ),
            ),
            // Pastille « pas de réseau », posée sur le bord du disque
            Positioned(
              right: size * 0.2,
              bottom: size * 0.2,
              child: Container(
                width: size * 0.2,
                height: size * 0.2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.background,
                  border: Border.all(color: c.background, width: 2),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.secondaryBackground,
                  ),
                  child: Icon(
                    CupertinoIcons.wifi_slash,
                    size: size * 0.1,
                    color: c.accentText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page impossible à charger faute de réseau (jamais visitée, donc pas de copie gardée) :
/// illustration, explication, accès aux téléchargements et « Réessayer ». La page se recharge
/// d'elle-même dès que la connexion revient.
class OfflineView extends StatelessWidget {
  const OfflineView({super.key, this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    // Sans Riverpod (tests de widgets isolés) : la même page, sans compteur ni rechargement automatique
    final scoped =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null;
    return scoped
        ? _ConnectedOfflineView(onRetry: onRetry)
        : _OfflineBody(onRetry: onRetry, downloads: null);
  }
}

class _ConnectedOfflineView extends ConsumerStatefulWidget {
  const _ConnectedOfflineView({this.onRetry});
  final VoidCallback? onRetry;

  @override
  ConsumerState<_ConnectedOfflineView> createState() =>
      _ConnectedOfflineViewState();
}

class _ConnectedOfflineViewState extends ConsumerState<_ConnectedOfflineView> {
  @override
  Widget build(BuildContext context) {
    // Connexion revenue : la page se recharge seule
    ref.listen<bool>(connectionProvider, (was, online) {
      if (online && was == false) widget.onRetry?.call();
    });
    return _OfflineBody(
      onRetry: widget.onRetry,
      downloads: ref.watch(downloadsProvider.select((d) => d.length)),
      onDownloads: () {
        ref.read(libraryTabProvider.notifier).set('downloads');
        GoRouter.maybeOf(context)?.go('/library');
      },
    );
  }
}

class _OfflineBody extends StatelessWidget {
  const _OfflineBody({this.onRetry, required this.downloads, this.onDownloads});
  final VoidCallback? onRetry;
  final int? downloads;
  final VoidCallback? onDownloads;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final router = GoRouter.maybeOf(context);
    final openDownloads =
        onDownloads ?? (router == null ? null : () => router.go('/library'));
    return LayoutBuilder(
      builder: (context, box) {
        // Page entière (hauteur connue) : grande illustration, défilement si l'écran est court.
        // Dans une liste qui défile déjà (hauteur libre) : version compacte, sans défilement propre.
        final bounded = box.hasBoundedHeight;
        final roomy = bounded && box.maxHeight >= 560;
        final content = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OfflineIllustration(size: roomy ? 168 : 96),
              SizedBox(height: roomy ? AppSpace.xl : AppSpace.md),
              Semantics(
                header: true,
                child: Text(
                  l10n.offlineTitle,
                  key: const ValueKey('offline-title'),
                  textAlign: TextAlign.center,
                  style: AppText.title2.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                l10n.offlineMessage,
                textAlign: TextAlign.center,
                style: AppText.subheadline
                    .tint(c.secondaryLabel)
                    .copyWith(height: 1.45),
              ),
              // Page entière : téléchargements d'abord ; dans une liste : « Réessayer » d'abord (visible sans défiler)
              if (roomy) ...[
                if (openDownloads != null) ...[
                  const SizedBox(height: AppSpace.xl),
                  PrimaryButton(
                    key: const ValueKey('offline-downloads'),
                    label: l10n.offlineOpenDownloads,
                    icon: CupertinoIcons.arrow_down_circle,
                    height: 50,
                    onPressed: openDownloads,
                  ),
                  if (downloads != null) ...[
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      l10n.offlineDownloadsCount(downloads!),
                      style: AppText.footnote.tint(c.tertiaryLabel),
                    ),
                  ],
                ],
                if (onRetry != null) ...[
                  const SizedBox(height: AppSpace.sm),
                  CupertinoButton(
                    key: const ValueKey('offline-retry'),
                    minimumSize: const Size(44, 44),
                    onPressed: onRetry,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.arrow_clockwise,
                          size: AppIconSize.lg,
                          color: c.accentText,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l10n.commonRetry,
                          style: AppText.subheadlineEmphasized.tint(
                            c.accentText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    l10n.offlineAutoRetry,
                    textAlign: TextAlign.center,
                    style: AppText.caption1.tint(c.tertiaryLabel),
                  ),
                ],
              ] else ...[
                if (onRetry != null) ...[
                  const SizedBox(height: AppSpace.sm),
                  CupertinoButton(
                    key: const ValueKey('offline-retry'),
                    minimumSize: const Size(44, 44),
                    onPressed: onRetry,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.arrow_clockwise,
                          size: AppIconSize.lg,
                          color: c.accentText,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l10n.commonRetry,
                          style: AppText.subheadlineEmphasized.tint(
                            c.accentText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (openDownloads != null) ...[
                  const SizedBox(height: AppSpace.xl),
                  PrimaryButton(
                    key: const ValueKey('offline-downloads'),
                    label: l10n.offlineOpenDownloads,
                    icon: CupertinoIcons.arrow_down_circle,
                    height: 50,
                    onPressed: openDownloads,
                  ),
                  if (downloads != null) ...[
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      l10n.offlineDownloadsCount(downloads!),
                      style: AppText.footnote.tint(c.tertiaryLabel),
                    ),
                  ],
                ],
              ],
            ],
          ),
        );
        const padding = EdgeInsets.fromLTRB(32, 24, 32, 24);
        if (!bounded) {
          return Padding(
            padding: padding,
            child: Center(child: content),
          );
        }
        return Center(
          child: SingleChildScrollView(padding: padding, child: content),
        );
      },
    );
  }
}

/// Bandeau de l'état du réseau, posé au-dessus de la barre d'onglets : « Hors connexion » tant
/// que le réseau manque, puis « Connexion rétablie » quelques secondes au retour.
class ConnectionBanner extends ConsumerStatefulWidget {
  const ConnectionBanner({super.key});

  @override
  ConsumerState<ConnectionBanner> createState() => _ConnectionBannerState();
}

class _ConnectionBannerState extends ConsumerState<ConnectionBanner> {
  bool _backOnline = false;
  Timer? _hide;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(connectionProvider, (was, online) {
      _hide?.cancel();
      if (online && was == false) {
        setState(() => _backOnline = true);
        _hide = Timer(const Duration(milliseconds: 2500), () {
          if (mounted) setState(() => _backOnline = false);
        });
      } else if (!online) {
        setState(() => _backOnline = false);
      }
    });
    final online = ref.watch(connectionProvider);
    final c = context.colors;
    final l10n = context.l10n;
    final Widget child;
    if (!online) {
      child = _Pill(
        key: const ValueKey('banner-offline'),
        icon: CupertinoIcons.wifi_slash,
        text: l10n.offlineBanner,
        background: c.label, // sombre en clair, clair en sombre : toujours contrasté
        foreground: c.background,
      );
    } else if (_backOnline) {
      child = _Pill(
        key: const ValueKey('banner-online'),
        icon: CupertinoIcons.checkmark_circle_fill,
        text: l10n.onlineBanner,
        background: c.accent,
        foreground: c.onAccent,
      );
    } else {
      child = const SizedBox.shrink(key: ValueKey('banner-none'));
    }
    return Semantics(
      liveRegion: true,
      child: AnimatedSwitcher(
        duration: AppMotion.move(context, AppMotion.normal),
        transitionBuilder: (w, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.4),
              end: Offset.zero,
            ).animate(anim),
            child: w,
          ),
        ),
        child: child,
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
  });
  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: [
          BoxShadow(
            color: context.colors.shadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppIconSize.md, color: foreground),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.footnote.copyWith(
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
