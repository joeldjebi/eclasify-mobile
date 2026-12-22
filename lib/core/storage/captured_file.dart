import 'dart:io';

/// Efface du téléphone une photo prise pour une vérification d'identité, une fois envoyée :
/// elle ne doit pas rester dans le cache de l'app. Sans effet si le fichier n'existe plus.
Future<void> discardCapturedFile(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } catch (_) {
    // le système videra le cache de toute façon
  }
}
