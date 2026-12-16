/// Mesure de l'écoute réelle d'un message (témoignages V2).
///
/// Le cumul `listenedSec` ne compte que les **avancées régulières** de la position pendant la
/// lecture, en secondes **de média** (à ×2, une seconde réelle compte pour 2 s de média, puisque
/// la position avance de 2 s). Un saut (curseur, ±10 s), une pause ou un retour en arrière ne
/// comptent pas et la position précédente est oubliée.
///
/// Règle du contrat : compter `delta = position - précédente` seulement si
/// `0 < delta <= 1,5 + vitesse`.
class ListenMeter {
  String? _id;
  Duration? _last;
  double _totalSec = 0;

  /// Message mesuré.
  String? get id => _id;

  /// Cumul en secondes de média (avec les fractions).
  double get totalSec => _totalSec;

  /// Cumul entier, à envoyer au serveur.
  int get seconds => _totalSec.floor();

  /// Marge ajoutée à la vitesse pour accepter un intervalle entre deux signaux de position.
  static const slack = 1.5;

  /// Démarre (ou reprend) la mesure d'un message avec le cumul déjà connu [base].
  void start(String id, {int base = 0}) {
    if (_id != id) {
      _id = id;
      _totalSec = base.toDouble();
    } else if (base > _totalSec) {
      _totalSec = base.toDouble();
    }
    _last = null;
  }

  /// Le cumul connu (autre appareil, réponse du serveur) dépasse le nôtre : on s'y aligne.
  void raiseTo(String id, int known) {
    if (_id == id && known > _totalSec) _totalSec = known.toDouble();
  }

  /// Oublie la position précédente : prochain signal = nouveau départ (saut, pause, changement de source).
  void breakAt() => _last = null;

  /// Signal de position pendant la lecture. Renvoie les secondes de média comptées (0 pour un saut).
  double tick(Duration position, {required bool playing, required double speed, Duration? duration}) {
    if (!playing) {
      _last = null;
      return 0;
    }
    final last = _last;
    _last = position;
    if (last == null) return 0;
    final delta = (position - last).inMicroseconds / Duration.microsecondsPerSecond;
    if (delta <= 0 || delta > slack + speed) return 0;
    _totalSec += delta;
    // Jamais plus que la durée du message
    final d = duration?.inSeconds ?? 0;
    if (d > 0 && _totalSec > d) _totalSec = d.toDouble();
    return delta;
  }
}

/// Part du message écoutée (0 à 1), plafonnée.
double listenedRatio(int listenedSec, int? durationSec) {
  final d = durationSec ?? 0;
  return d <= 0 ? 0 : (listenedSec / d).clamp(0.0, 1.0);
}

/// Seuil d'éligibilité aux témoignages (80 %).
const testimonyThreshold = 0.8;

/// Seuil atteint : 80 % de la durée réellement écoutés.
bool reachedTestimonyThreshold(int listenedSec, int? durationSec) =>
    listenedRatio(listenedSec, durationSec) >= testimonyThreshold;
