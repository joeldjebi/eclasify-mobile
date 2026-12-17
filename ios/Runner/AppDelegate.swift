import Flutter
import UIKit
import AVFoundation
import AVKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let pip = PipManager()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Push FCM : sans GoogleService-Info.plist, Firebase n'est pas initialisé (le push est désactivé)
    if let controller = window?.rootViewController as? FlutterViewController {
      FlutterMethodChannel(name: "com.eclesify/firebase", binaryMessenger: controller.binaryMessenger)
        .setMethodCallHandler { call, result in
          if call.method == "isConfigured" {
            result(Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil)
          } else {
            result(FlutterMethodNotImplemented)
          }
        }
    }
    if let controller = window?.rootViewController as? FlutterViewController {
      pip.attach(messenger: controller.binaryMessenger)
    }
    GeneratedPluginRegistrant.register(with: self)
    // Notifications locales des directs : affichées aussi quand l'app est ouverte
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

/// Image dans l'image (PiP) de la vidéo, canal « eclesify/pip ».
///
/// `video_player` n'expose pas de AVPlayerLayer : au passage en PiP, un AVPlayer natif reprend
/// le même lien à la même seconde, dans un AVPlayerLayer quasi invisible posé dans la fenêtre,
/// et pilote la fenêtre flottante du système (±10 s, pause, retour, fermer). À la fin du PiP,
/// la position et l'état de lecture sont renvoyés à Flutter, qui reprend son lecteur.
final class PipManager: NSObject, AVPictureInPictureControllerDelegate {
  private var channel: FlutterMethodChannel?
  private var player: AVPlayer?
  private var layer: AVPlayerLayer?
  private var host: UIView?
  private var pip: AVPictureInPictureController?
  private var possibleObservation: NSKeyValueObservation?
  private var startResult: FlutterResult?
  private var startTimeout: DispatchWorkItem?
  private var started = false
  private var restoreCalled = false
  private var appActiveAtStop = false
  private var wasPlayingAtStop = false
  private var silentStop = false

  func attach(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "eclesify/pip", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(false) }
      switch call.method {
      case "isSupported":
        result(AVPictureInPictureController.isPictureInPictureSupported())
      case "start":
        self.start(call.arguments as? [String: Any] ?? [:], result: result)
      case "stop":
        self.stop()
        result(nil)
      case "setArmed":
        result(nil) // Android seulement
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func start(_ args: [String: Any], result: @escaping FlutterResult) {
    guard AVPictureInPictureController.isPictureInPictureSupported(),
          pip == nil,
          let urlString = args["url"] as? String,
          let url = URL(string: urlString),
          let host = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.windows.first(where: { $0.isKeyWindow }) }).first
    else { return result(false) }
    let positionMs = (args["positionMs"] as? NSNumber)?.doubleValue ?? 0
    let playing = args["playing"] as? Bool ?? true

    // Le PiP exige une session audio « lecture » (UIBackgroundModes contient déjà « audio »)
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .moviePlayback)
    try? session.setActive(true)

    let item = AVPlayerItem(url: url)
    let player = AVPlayer(playerItem: item)
    player.allowsExternalPlayback = false
    let layer = AVPlayerLayer(player: player)
    let view = UIView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
    view.alpha = 0.011
    view.isUserInteractionEnabled = false
    view.layer.addSublayer(layer)
    layer.frame = view.bounds
    host.addSubview(view)
    self.player = player
    self.layer = layer
    self.host = view

    guard let controller = AVPictureInPictureController(playerLayer: layer) else {
      cleanup()
      return result(false)
    }
    controller.delegate = self
    if #available(iOS 14.2, *) {
      controller.canStartPictureInPictureAutomaticallyFromInline = true
    }
    pip = controller
    startResult = result
    started = false
    restoreCalled = false
    silentStop = false

    let time = CMTime(seconds: positionMs / 1000, preferredTimescale: 600)
    player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
      guard let self = self, self.pip === controller else { return }
      if playing { player.play() } else { player.pause() }
    }
    // La fenêtre démarre dès que le système la juge possible (lecteur prêt)
    possibleObservation = controller.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] c, _ in
      guard let self = self, c.isPictureInPicturePossible, !self.started else { return }
      self.started = true
      DispatchQueue.main.async { c.startPictureInPicture() }
    }
    let timeout = DispatchWorkItem { [weak self] in self?.finishStart(false) }
    startTimeout = timeout
    DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: timeout)
  }

  private func finishStart(_ ok: Bool) {
    startTimeout?.cancel()
    startTimeout = nil
    guard let result = startResult else { return }
    startResult = nil
    if !ok { cleanup() }
    result(ok)
  }

  /// Fermeture demandée par l'app (la lecture est fermée) : pas d'événement renvoyé.
  private func stop() {
    guard let pip = pip else { return }
    silentStop = true
    if pip.isPictureInPictureActive { pip.stopPictureInPicture() } else { cleanup() }
  }

  private func cleanup() {
    startTimeout?.cancel()
    startTimeout = nil
    possibleObservation?.invalidate()
    possibleObservation = nil
    player?.pause()
    layer?.removeFromSuperlayer()
    host?.removeFromSuperview()
    pip = nil
    player = nil
    layer = nil
    host = nil
  }

  // MARK: AVPictureInPictureControllerDelegate

  func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) {
    finishStart(true)
  }

  func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
    finishStart(false)
  }

  func pictureInPictureControllerWillStopPictureInPicture(_ c: AVPictureInPictureController) {
    appActiveAtStop = UIApplication.shared.applicationState == .active
    wasPlayingAtStop = (player?.rate ?? 0) > 0
  }

  func pictureInPictureController(
    _ c: AVPictureInPictureController,
    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
  ) {
    restoreCalled = true
    completionHandler(true)
  }

  func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
    let seconds = player?.currentTime().seconds ?? 0
    let positionMs = seconds.isFinite ? Int(seconds * 1000) : 0
    let silent = silentStop
    let restore = restoreCalled || appActiveAtStop
    let playing = wasPlayingAtStop
    let openScreen = restoreCalled
    silentStop = false
    cleanup()
    if silent { return }
    channel?.invokeMethod("pipStopped", arguments: [
      "positionMs": positionMs,
      "playing": playing,
      "restore": restore,
      "openScreen": openScreen,
    ])
  }
}
