import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../ui/spinner.dart';
import '../../core/lives/live_models.dart';
import '../../ui/tokens.dart';

/// Construit le lecteur intégré d'un direct ; [onFailed] est appelé si la lecture dans l'app
/// échoue (le bouton « Regarder sur YouTube / Facebook » prend alors le relais).
/// Remplacé par un faux lecteur dans les tests.
typedef LiveEmbedBuilder = Widget Function(LivePublic live, VoidCallback onFailed);

final liveEmbedBuilderProvider = Provider<LiveEmbedBuilder>(
  (_) =>
      (live, onFailed) => LiveWebEmbed(key: ValueKey('embed-${live.id}'), live: live, onFailed: onFailed),
);

/// Origine déclarée de la page du lecteur (YouTube refuse un lecteur sans origine).
const _origin = 'https://eclesify.app';

/// Identifiant de la vidéo YouTube d'un lien `…/embed/<id>`.
String? youtubeVideoId(String embedUrl) {
  final uri = Uri.tryParse(embedUrl);
  if (uri == null) return null;
  final i = uri.pathSegments.indexOf('embed');
  if (i < 0 || i + 1 >= uri.pathSegments.length) return null;
  final id = uri.pathSegments[i + 1];
  return RegExp(r'^[A-Za-z0-9_-]{6,}$').hasMatch(id) ? id : null;
}

/// Page HTML du lecteur : lecteur YouTube (API IFrame, erreurs signalées à l'app) ou cadre
/// Facebook, en lecture automatique, en ligne, plein écran permis.
String liveEmbedHtml(LivePublic live) {
  const style =
      '<style>html,body{margin:0;padding:0;background:#000;height:100%;overflow:hidden}'
      '#p,iframe{position:absolute;top:0;left:0;width:100%;height:100%;border:0}</style>';
  const head =
      '<!DOCTYPE html><html><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">$style</head><body>';
  final embed = live.embedUrl ?? '';
  final videoId = live.platform == LivePlatform.youtube ? youtubeVideoId(embed) : null;
  if (videoId != null) {
    return '$head<div id="p"></div>'
        '<script>'
        'function send(m){try{Eclesify.postMessage(m)}catch(e){}}'
        'var tag=document.createElement("script");tag.src="https://www.youtube.com/iframe_api";'
        'tag.onerror=function(){send("error:api")};document.body.appendChild(tag);'
        'function onYouTubeIframeAPIReady(){new YT.Player("p",{videoId:${jsonEncode(videoId)},'
        'playerVars:{autoplay:1,playsinline:1,rel:0,modestbranding:1,fs:1,origin:"$_origin"},'
        'events:{onReady:function(e){e.target.playVideo();send("ready")},onError:function(e){send("error:"+e.data)}}})}'
        'setTimeout(function(){if(!window.YT||!window.YT.Player){send("error:timeout")}},20000);'
        '</script></body></html>';
  }
  final src = Uri.parse(embed).replace(
    queryParameters: {
      ...Uri.parse(embed).queryParameters,
      if (live.platform == LivePlatform.facebook) ...{'autoplay': 'true', 'show_text': 'false', 'allowfullscreen': 'true'},
      if (live.platform == LivePlatform.youtube) ...{'autoplay': '1', 'playsinline': '1'},
    },
  );
  return '$head<iframe src="${const HtmlEscape(HtmlEscapeMode.attribute).convert(src.toString())}" '
      'allow="autoplay; encrypted-media; picture-in-picture; fullscreen" allowfullscreen="true" scrolling="no"></iframe>'
      '<script>setTimeout(function(){try{Eclesify.postMessage("ready")}catch(e){}},0)</script></body></html>';
}

const _iosSafariUserAgent =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

/// Lecteur Facebook intégré, chargé comme page principale (lecture auto, plein écran permis).
Uri facebookPlayerUri(LivePublic live) {
  final embed = Uri.parse(live.embedUrl ?? '');
  return embed.replace(queryParameters: {
    ...embed.queryParameters,
    'autoplay': 'true',
    'show_text': 'false',
    'allowfullscreen': 'true',
  });
}

/// Lien web (https ou http) : seul type de lien que le lecteur peut ouvrir hors de l'app
/// (jamais `intent:`, `tel:`, une autre app…).
bool isWebLink(String url) {
  final u = Uri.tryParse(url);
  return u != null && (u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty;
}

/// Pages du lecteur Facebook (www, m…) : elles restent dans le lecteur au lieu d'ouvrir Facebook.
bool isFacebookPlayerUrl(String url) {
  final u = Uri.tryParse(url);
  return u != null && u.scheme == 'https' && (u.host == 'facebook.com' || u.host.endsWith('.facebook.com')) && u.path.startsWith('/plugins/');
}

/// Lecteur YouTube / Facebook dans une WebView : lecture en ligne et automatique, plein écran
/// (bouton du lecteur), liens externes ouverts hors de l'app. La lecture s'arrête quand le
/// widget disparaît (on quitte l'écran).
class LiveWebEmbed extends StatefulWidget {
  const LiveWebEmbed({super.key, required this.live, required this.onFailed});
  final LivePublic live;
  final VoidCallback onFailed;

  @override
  State<LiveWebEmbed> createState() => _LiveWebEmbedState();
}

class _LiveWebEmbedState extends State<LiveWebEmbed> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _failed = false;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    final PlatformWebViewControllerCreationParams params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    _controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.videoBackground)
      ..addJavaScriptChannel(
        'Eclesify',
        onMessageReceived: (m) {
          if (m.message == 'ready') {
            _ready();
          } else if (m.message.startsWith('error')) {
            _fail();
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (widget.live.platform == LivePlatform.facebook) _ready();
          },
          onWebResourceError: (e) {
            if (e.isForMainFrame ?? false) _fail();
          },
          onNavigationRequest: (request) {
            // Le lecteur reste dans l'app ; un lien vers la plateforme s'ouvre dans son app
            final url = request.url;
            if (!request.isMainFrame || url.startsWith(_origin) || url == 'about:blank' || isFacebookPlayerUrl(url)) {
              return NavigationDecision.navigate;
            }
            if (isWebLink(url)) launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          },
        ),
      );
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
      platform.setCustomWidgetCallbacks(onShowCustomWidget: _showFullscreen, onHideCustomWidget: _hideFullscreen);
    }
    if (widget.live.platform == LivePlatform.facebook) {
      // Facebook en page principale, pas en cadre tiers : sinon la WebView bloque ses cookies et
      // le bouton lecture ne fait rien. Sur iPhone, l'identité Safari fait servir le lecteur mobile
      // de Facebook, le seul que WKWebView sait lire.
      if (WebViewPlatform.instance is WebKitWebViewPlatform) _controller.setUserAgent(_iosSafariUserAgent);
      _controller.loadRequest(facebookPlayerUri(widget.live));
    } else {
      _controller.loadHtmlString(liveEmbedHtml(widget.live), baseUrl: _origin);
    }
    // Rien après 25 s : on propose d'ouvrir la plateforme
    _timeout = Timer(const Duration(seconds: 25), () {
      if (_loading) _fail();
    });
  }

  void _ready() {
    _timeout?.cancel();
    if (mounted && _loading) setState(() => _loading = false);
  }

  void _fail() {
    _timeout?.cancel();
    if (_failed) return;
    _failed = true;
    if (mounted) widget.onFailed();
  }

  // Plein écran Android : la vue du lecteur est montrée dans une page à part, en paysage
  NavigatorState? _fullscreenNavigator;

  void _showFullscreen(Widget view, void Function() onHidden) {
    final navigator = Navigator.of(context, rootNavigator: true);
    _fullscreenNavigator = navigator;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    navigator
        .push(
          PageRouteBuilder<void>(
            opaque: true,
            pageBuilder: (_, _, _) => ColoredBox(color: AppColors.videoBackground, child: view),
          ),
        )
        .then((_) {
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
          _fullscreenNavigator = null;
          onHidden();
        });
  }

  void _hideFullscreen() {
    final navigator = _fullscreenNavigator;
    if (navigator != null && navigator.canPop()) navigator.pop();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    // Coupe le son tout de suite (la WebView peut survivre un instant à l'écran)
    _controller.loadRequest(Uri.parse('about:blank')).catchError((Object _) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      WebViewWidget(controller: _controller),
      if (_loading)
        const IgnorePointer(
          child: ColoredBox(
            color: AppColors.videoBackground,
            child: Center(child: AppSpinner(color: AppColors.onMedia)),
          ),
        ),
    ],
  );
}
