// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get commonOk => 'OK';

  @override
  String get commonCancel => 'Annuler';

  @override
  String get commonClose => 'Fermer';

  @override
  String get commonRetry => 'Réessayer';

  @override
  String get commonSave => 'Enregistrer';

  @override
  String get commonDelete => 'Supprimer';

  @override
  String get commonContinue => 'Continuer';

  @override
  String get commonShare => 'Partager';

  @override
  String get commonCopy => 'Copier';

  @override
  String get commonSeeAll => 'Tout voir';

  @override
  String get commonBack => 'Retour';

  @override
  String get commonLoading => 'Chargement…';

  @override
  String get languageTitle => 'Langue';

  @override
  String get languageAutomatic => 'Automatique (langue du téléphone)';

  @override
  String get languageAutomaticShort => 'Automatique';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSheetHint =>
      'L’app et les données de l’app s’affichent dans cette langue. Les messages publiés dans une autre langue restent visibles.';

  @override
  String get languageSyncFailed =>
      'Langue changée sur ce téléphone. Elle sera enregistrée sur votre compte à la prochaine connexion.';

  @override
  String contentLanguageBadgeSemantics(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'fr': 'Message en français',
      'en': 'Message en anglais',
      'other': 'Message dans une autre langue',
    });
    return '$_temp0';
  }

  @override
  String get contentLanguageFilterAll => 'Toutes les langues';

  @override
  String get contentLanguageFilterLabel => 'Langue des messages';

  @override
  String get appTitle => 'Eclesify';

  @override
  String liveInAppNotice(String church, String title) {
    return '$church est en direct : $title';
  }

  @override
  String get liveInAppNoticeWatch => 'Regarder';

  @override
  String loginNewCodeSent(String phone) {
    return 'Nouveau code envoyé au $phone.';
  }

  @override
  String get loginLater => 'Plus tard';

  @override
  String get loginTagline => 'Écoutez la Parole, où que vous soyez.';

  @override
  String get loginIntro =>
      'Connectez-vous pour suivre vos églises, télécharger les enseignements et faire des dons.';

  @override
  String get loginPhoneLabel => 'Numéro de téléphone';

  @override
  String get loginGetCode => 'Recevoir un code';

  @override
  String get loginContinueWithoutAccount => 'Continuer sans compte';

  @override
  String get loginCodeSentTo => 'Code envoyé par SMS au ';

  @override
  String get authDeletionCancelledWelcome =>
      'Bon retour ! La suppression de votre compte a été annulée.';

  @override
  String loginResendIn(String time) {
    return 'Renvoyer le code dans $time';
  }

  @override
  String get loginResend => 'Renvoyer le code';

  @override
  String get loginCodeTitle => 'Entrez le code';

  @override
  String get loginEditNumber => 'Modifier';

  @override
  String get loginChangeNumber => 'Changer de numéro';

  @override
  String get loginCodeNotReceived => 'Code non reçu ?';

  @override
  String get codeHelpResendSms => 'Renvoyer le SMS';

  @override
  String get codeHelpResendFromLogin =>
      'Revenez à l’écran de connexion et demandez un nouveau code';

  @override
  String codeHelpAvailableIn(String time) {
    return 'Disponible dans $time';
  }

  @override
  String get codeHelpResendSameNumber =>
      'Recevoir un nouveau code au même numéro';

  @override
  String get codeHelpVoiceTag => 'TÉL';

  @override
  String get codeHelpVoiceTitle => 'Recevoir un appel vocal';

  @override
  String get codeHelpVoiceDesc => 'Un appel automatique vous dicte le code';

  @override
  String get codeHelpVoiceUnavailable =>
      'L’appel vocal n’est pas encore disponible. Renvoyez le SMS ou utilisez votre e-mail de secours.';

  @override
  String get codeHelpEmailTitle => 'Recevoir un code par e-mail';

  @override
  String get codeHelpEmailDesc =>
      'Sur votre e-mail de secours, si vous en avez ajouté un';

  @override
  String get codeHelpCheckNumberTitle => 'Vérifier le numéro saisi';

  @override
  String get codeHelpCheckNumberDesc =>
      'Une erreur de chiffre est vite arrivée';

  @override
  String get codeHelpTitle => 'Vous n’avez pas reçu le code ?';

  @override
  String get codeHelpLead => 'Choisissez une autre façon de le recevoir.';

  @override
  String codeHelpLeadWithPhone(String phone) {
    return 'Il a été envoyé au $phone. Choisissez une autre façon de le recevoir.';
  }

  @override
  String get codeHelpLostNumber => 'Vous n’avez plus accès à ce numéro ?';

  @override
  String get codeHelpChangedNumber => 'J’ai changé de numéro';

  @override
  String get recoverInvalidEmail => 'Saisissez une adresse e-mail valide.';

  @override
  String get recoverEmailResent => 'Nouvel e-mail envoyé.';

  @override
  String get recoverDone =>
      'Compte récupéré : votre nouveau numéro est enregistré.';

  @override
  String get recoverTitle => 'Récupérer mon compte';

  @override
  String get recoverEmailLead =>
      'Saisissez l’e-mail de secours ajouté à votre profil. Nous y enverrons un code.';

  @override
  String get recoverCheckEmailTitle => 'Vérifiez vos e-mails';

  @override
  String recoverCheckEmailLead(String email) {
    return 'Saisissez le code envoyé à $email. Il est valable 15 minutes.';
  }

  @override
  String get recoverNewNumberTitle => 'Votre nouveau numéro';

  @override
  String get recoverNewNumberLead =>
      'Il remplacera l’ancien pour vous connecter.';

  @override
  String get recoverSmsTitle => 'Code SMS';

  @override
  String recoverSmsLead(String phone) {
    return 'Saisissez le code envoyé au $phone.';
  }

  @override
  String get recoverSmsNewNumber => 'nouveau numéro';

  @override
  String recoverStep(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String get recoverEmailLabel => 'E-mail de secours';

  @override
  String get recoverEmailPlaceholder => 'awa@exemple.com';

  @override
  String get recoverNoEmail =>
      'Pas d’e-mail de secours ? Contactez le support : nous vérifierons votre identité avec votre église.';

  @override
  String recoverResendEmailIn(String time) {
    return 'Renvoyer l’e-mail dans $time';
  }

  @override
  String get recoverResendEmail => 'Renvoyer l’e-mail';

  @override
  String get recoverNothingReceived =>
      'Rien reçu ? Regardez dans les courriers indésirables, ou vérifiez l’adresse saisie.';

  @override
  String get recoverNewNumberLabel => 'Nouveau numéro';

  @override
  String get recoverNewNumberHint =>
      'Un dernier code SMS confirmera ce numéro. Vous retrouverez ensuite vos églises, téléchargements et dons.';

  @override
  String recoverResendSmsIn(String time) {
    return 'Renvoyer le SMS dans $time';
  }

  @override
  String get recoverGetSmsCode => 'Recevoir un code SMS';

  @override
  String get avatarUnsupportedFormat =>
      'Format non pris en charge : choisissez une photo JPEG, PNG ou WebP.';

  @override
  String get avatarTooLarge => 'Photo trop lourde : 5 Mo maximum.';

  @override
  String get avatarTitle => 'Photo de profil';

  @override
  String get avatarTakePhoto => 'Prendre un selfie';

  @override
  String get avatarSheetMessage =>
      'Votre photo est un selfie : elle s’affiche aussi sur vos profils d’intercesseur et de serviteur.';

  @override
  String get avatarSelfieLabel => 'Votre photo';

  @override
  String get avatarSelfieTake => 'Prendre mon selfie';

  @override
  String get avatarSelfieChange => 'Changer mon selfie';

  @override
  String get avatarSelfieNote =>
      'C’est la même photo partout : votre selfie. Facultatif.';

  @override
  String get avatarRemovePhoto => 'Supprimer la photo';

  @override
  String get avatarRemoved => 'Photo de profil supprimée.';

  @override
  String get avatarPermissionDenied =>
      'Pour choisir une photo, autorisez Eclesify dans les réglages du téléphone.';

  @override
  String get avatarCameraUnavailable =>
      'L’appareil photo ne s’ouvre pas pour l’instant. Réessayez dans un instant.';

  @override
  String get avatarUpdated => 'Photo de profil mise à jour.';

  @override
  String get avatarInitialsSemantics => 'Photo de profil : initiales';

  @override
  String get avatarUploading => 'Envoi de la photo';

  @override
  String get avatarChange => 'Changer la photo de profil';

  @override
  String get avatarMyProfile => 'Mon profil';

  @override
  String get editProfileSaved => 'Profil enregistré.';

  @override
  String get profileEdit => 'Modifier le profil';

  @override
  String get editProfileUploadingPhoto => 'Envoi de la photo…';

  @override
  String get editProfileAddPhoto => 'Ajouter une photo';

  @override
  String get editProfileChangePhoto => 'Modifier la photo';

  @override
  String get editProfileFirstName => 'Prénom';

  @override
  String get editProfileLastName => 'Nom';

  @override
  String get editProfileRecoveryEmail => 'E-mail de secours (facultatif)';

  @override
  String get editProfileRecoveryEmailHint =>
      'Si vous perdez votre numéro, il permet de récupérer votre compte et vos téléchargements.';

  @override
  String get profileNoPhone => 'Aucun';

  @override
  String get editProfileChange => 'Changer';

  @override
  String get deleteAccountTitle => 'Supprimer mon compte';

  @override
  String get phoneChangeLead =>
      'Vos églises suivies, vos téléchargements et vos dons restent sur votre compte.';

  @override
  String get phoneChangeCurrent => 'Numéro actuel';

  @override
  String get phoneChangeHint =>
      'Un code va être envoyé par SMS à ce nouveau numéro pour vérifier qu’il vous appartient.';

  @override
  String get phoneChangeCodeSentTo => 'Code envoyé au ';

  @override
  String get phoneChangeConfirmed => 'Nouveau numéro confirmé.';

  @override
  String get phoneChangeEditNumber => 'Modifier le numéro';

  @override
  String get deleteNewCodeSent => 'Nouveau code envoyé.';

  @override
  String get deleteImmediateConfirmTitle => 'Supprimer immédiatement ?';

  @override
  String get deleteImmediateConfirmBody =>
      'Votre compte sera effacé tout de suite, sans possibilité de retour.';

  @override
  String get deleteIntroLead =>
      'Cette action est définitive. Vous pourrez toujours écouter sans compte.';

  @override
  String get deleteCodeWillBeSent =>
      'Un code de confirmation vous sera envoyé par SMS.';

  @override
  String get deleteWillBeDeleted => 'SERA SUPPRIMÉ';

  @override
  String get deleteItemProfile => 'Votre profil, votre photo et votre numéro';

  @override
  String get deleteItemFollows =>
      'Vos églises et prédicateurs suivis, vos J’aime';

  @override
  String get deleteItemHistory => 'Votre historique et vos reprises de lecture';

  @override
  String get deleteItemComments =>
      'Vos commentaires (remplacés par « Commentaire supprimé »)';

  @override
  String get deleteWillBeKept => 'SERA CONSERVÉ';

  @override
  String get deleteKeptReceipts =>
      'Les reçus de vos dons, sans votre nom ni votre numéro, pour la comptabilité des églises.';

  @override
  String get deleteWhyLeaving => 'Pourquoi partez-vous ? (facultatif)';

  @override
  String get deleteUnderstand =>
      'Je comprends que la suppression est définitive.';

  @override
  String get deleteConfirmTitle => 'Confirmez la suppression';

  @override
  String deleteEnterSmsCode(String phone) {
    return 'Saisissez le code envoyé par SMS au $phone.';
  }

  @override
  String get deleteAccountNumber => 'numéro de votre compte';

  @override
  String get deleteEnterPassword =>
      'Saisissez le mot de passe de votre compte.';

  @override
  String deleteInDays(int days) {
    return 'Supprimer dans $days jours';
  }

  @override
  String get deleteImmediately => 'Supprimer immédiatement';

  @override
  String get deletePassword => 'Mot de passe';

  @override
  String deleteScheduledInfo(String date) {
    return 'Vous êtes déconnecté partout. Changé d’avis ? Reconnectez-vous avant le $date : la suppression sera annulée.';
  }

  @override
  String get deleteImmediateInfo =>
      'Votre compte est effacé tout de suite, sans retour possible.';

  @override
  String get deleteDoneDeleted => 'Votre compte a été supprimé';

  @override
  String get deleteDoneScheduled => 'Suppression programmée';

  @override
  String get deleteDoneDeletedBody =>
      'Vos données personnelles ont été effacées. Merci d’avoir écouté la Parole avec Eclesify. Vous pouvez continuer à écouter sans compte.';

  @override
  String deleteDoneScheduledBody(String date) {
    return 'Votre compte sera supprimé le $date. Vous avez été déconnecté de tous vos appareils. Pour annuler, reconnectez-vous simplement avec votre numéro avant cette date.';
  }

  @override
  String get deleteDoneScheduledBodyNoDate =>
      'Votre compte sera supprimé dans 30 jours. Vous avez été déconnecté de tous vos appareils. Pour annuler, reconnectez-vous simplement avec votre numéro avant cette date.';

  @override
  String get deleteFinish => 'Terminer';

  @override
  String get deleteBlockedTitle => 'Une étape avant de supprimer votre compte';

  @override
  String deleteBlockedSoleAdmin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ces ministères',
      one: 'ce ministère',
    );
    return 'Vous êtes le seul administrateur de $_temp0. Nommez d’abord un autre administrateur depuis le back-office (Équipe), puis réessayez.';
  }

  @override
  String get deleteReasonNotUseful => 'Je n’utilise plus l’application';

  @override
  String get deleteReasonPrivacy => 'Je m’inquiète pour mes données';

  @override
  String get deleteReasonNotifications => 'Trop de notifications';

  @override
  String get deleteReasonOtherAccount => 'J’ai un autre compte';

  @override
  String get deleteReasonTechnical => 'L’application ne fonctionne pas bien';

  @override
  String get deleteReasonOther => 'Autre raison';

  @override
  String get audioNotificationChannelName => 'Lecture Eclesify';

  @override
  String get profileTitle => 'Profil';

  @override
  String get profileBackHome => 'Accueil';

  @override
  String get profileWelcome => 'Bienvenue';

  @override
  String get profileListeningWithoutAccount => 'Écoute sans compte';

  @override
  String profileFollowedChurches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count églises suivies',
      one: '1 église suivie',
      zero: '0 église suivie',
    );
    return '$_temp0';
  }

  @override
  String get profileSignInWithNumber => 'Se connecter avec mon numéro';

  @override
  String get profileMyChurch => 'Mon église';

  @override
  String get profileAppearance => 'Apparence';

  @override
  String get profileAppearanceFooter =>
      'Automatique suit le réglage du téléphone (clair le jour, sombre le soir si activé).';

  @override
  String get profileAppearanceAutomatic => 'Automatique';

  @override
  String get profileAppearanceLight => 'Clair';

  @override
  String get profileAppearanceDark => 'Sombre';

  @override
  String get profileDownloads => 'Téléchargements';

  @override
  String profileDownloadsUsed(String size) {
    return '$size utilisés sur ce téléphone.';
  }

  @override
  String get profileDownloadsFooter =>
      'La taille de chaque message s’affiche avant le téléchargement.';

  @override
  String get profileWifiOnly => 'Wi-Fi uniquement';

  @override
  String get profileWifiOnlySubtitle => 'Préserve vos données mobiles';

  @override
  String get profileAutoDownload => 'Télécharger les nouveautés';

  @override
  String get profilePlayback => 'Lecture';

  @override
  String get profileMySpace => 'Mon espace';

  @override
  String get profilePlaybackData => 'Lecture et données';

  @override
  String get profilePreferences => 'Préférences';

  @override
  String get profileLiveReminderFooter =>
      'Rappel 10 min avant les directs prévus.';

  @override
  String get profileDataSaver => 'Économie de data';

  @override
  String get profileDataAuto => 'Auto';

  @override
  String get profileDataEco => 'Économie';

  @override
  String get profileDataMax => 'Max';

  @override
  String get profileDataAutoFooter =>
      'Auto : la qualité s’adapte à votre réseau. Sur données mobiles, l’audio est léger et la vidéo plafonnée à 360p.';

  @override
  String get profileDataEcoFooter =>
      'Économie : audio léger et vidéo en 240p, sur tous les réseaux. Pas de préchargement de l’épisode suivant.';

  @override
  String get profileDataMaxFooter =>
      'Qualité max : meilleure qualité audio et vidéo, quel que soit le réseau. Consomme plus de données.';

  @override
  String get profileVideoAudioMobile => 'Vidéo en audio seul';

  @override
  String get profileVideoAudioMobileSubtitle =>
      'Sur données mobiles, les vidéos démarrent sans image';

  @override
  String get profileAutoDownloadSubtitle =>
      'Les derniers messages de vos églises';

  @override
  String get profileNotifications => 'Notifications';

  @override
  String get profileNotificationsFooter =>
      'Rappel 10 min avant les directs prévus. Sur iPhone, l’annonce « en direct » arrive quand Eclesify est ouverte ou vient d’être quittée.';

  @override
  String get profileLiveAlerts => 'Notifications Eclesify';

  @override
  String get profileLiveAlertsSubtitle =>
      'Directs, nouveautés, annonces et suggestions';

  @override
  String get profileMySeeds => 'Mes dons';

  @override
  String get profileReceipts => 'Reçus';

  @override
  String get profileHelp => 'Aide et contact';

  @override
  String get profileAbout => 'À propos';

  @override
  String get profileSignOut => 'Se déconnecter';

  @override
  String get profileSignOutConfirmTitle => 'Se déconnecter ?';

  @override
  String get profileSignOutConfirmBody =>
      'Vos téléchargements restent sur ce téléphone.';

  @override
  String get exploreTitle => 'Explorer';

  @override
  String get exploreSearch => 'Rechercher';

  @override
  String get exploreSearchPlaceholder => 'Un besoin, un pasteur, une église…';

  @override
  String get exploreByNeed => 'Par besoin';

  @override
  String get exploreByFormat => 'Par format';

  @override
  String get exploreFormatAudio => 'Audio';

  @override
  String get exploreFormatVideo => 'Vidéo';

  @override
  String get exploreFormatSeries => 'Séries & podcasts';

  @override
  String get exploreFormatShort => 'Courts (< 10 min)';

  @override
  String get explorePastors => 'Pasteurs';

  @override
  String get exploreMostLiked => 'Les plus aimés';

  @override
  String get exploreMostShared => 'Les plus partagés';

  @override
  String get exploreRising => 'En progression';

  @override
  String get exploreVerifiedChurches => 'Églises vérifiées';

  @override
  String exploreThemeSemantics(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ', $count messages',
      one: ', 1 messages',
      zero: '',
    );
    return '$name$_temp0';
  }

  @override
  String get exploreThemeSoon => 'Bientôt';

  @override
  String exploreThemeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String get orgVerifiedMinistry => 'Ministère vérifié';

  @override
  String orgFollowers(String count) {
    return '$count abonnés';
  }

  @override
  String orgFollowLoginReason(String name) {
    return 'suivre $name';
  }

  @override
  String get searchPlaceholder => 'Rechercher';

  @override
  String get searchTabAll => 'Tout';

  @override
  String get searchTabTeachings => 'Prédications';

  @override
  String get searchTabPreachers => 'Pasteurs';

  @override
  String get searchTabChurches => 'Églises';

  @override
  String get searchEmptyTitle => 'Rechercher';

  @override
  String get searchEmptyMessage =>
      'Un besoin, un pasteur, une église ou le titre d’un message.';

  @override
  String get searchRecent => 'RÉCENTES';

  @override
  String get searchClear => 'Effacer';

  @override
  String get searchNoResults => 'Aucun résultat';

  @override
  String searchNoResultsMessage(String query) {
    return 'Rien ne correspond à « $query ».';
  }

  @override
  String searchResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats',
      one: '1 résultat',
      zero: '0 résultat',
    );
    return '$_temp0';
  }

  @override
  String searchSeeAllTeachings(int count) {
    return 'Voir les $count prédications';
  }

  @override
  String get searchLanguageAll => 'Toutes';

  @override
  String searchLanguageSemantics(String label, String value) {
    return '$label : $value';
  }

  @override
  String preacherTileFollowers(String count) {
    return '$count abonnés';
  }

  @override
  String preacherTileMessages(int count) {
    return '$count messages';
  }

  @override
  String get libraryTitle => 'Bibliothèque';

  @override
  String get libraryMyProfile => 'Mon profil';

  @override
  String get libraryTabRecent => 'Récents';

  @override
  String get libraryTabFavorites => 'Favoris';

  @override
  String get libraryTabDownloads => 'Téléchargés';

  @override
  String get libraryTabSubscriptions => 'Abonnements';

  @override
  String get libraryNoFavorites => 'Aucun favori';

  @override
  String get libraryNoFavoritesMessage =>
      'Touchez ♥ sur un message pour le retrouver ici.';

  @override
  String libraryFavoritesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages aimés',
      one: '1 message aimé',
    );
    return '$_temp0';
  }

  @override
  String get libraryUnlike => 'Je n’aime plus';

  @override
  String get libraryNoDownloads => 'Rien de téléchargé';

  @override
  String get libraryNoDownloadsMessage =>
      'Téléchargez un message depuis le lecteur pour l’écouter sans connexion. La taille s’affiche avant.';

  @override
  String libraryDownloadsSummary(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0 · $size sur le téléphone';
  }

  @override
  String get libraryDownloadsWifiHint =>
      'Téléchargements en Wi-Fi uniquement (réglable dans Profil). Glissez une ligne pour libérer de la place.';

  @override
  String get libraryDownloadsHint =>
      'Glissez une ligne pour libérer de la place.';

  @override
  String get libraryNoSubscriptions => 'Aucun abonnement';

  @override
  String get libraryNoSubscriptionsMessage =>
      'Suivez des pasteurs et des églises depuis Explorer.';

  @override
  String get libraryPastors => 'Pasteurs';

  @override
  String get libraryChurches => 'Églises';

  @override
  String get libraryFollowedSeries => 'Séries suivies';

  @override
  String get libraryNoHistory => 'Rien d’écouté pour l’instant';

  @override
  String get libraryNoHistoryMessage =>
      'Les messages que vous écoutez apparaîtront ici. La lecture reprendra là où vous l’avez laissée.';

  @override
  String libraryHistoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages écoutés récemment',
      one: '1 message écouté récemment',
    );
    return '$_temp0';
  }

  @override
  String get libraryClear => 'Effacer';

  @override
  String get libraryDelete => 'Supprimer';

  @override
  String get libraryRemovedFromPhone => 'Retiré du téléphone.';

  @override
  String get libraryAvailableOffline => 'Disponible hors ligne';

  @override
  String rankingsMetricTrending(String count) {
    return '$count auditeurs qualifiés';
  }

  @override
  String rankingsMetricLikes(String count) {
    return '♥ $count J’aime';
  }

  @override
  String rankingsMetricShares(String count) {
    return '↗ $count partages ouverts';
  }

  @override
  String rankingsMetricRising(String count) {
    return '▲ $count auditeurs cette semaine';
  }

  @override
  String get rankingsTheme => 'Thème';

  @override
  String get rankingsAllThemes => 'Tous les thèmes';

  @override
  String get rankingsTitle => 'Classements';

  @override
  String get rankingsSubtitle =>
      'Auditeurs uniques qualifiés, J’aime et partages ouverts';

  @override
  String rankingsDays(int days) {
    return '$days j';
  }

  @override
  String get rankingsThemeAll => 'Thème : Tout ▾';

  @override
  String get rankingsMediaAll => 'Audio + vidéo';

  @override
  String get rankingsMediaAudio => 'Audio';

  @override
  String get rankingsMediaVideo => 'Vidéo';

  @override
  String get rankingsEmpty => 'Pas encore de classement';

  @override
  String get rankingsEmptyMessage =>
      'Aucun message ne correspond à ces filtres pour cette période.';

  @override
  String get rankingsProvisional =>
      'Classement provisoire, établi sur les messages récents : les mesures d’écoute arrivent avec la prochaine mise à jour du serveur.';

  @override
  String get rankingsFootnote =>
      'Une écoute compte si plus de 25 % du message ou 10 min sont écoutés · un compte = une écoute par message · partages comptés s’ils sont ouverts par quelqu’un d’autre.';

  @override
  String get orgPageTitle => 'Église';

  @override
  String get orgTabMessages => 'Messages';

  @override
  String get orgTabSeries => 'Séries';

  @override
  String get orgTabPastors => 'Pasteurs';

  @override
  String get orgTabAbout => 'À propos';

  @override
  String get orgNoMessages => 'Aucun message publié pour le moment';

  @override
  String orgChurchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count églises',
      one: '1 église',
      zero: '0 église',
    );
    return '$_temp0';
  }

  @override
  String orgUpcomingLive(String date) {
    return 'Direct · $date';
  }

  @override
  String get orgListen => 'Écouter';

  @override
  String get orgMyChurch => 'Mon église';

  @override
  String get orgChoose => 'Choisir';

  @override
  String orgChurchesHeader(int count) {
    return 'Églises ($count)';
  }

  @override
  String get orgSeedsFooter =>
      'Les dons vont au compte vérifié de l’église, jamais à une personne.';

  @override
  String channelFollowers(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted abonnés',
      one: '$formatted abonné',
      zero: '$formatted abonné',
    );
    return '$_temp0';
  }

  @override
  String channelMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
      zero: '0 message',
    );
    return '$_temp0';
  }

  @override
  String channelSeries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count séries',
      one: '1 série',
    );
    return '$_temp0';
  }

  @override
  String get preacherPageTitle => 'Pasteur';

  @override
  String get preacherSow => 'Faire un don';

  @override
  String preacherSeedsNote(String church) {
    return 'Les dons vont à $church, jamais au pasteur à titre personnel.';
  }

  @override
  String preacherChurches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Églises',
      one: 'Église',
    );
    return '$_temp0';
  }

  @override
  String get seriesPageTitle => 'Série';

  @override
  String get seriesKindPodcast => 'Podcast';

  @override
  String get seriesKindSeries => 'Série';

  @override
  String seriesEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count épisodes',
      one: '1 épisode',
      zero: '0 épisode',
    );
    return '$_temp0';
  }

  @override
  String get seriesResume => 'Reprendre';

  @override
  String get seriesPlay => 'Lire';

  @override
  String get seriesFollowing => 'Suivie';

  @override
  String get seriesFollow => 'Suivre';

  @override
  String get seriesFollowLoginReason => 'suivre cette série';

  @override
  String get seriesDownloadAll => 'Tout télécharger';

  @override
  String get seriesDownloadLoginReason => 'télécharger cette série';

  @override
  String seriesDownloading(int count) {
    return 'Téléchargement de $count épisodes…';
  }

  @override
  String get seriesAvailableOffline => 'Série disponible hors ligne.';

  @override
  String seriesEpisodeShort(int number) {
    return 'Ép. $number';
  }

  @override
  String get seriesEpisodeDone => 'terminé';

  @override
  String get seriesPlayFromStart => 'Lire depuis le début';

  @override
  String get seriesEpisodesTitle => 'Épisodes';

  @override
  String get seriesDescriptionMore => 'Plus';

  @override
  String get seriesAboutTitle => 'À propos';

  @override
  String get liveSoon => 'Bientôt';

  @override
  String get liveToday => 'Aujourd’hui';

  @override
  String get liveTomorrow => 'Demain';

  @override
  String liveDateTime(String day, String time) {
    return '$day · $time';
  }

  @override
  String get liveOnAir => 'En direct';

  @override
  String get liveUpcoming => 'À venir';

  @override
  String get liveReminderSet => 'Rappel prévu';

  @override
  String get liveRemindMe => 'Me prévenir';

  @override
  String liveFollowingReminder(String church) {
    return 'Vous suivez $church : un rappel est prévu 10 min avant le direct.';
  }

  @override
  String get liveReminderConfirmed =>
      'C’est noté : rappel 10 min avant le direct.';

  @override
  String get liveReminderNeedsPermission =>
      'Autorisez les notifications d’Eclesify dans les réglages du téléphone pour recevoir le rappel.';

  @override
  String liveNowSemantics(String title) {
    return 'En direct maintenant : $title. Regarder';
  }

  @override
  String get liveBadgeLabel => 'EN DIRECT';

  @override
  String get liveWatchAction => 'Regarder';

  @override
  String liveOrgOnAirSemantics(String church) {
    return '$church, en direct';
  }

  @override
  String get liveNow => 'En direct maintenant';

  @override
  String get liveEnded => 'Terminé';

  @override
  String get liveEndedTitle => 'Ce direct est terminé';

  @override
  String get liveEndedMessage =>
      'Merci d’avoir été là. Il est peut-être disponible en rediffusion.';

  @override
  String liveReplayOn(String platform) {
    return 'Revoir sur $platform';
  }

  @override
  String get liveStartsSoon => 'Le direct commence bientôt';

  @override
  String get liveOnTikTok => 'Ce direct se regarde sur TikTok';

  @override
  String get liveJoinTikTok => 'Rejoindre le live sur TikTok';

  @override
  String get liveEmbedFailed => 'Le lecteur ne s’est pas lancé ici';

  @override
  String liveWatchedOn(String platform) {
    return 'Ce direct se regarde sur $platform';
  }

  @override
  String liveEmbedFailedMessage(String platform) {
    return 'Pas d’inquiétude : il continue sur $platform.';
  }

  @override
  String liveWatchOn(String platform) {
    return 'Regarder sur $platform';
  }

  @override
  String liveOrgPageUnavailable(String church) {
    return 'La page de $church n’est pas encore disponible.';
  }

  @override
  String liveShareIsLive(String church) {
    return '$church est en direct';
  }

  @override
  String liveShareScheduled(String church, String when) {
    return '$church en direct$when';
  }

  @override
  String liveShareText(String lead, String title, String url) {
    return '$lead : $title\n$url';
  }

  @override
  String liveStarted(String ago) {
    return 'Commencé $ago';
  }

  @override
  String liveOnPlatform(String platform) {
    return 'Sur $platform';
  }

  @override
  String liveSeeChurch(String church) {
    return '$church, voir l’église';
  }

  @override
  String liveOpenIn(String platform) {
    return 'Ouvrir dans $platform';
  }

  @override
  String get liveChannelName => 'Directs des églises';

  @override
  String get liveChannelDescription =>
      'Quand vos églises passent en direct, et 10 min avant un direct prévu';

  @override
  String liveNotificationStarted(String church) {
    return '$church est en direct';
  }

  @override
  String liveNotificationReminder(String church) {
    return '$church : direct dans 10 min';
  }

  @override
  String formatSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String formatHoursMinutes(int hours, String minutes) {
    return '$hours h $minutes min';
  }

  @override
  String formatMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String formatThousands(String value) {
    return '$value k';
  }

  @override
  String formatMillions(String value) {
    return '$value M';
  }

  @override
  String formatKilobytes(String value) {
    return '$value Ko';
  }

  @override
  String formatMegabytes(String value) {
    return '$value Mo';
  }

  @override
  String formatGigabytes(String value) {
    return '$value Go';
  }

  @override
  String get timeJustNow => 'à l’instant';

  @override
  String timeMinutesAgo(int count) {
    return 'il y a $count min';
  }

  @override
  String timeHoursAgo(int count) {
    return 'il y a $count h';
  }

  @override
  String timeDaysAgo(int count) {
    return 'il y a $count j';
  }

  @override
  String timeWeeksAgo(int count) {
    return 'il y a $count sem.';
  }

  @override
  String get uiLogoOfPrefix => 'Logo de ';

  @override
  String get uiPhotoOfPrefix => 'Photo de ';

  @override
  String get uiVerified => 'Vérifié';

  @override
  String get uiVideo => 'Vidéo';

  @override
  String get uiAudio => 'Audio';

  @override
  String get uiVideoSuffix => ', vidéo';

  @override
  String get uiFollowing => 'Abonné';

  @override
  String get uiFollow => 'Suivre';

  @override
  String get uiPause => 'Pause';

  @override
  String get uiPlay => 'Lecture';

  @override
  String get uiLoading => 'Chargement';

  @override
  String get uiCountry => 'Pays';

  @override
  String get uiPhoneNumber => 'Numéro';

  @override
  String uiPhoneDigits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chiffres',
      one: '1 chiffre',
    );
    return '$_temp0';
  }

  @override
  String get uiRefreshing => 'Actualisation en cours';

  @override
  String get uiPullToRefresh => 'Tirer pour actualiser';

  @override
  String get uiPodcast => 'Podcast';

  @override
  String get uiSeries => 'Série';

  @override
  String get uiPodcastLower => 'podcast';

  @override
  String get uiSeriesLower => 'série';

  @override
  String get errorTitleOffline => 'Pas de connexion';

  @override
  String get errorTitleNotFound => 'Ce contenu a pris congé';

  @override
  String get errorTitleSession => 'Reconnectez-vous';

  @override
  String get errorTitleWait => 'Un petit instant';

  @override
  String get uiListenToDownloads => 'Écouter mes téléchargements';

  @override
  String get shellPlaybackStopped => 'Lecture arrêtée';

  @override
  String get shellUndo => 'Annuler';

  @override
  String get shellTabHome => 'Accueil';

  @override
  String get shellTabExplore => 'Explorer';

  @override
  String get shellTabTrending => 'Tendances';

  @override
  String get shellTabLibrary => 'Bibliothèque';

  @override
  String get shellClosePlayer => 'Fermer la lecture';

  @override
  String get themeModeAutomatic => 'Automatique';

  @override
  String get themeModeLight => 'Clair';

  @override
  String get themeModeDark => 'Sombre';

  @override
  String get historyClearTitle => 'Effacer l’historique ?';

  @override
  String get historyClearBody =>
      'Vos écoutes récentes et les positions de reprise seront effacées de cet appareil et de votre compte.';

  @override
  String get historyClear => 'Effacer';

  @override
  String get historyCleared => 'Historique effacé.';

  @override
  String get historyRemove => 'Retirer';

  @override
  String get historyRemoved => 'Retiré de l’historique.';

  @override
  String get historySwipeHint => 'Glisser vers la gauche pour retirer';

  @override
  String historyResumeLabel(String title, String status) {
    return 'Reprendre $title, $status';
  }

  @override
  String get historyContinueTitle => 'Reprendre la lecture';

  @override
  String get seeAllButton => 'Voir tout';

  @override
  String seeAllButtonCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Voir tout, $count éléments',
      one: 'Voir tout, 1 élément',
    );
    return '$_temp0';
  }

  @override
  String get seeAllPreachers => 'Pasteurs à découvrir';

  @override
  String get seeAllChurches => 'Églises à découvrir';

  @override
  String get seeAllFollowed => 'Nouveautés de vos abonnements';

  @override
  String get seeAllSeries => 'Séries & podcasts';

  @override
  String get seeAllShort => 'Courts messages';

  @override
  String get seeAllShortTitle => 'Courts messages (< 10 min)';

  @override
  String get seeAllEmptyDefault => 'Rien pour le moment';

  @override
  String get seeAllEmptyPreachers => 'Aucun pasteur pour le moment';

  @override
  String get seeAllEmptyChurches => 'Aucune église pour le moment';

  @override
  String get seeAllEmptyFollowed =>
      'Suivez des églises ou des serviteurs pour voir leurs nouveaux messages';

  @override
  String get seeAllEmptyShort => 'Aucun message court pour le moment';

  @override
  String get seeAllEmptySeries => 'Aucune série pour le moment';

  @override
  String sheetLoginTitle(String reason) {
    return 'Connectez-vous pour $reason';
  }

  @override
  String get sheetLoginBody =>
      'Avec un compte, vous recevez les nouveaux messages de vos églises, vous téléchargez pour écouter hors ligne et vous pouvez faire des dons.';

  @override
  String get sheetLoginPhoneOnly =>
      'Juste votre numéro : pas de mot de passe à retenir.';

  @override
  String get sheetLoginContinue => 'Continuer avec mon numéro';

  @override
  String get sheetLater => 'Plus tard';

  @override
  String get sheetLocalChurchTitle => 'Votre église locale';

  @override
  String sheetLocalChurchBody(String org, int count) {
    return '$org compte $count églises. Choisissez celle que vous fréquentez : ses messages et annonces passeront en premier.';
  }

  @override
  String sheetAttachedTo(String name) {
    return 'Rattachée à $name';
  }

  @override
  String get teachingLikeReason => 'aimer ce message';

  @override
  String get teachingDownloadReason => 'télécharger ce message';

  @override
  String teachingQuotedTitle(String title) {
    return '« $title »';
  }

  @override
  String get teachingShareListen => 'À écouter sur Eclesify.';

  @override
  String seriesShareUrl(String url) {
    return 'Découvrez cette série sur Eclesify : $url';
  }

  @override
  String teachingShareListenUrl(String url) {
    return 'À écouter sur Eclesify : $url';
  }

  @override
  String get teachingShareTitle => 'Partager ce message';

  @override
  String get teachingCopyLink => 'Copier le lien';

  @override
  String get teachingOtherApps => 'Autres applications…';

  @override
  String get teachingTextCopied => 'Texte copié.';

  @override
  String get teachingLinkCopied => 'Lien copié.';

  @override
  String get teachingAlreadyOffline => 'Déjà disponible hors ligne.';

  @override
  String get teachingWifiOnlyTitle => 'Wi-Fi uniquement';

  @override
  String get teachingWifiOnlyBody =>
      'Les téléchargements se font en Wi-Fi pour préserver vos données mobiles. Connectez-vous à un Wi-Fi, ou changez ce réglage dans Profil.';

  @override
  String get teachingDownloadConfirm => 'Télécharger ce message ?';

  @override
  String teachingDownloadConfirmSize(String size) {
    return 'Télécharger ($size) ?';
  }

  @override
  String teachingDownloadConfirmBody(String title) {
    return '« $title » sera disponible sans connexion.';
  }

  @override
  String get teachingDownload => 'Télécharger';

  @override
  String get teachingDownloading => 'Téléchargement en cours…';

  @override
  String get teachingAvailableOffline => 'Disponible hors ligne.';

  @override
  String get teachingPlay => 'Lire';

  @override
  String get teachingLike => 'J’aime';

  @override
  String get teachingUnlike => 'Je n’aime plus';

  @override
  String get teachingLiked => 'Aimé';

  @override
  String get teachingViewPastor => 'Voir le pasteur';

  @override
  String get teachingViewChurch => 'Voir l’église';

  @override
  String tileListens(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted écoutes',
      one: '$formatted écoute',
    );
    return '$_temp0';
  }

  @override
  String get tileLongPressHint => 'Appui long pour plus d’actions';

  @override
  String get tileMoreActions => 'Plus d’actions';

  @override
  String get tileFeatured => 'À LA UNE';

  @override
  String tileRankSemantics(int rank) {
    return 'N° $rank';
  }

  @override
  String get rankingTrending => 'Tendances';

  @override
  String get rankingMostLiked => 'Plus aimés';

  @override
  String get rankingMostShared => 'Plus partagés';

  @override
  String get rankingRising => 'En progression';

  @override
  String get themeDefaultFaith => 'Foi';

  @override
  String get themeDefaultPrayer => 'Prière';

  @override
  String get themeDefaultFamily => 'Famille & couple';

  @override
  String get themeDefaultHealing => 'Guérison & délivrance';

  @override
  String get themeDefaultFinance => 'Finances & travail';

  @override
  String get themeDefaultYouth => 'Jeunesse';

  @override
  String get themeDefaultWorship => 'Louange & adoration';

  @override
  String get themeDefaultEvangelism => 'Évangélisation';

  @override
  String get themeDefaultHolySpirit => 'Saint-Esprit';

  @override
  String get themeDefaultHope => 'Espérance & consolation';

  @override
  String get themeDefaultWisdom => 'Sagesse';

  @override
  String get themeDefaultChristianLife => 'Vie chrétienne';

  @override
  String get errorPastorNotFound => 'Pasteur introuvable.';

  @override
  String get modelPreacherFallback => 'Prédicateur';

  @override
  String get modelMyAccount => 'Mon compte';

  @override
  String get errorOffline =>
      'Vous semblez hors connexion. Vos messages téléchargés restent disponibles.';

  @override
  String get errorSlow =>
      'La connexion est un peu lente. Réessayez dans un instant.';

  @override
  String get errorServer =>
      'Petit contretemps de notre côté. Réessayez dans un instant.';

  @override
  String get errorMaintenance =>
      'Eclesify fait une courte pause. Réessayez dans un instant.';

  @override
  String get errorGeneric =>
      'Ça n’a pas fonctionné cette fois-ci. Réessayez dans un instant.';

  @override
  String get errorBadRequest =>
      'Certaines informations sont à vérifier. Corrigez-les puis réessayez.';

  @override
  String get errorSession => 'Pour continuer, reconnectez-vous en un instant.';

  @override
  String get errorForbidden => 'Cet espace ne vous est pas encore ouvert.';

  @override
  String get errorNotFound =>
      'Ce message n’est plus disponible, découvrez d’autres prédications.';

  @override
  String get errorConflict => 'C’est déjà fait : rien à changer.';

  @override
  String get errorTooLarge =>
      'Ce fichier est un peu lourd (max 300 Mo). Essayez une version plus légère.';

  @override
  String get errorUnsupported =>
      'Ce format n’est pas pris en charge. Essayez avec un autre fichier.';

  @override
  String get errorRateLimited =>
      'Doucement 🙂 Patientez quelques secondes avant de réessayer.';

  @override
  String get errorPlayback =>
      'La lecture n’a pas pu démarrer. Vérifiez votre connexion et réessayez.';

  @override
  String get errorDownload =>
      'Le téléchargement n’a pas pu aboutir. Réessayez une fois connecté au Wi-Fi ou au réseau mobile.';

  @override
  String get errorCancelled =>
      'Action annulée. Vous pouvez la relancer quand vous voulez.';

  @override
  String get homeGreetingMorning => 'Bonjour';

  @override
  String get homeGreetingAfternoon => 'Bonjour';

  @override
  String get homeGreetingEvening => 'Bonsoir';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String homeGreetingLead(String greeting) {
    return '$greeting,';
  }

  @override
  String get homeSearch => 'Rechercher';

  @override
  String homeVerseSemantics(String reference, String text) {
    return 'Verset du jour, $reference : $text';
  }

  @override
  String get homeVerseHint => 'Lire le verset en entier';

  @override
  String get homeFilterAll => 'Tout';

  @override
  String get homeFilterAudio => 'Audio';

  @override
  String get homeFilterVideo => 'Vidéo';

  @override
  String get homeThemeEmptyTitle => 'Pas encore de message';

  @override
  String get homeThemeEmptyMessage =>
      'Aucun message n’est encore classé dans ce thème.';

  @override
  String get homeFeatured => 'À la une';

  @override
  String homeFeaturedLabel(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'podcast': 'À LA UNE · PODCAST',
      'series': 'À LA UNE · SÉRIE',
      'other': 'À LA UNE',
    });
    return '$_temp0';
  }

  @override
  String get homeTestimonies => 'Ce message a touché des vies';

  @override
  String get homeTestimoniesSubtitle => 'Ce que des fidèles disent avoir reçu';

  @override
  String get homeNewsFollowed => 'Nouveautés de vos abonnements';

  @override
  String get homeNews => 'Nouveautés';

  @override
  String get homeSeries => 'Séries & podcasts';

  @override
  String homeSeriesKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'podcast': 'Podcast',
      'other': 'Série',
    });
    return '$_temp0';
  }

  @override
  String get homeShort => 'Courts messages (< 10 min)';

  @override
  String get homeDiscoverChurches => 'Découvrir une église';

  @override
  String get homeDiscoverChurchesSubtitle =>
      'Une sélection différente chaque jour';

  @override
  String get homeTrending => 'Tendances';

  @override
  String get homeTrendingSubtitle => 'Les plus écoutés cette semaine';

  @override
  String get homeMyProfile => 'Mon profil';

  @override
  String get homeBackToTop => 'Revenir en haut';

  @override
  String get homeFollowTitle => 'Suivez vos églises';

  @override
  String get homeFollowMessage => 'Leurs nouveaux messages apparaîtront ici.';

  @override
  String get homeFollowAction => 'Choisir';

  @override
  String get needsTitle => 'Pour ce que vous vivez';

  @override
  String get needsTabsSemantics => 'Besoins';

  @override
  String get needsLoadError => 'Impossible de charger ces messages.';

  @override
  String get needsEmpty => 'Pas encore de message pour ce besoin.';

  @override
  String get verseTitle => 'Verset du jour';

  @override
  String get verseTitleUpper => 'VERSET DU JOUR';

  @override
  String verseQuoted(String text) {
    return '« $text »';
  }

  @override
  String get verseQuoteOpen => '« ';

  @override
  String get verseQuoteClose => ' »';

  @override
  String verseShareText(String text, String reference, String version) {
    return '« $text » — $reference ($version)';
  }

  @override
  String verseShareSubject(String reference) {
    return 'Verset du jour — $reference';
  }

  @override
  String get verseImageFailed =>
      'L’image n’a pas pu être préparée : le verset est partagé en texte.';

  @override
  String get verseImageShareFailed =>
      'L’image n’a pas pu être partagée : le verset est partagé en texte.';

  @override
  String get verseShareFailed =>
      'Le partage n’a pas pu s’ouvrir. Réessayez ou copiez le verset.';

  @override
  String get verseCopied => 'Verset copié.';

  @override
  String get verseImageToShare => 'Image à partager';

  @override
  String versePreviewSemantics(String format) {
    return 'Aperçu de l’image à partager, format $format';
  }

  @override
  String get versePreviewUnavailable =>
      'Aperçu indisponible.\nLe verset sera partagé en texte.';

  @override
  String get verseFormatChat => 'Discussion';

  @override
  String get verseFormatStatus => 'Statut WhatsApp';

  @override
  String get storeTagline =>
      'Écoutez les prédications de vos églises sur Eclesify';

  @override
  String get storeComingSoon => 'Bientôt sur l’App Store et Google Play';

  @override
  String storeDownloadLine(String url) {
    return 'Téléchargez l’app : $url';
  }

  @override
  String storeMeanwhileLine(String url) {
    return 'En attendant : $url';
  }

  @override
  String storeShareComingSoon(String tagline, String url) {
    return '$tagline — bientôt sur l’App Store et Google Play. En attendant : $url';
  }

  @override
  String storeShareAvailable(String tagline, String links) {
    return '$tagline — téléchargez l’app : $links';
  }

  @override
  String get welcomeSeeAll => 'Voir tout';

  @override
  String get welcomeAllChurches => 'Toutes les églises';

  @override
  String get welcomeDone => 'Terminé';

  @override
  String get welcomeSkip => 'Passer';

  @override
  String get welcomeTitle => 'Quelles églises voulez-vous suivre ?';

  @override
  String get welcomeSubtitle =>
      'Vous recevrez leurs nouveaux messages sur votre accueil. Vous pourrez changer à tout moment.';

  @override
  String get welcomeSearch => 'Rechercher une église';

  @override
  String get welcomeNoResult => 'Aucune église trouvée.';

  @override
  String get welcomeChooseOne => 'Choisissez au moins une église';

  @override
  String welcomeFollowAndContinue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Suivre $count églises et continuer',
      one: 'Suivre 1 église et continuer',
    );
    return '$_temp0';
  }

  @override
  String get themeBackExplore => 'Explorer';

  @override
  String themeStatsMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
      zero: '0 message',
    );
    return '$_temp0';
  }

  @override
  String themeStatsPastors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pasteurs',
      one: '1 pasteur',
      zero: '0 pasteur',
    );
    return '$_temp0';
  }

  @override
  String themeStatsSeries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count séries',
      one: '1 série',
    );
    return '$_temp0';
  }

  @override
  String get themeEmptyMessage =>
      'Les églises n’ont pas encore classé de message dans ce thème.';

  @override
  String get themeFormatSeries => 'Séries & podcasts';

  @override
  String get themeFormatShort => 'Courts messages';

  @override
  String get themeFormatEmpty => 'Aucun message pour le moment';

  @override
  String storeAppStoreLink(String url) {
    return 'App Store : $url';
  }

  @override
  String storePlayStoreLink(String url) {
    return 'Google Play : $url';
  }

  @override
  String get impactReasonConsoledLabel => 'M’a consolé';

  @override
  String get impactReasonStrengthenedLabel => 'M’a fortifié';

  @override
  String get impactReasonFreedLabel => 'M’a libéré';

  @override
  String get impactReasonMovedForwardLabel => 'M’a fait avancer';

  @override
  String get impactReasonAnsweredLabel => 'A répondu à ma question';

  @override
  String get impactReasonConsoledShort => 'Consolé';

  @override
  String get impactReasonStrengthenedShort => 'Fortifié';

  @override
  String get impactReasonFreedShort => 'Libéré';

  @override
  String get impactReasonMovedForwardShort => 'A avancé';

  @override
  String get impactReasonAnsweredShort => 'Réponse trouvée';

  @override
  String impactReasonConsoledCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count consolés',
      one: '$count consolé',
    );
    return '$_temp0';
  }

  @override
  String impactReasonStrengthenedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fortifiés',
      one: '$count fortifié',
    );
    return '$_temp0';
  }

  @override
  String impactReasonFreedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count libérés',
      one: '$count libéré',
    );
    return '$_temp0';
  }

  @override
  String impactReasonMovedForwardCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ont avancé',
      one: '$count a avancé',
    );
    return '$_temp0';
  }

  @override
  String impactReasonAnsweredCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count réponses trouvées',
      one: '$count réponse trouvée',
    );
    return '$_temp0';
  }

  @override
  String get impactProblemMinReasons => 'Choisissez au moins une raison.';

  @override
  String impactProblemMaxReasons(int max) {
    return 'Choisissez $max raisons au plus.';
  }

  @override
  String impactProblemTooShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Encore $count caractères pour partager votre témoignage, ou laissez la zone vide.',
      one:
          'Encore $count caractère pour partager votre témoignage, ou laissez la zone vide.',
    );
    return '$_temp0';
  }

  @override
  String impactProblemTooLong(int max) {
    return '$max caractères au plus.';
  }

  @override
  String get testimonyAnonymousName => 'Un fidèle';

  @override
  String get impactHelpedLabelNone => 'Ce message m’a aidé';

  @override
  String impactHelpedLabelCount(int count, String digits) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ce message m’a aidé, $digits personnes',
      one: 'Ce message m’a aidé, $digits personne',
    );
    return '$_temp0';
  }

  @override
  String impactHelpedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ce message a aidé $count personnes',
      one: 'Ce message a aidé $count personne',
    );
    return '$_temp0';
  }

  @override
  String get testimonyStatusHiddenTitle => 'Mis en retrait';

  @override
  String get testimonyStatusHiddenDetail =>
      'Votre témoignage n’est plus affiché pour le moment. Vous pouvez le reformuler ou le retirer.';

  @override
  String get testimonyStatusApprovedTitle => 'Publié';

  @override
  String get testimonyStatusApprovedDetail =>
      'Votre témoignage est visible sous ce message. Merci de l’avoir partagé.';

  @override
  String get testimonyStatusRejectedTitle => 'Non retenu';

  @override
  String get testimonyStatusRejectedDetail =>
      'L’église ne l’a pas publié cette fois. Vous pouvez le reformuler.';

  @override
  String testimonyStatusRejectedDetailReason(String reason) {
    return 'L’église ne l’a pas publié : $reason Vous pouvez le reformuler.';
  }

  @override
  String get testimonyStatusPendingTitle => 'En relecture';

  @override
  String get testimonyStatusPendingDetail =>
      'L’église relit votre témoignage avant de le publier.';

  @override
  String get impactThanksTestimony =>
      'Merci ! Votre témoignage sera relu par l’église avant d’être publié.';

  @override
  String get impactThanksNoTestimony =>
      'Merci ! Votre retour encourage l’église et ceux qui écouteront ce message.';

  @override
  String get impactMessageLogin =>
      'Connectez-vous pour dire ce que ce message a fait pour vous.';

  @override
  String get impactMessageStaff =>
      'Vous faites partie de l’équipe de cette église : ce sont les fidèles qui disent ici ce que le message a fait pour eux. Merci pour votre service !';

  @override
  String get impactMessageRateLimited =>
      'Vous avez déjà beaucoup partagé aujourd’hui, merci ! Réessayez un peu plus tard.';

  @override
  String get impactMessageReported =>
      'Merci, l’équipe de l’église va regarder ce témoignage.';

  @override
  String get impactMessageRemoved =>
      'C’est retiré. Vous pourrez revenir quand vous voulez.';

  @override
  String get testimonyCharterFallback =>
      'Les témoignages sont là pour encourager. Avant de publier, gardez en tête ces quelques repères :\n• Parlez de ce que le message a fait pour vous, avec vos mots, simplement.\n• Respectez la vie privée : pas de nom, de numéro ni de détail qui permettrait de reconnaître quelqu’un.\n• Pas de publicité, de lien, ni de propos blessants envers qui que ce soit.\n• L’église relit chaque témoignage avant de le publier ; elle peut ne pas le retenir et vous en dira la raison.\n• Vous pouvez publier anonymement : seul « Un fidèle » apparaîtra.\n• Vous gardez la main : modifiez ou retirez votre témoignage à tout moment.';

  @override
  String get testimonyCharterReminder =>
      'Parlez de ce que le message a fait pour vous, sans nom ni détail qui permettrait de reconnaître quelqu’un. L’église relit avant de publier.';

  @override
  String get impactLoginReason => 'dire ce que ce message a fait pour vous';

  @override
  String get impactSheetTitle => 'Qu’est-ce que ce message a fait pour vous ?';

  @override
  String get impactReasonsMax => 'Trois raisons au plus.';

  @override
  String get impactReasonsChoose => 'Choisissez une à trois raisons.';

  @override
  String get impactTestimonyPrompt => 'Racontez en quelques mots (facultatif)';

  @override
  String get impactTestimonyPlaceholder =>
      'Ce que ce message a changé pour vous…';

  @override
  String impactTestimonyMinHint(int min) {
    return 'Au moins $min caractères';
  }

  @override
  String impactTestimonyRangeHint(int min, int max) {
    return 'Entre $min et $max caractères';
  }

  @override
  String impactTestimonyCounterSemantics(int count, int max) {
    return '$count caractères sur $max';
  }

  @override
  String get impactAnonymous => 'Publier anonymement';

  @override
  String get impactAnonymousHint => 'Seul « Un fidèle » apparaîtra.';

  @override
  String get impactReadCharter => 'Lire la charte';

  @override
  String get impactSend => 'Envoyer';

  @override
  String get impactRemoveMine => 'Retirer mon « m’a aidé »';

  @override
  String get impactRemoveConfirmTitle => 'Retirer votre « m’a aidé » ?';

  @override
  String get impactRemoveConfirmMessage =>
      'Votre témoignage sera retiré lui aussi. Vous pourrez revenir quand vous voulez.';

  @override
  String get impactRemove => 'Retirer';

  @override
  String get testimonyCharterTitle => 'Charte des témoignages';

  @override
  String get testimonyReport => 'Signaler';

  @override
  String get testimonyReportLoginReason => 'signaler ce témoignage';

  @override
  String get testimonyReportReasonPrivacy =>
      'Il dévoile la vie privée de quelqu’un';

  @override
  String get testimonyReportReasonHurtful => 'Propos blessants';

  @override
  String get testimonyReportReasonSpam => 'Publicité ou spam';

  @override
  String get testimonyReportReasonOther => 'Autre raison';

  @override
  String get testimonyReportTitle => 'Signaler ce témoignage';

  @override
  String get testimonyReportMessage => 'L’équipe de l’église le relira.';

  @override
  String get impactDidItHelpYou => 'Ce message vous a aidé ?';

  @override
  String get impactHelpedMe => 'Ce message m’a aidé';

  @override
  String get testimoniesTitle => 'Témoignages';

  @override
  String get testimoniesEmpty =>
      'Aucun témoignage publié pour l’instant. Le vôtre pourrait encourager quelqu’un.';

  @override
  String get testimoniesLoadFailed =>
      'Les témoignages n’ont pas pu s’afficher. Tirez vers le bas ou réessayez dans un instant.';

  @override
  String get testimoniesSeeMore => 'Voir plus';

  @override
  String get impactItHelpedYou => 'Ce message vous a aidé';

  @override
  String get impactAddTestimony => 'Ajouter un témoignage';

  @override
  String get impactEdit => 'Modifier';

  @override
  String testimonySemantics(String name, String text) {
    return 'Témoignage de $name : $text';
  }

  @override
  String testimonySemanticsWhen(String name, String when, String text) {
    return 'Témoignage de $name, $when : $text';
  }

  @override
  String testimonyMessageSemantics(String title, String preacher) {
    return 'Message : $title, $preacher';
  }

  @override
  String get testimonyMoreOptions => 'Plus d’options sur ce témoignage';

  @override
  String get impactSeeTestimonies => 'Voir les témoignages';

  @override
  String testimonyQuote(String text) {
    return '« $text »';
  }

  @override
  String get commentsBadgePreacher => 'Pasteur';

  @override
  String get commentsBadgeChurchStaff => 'Équipe de l’église';

  @override
  String get commentsSortTop => 'Top';

  @override
  String get commentsSortRecent => 'Récents';

  @override
  String get commentsReportSpam => 'Spam ou publicité';

  @override
  String get commentsReportAbuse => 'Insulte ou harcèlement';

  @override
  String get commentsReportHate => 'Propos haineux';

  @override
  String get commentsReportOffTopic => 'Hors sujet';

  @override
  String get commentsReportOther => 'Autre raison';

  @override
  String get commentsAuthorFallback => 'Fidèle';

  @override
  String commentsErrorTooLong(int max) {
    return 'Un commentaire compte jusqu’à $max caractères et 2 liens. Ajustez-le puis réessayez.';
  }

  @override
  String get commentsErrorClosed =>
      'Les commentaires ne sont pas ouverts ici, mais vous pouvez toujours écouter et partager ce message.';

  @override
  String get commentsErrorGone => 'Ce commentaire n’est plus disponible.';

  @override
  String get commentsErrorDuplicate =>
      'C’est noté : ce commentaire est déjà publié.';

  @override
  String get commentsErrorRateLimited =>
      'Doucement 🙂 Patientez quelques minutes avant de commenter à nouveau.';

  @override
  String get commentsMe => 'Moi';

  @override
  String get commentsGuest => 'Invité';

  @override
  String get commentsLoginReason => 'commenter';

  @override
  String get commentsPosted => 'Commentaire publié.';

  @override
  String get commentsReplyPosted => 'Réponse publiée.';

  @override
  String get commentsEdited => 'Commentaire modifié.';

  @override
  String get commentsLikeLoginReason => 'aimer ce commentaire';

  @override
  String get commentsDeleteTitle => 'Supprimer ce commentaire ?';

  @override
  String get commentsDeleteMine => 'Il sera retiré pour tout le monde.';

  @override
  String commentsDeleteOther(String name) {
    return 'Le commentaire de $name sera retiré pour tout le monde.';
  }

  @override
  String get commentsDeleted => 'Commentaire supprimé.';

  @override
  String get commentsReportLoginReason => 'signaler un commentaire';

  @override
  String get commentsReportTitle => 'Signaler ce commentaire';

  @override
  String get commentsReportMessage =>
      'Pourquoi ce commentaire pose-t-il problème ? L’équipe de l’église sera prévenue.';

  @override
  String get commentsReported => 'Merci, le commentaire a été signalé.';

  @override
  String get commentsEdit => 'Modifier';

  @override
  String get commentsReport => 'Signaler';

  @override
  String get commentsTitle => 'Commentaires';

  @override
  String get commentsCloseSemantics => 'Fermer les commentaires';

  @override
  String get commentsSoonTitle => 'Commentaires bientôt disponibles';

  @override
  String get commentsSoonMessage => 'Vous pourrez bientôt réagir à ce message.';

  @override
  String get commentsLoadingTitle =>
      'Les commentaires arrivent dans un instant';

  @override
  String get commentsDisabledTitle => 'Les commentaires sont désactivés';

  @override
  String get commentsDisabledMessage =>
      'L’église a désactivé les commentaires pour ce message.';

  @override
  String get commentsEmptyTitle => 'Soyez le premier à commenter';

  @override
  String get commentsEmptyMessage =>
      'Partagez ce que ce message vous a apporté.';

  @override
  String get commentsHideReplies => 'Masquer les réponses';

  @override
  String commentsShowReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Voir $count réponses',
      one: 'Voir 1 réponse',
    );
    return '$_temp0';
  }

  @override
  String get commentsEditing => 'Modification du commentaire';

  @override
  String commentsReplyingTo(String name) {
    return 'Réponse à $name';
  }

  @override
  String get commentsInputGuest => 'Connectez-vous pour commenter';

  @override
  String get commentsInputPlaceholder => 'Ajouter un commentaire…';

  @override
  String get commentsSaveEdit => 'Enregistrer la modification';

  @override
  String get commentsPublish => 'Publier le commentaire';

  @override
  String get commentsDeletedBody => 'Commentaire supprimé';

  @override
  String get commentsEditedTag => 'modifié';

  @override
  String get commentsPinned => 'Épinglé';

  @override
  String get commentsSending => 'Envoi…';

  @override
  String get commentsLess => 'Moins';

  @override
  String get commentsReadMore => 'Lire la suite';

  @override
  String get commentsUnlike => 'Je n’aime plus ce commentaire';

  @override
  String get commentsLike => 'J’aime ce commentaire';

  @override
  String get commentsReply => 'Répondre';

  @override
  String get commentsActions => 'Actions du commentaire';

  @override
  String commentsCountSemantics(int count) {
    return 'Commentaires, $count';
  }

  @override
  String get seedTitle => 'Faire un don';

  @override
  String get seedReceiptAmount => 'Montant';

  @override
  String get seedReceiptRecipient => 'Bénéficiaire';

  @override
  String get seedReceiptFor => 'Pour';

  @override
  String get seedReceiptDate => 'Date';

  @override
  String get seedReceiptReference => 'Référence';

  @override
  String seedReceiptDateTime(String date, String time) {
    return '$date à $time';
  }

  @override
  String get seedSuccessTitle => 'Merci, votre don est reçu';

  @override
  String get seedSuccessBlessing =>
      'Que Dieu vous bénisse. Votre reçu est aussi envoyé par e-mail si votre compte a une adresse.';

  @override
  String get seedShareReceipt => 'Partager le reçu';

  @override
  String get seedResumeListening => 'Reprendre l’écoute';

  @override
  String get seedFailedTitle => 'Votre don n’est pas encore parti';

  @override
  String get seedFailedNoCharge => 'Aucun montant n’a été débité.';

  @override
  String get seedFailedAdvice =>
      'Vérifiez votre solde puis réessayez. Vous pourrez choisir un autre moyen de paiement sur la page FineoPay.';

  @override
  String get seedDuringLive => 'Faire un don pendant ce direct';

  @override
  String get seedForMessage => 'Faire un don pour ce message';

  @override
  String get seedAmount => 'Montant';

  @override
  String get seedSecureNote => 'Paiement sécurisé';

  @override
  String get seedAddWord => 'Ajouter un mot pour le prédicateur';

  @override
  String seedFeeLine(String fee) {
    return '+ $fee de frais de service';
  }

  @override
  String get seedOtherAmount => 'Autre montant';

  @override
  String seedAmountRange(String min, String max) {
    return 'Entre $min et $max.';
  }

  @override
  String get seedMessagePlaceholder =>
      'Un mot pour le prédicateur (facultatif)';

  @override
  String seedSowAmount(String amount) {
    return 'Donner $amount';
  }

  @override
  String get seedLoginReason => 'faire un don';

  @override
  String seedSecureFooter(String church) {
    return 'Paiement sécurisé par FineoPay. Un reçu vous est envoyé.\nVotre don va à : $church.';
  }

  @override
  String get mySeedsTitle => 'Mes dons';

  @override
  String mySeedsTotalMonth(String month) {
    return 'Total donné en $month';
  }

  @override
  String mySeedsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dons',
      one: '1 don',
      zero: '0 don',
    );
    return '$_temp0';
  }

  @override
  String mySeedsChurches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count églises',
      one: '1 église',
      zero: '0 église',
    );
    return '$_temp0';
  }

  @override
  String get mySeedsEmpty =>
      'Aucun don ce mois-ci. Vos dons du mois et leurs reçus apparaîtront ici.';

  @override
  String get mySeedsReceived => 'Reçu';

  @override
  String get mySeedsFailed => 'Non aboutie';

  @override
  String get mySeedsDemo =>
      'Vos reçus sont aussi envoyés par e-mail si votre compte a une adresse e-mail.';

  @override
  String get playerHeaderNowPlaying => 'EN LECTURE';

  @override
  String get playerHeaderPodcast => 'PODCAST';

  @override
  String get playerHeaderSeries => 'SÉRIE';

  @override
  String get playerCollapse => 'Réduire le lecteur';

  @override
  String get playerStop => 'Fermer la lecture';

  @override
  String get playerPreviousEpisode => 'Épisode précédent';

  @override
  String get playerNextEpisode => 'Épisode suivant';

  @override
  String playerSkipBack(int seconds) {
    return 'Reculer de $seconds secondes';
  }

  @override
  String playerSkipForward(int seconds) {
    return 'Avancer de $seconds secondes';
  }

  @override
  String get playerPause => 'Pause';

  @override
  String get playerPlay => 'Lecture';

  @override
  String get playerReplay => 'Revoir';

  @override
  String get playerSpeedShort => 'Vitesse';

  @override
  String playerSpeedSemantics(String speed) {
    return 'Vitesse de lecture : $speed';
  }

  @override
  String playerSpeedValueSemantics(String speed) {
    return 'Vitesse $speed';
  }

  @override
  String get playerSleepEndShort => 'Fin épisode';

  @override
  String playerSleepSemantics(String state) {
    return 'Minuteur de sommeil : $state';
  }

  @override
  String get playerSleepOffSemantics => 'Minuteur de sommeil : désactivé';

  @override
  String get playerSleepShort => 'Minuteur';

  @override
  String get playerLoopShort => 'Boucle';

  @override
  String get playerLoopOnSemantics => 'Lecture en boucle : activée';

  @override
  String get playerLoopOffSemantics => 'Lecture en boucle : désactivée';

  @override
  String get playerUpNextShort => 'À suivre';

  @override
  String get playerQueue => 'File d’attente';

  @override
  String get playerMoreShort => 'Plus';

  @override
  String get playerMoreOptions => 'Plus d’options';

  @override
  String get playerSow => 'Faire un don';

  @override
  String get playerSowHint => 'Ce message m’a touché : faire un don';

  @override
  String get playerUnlike => 'Je n’aime plus';

  @override
  String get playerLike => 'J’aime';

  @override
  String get playerLikeOne => 'mention J’aime';

  @override
  String get playerLikeMany => 'mentions J’aime';

  @override
  String playerFollowReason(String name) {
    return 'suivre $name';
  }

  @override
  String get playerShareOne => 'partage';

  @override
  String get playerShareMany => 'partages';

  @override
  String get playerAvailableOffline => 'Disponible hors ligne';

  @override
  String get playerDownload => 'Télécharger';

  @override
  String playerDownloadWithSize(String size) {
    return 'Télécharger, $size';
  }

  @override
  String get playerDownloadOne => 'téléchargement';

  @override
  String get playerDownloadMany => 'téléchargements';

  @override
  String get playerDownloadedOffline => 'Téléchargé, disponible hors ligne';

  @override
  String playerViewMinistry(String name) {
    return '$name, voir le ministère';
  }

  @override
  String playerViewPastor(String name) {
    return '$name, voir le pasteur';
  }

  @override
  String get playerReadLess => 'Moins';

  @override
  String get playerReadMore => 'Plus';

  @override
  String get playerUnavailable => 'Ce message n’est plus disponible.';

  @override
  String playerEpisodeNumber(int number) {
    return 'Épisode $number';
  }

  @override
  String get playerVideo => 'Vidéo';

  @override
  String get playerAudio => 'Audio';

  @override
  String get playerCurrent => 'En cours';

  @override
  String playerCurrentMeta(String meta) {
    return 'En cours · $meta';
  }

  @override
  String get playbackSpeedTitle => 'Vitesse de lecture';

  @override
  String get playbackSpeedSubtitle => 'Mémorisée pour l’audio et la vidéo';

  @override
  String get playbackSpeedSlower => 'Plus lent';

  @override
  String get playbackSpeedFaster => 'Plus rapide';

  @override
  String get playbackSpeedNormal => 'Normale';

  @override
  String get playbackSkipTitle => 'Durée des sauts';

  @override
  String get playbackSkipSubtitle =>
      'Boutons du lecteur et double-touche sur la vidéo';

  @override
  String get playbackSkipBackBy => 'Reculer de';

  @override
  String get playbackSkipForwardBy => 'Avancer de';

  @override
  String get sleepTimerTitle => 'Minuteur de sommeil';

  @override
  String get sleepStopEndOfEpisode => 'Arrêt à la fin de l’épisode';

  @override
  String sleepStopEndOfEpisodeIn(String time) {
    return 'Arrêt à la fin de l’épisode, dans $time';
  }

  @override
  String sleepStopIn(String time) {
    return 'Arrêt dans $time';
  }

  @override
  String get sleepHint => 'La lecture se mettra en pause toute seule.';

  @override
  String sleepMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get sleepEndOfEpisode => 'Fin de l’épisode';

  @override
  String get sleepTurnOff => 'Désactiver le minuteur';

  @override
  String get sleepOff => 'Désactivé';

  @override
  String get playbackAutoplay => 'Lecture automatique';

  @override
  String get playbackAutoplayDetail => 'Enchaîne l’épisode suivant de la série';

  @override
  String get playbackQueueNoSeries =>
      'Ce message ne fait pas partie d’une série : rien à enchaîner.';

  @override
  String get playbackQueueOffline =>
      'Les épisodes s’afficheront dès le retour de la connexion.';

  @override
  String get playbackSettingsTitle => 'Réglages de lecture';

  @override
  String get playbackQuality => 'Qualité';

  @override
  String get playbackLoop => 'Lecture en boucle';

  @override
  String get playbackLoopDetail => 'Reprend le message au début à la fin';

  @override
  String get playbackCloseVideo => 'Fermer la vidéo';

  @override
  String get playbackStop => 'Arrêter la lecture';

  @override
  String playbackLabelValue(String label, String value) {
    return '$label : $value';
  }

  @override
  String get playbackQualityTitle => 'Qualité de la vidéo';

  @override
  String get playbackQualityMessage =>
      'Les prédications sont diffusées en 480p, une qualité adaptée aux données mobiles. Aucune autre qualité n’est proposée pour l’instant.';

  @override
  String get playbackTestimonies => 'Témoignages';

  @override
  String playbackHelpedCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted aidés',
      one: '$formatted aidé',
    );
    return '$_temp0';
  }

  @override
  String get playbackRemoveFromPhone => 'Retirer du téléphone';

  @override
  String get playbackOffline => 'Hors ligne';

  @override
  String get playbackViewMinistry => 'Voir le ministère';

  @override
  String get playbackViewSeries => 'Voir la série';

  @override
  String get playbackRemovedFromPhone => 'Retiré du téléphone.';

  @override
  String videoListens(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted écoutes',
      one: '$formatted écoute',
    );
    return '$_temp0';
  }

  @override
  String get videoDescription => 'Description';

  @override
  String get videoNoDescription => 'Aucune description.';

  @override
  String videoPosterOf(String title) {
    return 'Affiche de « $title »';
  }

  @override
  String get videoSettings => 'Réglages';

  @override
  String get videoExitFullscreen => 'Quitter le plein écran';

  @override
  String get videoFullscreen => 'Plein écran';

  @override
  String get videoUnlockOrientation => 'Déverrouiller l’orientation';

  @override
  String get videoLockOrientation => 'Verrouiller l’orientation';

  @override
  String get videoPosition => 'Position de lecture';

  @override
  String videoPositionValue(String position, String duration) {
    return '$position sur $duration';
  }

  @override
  String get videoAudioOnlyOnBack => 'Audio seul activé : revenir à la vidéo';

  @override
  String get videoPip => 'Image dans l\'image';

  @override
  String get videoPipActive => 'Vidéo en image dans l\'image';

  @override
  String get videoListenAudioOnly => 'Écouter en audio seul';

  @override
  String get videoNoAudioTrack => 'Cette vidéo n’a pas de son à écouter seul.';

  @override
  String get videoSleepTimer => 'Minuteur de sommeil';

  @override
  String get videoAudioOnly => 'Audio seul';

  @override
  String get videoAudioOnlyHint =>
      'Vidéo coupée pour économiser vos données. L’écoute continue écran verrouillé.';

  @override
  String get videoUpNext => 'À suivre';

  @override
  String videoSeriesEpisodes(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$title · $count épisodes',
      one: '$title · 1 épisode',
    );
    return '$_temp0';
  }

  @override
  String get videoAutoplayShort => 'Lecture auto';

  @override
  String get videoOrientationLocked => 'Orientation verrouillée.';

  @override
  String get videoOrientationFollows =>
      'L’image suit la rotation du téléphone.';

  @override
  String get historyCompleted => 'Terminé';

  @override
  String get historyLessThanMinuteLeft => 'Il reste moins d’une minute';

  @override
  String historyTimeLeft(String duration) {
    return 'Il reste $duration';
  }

  @override
  String historyResumeAt(String time) {
    return 'Reprendre à $time';
  }

  @override
  String historyHoursMinutes(int hours, String minutes) {
    return '$hours h $minutes min';
  }

  @override
  String historyMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String playbackResumedAt(String time) {
    return 'Reprise à $time';
  }

  @override
  String playbackShareText(String title) {
    return '« $title »';
  }

  @override
  String playbackShareTextBy(String title, String by) {
    return '« $title » — $by';
  }

  @override
  String get prayerTitle => 'Demander la prière';

  @override
  String get prayerFormLead =>
      'Confiez ce que vous portez. Une personne de l’église priera pour vous.';

  @override
  String prayerFormTrust(String who) {
    return 'Votre demande n’est vue que par $who. Elle n’est jamais publiée sans votre accord.';
  }

  @override
  String get prayerWhoPastor => 'le pasteur et les administrateurs de l’église';

  @override
  String get prayerWhoTeam =>
      'le pasteur, les administrateurs et l’équipe de prière de l’église';

  @override
  String get prayerChurch => 'Église destinataire';

  @override
  String get prayerNoChurch =>
      'Suivez une église pour lui adresser une demande de prière.';

  @override
  String get prayerFindChurch => 'Trouver une église';

  @override
  String get prayerSubject => 'Sujet';

  @override
  String get prayerOther => 'Autre';

  @override
  String get prayerText => 'Votre demande';

  @override
  String get prayerTextPlaceholder =>
      'Écrivez simplement ce que vous souhaitez confier…';

  @override
  String prayerCounter(int count, int max) {
    return '$count / $max';
  }

  @override
  String prayerCounterSemantics(int count, int max) {
    return '$count caractères sur $max';
  }

  @override
  String get prayerVisibility => 'Qui peut la lire ?';

  @override
  String get prayerPastorOnly => 'Le pasteur et les administrateurs';

  @override
  String get prayerPastorOnlyHint => 'Le plus confidentiel.';

  @override
  String get prayerTeam => 'L’équipe de prière aussi';

  @override
  String get prayerTeamHint =>
      'Le pasteur, les administrateurs et l’équipe de prière.';

  @override
  String get prayerAnonymous => 'Rester anonyme';

  @override
  String get prayerAnonymousHint =>
      'L’église verra « Un fidèle », sans votre nom, votre numéro ni votre photo.';

  @override
  String get prayerContactMe => 'Recontactez-moi';

  @override
  String get prayerContactMeHint =>
      'L’église ne voit votre numéro que si vous l’activez.';

  @override
  String get prayerContactMeOff => 'Indisponible en mode anonyme.';

  @override
  String get prayerChannel => 'Comment ?';

  @override
  String get prayerCall => 'Par appel';

  @override
  String get prayerWhatsapp => 'Par WhatsApp';

  @override
  String get prayerShareOnWall => 'Partager aussi sur le mur de prière';

  @override
  String get prayerShareOnWallHint =>
      'Version courte et publique, affichée tout de suite sur le mur.';

  @override
  String get prayerWallText => 'Version publique';

  @override
  String prayerWallTextHint(int max) {
    return 'Seul ce texte sera publié. Modifiez-le librement ($max caractères au plus).';
  }

  @override
  String get prayerWallAnonymous =>
      'Afficher « Anonyme » à la place de mon prénom';

  @override
  String get prayerSubmit => 'Envoyer ma demande';

  @override
  String get prayerSignInTitle => 'Connectez-vous pour envoyer une demande';

  @override
  String get prayerSignInText =>
      'Un compte protège votre demande. Le mur de prière reste lisible sans compte.';

  @override
  String get prayerSignIn => 'Se connecter';

  @override
  String get prayerErrChurchRequired =>
      'Choisissez l’église qui recevra votre demande.';

  @override
  String get prayerErrTextRequired =>
      'Écrivez votre demande de prière (3 caractères au moins).';

  @override
  String get prayerErrWallRequired =>
      'Ajoutez la version publique de votre demande.';

  @override
  String get prayerErrDailyLimit =>
      'Vous avez déjà envoyé 3 demandes aujourd’hui. Vous pourrez en envoyer une nouvelle demain.';

  @override
  String get prayerSentTitle => 'Votre demande a été envoyée';

  @override
  String prayerSentText(String church) {
    return '$church l’a reçue. Vous pourrez suivre ce qui en est fait dans « Mes demandes de prière ».';
  }

  @override
  String get prayerSentWallPending =>
      'Votre version publique apparaîtra sur le mur après vérification par l’église.';

  @override
  String get prayerSentMine => 'Mes demandes de prière';

  @override
  String get prayerSentDone => 'Terminé';

  @override
  String get prayerDistressTitle => 'Vous n’êtes pas seul(e)';

  @override
  String get prayerDistressText =>
      'Ce que vous traversez compte, et vous méritez d’être soutenu(e). Si vous pensez à vous faire du mal, parlez-en maintenant à une personne de confiance.';

  @override
  String get prayerDistressLines => 'Vous pouvez aussi appeler :';

  @override
  String get prayerDistressNone =>
      'Si vous êtes en danger, appelez dès maintenant les urgences de votre pays ou une personne de confiance.';

  @override
  String prayerDistressCall(String label, String phone) {
    return 'Appeler $label : $phone';
  }

  @override
  String get prayerMineTitle => 'Mes demandes de prière';

  @override
  String get prayerMineLead =>
      'Suivez ce que l’église fait de vos demandes. Vous pouvez les supprimer à tout moment.';

  @override
  String get prayerMineGuestTitle =>
      'Connectez-vous pour retrouver vos demandes';

  @override
  String get prayerMineNew => 'Nouvelle demande';

  @override
  String get prayerMineEmpty => 'Aucune demande pour le moment';

  @override
  String get prayerMineEmptyText =>
      'Quand vous confierez une prière, vous la retrouverez ici.';

  @override
  String get prayerStatusReceived => 'Reçue';

  @override
  String get prayerStatusPrayed => 'L’église a prié';

  @override
  String get prayerStatusAnswered => 'Exaucée';

  @override
  String get prayerStatusClosed => 'Close';

  @override
  String prayerPrayedTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Portée en prière $count fois',
      one: 'Portée en prière 1 fois',
      zero: 'Pas encore portée en prière',
    );
    return '$_temp0';
  }

  @override
  String prayerLastPrayed(String date) {
    return 'Dernière prière : $date';
  }

  @override
  String get prayerMarkAnswered => 'Marquer comme exaucée';

  @override
  String get prayerCloseRequest => 'Clore';

  @override
  String get prayerDelete => 'Supprimer';

  @override
  String get prayerConfirmDeleteTitle => 'Supprimer cette demande ?';

  @override
  String get prayerConfirmDelete =>
      'Supprimer définitivement cette demande ? Elle sera effacée pour toujours.';

  @override
  String get prayerConfirmYes => 'Oui, supprimer';

  @override
  String get prayerDeleted => 'Demande supprimée.';

  @override
  String get prayerAnsweredThanks =>
      'Quelle joie ! Demande marquée comme exaucée.';

  @override
  String get prayerClosedDone => 'Demande close.';

  @override
  String get prayerAnonymousName => 'Anonyme';

  @override
  String prayerContactLine(String channel) {
    return 'Recontactez-moi : $channel';
  }

  @override
  String get prayerChannelCall => 'appel';

  @override
  String get prayerChannelWhatsapp => 'WhatsApp';

  @override
  String get prayerVisibilityPastor => 'Pasteur et administrateurs';

  @override
  String get prayerVisibilityTeam => 'Équipe de prière';

  @override
  String prayerWallLine(String status) {
    return 'Mur de prière : $status';
  }

  @override
  String get prayerPostPending => 'en attente de validation';

  @override
  String get prayerPostApproved => 'publiée';

  @override
  String get prayerPostRejected => 'refusée';

  @override
  String get prayerPostHidden => 'masquée';

  @override
  String prayerReason(String reason) {
    return 'Motif : $reason';
  }

  @override
  String get prayerRetention =>
      'Les demandes terminées sont supprimées automatiquement 6 mois après leur dernière activité.';

  @override
  String get prayerMineLoadError => 'Vos demandes n’ont pas pu se charger.';

  @override
  String get prayerRemoveFromWall => 'Retirer du mur';

  @override
  String get prayerDetailTitle => 'Ma demande';

  @override
  String get prayerYourRequest => 'Votre demande';

  @override
  String get prayerWallTitle => 'Mur de prière';

  @override
  String get prayerWallLead =>
      'Des fidèles confient leurs prières. Priez avec eux.';

  @override
  String get prayerWallEmpty => 'Le mur est calme pour le moment';

  @override
  String get prayerWallEmptyText => 'Les prières partagées apparaîtront ici.';

  @override
  String get prayerPray => 'Je prie 🙏';

  @override
  String get prayerPraySemantics => 'Je prie pour cette demande';

  @override
  String get prayerPrayedSemantics => 'Vous priez pour cette demande';

  @override
  String prayerPrayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes prient',
      one: '1 personne prie',
      zero: 'Soyez le premier à prier',
    );
    return '$_temp0';
  }

  @override
  String get prayerLoginPray => 'prier avec eux';

  @override
  String get prayerLoginReport => 'signaler une publication';

  @override
  String get prayerLoginRequest => 'envoyer une demande de prière';

  @override
  String get prayerReport => 'Signaler';

  @override
  String get prayerReportConfirmTitle => 'Signaler cette publication ?';

  @override
  String get prayerReportConfirmBody =>
      'Elle sera examinée par l’équipe. Merci de veiller sur la communauté.';

  @override
  String get prayerReported => 'Merci, votre signalement a bien été reçu.';

  @override
  String prayerMoreActions(String who) {
    return 'Actions pour la publication de $who';
  }

  @override
  String get prayerOwn => 'Votre publication';

  @override
  String get prayerOwnPray => 'Les autres fidèles peuvent prier pour vous.';

  @override
  String get prayerRemove => 'Retirer';

  @override
  String get prayerRemoveConfirmTitle => 'Retirer cette publication ?';

  @override
  String get prayerRemoveConfirmBody =>
      'Elle disparaîtra du mur. Votre demande privée n’est pas supprimée.';

  @override
  String get prayerRemoved => 'Publication retirée.';

  @override
  String get prayerWallLoadError =>
      'Le mur n’a pas pu se charger. Réessayez dans un instant.';

  @override
  String get prayerThanks => 'Merci de prier.';

  @override
  String get prayerFilterAll => 'Tout le mur';

  @override
  String get prayerFilterMyChurch => 'Mon église';

  @override
  String get prayerFilterMine => 'Mes publications';

  @override
  String get prayerFilterSemantics => 'Filtrer le mur de prière';

  @override
  String prayerForChurch(String church) {
    return 'Pour $church';
  }

  @override
  String get prayerMineEmptyPosts => 'Aucune publication';

  @override
  String get prayerMineEmptyPostsText =>
      'Vos prières partagées sur le mur apparaîtront ici.';

  @override
  String get prayerHomeEntryAction => 'Demander la prière';

  @override
  String get prayerHomeKicker => 'Prière';

  @override
  String get prayerHomeTitle => 'Vous n’êtes pas seul.';

  @override
  String get prayerHomeLead =>
      'Confiez votre intention : votre église et des intercesseurs prient pour vous.';

  @override
  String prayerHomeIntercessors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercesseurs prient pour les fidèles',
      one: '1 intercesseur prie pour les fidèles',
    );
    return '$_temp0';
  }

  @override
  String get prayerHomeTabPrayer => 'Prière';

  @override
  String get prayerHomeAnswered => 'Prières exaucées';

  @override
  String get prayerHomeAnsweredBadge => 'Prière exaucée';

  @override
  String prayerHomeCarriedBy(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'portée par $count intercesseurs',
      one: 'portée par 1 intercesseur',
    );
    return '$_temp0';
  }

  @override
  String prayerHomeTestimonySemantics(String name, String text) {
    return 'Prière exaucée. Témoignage de $name : $text';
  }

  @override
  String get prayerHomeWallLink => 'Prier pour les autres sur le mur de prière';

  @override
  String get prayerHomeAnsweredEmpty =>
      'Les premiers témoignages des fidèles apparaîtront ici.';

  @override
  String get prayerHomeTestifyTitle => 'Votre prière a été exaucée ?';

  @override
  String get prayerHomeTestifyText =>
      'Racontez ce que Dieu a fait : votre témoignage encouragera d’autres fidèles.';

  @override
  String get prayerHomeTestifyAction => 'Témoigner';

  @override
  String prayerHomeQuote(String text) {
    return '« $text »';
  }

  @override
  String get answeredTestimoniesLead =>
      'Les témoignages des fidèles dont la prière a été exaucée.';

  @override
  String get testimonyCityLabel => 'Votre ville (facultatif)';

  @override
  String get testimonyCityHint => 'Ex. : Abidjan';

  @override
  String get testimonyCityHelp =>
      'Affichée sous votre témoignage s’il est publié.';

  @override
  String get prayerFollowKicker => 'Votre demande de prière';

  @override
  String get prayerFollowReceived => 'Votre demande est bien reçue';

  @override
  String get prayerFollowReceivedInter =>
      'Des intercesseurs vont la porter dans la prière.';

  @override
  String get prayerFollowReceivedChurch => 'Votre église va prier pour vous.';

  @override
  String get prayerFollowChurch => 'Votre église a prié pour vous';

  @override
  String prayerFollowInter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercesseurs ont prié pour vous',
      one: '1 intercesseur a prié pour vous',
    );
    return '$_temp0';
  }

  @override
  String prayerFollowChurchAndInter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Votre église et $count intercesseurs ont prié pour vous',
      one: 'Votre église et 1 intercesseur ont prié pour vous',
    );
    return '$_temp0';
  }

  @override
  String prayerFollowCommitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercesseurs se sont engagés à prier pour vous',
      one: '1 intercesseur s’est engagé à prier pour vous',
    );
    return '$_temp0';
  }

  @override
  String prayerFollowSent(String ago, String to) {
    return 'envoyée $ago $to';
  }

  @override
  String prayerFollowLast(String ago) {
    return 'Dernière prière $ago';
  }

  @override
  String get prayerFollowSee => 'Voir le journal';

  @override
  String get prayerFollowNew => 'Nouvelle demande';

  @override
  String prayerFollowNeed(String need) {
    return '« $need »';
  }

  @override
  String get prayerFollowToChurch => 'à votre église';

  @override
  String get prayerFollowToInter => 'aux intercesseurs';

  @override
  String get prayerFollowToBoth => 'à votre église et aux intercesseurs';

  @override
  String get prayerTestifyHomeAction =>
      'Votre prière a été exaucée ? Témoignez';

  @override
  String prayerFollowMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count autres demandes en cours',
      one: '+ 1 autre demande en cours',
    );
    return '$_temp0';
  }

  @override
  String get prayerTestifyAction => 'Témoigner';

  @override
  String get prayerTestifyPickTitle =>
      'De quelle prière voulez-vous témoigner ?';

  @override
  String get prayerTestifyPickLead =>
      'Choisissez la demande que Dieu a exaucée. Vous seul voyez cette liste.';

  @override
  String get prayerTestifyEmptyTitle => 'Aucune demande pour l’instant';

  @override
  String get prayerTestifyEmptyText =>
      'On témoigne d’une prière exaucée. Confiez d’abord votre intention : votre église et des intercesseurs prieront pour vous.';

  @override
  String get prayerTestifySeeAll => 'Voir toutes mes demandes';

  @override
  String get prayerTestifyLoadFailed => 'Vos demandes n’ont pas pu s’afficher.';

  @override
  String get prayerTestifyMarksAnswered =>
      'Votre demande sera aussi marquée comme exaucée.';

  @override
  String get prayerTestifySubmit => 'Envoyer mon témoignage';

  @override
  String get prayerTestifyThanks => 'Merci pour votre témoignage !';

  @override
  String get prayerTestifyLoginReason => 'témoigner d’une prière exaucée';

  @override
  String get prayerTestifyProfile => 'Témoigner d’une prière exaucée';

  @override
  String get prayerTestifyAnsweredTag => 'Exaucée';

  @override
  String get prayerTestifyOpenTag => 'En cours';

  @override
  String get prayerProfileMine => 'Mes demandes de prière';

  @override
  String get prayerProfileWall => 'Mur de prière';

  @override
  String get prayerExploreHeader => 'Prière';

  @override
  String get prayerWallRowSubtitle => 'Priez avec d’autres fidèles';

  @override
  String get prayerAskRowSubtitle => 'Confiez une intention à votre église';

  @override
  String get prayerChannelName => 'Prière';

  @override
  String get prayerChannelDescription => 'Quand votre église a prié pour vous';

  @override
  String prayerNotificationTitle(String church) {
    return '$church a prié pour vous 🙏';
  }

  @override
  String get prayerNotificationBody => 'Touchez pour voir votre demande.';

  @override
  String get prayerInAppNoticeView => 'Voir';

  @override
  String get prayerClose => 'Fermer';

  @override
  String get prayerNotificationTitleNoName =>
      'Votre église a prié pour vous 🙏';

  @override
  String get profileBlurAuto => 'Affichage : automatique';

  @override
  String get profileBlurLight => 'Mode léger activé (sans flou)';

  @override
  String get profileBlurFull => 'Flou toujours actif';

  @override
  String get testifyAction => 'Témoigner';

  @override
  String get testifyActionLabel => 'Témoigner : ce message vous a parlé';

  @override
  String get testifyPromptTitle => 'Ce message vous a parlé ? 🙏';

  @override
  String get testifyPromptBody =>
      'Racontez en quelques mots ce qu’il a changé pour vous : cela encourage d’autres fidèles.';

  @override
  String get testifyPromptLater => 'Plus tard';

  @override
  String get testifyPromptRegion => 'Invitation à témoigner';

  @override
  String get testifyFormatGroup => 'Comment voulez-vous témoigner ?';

  @override
  String get testifyFormatText => 'Écrire';

  @override
  String get testifyFormatVoice => 'Note vocale';

  @override
  String get testifyFormatVideo => 'Vidéo';

  @override
  String get testifyChecking => 'Vérification de votre écoute…';

  @override
  String testifyLockedTitle(int percent) {
    return 'Encore $percent % à écouter pour témoigner';
  }

  @override
  String testifyLockedBody(int listened) {
    return 'Pour que chaque témoignage soit sincère, il faut avoir écouté au moins 80 % du message. Vous en avez écouté $listened %. Votre « m’a aidé » reste possible dès maintenant.';
  }

  @override
  String get testifyLockedStaff =>
      'Comme vous faites partie de l’équipe de cette église, vous ne pouvez pas publier de témoignage sur ses messages. Votre « m’a aidé » reste possible.';

  @override
  String get testifyAttendedLink => 'J’étais présent(e) au culte';

  @override
  String get testifyAttendedNote =>
      'Vous étiez présent(e) au culte : votre témoignage est débloqué. L’église le verra en le relisant, avant toute publication.';

  @override
  String get testifyAttendedUndo => 'Annuler';

  @override
  String testifyAttendedMeter(int listened) {
    return 'Part du message écoutée : $listened %';
  }

  @override
  String testifySeriesMention(String title) {
    return 'Votre témoignage sera rattaché à la série, avec l’épisode « $title ».';
  }

  @override
  String get testifySeriesLocked =>
      'Écoutez un épisode de la série jusqu’à 80 % pour pouvoir témoigner.';

  @override
  String get testifyLimitVoice => 'Note vocale de 2 minutes au maximum.';

  @override
  String get testifyLimitVideo =>
      'Vidéo verticale de 90 secondes au maximum : tenez votre téléphone debout.';

  @override
  String get testifyRecord => 'Enregistrer';

  @override
  String get testifyRecStarting => 'Ouverture du micro ou de la caméra…';

  @override
  String get testifyRecStop => 'Terminer';

  @override
  String testifyRecTooShort(int min) {
    return 'C’est un peu court : enregistrez au moins $min secondes.';
  }

  @override
  String get testifyRecDenied =>
      'Nous n’avons pas accès au micro ou à la caméra. Autorisez-le dans les réglages du téléphone, puis réessayez.';

  @override
  String get testifyRecUnsupported =>
      'Ce téléphone ne permet pas d’enregistrer ici. Écrivez plutôt votre témoignage.';

  @override
  String get testifyRecFailed =>
      'L’enregistrement n’a pas abouti. Réessayez dans un instant.';

  @override
  String get testifyRecTimeUp =>
      'Durée maximale atteinte : l’enregistrement s’est arrêté.';

  @override
  String get testifyRecording => 'Enregistrement en cours';

  @override
  String get testifyLivePreview => 'Aperçu de la caméra';

  @override
  String get testifySwitchCamera => 'Changer de caméra';

  @override
  String get testifyReviewVoice =>
      'Réécoutez votre note vocale avant de l’envoyer.';

  @override
  String get testifyReviewVideo => 'Regardez votre vidéo avant de l’envoyer.';

  @override
  String get testifyRetake => 'Recommencer';

  @override
  String get testifyPlay => 'Lire';

  @override
  String get testifyPause => 'Pause';

  @override
  String get testifyConsentVoice =>
      'Ma voix pourra être entendue par les fidèles si l’église publie mon témoignage.';

  @override
  String get testifyConsentVideo =>
      'Mon visage pourra être vu par les fidèles si l’église publie mon témoignage.';

  @override
  String get testifyNoAnonymous =>
      'Pas d’anonymat pour la note vocale ni la vidéo : on vous reconnaîtrait. L’écrit reste possible en anonyme.';

  @override
  String get testifyProblemNoMedia =>
      'Enregistrez d’abord votre note vocale ou votre vidéo.';

  @override
  String get testifyProblemConsent =>
      'Cochez la case pour accepter que votre voix ou votre visage soit montré.';

  @override
  String get testifyTooLarge =>
      'Cet enregistrement est trop lourd pour être envoyé. Recommencez avec un enregistrement plus court.';

  @override
  String testifyUploading(int percent) {
    return 'Envoi de votre enregistrement… $percent %';
  }

  @override
  String get testifyUploadFailed =>
      'L’envoi n’a pas abouti, peut-être à cause du réseau. Votre enregistrement est gardé : réessayez sans le refaire.';

  @override
  String get testifyRetry => 'Réessayer l’envoi';

  @override
  String get testifyKeptVoice =>
      'Votre note vocale est enregistrée. Enregistrez-en une autre pour la remplacer.';

  @override
  String get testifyKeptVideo =>
      'Votre vidéo est enregistrée. Enregistrez-en une autre pour la remplacer.';

  @override
  String get testifyThanksMedia =>
      'Merci ! Votre enregistrement sera relu par l’église avant d’être publié.';

  @override
  String get testifyOfferLogin =>
      'Connectez-vous pour dire ce que ce message a fait pour vous.';

  @override
  String testifyDuration(String elapsed, String total) {
    return '$elapsed sur $total';
  }

  @override
  String testimonyVoiceSemantics(String name, String duration) {
    return 'Note vocale de $name, $duration';
  }

  @override
  String testimonyVideoSemantics(String name, String duration) {
    return 'Témoignage vidéo de $name, $duration. Ouvrir en plein écran';
  }

  @override
  String get testimonyVoiceLabel => 'Note vocale';

  @override
  String get testimonyVideoLabel => 'Vidéo';

  @override
  String get testimonyVideoOpen => 'Voir la vidéo';

  @override
  String get testimonyVideoClose => 'Fermer la vidéo';

  @override
  String get testimonyVideoFailed =>
      'La vidéo ne peut pas être lue pour le moment.';

  @override
  String get testimonyVoiceFailed =>
      'La note vocale ne peut pas être lue pour le moment.';

  @override
  String testimonyFromSeries(String title) {
    return 'Série « $title »';
  }

  @override
  String get seedMethodsAtCheckout =>
      'Vous choisirez Orange Money, MTN MoMo, Moov, Wave ou votre carte sur la page de paiement sécurisée.';

  @override
  String get seedPaymentUnavailable =>
      'Le paiement n’est pas disponible pour le moment. Réessayez dans un instant.';

  @override
  String get seedStepPageOpened => 'Page de paiement ouverte';

  @override
  String get seedStepPayOnPage => 'Payez sur la page FineoPay';

  @override
  String get seedStepReceipt => 'Reçu dans Mes dons';

  @override
  String get seedPayTitle => 'Terminez votre paiement';

  @override
  String get seedPayRequestBefore => 'Payez ';

  @override
  String seedPayRequestAfter(String church) {
    return ' à $church sur la page sécurisée de FineoPay, puis revenez ici.';
  }

  @override
  String get seedWaitingConfirmation =>
      'En attente de la confirmation du paiement…';

  @override
  String get seedStillWaitingTitle => 'Toujours en attente';

  @override
  String get seedStillWaitingText =>
      'FineoPay n’a pas encore confirmé. Si vous avez payé, votre reçu arrivera dans Mes dons.';

  @override
  String get seedCheckAgain => 'Vérifier maintenant';

  @override
  String get seedReopenPayment => 'Rouvrir la page de paiement';

  @override
  String get seedReceiptNumber => 'Reçu n°';

  @override
  String get seedFailedReason => 'Le paiement n’a pas abouti. ';

  @override
  String get seedExpiredReason => 'La demande a expiré. ';

  @override
  String seedShareReceiptText(
    String number,
    String amount,
    String church,
    String date,
  ) {
    return 'Reçu Eclesify $number : $amount pour $church ($date).';
  }

  @override
  String get pushChannelName => 'Annonces';

  @override
  String get pushChannelDescription =>
      'Nouveautés, annonces et invitations de vos églises';

  @override
  String get pushPromptTitle => 'Restez proche de votre église';

  @override
  String get pushPromptBody =>
      'Activez les notifications pour savoir quand vos églises passent en direct, publient un nouveau message ou partagent une annonce. Vous pouvez les désactiver à tout moment dans votre profil.';

  @override
  String get pushPromptAllow => 'Activer les notifications';

  @override
  String get pushDeniedHint =>
      'Les notifications sont désactivées pour Eclesify. Activez-les dans les réglages de votre téléphone.';

  @override
  String get loginTermsAcceptPrefix => 'J’accepte les ';

  @override
  String get loginTermsLink => 'conditions générales d’utilisation';

  @override
  String get loginTermsAnd => ' et la ';

  @override
  String get loginPrivacyLink => 'politique de confidentialité';

  @override
  String get profileNotificationsPhone => 'Notifications du téléphone';

  @override
  String get profileNotificationsOn => 'Autorisées';

  @override
  String get profileNotificationsOff => 'Désactivées';

  @override
  String get profileNotificationsOffFooter =>
      'Les notifications sont désactivées sur ce téléphone : touchez la ligne pour les activer et recevoir les directs, nouveaux messages et annonces de vos églises.';

  @override
  String get pushReminderBody =>
      'Activez les notifications pour ne rien manquer des messages et directs de vos églises.';

  @override
  String get pushReminderEnable => 'Activer';

  @override
  String get seedPrice => 'Don';

  @override
  String get seedServiceFee => 'Frais de service';

  @override
  String get seedTotal => 'Total';

  @override
  String get seedTotalPaid => 'Total payé';

  @override
  String get seedFeeExplain =>
      'Les frais de service couvrent le paiement mobile et le fonctionnement d’Eclesify.';

  @override
  String get seedFeeByChurch => 'Les frais sont pris en charge par l’église.';

  @override
  String get seedProviderFeeNote =>
      'Des frais de l’opérateur de paiement peuvent s’ajouter sur la page de paiement.';

  @override
  String get seedQuoteLoading => 'Calcul du total…';

  @override
  String mySeedsFeeIncluded(String fee) {
    return 'dont $fee de frais';
  }

  @override
  String get orgTabShop => 'Boutique';

  @override
  String get profileMyPurchases => 'Mes achats';

  @override
  String get profileMyPurchasesValue => 'Codes de retrait';

  @override
  String get shopSearchHint => 'Rechercher un produit';

  @override
  String get shopAll => 'Tout';

  @override
  String get shopCatBook => 'Livres';

  @override
  String get shopCatMagazine => 'Magazines';

  @override
  String get shopCatMusic => 'Musique';

  @override
  String get shopCatBible => 'Bibles';

  @override
  String get shopCatClothing => 'Vêtements';

  @override
  String get shopCatOther => 'Autres';

  @override
  String shopFromPrice(String price) {
    return 'À partir de $price';
  }

  @override
  String get shopSoldOut => 'Épuisé';

  @override
  String get shopNoResults => 'Aucun produit ne correspond.';

  @override
  String get shopProductUnavailable =>
      'Ce produit n’est plus disponible pour le moment.';

  @override
  String get shopChooseVariant => 'Choix';

  @override
  String get shopPickupBranch => 'Retrait à l’église';

  @override
  String get shopPickupHelp =>
      'Vous retirez votre commande à l’église choisie, avec un code, après le paiement.';

  @override
  String get shopQuantity => 'Quantité';

  @override
  String shopQuantityLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count disponibles',
      one: '1 disponible',
    );
    return '$_temp0';
  }

  @override
  String get shopQuantityLess => 'Diminuer la quantité';

  @override
  String get shopQuantityMore => 'Augmenter la quantité';

  @override
  String get shopUnitPrice => 'Prix';

  @override
  String get shopServiceFee => 'Frais de service';

  @override
  String get shopTotal => 'Total';

  @override
  String get shopProviderFeeNote =>
      'Des frais de l’opérateur de paiement peuvent s’ajouter sur la page de paiement.';

  @override
  String get shopQuoteLoading => 'Calcul du total…';

  @override
  String shopBuy(String total) {
    return 'Acheter $total';
  }

  @override
  String get shopLoginReason => 'acheter ce produit';

  @override
  String get shopLinkedHeader => 'Liés à ce produit';

  @override
  String get shopUnavailable =>
      'La boutique est indisponible pour le moment. Réessayez dans quelques instants.';

  @override
  String get shopPayTitle => 'Terminez votre paiement';

  @override
  String get shopPayRequestBefore =>
      'Une page de paiement sécurisée s’est ouverte pour ';

  @override
  String shopPayRequestAfter(String org) {
    return ' pour votre commande chez $org.';
  }

  @override
  String get shopStepPageOpened => 'Page de paiement ouverte';

  @override
  String get shopStepPayOnPage => 'Payez sur la page de paiement';

  @override
  String get shopStepCode => 'Recevez votre code de retrait';

  @override
  String get shopWaitingConfirmation => 'En attente de la confirmation…';

  @override
  String get shopStillWaitingTitle => 'Toujours en attente';

  @override
  String get shopStillWaitingText =>
      'Si vous avez payé, la confirmation peut prendre un instant.';

  @override
  String get shopCheckAgain => 'Vérifier le paiement';

  @override
  String get shopReopenPayment => 'Rouvrir la page de paiement';

  @override
  String shopStockHeld(String time) {
    return 'Votre commande est réservée jusqu’à $time.';
  }

  @override
  String get shopPaidTitle => 'Commande payée';

  @override
  String get shopReadyTitle => 'Commande prête au retrait';

  @override
  String get shopPickedUpTitle => 'Commande retirée';

  @override
  String get shopCancelledTitle => 'Commande annulée';

  @override
  String get shopCancelledBody =>
      'Le paiement n’a pas abouti. Vous n’avez pas été débité.';

  @override
  String get shopExpiredTitle => 'Commande expirée';

  @override
  String get shopExpiredBody =>
      'Le délai de paiement est dépassé. Vous pouvez recommencer votre achat.';

  @override
  String shopOrderNumber(String number) {
    return 'Commande n° $number';
  }

  @override
  String get shopPickupCode => 'Code de retrait';

  @override
  String get shopPickupInstruction =>
      'Présentez ce code au comptoir de l’église.';

  @override
  String get shopQrSemantics => 'QR code de retrait';

  @override
  String get shopPickupPlace => 'Retrait';

  @override
  String get shopOrderedItems => 'Articles';

  @override
  String get shopOrderDate => 'Date';

  @override
  String get shopTotalPaid => 'Total payé';

  @override
  String get shopOfflineCopy =>
      'Dernière version enregistrée sur votre téléphone. Votre code reste utilisable sans connexion.';

  @override
  String get shopSeeShop => 'Voir la boutique';

  @override
  String get shopStatusPending => 'En attente de paiement';

  @override
  String get shopStatusPaid => 'Payée';

  @override
  String get shopStatusReady => 'Prête au retrait';

  @override
  String get shopStatusPickedUp => 'Retirée';

  @override
  String get shopStatusCancelled => 'Annulée';

  @override
  String get shopStatusExpired => 'Expirée';

  @override
  String get shopMyOrdersTitle => 'Mes achats';

  @override
  String get shopMyOrdersEmpty =>
      'Aucun achat pour le moment. Les produits des églises apparaissent dans l’onglet Boutique de leur page.';

  @override
  String get shopMyOrdersMore => 'Voir plus';

  @override
  String shopOrderMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count autres articles',
      one: '+ 1 autre article',
    );
    return '$_temp0';
  }

  @override
  String shopBookOfMessage(String price) {
    return '📖 Le livre de ce message — $price';
  }

  @override
  String get shopSeeShopLinked => '📖 Voir la boutique';

  @override
  String get payMethodTitle => 'Moyen de paiement';

  @override
  String get payChooseMethod => 'Choisissez un moyen de paiement';

  @override
  String get payTypeMobileMoney => 'Mobile Money';

  @override
  String get payTypeCard => 'Carte bancaire';

  @override
  String get payInstructionsTitle => 'Validez le paiement';

  @override
  String get payInstructionsIntro =>
      'Suivez ces étapes pour terminer le paiement.';

  @override
  String get payInstructionUssd => 'Composez ce code sur votre téléphone';

  @override
  String get payInstructionLink => 'Ouvrez la page pour valider le paiement';

  @override
  String get payInstructionCode => 'Votre code';

  @override
  String get payInstructionOpen => 'Ouvrir';

  @override
  String get payCopied => 'Copié';

  @override
  String get payWaitingValidation => 'En attente de votre validation…';

  @override
  String get payInstructionsHint =>
      'Si vous ne voyez rien, vérifiez votre téléphone : une demande de confirmation peut s’y afficher.';

  @override
  String payInstructionsRequest(String amount, String org) {
    return 'Payez $amount à $org en suivant les étapes ci-dessous.';
  }

  @override
  String get prayerDestTitle => 'À qui l’adresser ?';

  @override
  String get prayerDestChurch => 'Mon église';

  @override
  String get prayerDestChurchHint => 'Le pasteur et son équipe la reçoivent.';

  @override
  String get prayerDestInter => 'Les intercesseurs';

  @override
  String get prayerDestInterHint =>
      'Des fidèles validés par Eclesify prient pour vous.';

  @override
  String get prayerDestBoth => 'Les deux';

  @override
  String get prayerDestBothHint => 'Votre église et les intercesseurs.';

  @override
  String get prayerConsent =>
      'J’accepte que des intercesseurs validés par Eclesify lisent le texte complet de ma demande. Mon numéro n’est jamais partagé ; si je reste anonyme, mon nom n’apparaît pas.';

  @override
  String get prayerErrConsent =>
      'Cochez la case pour accepter que les intercesseurs lisent votre demande.';

  @override
  String get prayerNeedsChurchHint =>
      'Disponible quand la demande est adressée à une église.';

  @override
  String get prayerFormTrustInter =>
      'Votre demande n’est lue que par des intercesseurs validés par Eclesify, avec votre accord. Votre numéro n’est jamais partagé.';

  @override
  String get prayerNoChurchInter =>
      'Vous ne suivez aucune église : votre demande sera adressée aux intercesseurs. Suivez une église pour pouvoir aussi la lui adresser.';

  @override
  String get prayerSentTextInter =>
      'Votre demande a été transmise aux intercesseurs. Dès que l’un d’eux s’engage à prier, vous le verrez dans « Mes demandes de prière ».';

  @override
  String prayerSentTextBoth(String church) {
    return '$church l’a reçue et elle a été transmise aux intercesseurs. Vous verrez ceux qui prient dans « Mes demandes de prière ».';
  }

  @override
  String get prayerMineToIntercessors => 'Intercesseurs';

  @override
  String prayerMineChurchAndIntercessors(String church) {
    return '$church + intercesseurs';
  }

  @override
  String get interAnd => 'et';

  @override
  String get interSpaceTitle => 'Espace intercesseur';

  @override
  String get interSpaceLink => 'Espace intercesseur';

  @override
  String get interSpaceLead =>
      'Priez pour les demandes que d’autres fidèles vous confient.';

  @override
  String get interIntroTitle => 'Devenir intercesseur';

  @override
  String get interIntroText =>
      'Les intercesseurs sont des fidèles validés par Eclesify qui prient pour les demandes que d’autres fidèles leur confient. Présentez-vous : votre candidature sera examinée avant d’être activée.';

  @override
  String get interFieldName => 'Nom affiché';

  @override
  String get interFieldNameHint => 'Ex : Sœur Marie';

  @override
  String get interFieldBio => 'Présentation';

  @override
  String get interFieldBioHint =>
      'Quelques mots sur vous et votre vie de prière';

  @override
  String get interFieldChurch => 'Votre église (facultatif)';

  @override
  String get interNoChurch => 'Aucune';

  @override
  String get interSubmitApply => 'Envoyer ma candidature';

  @override
  String get interSaveProfile => 'Enregistrer';

  @override
  String get interResubmit => 'Renvoyer ma candidature';

  @override
  String get interEditTitle => 'Mon profil d’intercesseur';

  @override
  String get interEditProfile => 'Modifier mon profil';

  @override
  String get interEdit => 'Modifier';

  @override
  String get interErrName =>
      'Le nom affiché doit comporter entre 2 et 80 caractères.';

  @override
  String get interErrConflict =>
      'Cette action n’est plus possible pour le moment.';

  @override
  String get interSaved => 'Profil enregistré.';

  @override
  String get interApplied => 'Candidature envoyée. Merci !';

  @override
  String get interPendingTitle => 'Candidature en cours d’examen';

  @override
  String get interPendingText =>
      'Eclesify examine votre candidature. Vous serez prévenu dès qu’elle sera validée.';

  @override
  String get interRejectedTitle => 'Candidature non retenue';

  @override
  String get interRejectedText =>
      'Vous pouvez corriger votre présentation puis la renvoyer.';

  @override
  String get interSuspendedTitle => 'Espace suspendu';

  @override
  String get interSuspendedText =>
      'Votre espace d’intercesseur est suspendu pour le moment.';

  @override
  String interReason(String note) {
    return 'Motif : $note';
  }

  @override
  String interStats(int active, int checkIns) {
    return '$active en cours · $checkIns prières pointées';
  }

  @override
  String get interTabSubjects => 'Sujets à porter';

  @override
  String get interTabCommitments => 'Mes engagements';

  @override
  String get interNeedAll => 'Tous';

  @override
  String get interSubjectsEmpty => 'Aucun sujet pour le moment';

  @override
  String get interSubjectsEmptyText =>
      'Revenez bientôt : de nouvelles demandes arrivent régulièrement.';

  @override
  String interSubjectBy(String name) {
    return 'Confiée par $name';
  }

  @override
  String interCapacity(int count, int max) {
    return '$count / $max intercesseurs';
  }

  @override
  String get interFull => 'Complet';

  @override
  String get interGo => 'Je vais prier';

  @override
  String get interYouPray => 'Vous priez pour ce sujet';

  @override
  String get interCommitTitle => 'Je vais prier';

  @override
  String get interCommitEditTitle => 'Modifier mon engagement';

  @override
  String get interModeOnce => 'Une fois';

  @override
  String get interModeDaily => 'Chaque jour';

  @override
  String get interDaysLabel => 'Nombre de jours';

  @override
  String interDaysValue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days jours',
      one: '1 jour',
    );
    return '$_temp0';
  }

  @override
  String get interTimesLabel => 'Heures de prière';

  @override
  String get interTimesHint => '1 à 3 heures, à votre heure locale.';

  @override
  String get interAddTime => 'Ajouter une heure';

  @override
  String interRemoveTime(String time) {
    return 'Retirer $time';
  }

  @override
  String get interNoteLabel => 'Un mot pour le fidèle (facultatif)';

  @override
  String get interNoteHint => 'Ex : Je prierai avec foi pour vous.';

  @override
  String get interCommitConfirm => 'Confirmer mon engagement';

  @override
  String get interCommitSave => 'Enregistrer';

  @override
  String get interCommitted => 'Merci, vous priez pour ce sujet.';

  @override
  String get interCommitUpdated => 'Engagement mis à jour.';

  @override
  String get interErrTimes => 'Choisissez au moins une heure de prière.';

  @override
  String interScheduleOnce(String times) {
    return 'Une fois, à $times';
  }

  @override
  String interScheduleDaily(int days, String times) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days jours',
      one: '1 jour',
    );
    return 'Chaque jour pendant $_temp0 à $times';
  }

  @override
  String get interCommitmentsEmpty => 'Aucun engagement';

  @override
  String get interCommitmentsEmptyText =>
      'Choisissez un sujet dans l’onglet « Sujets à porter ».';

  @override
  String get interSectionActive => 'En cours';

  @override
  String get interSectionDone => 'Terminés';

  @override
  String get interStatusActive => 'En cours';

  @override
  String get interStatusCompleted => 'Terminé';

  @override
  String get interStatusWithdrawn => 'Retiré';

  @override
  String interCheckInsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count prières pointées',
      one: '1 prière pointée',
      zero: 'Aucune prière pointée',
    );
    return '$_temp0';
  }

  @override
  String get interCheckIn => 'J’ai prié aujourd’hui';

  @override
  String get interCheckedToday => 'Prière pointée aujourd’hui';

  @override
  String get interCheckedThanks => 'Merci, prière pointée.';

  @override
  String get interWithdraw => 'Me retirer';

  @override
  String get interWithdrawTitle => 'Vous retirer de ce sujet ?';

  @override
  String get interWithdrawBody =>
      'Le fidèle ne verra plus votre nom parmi ceux qui prient pour lui.';

  @override
  String get interWithdrawYes => 'Me retirer';

  @override
  String get interWithdrawn => 'Vous vous êtes retiré de ce sujet.';

  @override
  String get interAnsweredBanner => 'Prière exaucée, gloire à Dieu !';

  @override
  String get interYoursTitle => 'Ils prient pour vous';

  @override
  String get interYoursEmpty =>
      'Pas encore d’intercesseur. Dès qu’un intercesseur s’engage, vous le verrez ici.';

  @override
  String get interReport => 'Signaler';

  @override
  String interReportTitle(String name) {
    return 'Signaler $name';
  }

  @override
  String get interReportBody =>
      'Dites-nous ce qui ne va pas. Eclesify examinera votre message.';

  @override
  String get interReportHint => 'Votre message (3 caractères au moins)';

  @override
  String get interReportSend => 'Envoyer';

  @override
  String get interReported => 'Merci, votre signalement a été transmis.';

  @override
  String get interReportedAlready => 'Vous avez déjà signalé cet intercesseur.';

  @override
  String get interErrReason => 'Écrivez une raison (3 caractères au moins).';

  @override
  String get prayerFormLeadInter =>
      'Confiez ce que vous portez. Des intercesseurs validés par Eclesify prieront pour vous.';

  @override
  String get prayerFormLeadBoth =>
      'Confiez ce que vous portez. Votre église et des intercesseurs validés par Eclesify prieront pour vous.';

  @override
  String prayerFormTrustBoth(String who) {
    return 'Votre demande est vue par $who et, avec votre accord, par des intercesseurs validés par Eclesify. Elle n’est jamais publiée sans votre accord.';
  }

  @override
  String prayerBlockedUntil(String date) {
    return 'Vous pourrez envoyer une nouvelle demande le $date.';
  }

  @override
  String prayerDeletedBlocked(String date) {
    return 'Demande supprimée. Vous pourrez envoyer une nouvelle demande le $date.';
  }

  @override
  String get prayerDeleteAnyway => 'Supprimer quand même';

  @override
  String get prayerDeleteWarningTitle => 'Des intercesseurs prient pour vous';

  @override
  String interPrayingCount(int count, int max) {
    return '$count/$max intercesseurs prient pour vous';
  }

  @override
  String interPrayingCountNoMax(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercesseurs prient pour vous',
      one: '1 intercesseur prie pour vous',
    );
    return '$_temp0';
  }

  @override
  String interAttendance(int prayed, int planned) {
    return '$prayed prières sur $planned prévues';
  }

  @override
  String interAttendanceRate(int prayed, int planned, int rate) {
    return '$prayed prières sur $planned prévues ($rate %)';
  }

  @override
  String interAttendanceMissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count manquées',
      one: '1 manquée',
    );
    return '$_temp0';
  }

  @override
  String get interAttendanceNone => 'Pas encore de créneau échu.';

  @override
  String get interAttendanceShow => 'Voir le détail jour par jour';

  @override
  String get interAttendanceHide => 'Masquer le détail';

  @override
  String get interSlotPrayed => 'Prié';

  @override
  String get interSlotMissed => 'Manqué';

  @override
  String get interSlotUpcoming => 'À venir';

  @override
  String interAttendancePct(int rate) {
    return '$rate % d’assiduité';
  }

  @override
  String get interPrayedSlot => 'J’ai prié';

  @override
  String get interRequestRemoved => 'Sujet retiré par le fidèle';

  @override
  String get interEndAnswered => 'Prière exaucée';

  @override
  String get interEndClosed => 'Demande close';

  @override
  String get interEndDeleted => 'Demande supprimée par le fidèle';

  @override
  String get interEndExpired => 'Période terminée';

  @override
  String get interEndWithdrawn => 'Engagement retiré';

  @override
  String get interEndSuspended => 'Intercession suspendue';

  @override
  String interSlotOpensSoon(String time) {
    return 'À venir · ouvre 30 min avant $time';
  }

  @override
  String get testimonyLeadAnswer =>
      'Gloire à Dieu ! Racontez ce que Dieu a fait : votre témoignage encouragera d’autres fidèles. Vous pouvez aussi marquer la prière exaucée sans témoignage.';

  @override
  String get testimonySkipAnswer => 'Marquer exaucée sans témoignage';

  @override
  String get testimonyLead => 'Racontez ce que Dieu a fait pour vous.';

  @override
  String get testimonyPlaceholder => 'Mon témoignage (10 caractères au moins)…';

  @override
  String testimonyErrText(int min) {
    return 'Votre témoignage doit comporter au moins $min caractères.';
  }

  @override
  String get testimonyThanks =>
      'Un mot de remerciement pour les intercesseurs (facultatif)';

  @override
  String get testimonyThanksHint => 'Merci d’avoir prié pour moi…';

  @override
  String get testimonyAnonymous => 'Rester anonyme';

  @override
  String get testimonyConsent =>
      'J’accepte que mon témoignage soit publié dans l’app Eclesify (accueil et page des intercesseurs qui ont prié). Je peux le retirer à tout moment.';

  @override
  String get testimonyConsentVoice =>
      'Ma voix pourra être entendue par les intercesseurs qui ont prié pour moi, et dans l’app si mon témoignage est publié.';

  @override
  String get testimonyConsentVideo =>
      'Mon visage pourra être vu par les intercesseurs qui ont prié pour moi, et dans l’app si mon témoignage est publié.';

  @override
  String get testimonyMediaPending =>
      'Votre enregistrement est en cours de préparation. Il sera disponible dans un instant.';

  @override
  String get testimonyFormatLabelVoice => 'Note vocale';

  @override
  String get testimonyFormatLabelVideo => 'Vidéo';

  @override
  String get testimonyConfirmAnswer => 'Confirmer l’exaucement';

  @override
  String get testimonySave => 'Enregistrer';

  @override
  String get testimonyWrite => 'Écrire mon témoignage';

  @override
  String get testimonyEditTitle => 'Modifier mon témoignage';

  @override
  String get testimonyTitle => 'Mon témoignage';

  @override
  String testimonyThanksLine(String note) {
    return 'Remerciement : $note';
  }

  @override
  String get testimonyDelete => 'Supprimer';

  @override
  String get testimonyDeleteTitle => 'Supprimer votre témoignage ?';

  @override
  String get testimonyDeleteBody =>
      'Il ne sera plus visible, y compris sur la page des intercesseurs.';

  @override
  String get testimonyDeleted => 'Témoignage supprimé.';

  @override
  String get testimonySaved => 'Témoignage enregistré.';

  @override
  String get testimonyPending => 'En attente de validation';

  @override
  String get testimonyPublished => 'Publié';

  @override
  String get testimonyRejected => 'Refusé';

  @override
  String get testimonyHidden => 'Masqué';

  @override
  String get testimonyPrivate => 'Privé : vous seul le voyez';

  @override
  String get interDiscover => 'Découvrir les intercesseurs';

  @override
  String get interDirectoryTitle => 'Intercesseurs';

  @override
  String get interDirectoryLead =>
      'Des fidèles validés par Eclesify qui prient pour les autres.';

  @override
  String get interDirectorySearch => 'Rechercher un intercesseur';

  @override
  String get interSortAnswered => 'Les plus exaucés';

  @override
  String get interSortRecent => 'Récents';

  @override
  String get interDirectoryEmpty => 'Aucun intercesseur trouvé';

  @override
  String interPublicStats(int carried, int answered) {
    return '$carried sujets portés · $answered exaucés';
  }

  @override
  String interPublicSince(String date) {
    return 'Intercesseur depuis $date';
  }

  @override
  String get interPublicCarried => 'Sujets portés';

  @override
  String get interPublicAnswered => 'Exaucés';

  @override
  String get interPublicAttendance => 'Assiduité';

  @override
  String get interPublicTestimonies => 'Témoignages';

  @override
  String get interPublicNoTestimonies => 'Pas encore de témoignage publié.';

  @override
  String get interPublicMore => 'Voir plus de témoignages';

  @override
  String get interPublicPage => 'Voir ma page publique';

  @override
  String interPublicChurch(String name) {
    return 'Église : $name';
  }

  @override
  String get interCommitTestimony => 'Témoignage';

  @override
  String get interCommitThanks => 'Mot de remerciement';

  @override
  String get offerTitle => 'Faire une offrande';

  @override
  String offerTo(String name) {
    return 'Pour $name';
  }

  @override
  String offerNote(String name) {
    return 'Une offrande est un remerciement libre, jamais une condition de la prière. Elle va directement à $name.';
  }

  @override
  String offerAlreadyGiven(String amount) {
    return 'Déjà donné : $amount';
  }

  @override
  String get offerMessage => 'Un mot (facultatif)';

  @override
  String get offerMessageHint => 'Merci d’avoir prié pour moi…';

  @override
  String get offerAnonymous => 'Rester anonyme';

  @override
  String get offerAnonymousHint => 'L’intercesseur verra « Un fidèle ».';

  @override
  String offerGive(String amount) {
    return 'Offrir $amount';
  }

  @override
  String get offerSecureFooter =>
      'Le paiement se fait sur la page sécurisée FineoPay. Les frais de service sont à votre charge ; l’intercesseur reçoit le montant choisi en entier.';

  @override
  String get offerReceives => 'L’intercesseur reçoit';

  @override
  String get offerFeeExplain =>
      'Les frais de service servent au fonctionnement d’Eclesify.';

  @override
  String get offerThanksTitle => 'Merci pour votre offrande';

  @override
  String offerThanksText(String amount, String name) {
    return 'Vos $amount ont été transmis à $name.';
  }

  @override
  String get offerFailedTitle => 'Paiement non abouti';

  @override
  String get offerFailedText =>
      'Aucun montant n’a été prélevé. Vous pouvez réessayer quand vous le souhaitez.';

  @override
  String offerPayRequest(String amount, String name) {
    return 'Payez $amount pour votre offrande à $name en suivant la page de paiement.';
  }

  @override
  String get offeringsTitle => 'Mes offrandes';

  @override
  String get offeringsEmpty => 'Aucune offrande';

  @override
  String get offeringsEmptyText =>
      'Vos offrandes aux intercesseurs apparaîtront ici.';

  @override
  String get offerStatusDone => 'Reçue';

  @override
  String get offerStatusFailed => 'Non aboutie';

  @override
  String get offerStatusRefunded => 'Remboursée';

  @override
  String get offerStatusPending => 'En attente';

  @override
  String get interOfferAction => 'Faire une offrande';

  @override
  String get interOfferNeedTestimony =>
      'Écrivez votre témoignage pour pouvoir faire une offrande.';

  @override
  String get interWalletLink => 'Mon portefeuille';

  @override
  String get walletTitle => 'Mon portefeuille';

  @override
  String get walletBalance => 'Solde';

  @override
  String get walletAvailable => 'Disponible';

  @override
  String get walletPending => 'En cours de retrait';

  @override
  String get walletTotalReceived => 'Total reçu';

  @override
  String get walletOfferings => 'Offrandes reçues';

  @override
  String get walletNoOfferings => 'Aucune offrande reçue pour le moment.';

  @override
  String walletFrom(String name) {
    return 'De $name';
  }

  @override
  String get walletWithdrawals => 'Retraits';

  @override
  String get withdrawRequest => 'Demander un retrait';

  @override
  String get withdrawManualNote =>
      'Chaque retrait est validé manuellement par Eclesify avant le versement.';

  @override
  String get withdrawCancel => 'Annuler ce retrait';

  @override
  String get withdrawCancelTitle => 'Annuler cette demande de retrait ?';

  @override
  String get withdrawCancelYes => 'Annuler le retrait';

  @override
  String get withdrawCancelled => 'Retrait annulé.';

  @override
  String get withdrawStatusRequested => 'En attente de validation';

  @override
  String get withdrawStatusApproved => 'Approuvé';

  @override
  String get withdrawStatusPaid => 'Versé';

  @override
  String get withdrawStatusRejected => 'Refusé';

  @override
  String get withdrawStatusCancelled => 'Annulé';

  @override
  String get withdrawStatusFailed => 'Échec';

  @override
  String get withdrawBlockNotVerified =>
      'Votre espace intercesseur doit être validé pour retirer de l’argent.';

  @override
  String get withdrawBlockKycRequired =>
      'Vérifiez votre identité pour pouvoir demander un retrait.';

  @override
  String get withdrawBlockKycPending =>
      'Votre identité est en cours de vérification par Eclesify.';

  @override
  String get withdrawBlockKycRejected =>
      'Votre identité n’a pas été validée : corrigez-la pour demander un retrait.';

  @override
  String get withdrawBlockActive =>
      'Un retrait est déjà en cours : attendez son traitement.';

  @override
  String get withdrawBlockOther =>
      'Le retrait n’est pas disponible pour le moment (solde ou minimum insuffisant).';

  @override
  String get kycVerified => 'Identité vérifiée';

  @override
  String get kycPending => 'Identité en cours de vérification';

  @override
  String get kycRejected => 'Identité non validée';

  @override
  String get kycNone => 'Identité à vérifier';

  @override
  String get kycVerifyCta => 'Vérifier mon identité';

  @override
  String get kycTitle => 'Vérifier mon identité';

  @override
  String get kycLead =>
      'Nécessaire avant votre premier retrait. Eclesify vérifie ces informations à la main.';

  @override
  String get kycFullName => 'Nom et prénoms';

  @override
  String get kycFullNameHint => 'Comme sur votre pièce d’identité';

  @override
  String get kycIdType => 'Type de pièce (facultatif)';

  @override
  String get kycIdTypeHint => 'Carte nationale, passeport…';

  @override
  String get kycIdNumber => 'Numéro de pièce';

  @override
  String get kycIdNumberHint => 'Numéro de votre pièce';

  @override
  String get kycSelfie => 'Selfie';

  @override
  String get kycSelfieHint =>
      'Prenez-vous en photo maintenant, visage bien visible. La galerie n’est pas acceptée.';

  @override
  String get kycTakeSelfie => 'Prendre mon selfie';

  @override
  String get kycRetake => 'Reprendre mon selfie';

  @override
  String get kycPrivacy =>
      'Votre numéro de pièce est chiffré et votre selfie n’est jamais public : seul le Super Admin Eclesify peut les consulter.';

  @override
  String get kycSubmit => 'Envoyer pour vérification';

  @override
  String get kycSent => 'Informations envoyées. Eclesify les vérifie.';

  @override
  String get kycErrName =>
      'Indiquez vos nom et prénoms (3 caractères au moins).';

  @override
  String get kycErrNumber =>
      'Indiquez le numéro de votre pièce (4 caractères au moins).';

  @override
  String get kycErrSelfie => 'Prenez votre selfie avec la caméra.';

  @override
  String get kycErrSelfieSize =>
      'Cette photo est trop lourde (5 Mo au plus). Reprenez-la.';

  @override
  String withdrawErrMin(String min) {
    return 'Le montant minimum d’un retrait est $min.';
  }

  @override
  String withdrawErrAvailable(String available) {
    return 'Vous pouvez retirer $available au plus.';
  }

  @override
  String get withdrawErrPhone =>
      'Indiquez un numéro Mobile Money au format +225…';

  @override
  String get withdrawSent => 'Demande de retrait envoyée.';

  @override
  String withdrawAvailableLine(String amount) {
    return 'Disponible : $amount';
  }

  @override
  String get withdrawAmount => 'Montant à retirer';

  @override
  String withdrawAmountHint(String min) {
    return 'Minimum $min';
  }

  @override
  String get withdrawPhone => 'Numéro Mobile Money';

  @override
  String get withdrawOperator => 'Opérateur';

  @override
  String get withdrawQuoteAmount => 'Montant demandé';

  @override
  String get withdrawQuoteFee => 'Frais de retrait';

  @override
  String get withdrawQuoteNet => 'Vous recevrez';

  @override
  String get withdrawContinue => 'Continuer';

  @override
  String withdrawConfirmText(String net, String operator, String phone) {
    return 'Vous allez demander le versement de $net sur le $operator $phone. Eclesify validera la demande à la main.';
  }

  @override
  String get withdrawConfirm => 'Confirmer la demande';

  @override
  String get profileMyOfferings => 'Mes offrandes';

  @override
  String interTimezoneNote(String tz) {
    return 'heure de $tz';
  }

  @override
  String interNextPrayer(String when) {
    return 'Prochaine prière : $when';
  }

  @override
  String interWhenToday(String time) {
    return 'aujourd’hui à $time';
  }

  @override
  String interWhenTomorrow(String time) {
    return 'demain à $time';
  }

  @override
  String interWhenDate(String date, String time) {
    return 'le $date à $time';
  }

  @override
  String get prayerNotifyEach => 'Me notifier à chaque prière';

  @override
  String get prayerNotifyEachHint =>
      'Vous recevez une notification quand un intercesseur pointe une prière.';

  @override
  String get prayerLogTitle => 'Historique des prières';

  @override
  String get prayerLogLead =>
      'Les engagements et les prières des intercesseurs pour votre demande.';

  @override
  String get prayerLogEmpty => 'Pas encore d’historique';

  @override
  String get prayerLogEmptyText =>
      'Dès qu’un intercesseur s’engage ou prie, vous le verrez ici.';

  @override
  String get prayerLogAt => 'à';

  @override
  String prayerLogPrayed(String name, String when) {
    return '$name a prié · $when';
  }

  @override
  String prayerLogPrayedSlot(String name, String when, String slot) {
    return '$name a prié · $when (créneau de $slot)';
  }

  @override
  String prayerLogCommitted(String name, String when) {
    return '$name a commencé à porter ce sujet · $when';
  }

  @override
  String prayerLogEnded(String name, String when) {
    return '$name a arrêté de porter ce sujet · $when';
  }

  @override
  String get prayerShareOnWallInterHint =>
      'Seul ce résumé est publié. Sans lien ni numéro de téléphone, il apparaît tout de suite ; sinon, après vérification par Eclesify. Le texte complet reste réservé aux intercesseurs.';

  @override
  String get prayerEntrustedToIntercessors => 'Confiée aux intercesseurs';

  @override
  String get prayerFilterIntercessors => 'Intercesseurs';

  @override
  String wallIntercessorsPraying(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercesseurs prient',
      one: '1 intercesseur prie',
    );
    return '$_temp0';
  }

  @override
  String get prayerPostPendingEclesify =>
      'en attente de validation par Eclesify';

  @override
  String get prayerShareOnWallInterShort =>
      'Version courte et publique, sans lien ni numéro de téléphone.';

  @override
  String get prayerAnonymousHintInter =>
      'Les intercesseurs verront « Un fidèle », sans votre nom, votre numéro ni votre photo.';

  @override
  String get prayerAnonymousHintBoth =>
      'L’église et les intercesseurs verront « Un fidèle », sans votre nom, votre numéro ni votre photo.';

  @override
  String get prayerSentWallPendingInter =>
      'Votre version publique apparaîtra sur le mur après vérification par l’équipe Eclesify.';

  @override
  String get prayerSentWallPublished =>
      'Votre version publique est déjà sur le mur de prière.';

  @override
  String get subtitlesTitle => 'Sous-titres';

  @override
  String get subtitlesOff => 'Désactivés';

  @override
  String get subtitlesAutoNote => 'Sous-titres générés automatiquement.';

  @override
  String get subtitlesAutoTranslation => 'traduction automatique';

  @override
  String subtitlesBadge(String codes) {
    return 'Sous-titres $codes';
  }

  @override
  String subtitlesBadgeSemantics(String codes) {
    return 'Sous-titres disponibles : $codes';
  }

  @override
  String get transcriptShort => 'Texte';

  @override
  String get transcriptTitle => 'Transcription';

  @override
  String get transcriptUnavailable =>
      'La transcription n’est pas disponible pour le moment.';

  @override
  String get audioLanguageTitle => 'Langue audio';

  @override
  String get audioLanguageNote =>
      'Choix mémorisé pour tous les messages. Les versions doublées sont fournies par l’église ; un doublage automatique est lu par une voix de synthèse.';

  @override
  String audioLanguageOriginal(String language) {
    return '$language (original)';
  }

  @override
  String audioLanguageDubbed(String language) {
    return '$language (doublé)';
  }

  @override
  String audioLanguageOffline(String language) {
    return 'Ce message est téléchargé en $language. Connectez-vous à internet pour l’écouter dans une autre langue.';
  }

  @override
  String dubbedBadge(String codes) {
    return 'Doublé $codes';
  }

  @override
  String dubbedBadgeSemantics(String codes) {
    return 'Version doublée disponible : $codes';
  }

  @override
  String audioLanguageAutomatic(String language) {
    return '$language (doublage automatique)';
  }

  @override
  String dubbedBadgeAutomatic(String codes) {
    return 'Doublage automatique $codes';
  }

  @override
  String dubbedBadgeAutomaticSemantics(String codes) {
    return 'Doublage automatique disponible, voix de synthèse : $codes';
  }

  @override
  String get shellTabSpace => 'Mon espace';

  @override
  String get servantProfileBecome => 'Devenir serviteur de Dieu';

  @override
  String get servantProfileSpace => 'Mon espace serviteur';

  @override
  String get servantProfileStatus => 'Ma demande de serviteur';

  @override
  String get servantApplyTitle => 'Serviteur de Dieu';

  @override
  String get servantApplyLead =>
      'Une page à vous et des fidèles qui vous suivent, pour celles et ceux qui servent Dieu sans église.';

  @override
  String get servantChurchTitle => 'Votre ministère passe par votre église';

  @override
  String servantChurchBody(String church) {
    return 'Vous dirigez ou prêchez dans l’église $church : votre ministère passe par cette église, sur le web. Vous y gérez vos messages et vos fidèles.';
  }

  @override
  String get servantChurchCta => 'Ouvrir pro.eclesify.com';

  @override
  String get servantChurchYesTitle => 'Inscrivez votre ministère sur le web';

  @override
  String get servantChurchYesBody =>
      'Si vous dirigez une église ou y prêchez, votre ministère s’inscrit sur pro.eclesify.com. Vous y gérez votre église, vos messages et vos fidèles.';

  @override
  String get servantQuestionTitle =>
      'Dirigez-vous une église, ou y prêchez-vous ?';

  @override
  String get servantQuestionHint =>
      'Les serviteurs de Dieu sont des personnes sans église. Si vous en avez une, votre ministère se gère sur le web.';

  @override
  String get servantQuestionYes => 'Oui, j’ai une église';

  @override
  String get servantQuestionNo => 'Non, je n’ai pas d’église';

  @override
  String servantStepOf(int n, int total) {
    return 'Étape $n sur $total';
  }

  @override
  String get servantTypeTitle => 'Quel est votre ministère ?';

  @override
  String get servantTypeLead => 'Choisissez ce qui vous décrit le mieux.';

  @override
  String get servantTypesEmpty =>
      'Aucun ministère n’est proposé pour le moment. Revenez bientôt.';

  @override
  String get servantFormTitle => 'Votre page';

  @override
  String get servantFormLead =>
      'Voici ce que les fidèles verront sur votre page.';

  @override
  String get servantFieldType => 'Ministère';

  @override
  String get servantFieldName => 'Nom public';

  @override
  String get servantFieldNameHint => 'Ex : Prophète Jean K.';

  @override
  String get servantFieldBio => 'Présentation';

  @override
  String get servantFieldBioHint =>
      'Parlez de votre ministère en quelques mots.';

  @override
  String get servantFieldCity => 'Ville (facultatif)';

  @override
  String get servantFieldCityHint => 'Ex : Abidjan';

  @override
  String get servantFieldLinks => 'Vos réseaux (facultatif)';

  @override
  String get servantLinkWebsite => 'Site web';

  @override
  String get servantErrType => 'Choisissez votre ministère.';

  @override
  String get servantErrName =>
      'Indiquez votre nom public (2 caractères au moins).';

  @override
  String get servantErrBio => 'Présentez votre ministère en quelques mots.';

  @override
  String servantErrLink(String network) {
    return 'Le lien $network doit commencer par https://';
  }

  @override
  String get servantDeclTitle => 'Une déclaration sincère';

  @override
  String get servantDeclLead =>
      'Avant d’envoyer votre demande, confirmez ceci.';

  @override
  String get servantDeclCheck =>
      'Je déclare sur l’honneur que je ne dirige aucune église et que je n’y prêche pas.';

  @override
  String get servantDeclNote =>
      'Si cette déclaration est fausse, votre page pourra être suspendue.';

  @override
  String get servantErrDecl => 'Cochez la déclaration pour continuer.';

  @override
  String get servantSubmit => 'Envoyer ma demande';

  @override
  String get servantApplied => 'Demande envoyée.';

  @override
  String get servantBack => 'Retour';

  @override
  String get servantKycTitle => 'Votre identité';

  @override
  String get servantKycLead =>
      'Eclesify vérifie l’identité de chaque serviteur avant de publier sa page. C’est fait à la main, avec soin.';

  @override
  String get servantKycAlreadyVerified =>
      'Votre identité est déjà vérifiée : rien de plus à envoyer.';

  @override
  String get servantKycFromIntercessor =>
      'Nous reprenons l’identité déjà vérifiée de votre profil d’intercesseur : rien de plus à envoyer.';

  @override
  String get servantKycLater => 'Plus tard';

  @override
  String get servantStatusTitle => 'Ma demande';

  @override
  String get servantPendingTitle =>
      'Votre demande est en cours de vérification';

  @override
  String get servantPendingText =>
      'Eclesify examine votre demande. Vous recevrez une notification dès qu’elle sera traitée.';

  @override
  String get servantRejectedTitle => 'Votre demande n’a pas été validée';

  @override
  String get servantRejectedText =>
      'Corrigez-la selon le motif ci-dessous, puis renvoyez-la.';

  @override
  String servantReason(String note) {
    return 'Motif : $note';
  }

  @override
  String get servantFix => 'Corriger ma demande';

  @override
  String get servantIdVerified => 'Identité vérifiée';

  @override
  String get servantIdFromIntercessor =>
      'Identité reprise de votre profil d’intercesseur';

  @override
  String get servantIdPending => 'Identité en cours de vérification';

  @override
  String get servantIdRejected => 'Identité non validée';

  @override
  String get servantIdMissing => 'Identité à envoyer';

  @override
  String get servantIdSend => 'Envoyer mon identité';

  @override
  String get servantIdResend => 'Renvoyer mon identité';

  @override
  String get servantOpenSpace => 'Ouvrir mon espace';

  @override
  String get servantApprovedText =>
      'Votre page est validée et visible des fidèles.';

  @override
  String get servantEditTitle => 'Modifier mon profil';

  @override
  String get servantEditWarning =>
      'Changer votre nom public ou votre ministère remet votre page en vérification : elle reste masquée le temps de la vérification. Le reste (présentation, photo, ville, réseaux) se modifie sans vérification.';

  @override
  String get servantEditConfirmTitle => 'Remettre votre page en vérification ?';

  @override
  String get servantEditConfirmBody =>
      'Votre page sera masquée jusqu’à ce qu’Eclesify valide ce changement.';

  @override
  String get servantEditConfirmOk => 'Modifier quand même';

  @override
  String get servantSaved => 'Profil enregistré.';

  @override
  String get servantSavedPending =>
      'Changement envoyé. Votre page est masquée le temps de la vérification.';

  @override
  String get servantResubmit => 'Renvoyer ma demande';

  @override
  String get servantResubmitted => 'Demande renvoyée.';

  @override
  String get servantSpaceTitle => 'Mon espace';

  @override
  String get servantVerified => 'Vérifié';

  @override
  String servantFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count abonnés',
      one: '1 abonné',
      zero: 'Aucun abonné',
    );
    return '$_temp0';
  }

  @override
  String get servantViewPage => 'Voir ma page publique';

  @override
  String get servantEditProfile => 'Modifier mon profil';

  @override
  String get servantSuspendedTitle => 'Votre page est suspendue';

  @override
  String get servantSuspendedHidden => 'Les fidèles ne la voient plus.';

  @override
  String get servantSuspendedChurch =>
      'Vous êtes maintenant responsable ou prédicateur d’une église : votre ministère passe par cette église. Si ce n’est plus le cas, vous pouvez demander la réactivation.';

  @override
  String get servantReactivate => 'Demander la réactivation';

  @override
  String get servantReactivateBody =>
      'Eclesify revérifiera votre profil. Votre page reste masquée jusqu’à la validation.';

  @override
  String get servantReactivated => 'Demande de réactivation envoyée.';

  @override
  String get servantSectionTitle => 'Serviteurs de Dieu';

  @override
  String get servantFilterAll => 'Tous';

  @override
  String get servantDirectoryLead =>
      'Pasteurs, prophètes et serviteurs sans église, à suivre.';

  @override
  String get servantDirectorySearch => 'Rechercher un serviteur';

  @override
  String get servantDirectoryEmpty => 'Aucun serviteur pour le moment.';

  @override
  String get servantDirectoryNoResult => 'Aucun serviteur ne correspond.';

  @override
  String get servantMine => 'C’est votre page';

  @override
  String servantFollowReason(String name) {
    return 'suivre $name';
  }

  @override
  String get servantReport => 'Signaler';

  @override
  String get servantReportedAlready => 'Vous avez déjà signalé cette page.';

  @override
  String get servantNetworks => 'Ses réseaux';

  @override
  String get servantPageUnavailable => 'Cette page n’est pas disponible.';

  @override
  String get cityChoose => 'Choisir votre ville';

  @override
  String get cityChooseTitle => 'Choisir votre ville';

  @override
  String get citySearch => 'Rechercher une ville';

  @override
  String get cityNone => 'Aucune';

  @override
  String get cityNoResult => 'Aucune ville trouvée. Utilisez « Autre ville… ».';

  @override
  String get cityOther => 'Autre ville…';

  @override
  String get cityOtherHint => 'Nom de votre ville';

  @override
  String get cityOtherUse => 'Utiliser cette ville';

  @override
  String get idTypeChoose => 'Choisir le type de pièce';

  @override
  String get idTypeTitle => 'Type de pièce';

  @override
  String get servantSectionTitleSingle => 'Serviteur de Dieu';

  @override
  String get servantReportTeachingReason => 'signaler ce message';

  @override
  String get servantReportTeachingAlready =>
      'Vous avez déjà signalé ce message.';

  @override
  String teachingViewServant(String name) {
    return 'Voir la page de $name';
  }

  @override
  String get servantReportTeaching => 'Signaler ce message';

  @override
  String get playbackViewServant => 'Voir la page du serviteur';

  @override
  String get libraryServants => 'Serviteurs de Dieu';

  @override
  String get servantSeriesHeader => 'Ses séries';

  @override
  String get servantPodcastsHeader => 'Ses podcasts';

  @override
  String get servantMessagesHeader => 'Ses messages';

  @override
  String get servantNoMessages => 'Aucun message pour le moment.';

  @override
  String servantEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
      zero: 'Aucun message',
    );
    return '$_temp0';
  }

  @override
  String get servantStatFollowers => 'Abonnés';

  @override
  String get servantStatListens => 'Écoutes';

  @override
  String get servantStatMessages => 'Messages';

  @override
  String get servantStatSeries => 'Séries';

  @override
  String get servantStatPodcasts => 'Podcasts';

  @override
  String get servantReadOnlyDefault =>
      'Votre espace est en lecture seule : vous ne pouvez pas publier pour le moment.';

  @override
  String get servantPublishMessage => 'Publier un message';

  @override
  String get servantTabMessages => 'Messages';

  @override
  String get servantTabSeries => 'Séries';

  @override
  String get servantTabPodcasts => 'Podcasts';

  @override
  String get servantNoMessagesTitle => 'Aucun message pour le moment';

  @override
  String get servantNoMessagesBody =>
      'Publiez votre premier enseignement : un audio ou une vidéo.';

  @override
  String get servantNoSeries => 'Aucune série';

  @override
  String get servantNoPodcasts => 'Aucun podcast';

  @override
  String get servantSeriesHint =>
      'Rangez vos messages dans une série ou un podcast au moment de publier, ou créez-les ici.';

  @override
  String get servantNewSeries => 'Nouvelle série';

  @override
  String get servantNewPodcast => 'Nouveau podcast';

  @override
  String get servantCreate => 'Créer';

  @override
  String get servantSeriesCreated => 'Créé.';

  @override
  String get servantSeriesRenamed => 'Titre modifié.';

  @override
  String get servantSeriesDeleted => 'Supprimé.';

  @override
  String get servantSeriesTitleHint => 'Titre';

  @override
  String get servantErrSeriesTitle =>
      'Donnez un titre d’au moins 2 caractères.';

  @override
  String get servantActionEdit => 'Modifier';

  @override
  String get servantActionPublish => 'Publier';

  @override
  String get servantActionRepublish => 'Publier à nouveau';

  @override
  String get servantActionArchive => 'Retirer de la publication';

  @override
  String get servantActionDelete => 'Supprimer';

  @override
  String get servantActionRename => 'Renommer';

  @override
  String get servantPublishedDone => 'Message publié.';

  @override
  String get servantArchivedDone => 'Message retiré de la publication.';

  @override
  String get servantDeletedDone => 'Brouillon supprimé.';

  @override
  String get servantDeleteDraftTitle => 'Supprimer ce brouillon ?';

  @override
  String servantDeleteDraftBody(String title) {
    return '« $title » sera supprimé définitivement.';
  }

  @override
  String get servantDeleteSeriesTitle => 'Supprimer ?';

  @override
  String servantDeleteSeriesBody(String title) {
    return '« $title » est vide : il sera supprimé définitivement.';
  }

  @override
  String get servantSeriesNotEmpty =>
      'Seul un élément vide peut être supprimé.';

  @override
  String get servantStateOnline => 'En ligne';

  @override
  String get servantStateProcessing => 'En traitement';

  @override
  String get servantStateFailed => 'Échec';

  @override
  String get servantStateDraft => 'Brouillon';

  @override
  String get servantStateArchived => 'Archivé';

  @override
  String get servantStateHidden => 'Masqué par Eclesify';

  @override
  String get servantStateSuspended => 'Masqué (profil non validé)';

  @override
  String get servantKindAudio => 'Audio';

  @override
  String get servantKindVideo => 'Vidéo';

  @override
  String get servantEditMessageTitle => 'Modifier le message';

  @override
  String get servantMessageSaved => 'Message enregistré.';

  @override
  String get servantPublishedProcessing =>
      'Message publié. Il apparaîtra dès la fin de la conversion.';

  @override
  String get servantDraftSaved => 'Brouillon enregistré.';

  @override
  String get servantErrTitle => 'Donnez un titre d’au moins 2 caractères.';

  @override
  String get servantErrNeedFile =>
      'Ajoutez d’abord un fichier audio ou vidéo et attendez la fin de l’envoi.';

  @override
  String get servantErrCoverBusy => 'La pochette est en cours d’envoi.';

  @override
  String get servantErrPickSeries => 'Choisissez une série ou un podcast.';

  @override
  String get servantStepFile => 'Votre message';

  @override
  String get servantFieldMessageTitle => 'Titre';

  @override
  String get servantFieldMessageTitleHint => 'Titre de votre message';

  @override
  String get servantFieldMessageDescription => 'Description (facultatif)';

  @override
  String get servantFieldMessageDescriptionHint => 'De quoi parle ce message ?';

  @override
  String get servantFieldLanguage => 'Langue du message';

  @override
  String get servantLangFr => 'Français';

  @override
  String get servantLangEn => 'English';

  @override
  String servantFieldThemes(int max) {
    return 'Thèmes (jusqu’à $max)';
  }

  @override
  String get servantNoThemes => 'Aucun thème disponible.';

  @override
  String get servantFieldCover => 'Pochette (facultatif)';

  @override
  String get servantCoverNone => 'Aucune : une image sera choisie pour vous.';

  @override
  String get servantCoverKept => 'Pochette actuelle';

  @override
  String get servantAddCover => 'Ajouter';

  @override
  String get servantRemove => 'Retirer';

  @override
  String get servantFieldSeries => 'Série ou podcast';

  @override
  String get servantSeriesNone => 'Aucune';

  @override
  String get servantSeriesExisting => 'Existante';

  @override
  String get servantSeriesNew => 'Nouvelle';

  @override
  String get servantSeriesEmptyPick =>
      'Vous n’avez pas encore de série ni de podcast : choisissez « Nouvelle ».';

  @override
  String get servantNewKindSeries => 'Série';

  @override
  String get servantNewKindPodcast => 'Podcast';

  @override
  String get servantCommentsOn => 'Autoriser les commentaires';

  @override
  String get servantProcessingNote =>
      'Votre fichier est en cours de conversion. Si vous publiez maintenant, le message apparaîtra dès la fin de la conversion.';

  @override
  String get servantPublishNow => 'Publier';

  @override
  String get servantSaveDraft => 'Enregistrer en brouillon';

  @override
  String get servantPublishExplain =>
      'Un message publié pendant le traitement apparaîtra dès la fin de la conversion. Un brouillon n’est visible que de vous.';

  @override
  String get servantPickAudio => 'Choisir un fichier audio';

  @override
  String get servantPickVideo => 'Choisir une vidéo';

  @override
  String get servantRecordAudio => 'Enregistrer un audio';

  @override
  String servantMaxMinutes(int minutes) {
    return '$minutes min maximum';
  }

  @override
  String get servantFileChecking => 'Vérification du fichier…';

  @override
  String servantFileUploading(int percent) {
    return 'Envoi en cours… $percent %';
  }

  @override
  String get servantFileProcessing =>
      'Conversion en cours : vous pouvez déjà remplir le message.';

  @override
  String get servantFileReady => 'Fichier prêt.';

  @override
  String get servantChangeFile => 'Changer';

  @override
  String get servantErrMediaFailed =>
      'Le traitement du fichier a échoué. Choisissez-en un autre.';

  @override
  String servantErrTooHeavy(String size) {
    return 'Ce fichier est trop lourd (maximum $size).';
  }

  @override
  String get servantErrUnreadable =>
      'Ce fichier est illisible. Choisissez-en un autre.';

  @override
  String servantErrVideoTooLong(int minutes) {
    return 'Votre vidéo dépasse $minutes minutes.';
  }

  @override
  String servantErrAudioTooLong(int minutes) {
    return 'Votre audio dépasse $minutes minutes.';
  }

  @override
  String get servantViewPageShort => 'Ma page publique';

  @override
  String get servantEditProfileShort => 'Modifier le profil';

  @override
  String get servantDraftShort => 'Brouillon';

  @override
  String get servantDraftOnlyYou =>
      'Un brouillon n’est visible que de vous. Vous pourrez le publier plus tard depuis Mon espace.';

  @override
  String get sbatchNewSeriesTitle => 'Nouvelle série';

  @override
  String get sbatchNewPodcastTitle => 'Nouveau podcast';

  @override
  String get sbatchAddTitle => 'Ajouter des épisodes';

  @override
  String sbatchStepOf(int n, String label) {
    return 'Étape $n sur 3 · $label';
  }

  @override
  String get sbatchStepSeries => 'La série';

  @override
  String get sbatchStepPodcast => 'Le podcast';

  @override
  String get sbatchStepEpisodes => 'Les épisodes';

  @override
  String get sbatchStepReview => 'Vérifier et publier';

  @override
  String get sbatchSeriesIntro =>
      'Ces informations valent pour tous les épisodes : vous ne les saisissez qu’une fois.';

  @override
  String get sbatchKind => 'Type';

  @override
  String get sbatchFieldTitle => 'Nom';

  @override
  String get sbatchTitleHintSeries => 'Ex. : La foi qui agit';

  @override
  String get sbatchTitleHintPodcast => 'Ex. : Une parole pour aujourd’hui';

  @override
  String get sbatchFieldDescription => 'Description';

  @override
  String get sbatchDescriptionHint =>
      'En quelques mots, de quoi parle-t-elle ?';

  @override
  String get sbatchCoverNone =>
      'Aucune image : une pochette est créée automatiquement.';

  @override
  String get sbatchNextEpisodes => 'Suivant : les épisodes';

  @override
  String get sbatchNextReview => 'Suivant : vérifier';

  @override
  String get sbatchBack => 'Retour';

  @override
  String get sbatchEpisodesIntro =>
      'Ajoutez tous vos fichiers d’un coup. Pendant l’envoi, donnez à chaque épisode son titre et une courte description.';

  @override
  String get sbatchAddAudios => 'Ajouter des audios';

  @override
  String get sbatchAddVideos => 'Ajouter des vidéos';

  @override
  String get sbatchAddMore => 'Ajouter d’autres épisodes';

  @override
  String sbatchOnline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count épisodes déjà en ligne : les nouveaux viennent à la suite.',
      one: '1 épisode déjà en ligne : les nouveaux viennent à la suite.',
    );
    return '$_temp0';
  }

  @override
  String sbatchEpisodeN(int n) {
    return 'Épisode $n';
  }

  @override
  String get sbatchEpisodeTitleHint => 'Titre de l’épisode';

  @override
  String get sbatchEpisodeDescHint => 'Description (conseillée)';

  @override
  String get sbatchToComplete => 'À compléter';

  @override
  String get sbatchWaiting => 'En attente d’envoi…';

  @override
  String get sbatchSaved => 'Envoyé et enregistré en brouillon.';

  @override
  String get sbatchSavedProcessing =>
      'Envoyé et enregistré ; conversion en cours.';

  @override
  String get sbatchRemove => 'Retirer';

  @override
  String get sbatchRemoveTitle => 'Retirer cet épisode ?';

  @override
  String sbatchRemoveBody(String title) {
    return '« $title » sera retiré de la série.';
  }

  @override
  String get sbatchRetry => 'Réessayer';

  @override
  String get sbatchDragHint => 'Maintenez ≡ et glissez pour changer l’ordre.';

  @override
  String get sbatchErrNoEpisode =>
      'Ajoutez au moins un fichier audio ou vidéo.';

  @override
  String sbatchErrUploading(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count fichiers sont encore en cours d’envoi : patientez, le bouton s’activera tout seul.',
      one:
          '1 fichier est encore en cours d’envoi : patientez, le bouton s’activera tout seul.',
    );
    return '$_temp0';
  }

  @override
  String sbatchErrNoTitle(int n) {
    return 'Épisode $n : ajoutez un titre.';
  }

  @override
  String sbatchErrFailed(int n) {
    return 'Épisode $n : le fichier n’a pas pu être envoyé ou lu. Réessayez ou retirez-le.';
  }

  @override
  String get sbatchReviewIntro =>
      'Dernier coup d’œil : les épisodes seront publiés dans cet ordre. Touchez un épisode pour le modifier.';

  @override
  String sbatchSummary(int count, String duration) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux épisodes · $duration',
      one: '1 nouvel épisode · $duration',
    );
    return '$_temp0';
  }

  @override
  String get sbatchNoTitle => 'Sans titre';

  @override
  String get sbatchNoDescription => 'sans description';

  @override
  String sbatchPublishAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Publier les $count épisodes',
      one: 'Publier l’épisode',
    );
    return '$_temp0';
  }

  @override
  String get sbatchKeepDraft => 'Garder en brouillon';

  @override
  String sbatchPublished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count épisodes publiés.',
      one: 'Épisode publié.',
    );
    return '$_temp0';
  }

  @override
  String get sbatchPublishedProcessing =>
      'Publié : les épisodes encore en conversion apparaîtront dès qu’ils seront prêts.';

  @override
  String get sbatchDraftKept =>
      'Brouillon enregistré. Reprenez-le quand vous voulez depuis Mon espace.';

  @override
  String get sbatchLeaveTitle => 'Des fichiers sont encore en cours d’envoi';

  @override
  String get sbatchLeaveBody =>
      'Si vous quittez maintenant, ces envois s’arrêtent. Les épisodes déjà envoyés restent enregistrés en brouillon.';

  @override
  String get sbatchLeaveConfirm => 'Quitter quand même';

  @override
  String get sbatchLeaveStay => 'Rester';

  @override
  String get sbatchChooseTitle => 'Que voulez-vous publier ?';

  @override
  String get sbatchChooseMessage => 'Un message seul';

  @override
  String get sbatchChooseSeries => 'Une série (plusieurs épisodes)';

  @override
  String get sbatchChoosePodcast => 'Un podcast (plusieurs épisodes)';

  @override
  String get sbatchPublishCta => 'Publier';

  @override
  String sbatchInProgress(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '« $title » : $count épisodes en brouillon',
      one: '« $title » : 1 épisode en brouillon',
    );
    return '$_temp0';
  }

  @override
  String get sbatchResume => 'Reprendre';

  @override
  String sbatchDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brouillons',
      one: '1 brouillon',
    );
    return '$_temp0';
  }

  @override
  String get shelfEpisodesTitle => 'Épisodes';

  @override
  String shelfEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count épisodes',
      one: '1 épisode',
      zero: 'Aucun épisode',
    );
    return '$_temp0';
  }

  @override
  String shelfOnline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count en ligne',
      one: '1 en ligne',
    );
    return '$_temp0';
  }

  @override
  String get shelfEdit => 'Modifier';

  @override
  String get shelfReorder => 'Ordre';

  @override
  String get shelfDelete => 'Supprimer';

  @override
  String get shelfReorderHint =>
      'Maintenez ≡ et glissez les épisodes, puis enregistrez.';

  @override
  String get shelfSaveOrder => 'Enregistrer l’ordre';

  @override
  String get shelfOrderSaved => 'Ordre enregistré.';

  @override
  String shelfDraftsBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count épisodes attendent en brouillon.',
      one: '1 épisode attend en brouillon.',
    );
    return '$_temp0';
  }

  @override
  String shelfPublishDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tout publier',
      one: 'Publier',
    );
    return '$_temp0';
  }

  @override
  String get shelfEmptyTitle => 'Aucun épisode pour le moment';

  @override
  String get shelfEmptyBody =>
      'Ajoutez vos fichiers : chacun aura son titre et sa description.';

  @override
  String get shelfNotEmptyNote =>
      'Pour supprimer cette série, retirez d’abord ses épisodes.';

  @override
  String get shelfEditSeriesTitle => 'Modifier la série';

  @override
  String get shelfEditPodcastTitle => 'Modifier le podcast';

  @override
  String get shelfSaved => 'Modifications enregistrées.';

  @override
  String get shelfNotFound => 'Cette série n’existe plus.';

  @override
  String get publishSectionTitle => 'Publier';

  @override
  String get publishTileMessage => 'Message';

  @override
  String get publishTileMessageSub => 'Un seul fichier';

  @override
  String get publishTileSeries => 'Série';

  @override
  String get publishTilePodcast => 'Podcast';

  @override
  String get publishTileManySub => 'Plusieurs épisodes';

  @override
  String get allTestimoniesEmpty => 'Aucun témoignage publié pour le moment.';

  @override
  String get welcomeFollowTitle => 'Qui voulez-vous suivre ?';

  @override
  String get welcomeTabChurches => 'Églises';

  @override
  String get welcomeTabServants => 'Serviteurs';

  @override
  String get welcomeSearchServant => 'Rechercher un serviteur';

  @override
  String get welcomeNoServants => 'Aucun serviteur pour le moment.';

  @override
  String get welcomeNoServantResult => 'Aucun serviteur trouvé.';

  @override
  String get welcomeAllServants => 'Tous les serviteurs';

  @override
  String get welcomeContinue => 'Continuer';

  @override
  String welcomeFollowCountAndContinue(int count) {
    return 'Suivre $count et continuer';
  }

  @override
  String get welcomeNeedsTitle => 'Que vivez-vous en ce moment ?';

  @override
  String get welcomeNeedsSubtitle =>
      'Si vous le souhaitez, choisissez : votre accueil vous proposera des messages pour vous accompagner.';

  @override
  String get welcomeNeedsPrivate =>
      'Ce choix reste sur votre téléphone. Vous pourrez le changer depuis l’accueil.';

  @override
  String get welcomeStart => 'Commencer';

  @override
  String welcomeStepSemantics(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String get homeFollowCardTitle => 'Suivez vos églises et serviteurs';

  @override
  String get homeFollowCardMessage =>
      'Leurs nouveaux messages arriveront ici, en premier.';

  @override
  String get homeFollowCardAction => 'Choisir qui suivre';

  @override
  String get homeNeedsCardTitle => 'Que vivez-vous en ce moment ?';

  @override
  String get homeNeedsCardMessage =>
      'Un toucher suffit : votre accueil s’adapte. Ce choix reste sur votre téléphone.';

  @override
  String get homeNeedsCardAll => 'Tout voir';

  @override
  String get homeNeedsReviewTitle => 'Vivez-vous toujours ceci ?';

  @override
  String get homeNeedsReviewKeep => 'Oui, toujours';

  @override
  String get homeNeedsReviewChange => 'Modifier';

  @override
  String get homeCardClose => 'Fermer';

  @override
  String get homeNeedsEdit => 'Modifier';

  @override
  String get homeForYou => 'Pour vous';

  @override
  String get homeForYouSubtitle =>
      'Selon ce que vous vivez et ce que vous écoutez';

  @override
  String homeForYouBecauseNeed(String need) {
    return 'Vous vivez : $need';
  }

  @override
  String homeForYouBecauseListened(String name) {
    return 'Vous avez écouté $name';
  }

  @override
  String get homeDiscoverForYou => 'Églises et serviteurs pour vous';

  @override
  String get homeDiscoverForYouSubtitle => 'Que vous ne suivez pas encore';

  @override
  String get homeDiscoverServant => 'Serviteur';

  @override
  String get companionChannelName => 'Suggestions';

  @override
  String get companionChannelDescription =>
      'Un message à reprendre ou pour ce que vous vivez, une fois de temps en temps';

  @override
  String get companionResumeTitle => 'Reprenez votre écoute';

  @override
  String companionResumeBody(String duration, String title) {
    return 'Il vous reste $duration de « $title »';
  }

  @override
  String companionResumeBodyShort(String title) {
    return 'Vous n\'avez pas fini « $title »';
  }

  @override
  String get companionNeedsTitle => 'Un message pour ce que vous vivez';

  @override
  String get companionNeedsBody =>
      'Des messages choisis pour vous, à écouter quand vous le souhaitez.';

  @override
  String get profileSuggestions => 'Suggestions';

  @override
  String get profileSuggestionsSubtitle =>
      'Une notification de temps en temps, jamais la nuit';

  @override
  String get companionSettingsPhone => 'Sur ce téléphone';

  @override
  String get companionSettingsPhoneFooter =>
      'Au plus une suggestion par jour, entre 7 h et 20 h. Ce que vous vivez reste sur ce téléphone.';

  @override
  String get companionSettingsAccount => 'Avec votre compte';

  @override
  String get companionSettingsAccountFooter =>
      'Envoyées selon les églises et serviteurs que vous suivez et ce que vous écoutez.';

  @override
  String get companionSettingsLoginFooter =>
      'Connectez-vous pour recevoir aussi ces suggestions.';

  @override
  String get companionSettingsOffFooter =>
      'Activez « Notifications Eclesify » dans le Profil pour recevoir les suggestions.';

  @override
  String get companionResume => 'Reprendre l\'écoute';

  @override
  String get companionResumeSubtitle => 'Un message commencé et pas fini';

  @override
  String get companionNeeds => 'Pour ce que vous vivez';

  @override
  String get companionNeedsSubtitle =>
      'Des messages sur ce que vous avez choisi';

  @override
  String get companionPopular => 'Populaire chez vous';

  @override
  String get companionPopularSubtitle =>
      'Le message le plus écouté de vos églises';

  @override
  String get companionTestimony => 'Témoignages';

  @override
  String get companionTestimonySubtitle =>
      'Quand un message écouté touche des vies';

  @override
  String companionNeedsTeachingBody(String title, String author) {
    return '« $title » · $author';
  }

  @override
  String get offlineTitle => 'Vous êtes hors connexion';

  @override
  String get offlineMessage =>
      'Les pages déjà visitées restent consultables, et vos messages téléchargés s’écoutent sans réseau.';

  @override
  String get offlineOpenDownloads => 'Accéder à mes téléchargements';

  @override
  String offlineDownloadsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages téléchargés',
      one: '1 message téléchargé',
      zero: 'Aucun message téléchargé pour l’instant',
    );
    return '$_temp0';
  }

  @override
  String get offlineAutoRetry =>
      'La page se recharge d’elle-même au retour du réseau.';

  @override
  String get offlineBanner => 'Hors connexion · pages enregistrées';

  @override
  String get onlineBanner => 'Connexion rétablie';

  @override
  String get youtubeUnavailable =>
      'Cette vidéo YouTube ne peut pas être lue dans Eclesify.';

  @override
  String get youtubeOpen => 'Ouvrir dans YouTube';

  @override
  String get homeFilterFilms => 'Films';

  @override
  String get homeFilterDocumentaries => 'Documentaires';

  @override
  String get homeFilterDramas => 'Dramas';

  @override
  String get homeFilms => 'Films et séries';

  @override
  String get homeFilmsSubtitle =>
      'Films, documentaires et dramas des ministères';

  @override
  String get homeGenreEmptyTitle => 'Rien pour l’instant';

  @override
  String get homeGenreEmptyMessage =>
      'Les ministères n’ont encore rien publié ici. Revenez bientôt.';

  @override
  String filmGenre(String genre) {
    String _temp0 = intl.Intl.selectLogic(genre, {
      'FILM': 'Film',
      'DOCUMENTARY': 'Documentaire',
      'DRAMA': 'Drama',
      'other': 'Vidéo',
    });
    return '$_temp0';
  }

  @override
  String filmAgeBadge(String rating) {
    String _temp0 = intl.Intl.selectLogic(rating, {
      'AGE_12': '12+',
      'AGE_16': '16+',
      'other': 'Tous publics',
    });
    return '$_temp0';
  }

  @override
  String filmAgeLong(String rating) {
    String _temp0 = intl.Intl.selectLogic(rating, {
      'AGE_12': 'Déconseillé aux moins de 12 ans',
      'AGE_16': 'Déconseillé aux moins de 16 ans',
      'other': 'Tout public',
    });
    return '$_temp0';
  }

  @override
  String filmEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count épisodes',
      one: '1 épisode',
    );
    return '$_temp0';
  }
}
