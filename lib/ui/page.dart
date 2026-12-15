import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'logo_refresh.dart';
import 'tab_reselect.dart';
import 'tokens.dart';
import '../core/i18n/i18n.dart';

/// Page iOS à grand titre : le titre se replie dans la barre de navigation (translucide et
/// floutée) en défilant ; retour par chevron ou glissement depuis le bord ; « tirer pour
/// actualiser » avec le logo animé (LogoSliverRefreshControl) si [onRefresh] est fourni.
class LargeTitlePage extends StatelessWidget {
  const LargeTitlePage({
    super.key,
    required this.title,
    required this.slivers,
    this.trailing,
    this.leading,
    this.onRefresh,
    this.previousPageTitle,
    this.bottom,
    this.controller,
    this.reselectTab,
  });
  final String title;
  final List<Widget> slivers;
  final Widget? trailing;
  final Widget? leading;
  final Future<void> Function()? onRefresh;
  final String? previousPageTitle;

  /// Contenu épinglé sous le titre (champ de recherche, segments).
  final PreferredSizeWidget? bottom;
  final ScrollController? controller;

  /// Page racine d'un onglet de la barre du bas (index) : toucher l'onglet alors qu'on y est
  /// déjà remonte la page en haut.
  final int? reselectTab;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scroll = CustomScrollView(
        controller: controller,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: trailing,
            leading: leading,
            previousPageTitle: previousPageTitle,
            backgroundColor: c.chrome,
            border: Border(bottom: BorderSide(color: c.separator, width: 0.5)),
            transitionBetweenRoutes: false,
            bottom: bottom,
            bottomMode: bottom == null ? null : NavigationBarBottomMode.always,
          ),
          if (onRefresh != null)
            LogoSliverRefreshControl(onRefresh: () => onRefresh!()),
          ...slivers,
          SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 20)),
        ],
      );
    return Scaffold(
      backgroundColor: c.background,
      body: reselectTab == null ? scroll : ScrollToTopOnReselect(tab: reselectTab!, controller: controller, child: scroll),
    );
  }
}

/// Espace vertical en sliver.
class SliverGap extends StatelessWidget {
  const SliverGap(this.height, {super.key});
  final double height;
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(child: SizedBox(height: height));
}

/// Section d'une page : titre puis contenu (en sliver).
class SliverSection extends StatelessWidget {
  const SliverSection({super.key, required this.child, this.bottom = 24});
  final Widget child;
  final double bottom;
  @override
  Widget build(BuildContext context) =>
      SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(bottom: bottom), child: child));
}

/// Page « chaîne » (pasteur, église, série) : en-tête libre en haut ; une barre translucide et
/// floutée apparaît avec le nom quand l'en-tête sort de l'écran. Chevron retour, glissement retour.
class ChannelPage extends StatefulWidget {
  const ChannelPage({super.key, required this.title, required this.header, required this.slivers, this.trailing, this.onRefresh});
  final String title;
  final Widget header;
  final List<Widget> slivers;
  final Widget? trailing;
  final Future<void> Function()? onRefresh;

  @override
  State<ChannelPage> createState() => _ChannelPageState();
}

class _ChannelPageState extends State<ChannelPage> {
  final _scroll = ScrollController();
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final c = _scroll.offset > 120;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(children: [
        CustomScrollView(
          controller: _scroll,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverTopInset(top + 44),
            if (widget.onRefresh != null)
              LogoSliverRefreshControl(onRefresh: () => widget.onRefresh!()),
            SliverToBoxAdapter(child: widget.header),
            ...widget.slivers,
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 20)),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            child: Stack(children: [
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _collapsed ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.chrome,
                          border: Border(bottom: BorderSide(color: c.separator, width: 0.5)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: top),
                child: SizedBox(
                  height: 44,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Row(children: [
                      if (canPop)
                        CupertinoButton(
                          padding: const EdgeInsets.only(left: 8, right: 4),
                          minimumSize: const Size(44, 44),
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: Icon(CupertinoIcons.chevron_back, size: 26, color: c.accentText, semanticLabel: context.l10n.commonBack),
                        )
                      else
                        const SizedBox(width: 52),
                      Expanded(
                        child: AnimatedOpacity(
                          opacity: _collapsed ? 1 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Text(widget.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.headline),
                        ),
                      ),
                      SizedBox(width: 52, child: widget.trailing),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
