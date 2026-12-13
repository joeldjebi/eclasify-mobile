import 'dart:async';

import 'package:flutter/widgets.dart';

/// « 0:42 » : secondes restantes au format minutes:secondes.
String formatCountdown(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Reconstruit [builder] chaque seconde jusqu'à [until] (secondes restantes, 0 une fois écoulé).
/// Sert aux boutons « Renvoyer le code » (délai `retryAfterSec` donné par l'API).
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.until, required this.builder});
  final DateTime? until;
  final Widget Function(BuildContext context, int secondsLeft) builder;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;
  int _left = 0;

  /// Secondes restantes d'après l'horloge (juste après un retour d'arrière-plan).
  int get _fromClock {
    final until = widget.until;
    if (until == null) return 0;
    final ms = until.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  void _schedule() {
    _timer?.cancel();
    _left = _fromClock;
    if (_left > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        // Au moins une seconde de moins à chaque tic (l'horloge peut avoir sauté davantage)
        setState(() => _left = (_left - 1).clamp(0, _fromClock));
        if (_left == 0) t.cancel();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(Countdown old) {
    super.didUpdateWidget(old);
    if (old.until != widget.until) _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _left);
}
