import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/net_image.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_state.dart';
import '../../core/servants/servant_state.dart';

/// Poids maximal accepté par le serveur pour une photo de profil.
const avatarMaxBytes = 5 * 1024 * 1024;

/// Choix d'une image depuis l'appareil photo ou la galerie ; renvoie son chemin (null = annulé).
/// Remplaçable dans les tests.
typedef PickImage = Future<String?> Function(ImageSource source);

final pickImageProvider = Provider<PickImage>((ref) => (source) async {
      final file = await ImagePicker().pickImage(
        source: source,
        // Réduite et réencodée sur le téléphone : envoi plus rapide, orientation corrigée.
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
        requestFullMetadata: false,
      );
      return file?.path;
    });

/// Envoi en cours : image choisie (aperçu immédiat) et avancement, de 0 à 1.
class AvatarUpload {
  const AvatarUpload(this.localPath, this.progress);
  final String localPath;
  final double progress;
}

class AvatarUploadController extends Notifier<AvatarUpload?> {
  @override
  AvatarUpload? build() => null;

  /// Envoie la photo ; l'aperçu et l'avancement sont visibles partout où l'avatar s'affiche.
  Future<void> upload(String path) async {
    final contentType = avatarContentType(path);
    if (contentType == null) {
      throw ApiException(AppLanguage.l10n.avatarUnsupportedFormat);
    }
    if (await File(path).length() > avatarMaxBytes) {
      throw ApiException(AppLanguage.l10n.avatarTooLarge);
    }
    state = AvatarUpload(path, 0);
    try {
      await ref.read(authProvider.notifier).setAvatar(
            path,
            contentType: contentType,
            onProgress: (p) => state = AvatarUpload(path, p),
          );
    } finally {
      state = null;
    }
  }
}

final avatarUploadProvider = NotifierProvider<AvatarUploadController, AvatarUpload?>(AvatarUploadController.new);

/// Type MIME d'une image d'après son extension (null = format refusé par le serveur).
String? avatarContentType(String path) {
  final ext = path.split('.').last.toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => null,
  };
}

/// Feuille d'actions « Prendre un selfie / Supprimer la photo » (pas de galerie : une personne n'a
/// qu'un selfie, affiché aussi sur ses profils d'intercesseur et de serviteur), puis envoi ou
/// suppression de la photo de profil.
Future<void> showAvatarActions(BuildContext context, WidgetRef ref) async {
  final me = ref.read(meProvider);
  if (me == null || ref.read(avatarUploadProvider) != null) return;
  final choice = await showCupertinoModalPopup<String>(
    context: context,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(context.l10n.avatarTitle),
      message: Text(context.l10n.avatarSheetMessage),
      actions: [
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, 'camera'),
          child: Text(context.l10n.avatarTakePhoto),
        ),
        if (me.avatarUrl != null)
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(sheet, 'remove'),
            child: Text(context.l10n.avatarRemovePhoto),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(context.l10n.commonCancel)),
    ),
  );
  if (choice == null || !context.mounted) return;

  try {
    if (choice == 'remove') {
      await ref.read(authProvider.notifier).removeAvatar();
      _refreshProfiles(ref);
      if (context.mounted) showToast(context, context.l10n.avatarRemoved);
      return;
    }
    final String? path;
    try {
      path = await ref.read(pickImageProvider)(ImageSource.camera);
    } on PlatformException catch (e) {
      if (context.mounted) {
        showToast(
          context,
          e.code.contains('access_denied') ? context.l10n.avatarPermissionDenied : context.l10n.avatarCameraUnavailable,
        );
      }
      return;
    }
    if (path == null) return;
    await ref.read(avatarUploadProvider.notifier).upload(path);
    _refreshProfiles(ref);
    if (context.mounted) showToast(context, context.l10n.avatarUpdated);
  } on ApiException catch (e) {
    if (context.mounted) showToast(context, e.message);
  }
}

/// Les profils d'intercesseur et de serviteur affichent le selfie du compte : les recharger après
/// un envoi ou une suppression (sans effet tant qu'ils n'ont pas été lus).
void _refreshProfiles(WidgetRef ref) {
  ref.invalidate(intercessorProfileProvider);
  ref.invalidate(servantProfileProvider);
}

/// Bloc « Votre photo » des formulaires intercesseur et serviteur : le selfie du compte (aperçu
/// d'envoi compris) et un bouton « Prendre mon selfie » / « Changer mon selfie ». Facultatif.
class SelfieField extends ConsumerWidget {
  const SelfieField({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final has = ref.watch(meProvider.select((m) => m?.avatarUrl != null)) || ref.watch(avatarUploadProvider) != null;
    return Row(
      key: const ValueKey('selfie-field'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const MyAvatar(size: 64),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CupertinoButton(
                key: const ValueKey('selfie-button'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 36),
                alignment: AlignmentDirectional.centerStart,
                onPressed: () => showAvatarActions(context, ref),
                child: Text(
                  has ? l10n.avatarSelfieChange : l10n.avatarSelfieTake,
                  style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600, color: c.accentText),
                ),
              ),
              Text(l10n.avatarSelfieNote, style: AppText.footnote.tint(c.secondaryLabel)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Avatar rond d'un fidèle : sa photo, sinon ses initiales sur fond or.
/// [localPath] affiche une image du téléphone (aperçu pendant l'envoi).
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.me, this.size = 34, this.localPath});
  final Me? me;
  final double size;
  final String? localPath;

  @override
  Widget build(BuildContext context) {
    final initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(color: context.colors.accent, shape: BoxShape.circle),
      // Texte proportionnel à l'avatar : il ne suit pas la taille de texte du téléphone.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          me?.initials ?? 'E',
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: AppText.largeTitle.copyWith(fontSize: size * 0.4, letterSpacing: -0.5).tint(context.colors.onAccent),
        ),
      ),
    );
    final Widget image;
    if (localPath != null) {
      image = Image.file(File(localPath!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: NetImage.decodeSize(size, MediaQuery.devicePixelRatioOf(context)), errorBuilder: (_, _, _) => initials);
    } else if (me?.avatarUrl case final url? when url.isNotEmpty) {
      image = NetImage(url: url, width: size, height: size, placeholder: initials);
    } else {
      return Semantics(label: context.l10n.avatarInitialsSemantics, excludeSemantics: true, child: initials);
    }
    return Semantics(
      label: context.l10n.avatarTitle,
      image: true,
      excludeSemantics: true,
      child: SizedBox(width: size, height: size, child: ClipOval(child: image)),
    );
  }
}

/// Avatar du fidèle connecté, avec l'aperçu et l'avancement de l'envoi en cours.
/// [editable] ajoute un badge appareil photo et ouvre les actions au toucher.
class MyAvatar extends ConsumerWidget {
  const MyAvatar({super.key, this.size = 34, this.editable = false, this.onTap});
  final double size;
  final bool editable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final upload = ref.watch(avatarUploadProvider);
    Widget avatar = UserAvatar(me: me, size: size, localPath: upload?.localPath);

    if (upload != null) {
      avatar = Stack(alignment: Alignment.center, children: [
        avatar,
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: AppColors.barrier, shape: BoxShape.circle),
        ),
        SizedBox(
          width: size * 0.42,
          height: size * 0.42,
          child: CircularProgressIndicator(
            value: upload.progress > 0 && upload.progress < 1 ? upload.progress : null,
            strokeWidth: 3,
            color: context.colors.accentText,
            backgroundColor: AppColors.mediaTrack,
            semanticsLabel: context.l10n.avatarUploading,
          ),
        ),
      ]);
    }

    if (editable && me != null) {
      final badge = (size * 0.3).clamp(24.0, 34.0);
      avatar = Stack(clipBehavior: Clip.none, children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: badge,
            height: badge,
            decoration: BoxDecoration(
              color: context.colors.secondaryBackground,
              shape: BoxShape.circle,
              border: Border.all(color: context.colors.background, width: 2),
            ),
            child: Icon(CupertinoIcons.camera_fill, size: badge * 0.5, color: context.colors.label),
          ),
        ),
      ]);
    }

    final tap = onTap ?? (editable && me != null ? () => showAvatarActions(context, ref) : null);
    if (tap == null) return avatar;
    return Semantics(
      button: true,
      label: editable ? context.l10n.avatarChange : context.l10n.avatarMyProfile,
      excludeSemantics: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: tap, child: avatar),
    );
  }
}
