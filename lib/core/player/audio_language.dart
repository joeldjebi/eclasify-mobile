import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../i18n/i18n.dart';
import '../storage/local_store.dart';

// « Langue audio » : l'église peut fournir une version doublée d'un message (fr ↔ en). Ni video_player
// ni just_audio ne choisissent de piste audio : l'API sert un master HLS par langue, et changer de
// langue revient à changer de source (à la même position, voir les contrôleurs de lecture).

/// Version audio à jouer : celle de la langue préférée si elle existe (original ou doublée, avec
/// un lien), sinon l'original. Null si le message n'a aucune version lisible.
AudioTrack? resolveAudioTrack(Teaching t, String? preferred) {
  final tracks = t.audioTracks;
  if (tracks.isEmpty) return null;
  final original = tracks.where((a) => a.original).firstOrNull ?? tracks.first;
  if (preferred != null && preferred.isNotEmpty) {
    final match = tracks.where((a) => a.language == preferred && (!a.dubbed || a.hasSource)).firstOrNull;
    if (match != null) return match;
  }
  return original;
}

/// Langue du son joué : celle de la version choisie, à défaut la langue du message.
String? playedAudioLanguage(Teaching t, String? preferred) {
  final lang = resolveAudioTrack(t, preferred)?.language;
  return lang != null && lang.isNotEmpty ? lang : t.language?.toLowerCase();
}

/// Choix mémorisé du fidèle (global, pas par message) : `fr`, `en` ; null tant qu'il n'a rien choisi.
class AudioLanguageChoiceNotifier extends Notifier<String?> {
  static const key = 'audio.language';

  @override
  String? build() {
    try {
      return ref.read(prefsProvider).getString(key);
    } catch (_) {
      return null;
    }
  }

  void set(String language) {
    state = language;
    try {
      ref.read(prefsProvider).setString(key, language);
    } catch (_) {}
  }
}

final audioLanguageChoiceProvider = NotifierProvider<AudioLanguageChoiceNotifier, String?>(AudioLanguageChoiceNotifier.new);

/// Langue audio préférée : le choix mémorisé, sinon la langue de l'app.
final audioLanguageProvider = Provider<String>((ref) => ref.watch(audioLanguageChoiceProvider) ?? ref.watch(appLanguageProvider));

/// Même valeur que [audioLanguageProvider], lue sans attendre sa mise à jour (dans un écouteur du choix).
String preferredAudioLanguage(Ref ref) => ref.read(audioLanguageChoiceProvider) ?? ref.read(appLanguageProvider);

/// Nom d'une langue dans sa propre langue.
String audioLanguageName(String code) => switch (code) {
      'fr' => 'Français',
      'en' => 'English',
      _ => code.toUpperCase(),
    };
