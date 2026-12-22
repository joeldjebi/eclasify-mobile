import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/video_controller.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../live/live_embed.dart' show isWebLink;

/// Construit le lecteur d'un message YouTube. Remplacé par un faux lecteur dans les tests.
typedef YoutubePlayerBuilder = Widget Function(Teaching teaching);

final youtubePlayerBuilderProvider = Provider<YoutubePlayerBuilder>(
  (_) =>
      (t) =>
          YoutubeTeachingPlayer(key: ValueKey('youtube-${t.id}'), teaching: t),
);

/// Origine déclarée de la page du lecteur (YouTube refuse un lecteur sans origine).
const _origin = 'https://eclesify.app';

/// Lien public de la vidéo (ouverture dans l'app YouTube quand le lecteur intégré échoue).
Uri youtubeWatchUri(String videoId) =>
    Uri.https('www.youtube.com', '/watch', {'v': videoId});

/// Page HTML du lecteur YouTube officiel (API IFrame) : lecture automatique, en ligne, plein
/// écran permis, reprise à [startSec]. La position, la durée et l'état du lecteur sont envoyés
/// à l'app (« t:position:durée:état ») chaque seconde pendant la lecture et à chaque changement.
String youtubePlayerHtml(String videoId, {int startSec = 0}) {
  const style =
      '<style>html,body{margin:0;padding:0;background:#000;height:100%;overflow:hidden}'
      '#p{position:absolute;top:0;left:0;width:100%;height:100%;border:0}</style>';
  return '<!DOCTYPE html><html><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">$style</head><body>'
      '<div id="p"></div>'
      '<script>'
      'var p;function send(m){try{Eclesify.postMessage(m)}catch(e){}}'
      'function report(s){if(!p||!p.getCurrentTime)return;var st=(s===undefined)?p.getPlayerState():s;'
      'send("t:"+p.getCurrentTime()+":"+p.getDuration()+":"+st)}'
      'var tag=document.createElement("script");tag.src="https://www.youtube.com/iframe_api";'
      'tag.onerror=function(){send("error:api")};document.body.appendChild(tag);'
      'function onYouTubeIframeAPIReady(){p=new YT.Player("p",{videoId:${jsonEncode(videoId)},'
      'playerVars:{autoplay:1,playsinline:1,rel:0,modestbranding:1,fs:1,start:$startSec,origin:"$_origin"},'
      'events:{onReady:function(e){e.target.playVideo();send("ready")},'
      'onStateChange:function(e){report(e.data)},'
      'onError:function(e){send("error:"+e.data)}}})}'
      'setInterval(function(){if(p&&p.getPlayerState&&p.getPlayerState()===1)report()},1000);'
      'setTimeout(function(){if(!window.YT||!window.YT.Player){send("error:timeout")}},20000);'
      '</script></body></html>';
}

/// Position remontée par le lecteur : « t:12.3:1834.5:1 » (état YouTube : 1 lecture, 0 fin).
({Duration position, Duration duration, bool playing, bool ended})?
parseYoutubeReport(String message) {
  final parts = message.split(':');
  if (parts.length != 4 || parts[0] != 't') return null;
  final pos = double.tryParse(parts[1]);
  final dur = double.tryParse(parts[2]);
  final st = int.tryParse(parts[3]);
  if (pos == null || dur == null || st == null || dur <= 0) return null;
  Duration ms(double sec) => Duration(milliseconds: (sec * 1000).round());
  return (
    position: ms(pos),
    duration: ms(dur),
    playing: st == 1,
    ended: st == 0,
  );
}

/// Lecteur d'un message YouTube dans une WebView. La lecture s'arrête (et la séance se ferme)
/// quand on quitte l'écran ; une vidéo illisible ici propose de l'ouvrir dans YouTube.
class YoutubeTeachingPlayer extends ConsumerStatefulWidget {
  const YoutubeTeachingPlayer({super.key, required this.teaching});
  final Teaching teaching;

  @override
  ConsumerState<YoutubeTeachingPlayer> createState() =>
      _YoutubeTeachingPlayerState();
}

class _YoutubeTeachingPlayerState extends ConsumerState<YoutubeTeachingPlayer> {
  late final WebViewController _controller;
  late final VideoController _video;
  bool _loading = true;
  bool _failed = false;
  Timer? _timeout;

  String get _videoId => widget.teaching.youtubeVideoId!;

  @override
  void initState() {
    super.initState();
    _video = ref.read(videoProvider.notifier);
    final PlatformWebViewControllerCreationParams params =
        WebViewPlatform.instance is WebKitWebViewPlatform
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
        onMessageReceived: (m) => _onMessage(m.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (e) {
            if (e.isForMainFrame ?? false) _fail();
          },
          onNavigationRequest: (request) {
            // Le lecteur reste dans l'app ; un lien vers YouTube (titre, logo) s'ouvre dans son app
            final url = request.url;
            if (!request.isMainFrame ||
                url.startsWith(_origin) ||
                url == 'about:blank') {
              return NavigationDecision.navigate;
            }
            if (isWebLink(url)) {
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            }
            return NavigationDecision.prevent;
          },
        ),
      );
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
      platform.setCustomWidgetCallbacks(
        onShowCustomWidget: _showFullscreen,
        onHideCustomWidget: _hideFullscreen,
      );
    }
    final start = _video.youtubeStart(widget.teaching).inSeconds;
    _controller.loadHtmlString(
      youtubePlayerHtml(_videoId, startSec: start),
      baseUrl: _origin,
    );
    _timeout = Timer(const Duration(seconds: 25), () {
      if (_loading) _fail();
    });
  }

  void _onMessage(String message) {
    if (message == 'ready') {
      _timeout?.cancel();
      if (mounted && _loading) setState(() => _loading = false);
    } else if (message.startsWith('error')) {
      _fail();
    } else {
      final r = parseYoutubeReport(message);
      if (r != null) {
        _video.youtubeProgress(
          widget.teaching,
          r.position,
          r.duration,
          playing: r.playing,
          ended: r.ended,
        );
      }
    }
  }

  void _fail() {
    _timeout?.cancel();
    if (_failed || !mounted) return;
    setState(() {
      _failed = true;
      _loading = false;
    });
  }

  // Plein écran Android : la vue du lecteur est montrée dans une page à part
  NavigatorState? _fullscreenNavigator;

  void _showFullscreen(Widget view, void Function() onHidden) {
    final navigator = Navigator.of(context, rootNavigator: true);
    _fullscreenNavigator = navigator;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    navigator
        .push(
          PageRouteBuilder<void>(
            opaque: true,
            pageBuilder: (_, _, _) =>
                ColoredBox(color: AppColors.videoBackground, child: view),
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
    final t = widget.teaching;
    final video = _video;
    // Pas de modification d'état pendant la destruction de l'arbre
    Future<void>.microtask(() => video.youtubeClosed(t));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return _YoutubeFailed(videoId: _videoId);
    return Stack(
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
}

/// Vidéo illisible dans l'app (privée, supprimée, intégration interdite, réseau) : ouvrir YouTube.
class _YoutubeFailed extends StatelessWidget {
  const _YoutubeFailed({required this.videoId});
  final String videoId;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.videoBackground,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.youtubeUnavailable,
              textAlign: TextAlign.center,
              style: AppText.subheadline.copyWith(color: AppColors.onMedia),
            ),
            const SizedBox(height: 12),
            CupertinoButton.filled(
              key: const ValueKey('youtube-open'),
              onPressed: () => launchUrl(
                youtubeWatchUri(videoId),
                mode: LaunchMode.externalApplication,
              ),
              child: Text(context.l10n.youtubeOpen),
            ),
          ],
        ),
      ),
    ),
  );
}
