import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'adaptive_blur.dart';
import 'logo_refresh.dart';
import 'motion.dart';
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
            backgroundColor: AdaptiveBlur.barColor(context, c.chrome, c.background),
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
          child: Stack(children: [
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _collapsed ? 1 : 0,
                  duration: AppMotion.fade(context, AppMotion.normal),
                  child: ClipRect(
                    child: AdaptiveBlur(
                      decoration: (fill) => BoxDecoration(
                        color: fill,
                        border: Border(bottom: BorderSide(color: c.separator, width: 0.5)),
                      ),
                      child: const SizedBox.expand(),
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
                          duration: AppMotion.fade(context, AppMotion.normal),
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
      ]),
    );
  }
}

/// Page à en-tête fixe : la barre du haut (grand titre d'un onglet, ou chevron retour d'une page
/// poussée), l'[header] et les [tabs] (onglets, segments, filtres) restent en place ; seul [body]
/// défile (en général un [PinnedScrollBody], un par onglet).
///
/// Grandes tailles de texte : le texte de l'en-tête est borné à 1,35×, et l'en-tête ne prend
/// jamais plus de [maxHeaderFraction] de la hauteur disponible ; au-delà, il défile sur place
/// (rien ne déborde) et la liste garde sa place. Un filet apparaît sous les onglets dès que la liste a défilé.
class FixedHeaderPage extends StatefulWidget {
  const FixedHeaderPage({
    super.key,
    required this.body,
    this.largeTitle,
    this.header,
    this.tabs,
    this.trailing,
    this.maxHeaderFraction = 0.42,
  });

  /// Grand titre (page racine d'un onglet de la barre du bas) ; sinon, barre avec chevron retour.
  final String? largeTitle;
  final Widget? header;
  final Widget? tabs;
  final Widget body;
  final Widget? trailing;
  final double maxHeaderFraction;

  static const headerKey = ValueKey('fixed-header');
  static const tabsKey = ValueKey('fixed-tabs');
  static const bodyKey = ValueKey('fixed-body');

  @override
  State<FixedHeaderPage> createState() => _FixedHeaderPageState();
}

class _FixedHeaderPageState extends State<FixedHeaderPage> {
  bool _scrolled = false;

  bool _onScroll(Notification n) {
    final ScrollMetrics? m = switch (n) {
      ScrollNotification(:final metrics, :final depth) when depth == 0 => metrics,
      ScrollMetricsNotification(:final metrics, :final depth) when depth == 0 => metrics,
      _ => null,
    };
    if (m != null && m.axis == Axis.vertical) {
      final s = m.pixels > m.minScrollExtent + 0.5;
      if (s != _scrolled) setState(() => _scrolled = s);
    }
    return false;
  }

  Widget _topBar(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final title = widget.largeTitle;
    if (title != null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, top + 6, 12, 8),
        child: Row(children: [
          Expanded(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Semantics(
                header: true,
                child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.largeTitle.copyWith(fontSize: 30, color: c.label)),
              ),
            ),
          ),
          ?widget.trailing,
        ]),
      );
    }
    final canPop = Navigator.of(context).canPop();
    return Padding(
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
              ),
            const Spacer(),
            SizedBox(width: 52, child: widget.trailing),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: LayoutBuilder(builder: (context, box) {
        final maxHeader = box.maxHeight * widget.maxHeaderFraction;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _topBar(context),
          if (widget.header != null)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeader),
              child: SingleChildScrollView(
                key: FixedHeaderPage.headerKey,
                primary: false,
                physics: const ClampingScrollPhysics(),
                // Texte de l'en-tête borné à 1,35× : aux plus grandes tailles, l'en-tête reste
                // compact et la liste (texte à la taille choisie) garde sa place
                child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.35, child: widget.header!),
              ),
            ),
          if (widget.tabs != null) KeyedSubtree(key: FixedHeaderPage.tabsKey, child: widget.tabs!),
          AnimatedOpacity(
            opacity: _scrolled ? 1 : 0,
            duration: AppMotion.fade(context, AppMotion.fast),
            child: Container(height: 0.5, color: c.separator),
          ),
          Expanded(
            child: NotificationListener<Notification>(
              onNotification: _onScroll,
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: KeyedSubtree(key: FixedHeaderPage.bodyKey, child: widget.body),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

/// Liste qui défile sous un en-tête fixe : « tirer pour actualiser » (logo) en haut de la liste,
/// marge du bas (barre d'onglets, mini-lecteur, indicateur d'accueil). Sa position est gardée
/// par [storageKey] (une par onglet : changer d'onglet puis revenir retrouve la même position).
/// Elle suit le défilement principal de la page : un toucher sur la barre d'état, ou sur
/// l'onglet [reselectTab] de la barre du bas, la remonte en haut.
class PinnedScrollBody extends StatelessWidget {
  const PinnedScrollBody({super.key, required this.storageKey, required this.slivers, this.onRefresh, this.reselectTab});
  final Object storageKey;
  final List<Widget> slivers;
  final Future<void> Function()? onRefresh;
  final int? reselectTab;

  @override
  Widget build(BuildContext context) {
    final scroll = CustomScrollView(
      key: PageStorageKey<Object>(storageKey),
      primary: true,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        if (onRefresh != null) LogoSliverRefreshControl(onRefresh: () => onRefresh!()),
        ...slivers,
        SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 20)),
      ],
    );
    return reselectTab == null ? scroll : ScrollToTopOnReselect(tab: reselectTab!, child: scroll);
  }
}

/// Page à en-tête repliable (à la Instagram) : la barre du haut (chevron retour) reste en place ;
/// l'[header] défile et se replie, puis les [tabs] restent collés en haut pendant que seul le
/// contenu de l'onglet ([body], en général un [PinnedScrollBody] précédé d'un
/// [SliverOverlapInjector] — voir [bodyBuilder]) défile dessous. « Tirer pour actualiser » : un
/// [LogoSliverRefreshControl] placé par le contenu, après l'injecteur (le tirage est reçu par la
/// liste interne, pas par l'en-tête). Un filet apparaît sous les onglets dès
/// qu'ils recouvrent le contenu.
class CollapsingHeaderPage extends StatelessWidget {
  const CollapsingHeaderPage({super.key, required this.header, required this.tabs, required this.bodyBuilder, this.trailing});
  final Widget header;
  final Widget tabs;

  /// Contenu de l'onglet ; reçoit un contexte sous le [NestedScrollView] (pour l'injecteur de chevauchement).
  final WidgetBuilder bodyBuilder;
  final Widget? trailing;

  static const headerKey = ValueKey('collapsing-header');
  static const tabsKey = ValueKey('collapsing-tabs');
  static const bodyKey = ValueKey('collapsing-body');

  /// Hauteur de la barre d'onglets (segments + marges) : suit la taille de texte (bornée à 1,3×).
  static double tabsExtent(BuildContext context) {
    final scale = (MediaQuery.textScalerOf(context).scale(13) / 13).clamp(1.0, 1.3);
    return 10 + 34 + 5 * ((scale - 1) / 0.3) + 1;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    final extent = tabsExtent(context);
    return Scaffold(
      backgroundColor: c.background,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
                  ),
                const Spacer(),
                SizedBox(width: 52, child: trailing),
              ]),
            ),
          ),
        ),
        Expanded(
          child: NestedScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: KeyedSubtree(
                  key: headerKey,
                  child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.35, child: header),
                ),
              ),
              SliverOverlapAbsorber(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                sliver: SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedBar(extent: extent, background: c.background, line: c.separator, child: tabs),
                ),
              ),
            ],
            body: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: KeyedSubtree(key: bodyKey, child: Builder(builder: bodyBuilder)),
            ),
          ),
        ),
      ]),
    );
  }
}

class _PinnedBar extends SliverPersistentHeaderDelegate {
  _PinnedBar({required this.extent, required this.background, required this.line, required this.child});
  final double extent;
  final Color background;
  final Color line;
  final Widget child;

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
        key: CollapsingHeaderPage.tabsKey,
        color: background,
        child: Column(children: [
          Expanded(child: ClipRect(child: Align(alignment: Alignment.topCenter, child: child))),
          AnimatedOpacity(
            opacity: overlapsContent ? 1 : 0,
            duration: const Duration(milliseconds: 150),
            child: Container(height: 0.5, color: line),
          ),
        ]),
      );

  @override
  bool shouldRebuild(_PinnedBar old) =>
      old.extent != extent || old.background != background || old.line != line || old.child != child;
}
