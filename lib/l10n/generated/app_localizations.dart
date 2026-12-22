import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @commonOk.
  ///
  /// In fr, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get commonClose;

  /// No description provided for @commonRetry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get commonRetry;

  /// No description provided for @commonSave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get commonDelete;

  /// No description provided for @commonContinue.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get commonContinue;

  /// No description provided for @commonShare.
  ///
  /// In fr, this message translates to:
  /// **'Partager'**
  String get commonShare;

  /// No description provided for @commonCopy.
  ///
  /// In fr, this message translates to:
  /// **'Copier'**
  String get commonCopy;

  /// No description provided for @commonSeeAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout voir'**
  String get commonSeeAll;

  /// No description provided for @commonBack.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get commonBack;

  /// No description provided for @commonLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement…'**
  String get commonLoading;

  /// No description provided for @languageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get languageTitle;

  /// No description provided for @languageAutomatic.
  ///
  /// In fr, this message translates to:
  /// **'Automatique (langue du téléphone)'**
  String get languageAutomatic;

  /// No description provided for @languageAutomaticShort.
  ///
  /// In fr, this message translates to:
  /// **'Automatique'**
  String get languageAutomaticShort;

  /// No description provided for @languageFrench.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get languageFrench;

  /// No description provided for @languageEnglish.
  ///
  /// In fr, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageSheetHint.
  ///
  /// In fr, this message translates to:
  /// **'L’app et les données de l’app s’affichent dans cette langue. Les messages publiés dans une autre langue restent visibles.'**
  String get languageSheetHint;

  /// No description provided for @languageSyncFailed.
  ///
  /// In fr, this message translates to:
  /// **'Langue changée sur ce téléphone. Elle sera enregistrée sur votre compte à la prochaine connexion.'**
  String get languageSyncFailed;

  /// No description provided for @contentLanguageBadgeSemantics.
  ///
  /// In fr, this message translates to:
  /// **'{language, select, fr{Message en français} en{Message en anglais} other{Message dans une autre langue}}'**
  String contentLanguageBadgeSemantics(String language);

  /// No description provided for @contentLanguageFilterAll.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les langues'**
  String get contentLanguageFilterAll;

  /// No description provided for @contentLanguageFilterLabel.
  ///
  /// In fr, this message translates to:
  /// **'Langue des messages'**
  String get contentLanguageFilterLabel;

  /// No description provided for @appTitle.
  ///
  /// In fr, this message translates to:
  /// **'Eclesify'**
  String get appTitle;

  /// No description provided for @liveInAppNotice.
  ///
  /// In fr, this message translates to:
  /// **'{church} est en direct : {title}'**
  String liveInAppNotice(String church, String title);

  /// No description provided for @liveInAppNoticeWatch.
  ///
  /// In fr, this message translates to:
  /// **'Regarder'**
  String get liveInAppNoticeWatch;

  /// No description provided for @loginNewCodeSent.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau code envoyé au {phone}.'**
  String loginNewCodeSent(String phone);

  /// No description provided for @loginLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get loginLater;

  /// No description provided for @loginTagline.
  ///
  /// In fr, this message translates to:
  /// **'Écoutez la Parole, où que vous soyez.'**
  String get loginTagline;

  /// No description provided for @loginIntro.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour suivre vos églises, télécharger les enseignements et faire des dons.'**
  String get loginIntro;

  /// No description provided for @loginPhoneLabel.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone'**
  String get loginPhoneLabel;

  /// No description provided for @loginGetCode.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir un code'**
  String get loginGetCode;

  /// No description provided for @loginContinueWithoutAccount.
  ///
  /// In fr, this message translates to:
  /// **'Continuer sans compte'**
  String get loginContinueWithoutAccount;

  /// No description provided for @loginCodeSentTo.
  ///
  /// In fr, this message translates to:
  /// **'Code envoyé par SMS au '**
  String get loginCodeSentTo;

  /// No description provided for @authDeletionCancelledWelcome.
  ///
  /// In fr, this message translates to:
  /// **'Bon retour ! La suppression de votre compte a été annulée.'**
  String get authDeletionCancelledWelcome;

  /// No description provided for @loginResendIn.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code dans {time}'**
  String loginResendIn(String time);

  /// No description provided for @loginResend.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code'**
  String get loginResend;

  /// No description provided for @loginCodeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code'**
  String get loginCodeTitle;

  /// No description provided for @loginEditNumber.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get loginEditNumber;

  /// No description provided for @loginChangeNumber.
  ///
  /// In fr, this message translates to:
  /// **'Changer de numéro'**
  String get loginChangeNumber;

  /// No description provided for @loginCodeNotReceived.
  ///
  /// In fr, this message translates to:
  /// **'Code non reçu ?'**
  String get loginCodeNotReceived;

  /// No description provided for @codeHelpResendSms.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le SMS'**
  String get codeHelpResendSms;

  /// No description provided for @codeHelpResendFromLogin.
  ///
  /// In fr, this message translates to:
  /// **'Revenez à l’écran de connexion et demandez un nouveau code'**
  String get codeHelpResendFromLogin;

  /// No description provided for @codeHelpAvailableIn.
  ///
  /// In fr, this message translates to:
  /// **'Disponible dans {time}'**
  String codeHelpAvailableIn(String time);

  /// No description provided for @codeHelpResendSameNumber.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir un nouveau code au même numéro'**
  String get codeHelpResendSameNumber;

  /// No description provided for @codeHelpVoiceTag.
  ///
  /// In fr, this message translates to:
  /// **'TÉL'**
  String get codeHelpVoiceTag;

  /// No description provided for @codeHelpVoiceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir un appel vocal'**
  String get codeHelpVoiceTitle;

  /// No description provided for @codeHelpVoiceDesc.
  ///
  /// In fr, this message translates to:
  /// **'Un appel automatique vous dicte le code'**
  String get codeHelpVoiceDesc;

  /// No description provided for @codeHelpVoiceUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'L’appel vocal n’est pas encore disponible. Renvoyez le SMS ou utilisez votre e-mail de secours.'**
  String get codeHelpVoiceUnavailable;

  /// No description provided for @codeHelpEmailTitle.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir un code par e-mail'**
  String get codeHelpEmailTitle;

  /// No description provided for @codeHelpEmailDesc.
  ///
  /// In fr, this message translates to:
  /// **'Sur votre e-mail de secours, si vous en avez ajouté un'**
  String get codeHelpEmailDesc;

  /// No description provided for @codeHelpCheckNumberTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier le numéro saisi'**
  String get codeHelpCheckNumberTitle;

  /// No description provided for @codeHelpCheckNumberDesc.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur de chiffre est vite arrivée'**
  String get codeHelpCheckNumberDesc;

  /// No description provided for @codeHelpTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’avez pas reçu le code ?'**
  String get codeHelpTitle;

  /// No description provided for @codeHelpLead.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une autre façon de le recevoir.'**
  String get codeHelpLead;

  /// No description provided for @codeHelpLeadWithPhone.
  ///
  /// In fr, this message translates to:
  /// **'Il a été envoyé au {phone}. Choisissez une autre façon de le recevoir.'**
  String codeHelpLeadWithPhone(String phone);

  /// No description provided for @codeHelpLostNumber.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’avez plus accès à ce numéro ?'**
  String get codeHelpLostNumber;

  /// No description provided for @codeHelpChangedNumber.
  ///
  /// In fr, this message translates to:
  /// **'J’ai changé de numéro'**
  String get codeHelpChangedNumber;

  /// No description provided for @recoverInvalidEmail.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez une adresse e-mail valide.'**
  String get recoverInvalidEmail;

  /// No description provided for @recoverEmailResent.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel e-mail envoyé.'**
  String get recoverEmailResent;

  /// No description provided for @recoverDone.
  ///
  /// In fr, this message translates to:
  /// **'Compte récupéré : votre nouveau numéro est enregistré.'**
  String get recoverDone;

  /// No description provided for @recoverTitle.
  ///
  /// In fr, this message translates to:
  /// **'Récupérer mon compte'**
  String get recoverTitle;

  /// No description provided for @recoverEmailLead.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez l’e-mail de secours ajouté à votre profil. Nous y enverrons un code.'**
  String get recoverEmailLead;

  /// No description provided for @recoverCheckEmailTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez vos e-mails'**
  String get recoverCheckEmailTitle;

  /// No description provided for @recoverCheckEmailLead.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le code envoyé à {email}. Il est valable 15 minutes.'**
  String recoverCheckEmailLead(String email);

  /// No description provided for @recoverNewNumberTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre nouveau numéro'**
  String get recoverNewNumberTitle;

  /// No description provided for @recoverNewNumberLead.
  ///
  /// In fr, this message translates to:
  /// **'Il remplacera l’ancien pour vous connecter.'**
  String get recoverNewNumberLead;

  /// No description provided for @recoverSmsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Code SMS'**
  String get recoverSmsTitle;

  /// No description provided for @recoverSmsLead.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le code envoyé au {phone}.'**
  String recoverSmsLead(String phone);

  /// No description provided for @recoverSmsNewNumber.
  ///
  /// In fr, this message translates to:
  /// **'nouveau numéro'**
  String get recoverSmsNewNumber;

  /// No description provided for @recoverStep.
  ///
  /// In fr, this message translates to:
  /// **'Étape {step} sur {total}'**
  String recoverStep(int step, int total);

  /// No description provided for @recoverEmailLabel.
  ///
  /// In fr, this message translates to:
  /// **'E-mail de secours'**
  String get recoverEmailLabel;

  /// No description provided for @recoverEmailPlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'awa@exemple.com'**
  String get recoverEmailPlaceholder;

  /// No description provided for @recoverNoEmail.
  ///
  /// In fr, this message translates to:
  /// **'Pas d’e-mail de secours ? Contactez le support : nous vérifierons votre identité avec votre église.'**
  String get recoverNoEmail;

  /// No description provided for @recoverResendEmailIn.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer l’e-mail dans {time}'**
  String recoverResendEmailIn(String time);

  /// No description provided for @recoverResendEmail.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer l’e-mail'**
  String get recoverResendEmail;

  /// No description provided for @recoverNothingReceived.
  ///
  /// In fr, this message translates to:
  /// **'Rien reçu ? Regardez dans les courriers indésirables, ou vérifiez l’adresse saisie.'**
  String get recoverNothingReceived;

  /// No description provided for @recoverNewNumberLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau numéro'**
  String get recoverNewNumberLabel;

  /// No description provided for @recoverNewNumberHint.
  ///
  /// In fr, this message translates to:
  /// **'Un dernier code SMS confirmera ce numéro. Vous retrouverez ensuite vos églises, téléchargements et dons.'**
  String get recoverNewNumberHint;

  /// No description provided for @recoverResendSmsIn.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le SMS dans {time}'**
  String recoverResendSmsIn(String time);

  /// No description provided for @recoverGetSmsCode.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir un code SMS'**
  String get recoverGetSmsCode;

  /// No description provided for @avatarUnsupportedFormat.
  ///
  /// In fr, this message translates to:
  /// **'Format non pris en charge : choisissez une photo JPEG, PNG ou WebP.'**
  String get avatarUnsupportedFormat;

  /// No description provided for @avatarTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Photo trop lourde : 5 Mo maximum.'**
  String get avatarTooLarge;

  /// No description provided for @avatarTitle.
  ///
  /// In fr, this message translates to:
  /// **'Photo de profil'**
  String get avatarTitle;

  /// No description provided for @avatarTakePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Prendre un selfie'**
  String get avatarTakePhoto;

  /// No description provided for @avatarSheetMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre photo est un selfie : elle s’affiche aussi sur vos profils d’intercesseur et de serviteur.'**
  String get avatarSheetMessage;

  /// No description provided for @avatarSelfieLabel.
  ///
  /// In fr, this message translates to:
  /// **'Votre photo'**
  String get avatarSelfieLabel;

  /// No description provided for @avatarSelfieTake.
  ///
  /// In fr, this message translates to:
  /// **'Prendre mon selfie'**
  String get avatarSelfieTake;

  /// No description provided for @avatarSelfieChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer mon selfie'**
  String get avatarSelfieChange;

  /// No description provided for @avatarSelfieNote.
  ///
  /// In fr, this message translates to:
  /// **'C’est la même photo partout : votre selfie. Facultatif.'**
  String get avatarSelfieNote;

  /// No description provided for @avatarRemovePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la photo'**
  String get avatarRemovePhoto;

  /// No description provided for @avatarRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Photo de profil supprimée.'**
  String get avatarRemoved;

  /// No description provided for @avatarPermissionDenied.
  ///
  /// In fr, this message translates to:
  /// **'Pour choisir une photo, autorisez Eclesify dans les réglages du téléphone.'**
  String get avatarPermissionDenied;

  /// No description provided for @avatarCameraUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'L’appareil photo ne s’ouvre pas pour l’instant. Réessayez dans un instant.'**
  String get avatarCameraUnavailable;

  /// No description provided for @avatarUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Photo de profil mise à jour.'**
  String get avatarUpdated;

  /// No description provided for @avatarInitialsSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Photo de profil : initiales'**
  String get avatarInitialsSemantics;

  /// No description provided for @avatarUploading.
  ///
  /// In fr, this message translates to:
  /// **'Envoi de la photo'**
  String get avatarUploading;

  /// No description provided for @avatarChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer la photo de profil'**
  String get avatarChange;

  /// No description provided for @avatarMyProfile.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get avatarMyProfile;

  /// No description provided for @editProfileSaved.
  ///
  /// In fr, this message translates to:
  /// **'Profil enregistré.'**
  String get editProfileSaved;

  /// No description provided for @profileEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le profil'**
  String get profileEdit;

  /// No description provided for @editProfileUploadingPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Envoi de la photo…'**
  String get editProfileUploadingPhoto;

  /// No description provided for @editProfileAddPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une photo'**
  String get editProfileAddPhoto;

  /// No description provided for @editProfileChangePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la photo'**
  String get editProfileChangePhoto;

  /// No description provided for @editProfileFirstName.
  ///
  /// In fr, this message translates to:
  /// **'Prénom'**
  String get editProfileFirstName;

  /// No description provided for @editProfileLastName.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get editProfileLastName;

  /// No description provided for @editProfileRecoveryEmail.
  ///
  /// In fr, this message translates to:
  /// **'E-mail de secours (facultatif)'**
  String get editProfileRecoveryEmail;

  /// No description provided for @editProfileRecoveryEmailHint.
  ///
  /// In fr, this message translates to:
  /// **'Si vous perdez votre numéro, il permet de récupérer votre compte et vos téléchargements.'**
  String get editProfileRecoveryEmailHint;

  /// No description provided for @profileNoPhone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun'**
  String get profileNoPhone;

  /// No description provided for @editProfileChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer'**
  String get editProfileChange;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get deleteAccountTitle;

  /// No description provided for @phoneChangeLead.
  ///
  /// In fr, this message translates to:
  /// **'Vos églises suivies, vos téléchargements et vos dons restent sur votre compte.'**
  String get phoneChangeLead;

  /// No description provided for @phoneChangeCurrent.
  ///
  /// In fr, this message translates to:
  /// **'Numéro actuel'**
  String get phoneChangeCurrent;

  /// No description provided for @phoneChangeHint.
  ///
  /// In fr, this message translates to:
  /// **'Un code va être envoyé par SMS à ce nouveau numéro pour vérifier qu’il vous appartient.'**
  String get phoneChangeHint;

  /// No description provided for @phoneChangeCodeSentTo.
  ///
  /// In fr, this message translates to:
  /// **'Code envoyé au '**
  String get phoneChangeCodeSentTo;

  /// No description provided for @phoneChangeConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau numéro confirmé.'**
  String get phoneChangeConfirmed;

  /// No description provided for @phoneChangeEditNumber.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le numéro'**
  String get phoneChangeEditNumber;

  /// No description provided for @deleteNewCodeSent.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau code envoyé.'**
  String get deleteNewCodeSent;

  /// No description provided for @deleteImmediateConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer immédiatement ?'**
  String get deleteImmediateConfirmTitle;

  /// No description provided for @deleteImmediateConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte sera effacé tout de suite, sans possibilité de retour.'**
  String get deleteImmediateConfirmBody;

  /// No description provided for @deleteIntroLead.
  ///
  /// In fr, this message translates to:
  /// **'Cette action est définitive. Vous pourrez toujours écouter sans compte.'**
  String get deleteIntroLead;

  /// No description provided for @deleteCodeWillBeSent.
  ///
  /// In fr, this message translates to:
  /// **'Un code de confirmation vous sera envoyé par SMS.'**
  String get deleteCodeWillBeSent;

  /// No description provided for @deleteWillBeDeleted.
  ///
  /// In fr, this message translates to:
  /// **'SERA SUPPRIMÉ'**
  String get deleteWillBeDeleted;

  /// No description provided for @deleteItemProfile.
  ///
  /// In fr, this message translates to:
  /// **'Votre profil, votre photo et votre numéro'**
  String get deleteItemProfile;

  /// No description provided for @deleteItemFollows.
  ///
  /// In fr, this message translates to:
  /// **'Vos églises et prédicateurs suivis, vos J’aime'**
  String get deleteItemFollows;

  /// No description provided for @deleteItemHistory.
  ///
  /// In fr, this message translates to:
  /// **'Votre historique et vos reprises de lecture'**
  String get deleteItemHistory;

  /// No description provided for @deleteItemComments.
  ///
  /// In fr, this message translates to:
  /// **'Vos commentaires (remplacés par « Commentaire supprimé »)'**
  String get deleteItemComments;

  /// No description provided for @deleteWillBeKept.
  ///
  /// In fr, this message translates to:
  /// **'SERA CONSERVÉ'**
  String get deleteWillBeKept;

  /// No description provided for @deleteKeptReceipts.
  ///
  /// In fr, this message translates to:
  /// **'Les reçus de vos dons, sans votre nom ni votre numéro, pour la comptabilité des églises.'**
  String get deleteKeptReceipts;

  /// No description provided for @deleteWhyLeaving.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi partez-vous ? (facultatif)'**
  String get deleteWhyLeaving;

  /// No description provided for @deleteUnderstand.
  ///
  /// In fr, this message translates to:
  /// **'Je comprends que la suppression est définitive.'**
  String get deleteUnderstand;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Confirmez la suppression'**
  String get deleteConfirmTitle;

  /// No description provided for @deleteEnterSmsCode.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le code envoyé par SMS au {phone}.'**
  String deleteEnterSmsCode(String phone);

  /// No description provided for @deleteAccountNumber.
  ///
  /// In fr, this message translates to:
  /// **'numéro de votre compte'**
  String get deleteAccountNumber;

  /// No description provided for @deleteEnterPassword.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le mot de passe de votre compte.'**
  String get deleteEnterPassword;

  /// No description provided for @deleteInDays.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer dans {days} jours'**
  String deleteInDays(int days);

  /// No description provided for @deleteImmediately.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer immédiatement'**
  String get deleteImmediately;

  /// No description provided for @deletePassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get deletePassword;

  /// No description provided for @deleteScheduledInfo.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes déconnecté partout. Changé d’avis ? Reconnectez-vous avant le {date} : la suppression sera annulée.'**
  String deleteScheduledInfo(String date);

  /// No description provided for @deleteImmediateInfo.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte est effacé tout de suite, sans retour possible.'**
  String get deleteImmediateInfo;

  /// No description provided for @deleteDoneDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte a été supprimé'**
  String get deleteDoneDeleted;

  /// No description provided for @deleteDoneScheduled.
  ///
  /// In fr, this message translates to:
  /// **'Suppression programmée'**
  String get deleteDoneScheduled;

  /// No description provided for @deleteDoneDeletedBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos données personnelles ont été effacées. Merci d’avoir écouté la Parole avec Eclesify. Vous pouvez continuer à écouter sans compte.'**
  String get deleteDoneDeletedBody;

  /// No description provided for @deleteDoneScheduledBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte sera supprimé le {date}. Vous avez été déconnecté de tous vos appareils. Pour annuler, reconnectez-vous simplement avec votre numéro avant cette date.'**
  String deleteDoneScheduledBody(String date);

  /// No description provided for @deleteDoneScheduledBodyNoDate.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte sera supprimé dans 30 jours. Vous avez été déconnecté de tous vos appareils. Pour annuler, reconnectez-vous simplement avec votre numéro avant cette date.'**
  String get deleteDoneScheduledBodyNoDate;

  /// No description provided for @deleteFinish.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get deleteFinish;

  /// No description provided for @deleteBlockedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Une étape avant de supprimer votre compte'**
  String get deleteBlockedTitle;

  /// No description provided for @deleteBlockedSoleAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes le seul administrateur de {count, plural, =1{ce ministère} other{ces ministères}}. Nommez d’abord un autre administrateur depuis le back-office (Équipe), puis réessayez.'**
  String deleteBlockedSoleAdmin(int count);

  /// No description provided for @deleteReasonNotUseful.
  ///
  /// In fr, this message translates to:
  /// **'Je n’utilise plus l’application'**
  String get deleteReasonNotUseful;

  /// No description provided for @deleteReasonPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Je m’inquiète pour mes données'**
  String get deleteReasonPrivacy;

  /// No description provided for @deleteReasonNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Trop de notifications'**
  String get deleteReasonNotifications;

  /// No description provided for @deleteReasonOtherAccount.
  ///
  /// In fr, this message translates to:
  /// **'J’ai un autre compte'**
  String get deleteReasonOtherAccount;

  /// No description provided for @deleteReasonTechnical.
  ///
  /// In fr, this message translates to:
  /// **'L’application ne fonctionne pas bien'**
  String get deleteReasonTechnical;

  /// No description provided for @deleteReasonOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre raison'**
  String get deleteReasonOther;

  /// No description provided for @audioNotificationChannelName.
  ///
  /// In fr, this message translates to:
  /// **'Lecture Eclesify'**
  String get audioNotificationChannelName;

  /// No description provided for @profileTitle.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @profileBackHome.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get profileBackHome;

  /// No description provided for @profileWelcome.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue'**
  String get profileWelcome;

  /// No description provided for @profileListeningWithoutAccount.
  ///
  /// In fr, this message translates to:
  /// **'Écoute sans compte'**
  String get profileListeningWithoutAccount;

  /// No description provided for @profileFollowedChurches.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 église suivie} =1{1 église suivie} other{{count} églises suivies}}'**
  String profileFollowedChurches(int count);

  /// No description provided for @profileSignInWithNumber.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter avec mon numéro'**
  String get profileSignInWithNumber;

  /// No description provided for @profileMyChurch.
  ///
  /// In fr, this message translates to:
  /// **'Mon église'**
  String get profileMyChurch;

  /// No description provided for @profileAppearance.
  ///
  /// In fr, this message translates to:
  /// **'Apparence'**
  String get profileAppearance;

  /// No description provided for @profileAppearanceFooter.
  ///
  /// In fr, this message translates to:
  /// **'Automatique suit le réglage du téléphone (clair le jour, sombre le soir si activé).'**
  String get profileAppearanceFooter;

  /// No description provided for @profileAppearanceAutomatic.
  ///
  /// In fr, this message translates to:
  /// **'Automatique'**
  String get profileAppearanceAutomatic;

  /// No description provided for @profileAppearanceLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get profileAppearanceLight;

  /// No description provided for @profileAppearanceDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get profileAppearanceDark;

  /// No description provided for @profileDownloads.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargements'**
  String get profileDownloads;

  /// No description provided for @profileDownloadsUsed.
  ///
  /// In fr, this message translates to:
  /// **'{size} utilisés sur ce téléphone.'**
  String profileDownloadsUsed(String size);

  /// No description provided for @profileDownloadsFooter.
  ///
  /// In fr, this message translates to:
  /// **'La taille de chaque message s’affiche avant le téléchargement.'**
  String get profileDownloadsFooter;

  /// No description provided for @profileWifiOnly.
  ///
  /// In fr, this message translates to:
  /// **'Wi-Fi uniquement'**
  String get profileWifiOnly;

  /// No description provided for @profileWifiOnlySubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Préserve vos données mobiles'**
  String get profileWifiOnlySubtitle;

  /// No description provided for @profileAutoDownload.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger les nouveautés'**
  String get profileAutoDownload;

  /// No description provided for @profilePlayback.
  ///
  /// In fr, this message translates to:
  /// **'Lecture'**
  String get profilePlayback;

  /// No description provided for @profileMySpace.
  ///
  /// In fr, this message translates to:
  /// **'Mon espace'**
  String get profileMySpace;

  /// No description provided for @profilePlaybackData.
  ///
  /// In fr, this message translates to:
  /// **'Lecture et données'**
  String get profilePlaybackData;

  /// No description provided for @profilePreferences.
  ///
  /// In fr, this message translates to:
  /// **'Préférences'**
  String get profilePreferences;

  /// No description provided for @profileLiveReminderFooter.
  ///
  /// In fr, this message translates to:
  /// **'Rappel 10 min avant les directs prévus.'**
  String get profileLiveReminderFooter;

  /// No description provided for @profileDataSaver.
  ///
  /// In fr, this message translates to:
  /// **'Économie de data'**
  String get profileDataSaver;

  /// No description provided for @profileDataAuto.
  ///
  /// In fr, this message translates to:
  /// **'Auto'**
  String get profileDataAuto;

  /// No description provided for @profileDataEco.
  ///
  /// In fr, this message translates to:
  /// **'Économie'**
  String get profileDataEco;

  /// No description provided for @profileDataMax.
  ///
  /// In fr, this message translates to:
  /// **'Max'**
  String get profileDataMax;

  /// No description provided for @profileDataAutoFooter.
  ///
  /// In fr, this message translates to:
  /// **'Auto : la qualité s’adapte à votre réseau. Sur données mobiles, l’audio est léger et la vidéo plafonnée à 360p.'**
  String get profileDataAutoFooter;

  /// No description provided for @profileDataEcoFooter.
  ///
  /// In fr, this message translates to:
  /// **'Économie : audio léger et vidéo en 240p, sur tous les réseaux. Pas de préchargement de l’épisode suivant.'**
  String get profileDataEcoFooter;

  /// No description provided for @profileDataMaxFooter.
  ///
  /// In fr, this message translates to:
  /// **'Qualité max : meilleure qualité audio et vidéo, quel que soit le réseau. Consomme plus de données.'**
  String get profileDataMaxFooter;

  /// No description provided for @profileVideoAudioMobile.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo en audio seul'**
  String get profileVideoAudioMobile;

  /// No description provided for @profileVideoAudioMobileSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Sur données mobiles, les vidéos démarrent sans image'**
  String get profileVideoAudioMobileSubtitle;

  /// No description provided for @profileAutoDownloadSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Les derniers messages de vos églises'**
  String get profileAutoDownloadSubtitle;

  /// No description provided for @profileNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get profileNotifications;

  /// No description provided for @profileNotificationsFooter.
  ///
  /// In fr, this message translates to:
  /// **'Rappel 10 min avant les directs prévus. Sur iPhone, l’annonce « en direct » arrive quand Eclesify est ouverte ou vient d’être quittée.'**
  String get profileNotificationsFooter;

  /// No description provided for @profileLiveAlerts.
  ///
  /// In fr, this message translates to:
  /// **'Notifications Eclesify'**
  String get profileLiveAlerts;

  /// No description provided for @profileLiveAlertsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Directs, nouveautés, annonces et suggestions'**
  String get profileLiveAlertsSubtitle;

  /// No description provided for @profileMySeeds.
  ///
  /// In fr, this message translates to:
  /// **'Mes dons'**
  String get profileMySeeds;

  /// No description provided for @profileReceipts.
  ///
  /// In fr, this message translates to:
  /// **'Reçus'**
  String get profileReceipts;

  /// No description provided for @profileHelp.
  ///
  /// In fr, this message translates to:
  /// **'Aide et contact'**
  String get profileHelp;

  /// No description provided for @profileAbout.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get profileAbout;

  /// No description provided for @profileSignOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get profileSignOut;

  /// No description provided for @profileSignOutConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter ?'**
  String get profileSignOutConfirmTitle;

  /// No description provided for @profileSignOutConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos téléchargements restent sur ce téléphone.'**
  String get profileSignOutConfirmBody;

  /// No description provided for @exploreTitle.
  ///
  /// In fr, this message translates to:
  /// **'Explorer'**
  String get exploreTitle;

  /// No description provided for @exploreSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get exploreSearch;

  /// No description provided for @exploreSearchPlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Un besoin, un pasteur, une église…'**
  String get exploreSearchPlaceholder;

  /// No description provided for @exploreByNeed.
  ///
  /// In fr, this message translates to:
  /// **'Par besoin'**
  String get exploreByNeed;

  /// No description provided for @exploreByFormat.
  ///
  /// In fr, this message translates to:
  /// **'Par format'**
  String get exploreByFormat;

  /// No description provided for @exploreFormatAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio'**
  String get exploreFormatAudio;

  /// No description provided for @exploreFormatVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get exploreFormatVideo;

  /// No description provided for @exploreFormatSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries & podcasts'**
  String get exploreFormatSeries;

  /// No description provided for @exploreFormatShort.
  ///
  /// In fr, this message translates to:
  /// **'Courts (< 10 min)'**
  String get exploreFormatShort;

  /// No description provided for @explorePastors.
  ///
  /// In fr, this message translates to:
  /// **'Pasteurs'**
  String get explorePastors;

  /// No description provided for @exploreMostLiked.
  ///
  /// In fr, this message translates to:
  /// **'Les plus aimés'**
  String get exploreMostLiked;

  /// No description provided for @exploreMostShared.
  ///
  /// In fr, this message translates to:
  /// **'Les plus partagés'**
  String get exploreMostShared;

  /// No description provided for @exploreRising.
  ///
  /// In fr, this message translates to:
  /// **'En progression'**
  String get exploreRising;

  /// No description provided for @exploreVerifiedChurches.
  ///
  /// In fr, this message translates to:
  /// **'Églises vérifiées'**
  String get exploreVerifiedChurches;

  /// No description provided for @exploreThemeSemantics.
  ///
  /// In fr, this message translates to:
  /// **'{name}{count, plural, =0{} =1{, 1 messages} other{, {count} messages}}'**
  String exploreThemeSemantics(String name, int count);

  /// No description provided for @exploreThemeSoon.
  ///
  /// In fr, this message translates to:
  /// **'Bientôt'**
  String get exploreThemeSoon;

  /// No description provided for @exploreThemeCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 message} other{{count} messages}}'**
  String exploreThemeCount(int count);

  /// No description provided for @orgVerifiedMinistry.
  ///
  /// In fr, this message translates to:
  /// **'Ministère vérifié'**
  String get orgVerifiedMinistry;

  /// No description provided for @orgFollowers.
  ///
  /// In fr, this message translates to:
  /// **'{count} abonnés'**
  String orgFollowers(String count);

  /// No description provided for @orgFollowLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'suivre {name}'**
  String orgFollowLoginReason(String name);

  /// No description provided for @searchPlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get searchPlaceholder;

  /// No description provided for @searchTabAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout'**
  String get searchTabAll;

  /// No description provided for @searchTabTeachings.
  ///
  /// In fr, this message translates to:
  /// **'Prédications'**
  String get searchTabTeachings;

  /// No description provided for @searchTabPreachers.
  ///
  /// In fr, this message translates to:
  /// **'Pasteurs'**
  String get searchTabPreachers;

  /// No description provided for @searchTabChurches.
  ///
  /// In fr, this message translates to:
  /// **'Églises'**
  String get searchTabChurches;

  /// No description provided for @searchEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get searchEmptyTitle;

  /// No description provided for @searchEmptyMessage.
  ///
  /// In fr, this message translates to:
  /// **'Un besoin, un pasteur, une église ou le titre d’un message.'**
  String get searchEmptyMessage;

  /// No description provided for @searchRecent.
  ///
  /// In fr, this message translates to:
  /// **'RÉCENTES'**
  String get searchRecent;

  /// No description provided for @searchClear.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get searchClear;

  /// No description provided for @searchNoResults.
  ///
  /// In fr, this message translates to:
  /// **'Aucun résultat'**
  String get searchNoResults;

  /// No description provided for @searchNoResultsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Rien ne correspond à « {query} ».'**
  String searchNoResultsMessage(String query);

  /// No description provided for @searchResultCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 résultat} =1{1 résultat} other{{count} résultats}}'**
  String searchResultCount(int count);

  /// No description provided for @searchSeeAllTeachings.
  ///
  /// In fr, this message translates to:
  /// **'Voir les {count} prédications'**
  String searchSeeAllTeachings(int count);

  /// No description provided for @searchLanguageAll.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get searchLanguageAll;

  /// No description provided for @searchLanguageSemantics.
  ///
  /// In fr, this message translates to:
  /// **'{label} : {value}'**
  String searchLanguageSemantics(String label, String value);

  /// No description provided for @preacherTileFollowers.
  ///
  /// In fr, this message translates to:
  /// **'{count} abonnés'**
  String preacherTileFollowers(String count);

  /// No description provided for @preacherTileMessages.
  ///
  /// In fr, this message translates to:
  /// **'{count} messages'**
  String preacherTileMessages(int count);

  /// No description provided for @libraryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bibliothèque'**
  String get libraryTitle;

  /// No description provided for @libraryMyProfile.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get libraryMyProfile;

  /// No description provided for @libraryTabRecent.
  ///
  /// In fr, this message translates to:
  /// **'Récents'**
  String get libraryTabRecent;

  /// No description provided for @libraryTabFavorites.
  ///
  /// In fr, this message translates to:
  /// **'Favoris'**
  String get libraryTabFavorites;

  /// No description provided for @libraryTabDownloads.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargés'**
  String get libraryTabDownloads;

  /// No description provided for @libraryTabSubscriptions.
  ///
  /// In fr, this message translates to:
  /// **'Abonnements'**
  String get libraryTabSubscriptions;

  /// No description provided for @libraryNoFavorites.
  ///
  /// In fr, this message translates to:
  /// **'Aucun favori'**
  String get libraryNoFavorites;

  /// No description provided for @libraryNoFavoritesMessage.
  ///
  /// In fr, this message translates to:
  /// **'Touchez ♥ sur un message pour le retrouver ici.'**
  String get libraryNoFavoritesMessage;

  /// No description provided for @libraryFavoritesCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 message aimé} other{{count} messages aimés}}'**
  String libraryFavoritesCount(int count);

  /// No description provided for @libraryUnlike.
  ///
  /// In fr, this message translates to:
  /// **'Je n’aime plus'**
  String get libraryUnlike;

  /// No description provided for @libraryNoDownloads.
  ///
  /// In fr, this message translates to:
  /// **'Rien de téléchargé'**
  String get libraryNoDownloads;

  /// No description provided for @libraryNoDownloadsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargez un message depuis le lecteur pour l’écouter sans connexion. La taille s’affiche avant.'**
  String get libraryNoDownloadsMessage;

  /// No description provided for @libraryDownloadsSummary.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 message} other{{count} messages}} · {size} sur le téléphone'**
  String libraryDownloadsSummary(int count, String size);

  /// No description provided for @libraryDownloadsWifiHint.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargements en Wi-Fi uniquement (réglable dans Profil). Glissez une ligne pour libérer de la place.'**
  String get libraryDownloadsWifiHint;

  /// No description provided for @libraryDownloadsHint.
  ///
  /// In fr, this message translates to:
  /// **'Glissez une ligne pour libérer de la place.'**
  String get libraryDownloadsHint;

  /// No description provided for @libraryNoSubscriptions.
  ///
  /// In fr, this message translates to:
  /// **'Aucun abonnement'**
  String get libraryNoSubscriptions;

  /// No description provided for @libraryNoSubscriptionsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Suivez des pasteurs et des églises depuis Explorer.'**
  String get libraryNoSubscriptionsMessage;

  /// No description provided for @libraryPastors.
  ///
  /// In fr, this message translates to:
  /// **'Pasteurs'**
  String get libraryPastors;

  /// No description provided for @libraryChurches.
  ///
  /// In fr, this message translates to:
  /// **'Églises'**
  String get libraryChurches;

  /// No description provided for @libraryFollowedSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries suivies'**
  String get libraryFollowedSeries;

  /// No description provided for @libraryNoHistory.
  ///
  /// In fr, this message translates to:
  /// **'Rien d’écouté pour l’instant'**
  String get libraryNoHistory;

  /// No description provided for @libraryNoHistoryMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les messages que vous écoutez apparaîtront ici. La lecture reprendra là où vous l’avez laissée.'**
  String get libraryNoHistoryMessage;

  /// No description provided for @libraryHistoryCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 message écouté récemment} other{{count} messages écoutés récemment}}'**
  String libraryHistoryCount(int count);

  /// No description provided for @libraryClear.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get libraryClear;

  /// No description provided for @libraryDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get libraryDelete;

  /// No description provided for @libraryRemovedFromPhone.
  ///
  /// In fr, this message translates to:
  /// **'Retiré du téléphone.'**
  String get libraryRemovedFromPhone;

  /// No description provided for @libraryAvailableOffline.
  ///
  /// In fr, this message translates to:
  /// **'Disponible hors ligne'**
  String get libraryAvailableOffline;

  /// No description provided for @rankingsMetricTrending.
  ///
  /// In fr, this message translates to:
  /// **'{count} auditeurs qualifiés'**
  String rankingsMetricTrending(String count);

  /// No description provided for @rankingsMetricLikes.
  ///
  /// In fr, this message translates to:
  /// **'♥ {count} J’aime'**
  String rankingsMetricLikes(String count);

  /// No description provided for @rankingsMetricShares.
  ///
  /// In fr, this message translates to:
  /// **'↗ {count} partages ouverts'**
  String rankingsMetricShares(String count);

  /// No description provided for @rankingsMetricRising.
  ///
  /// In fr, this message translates to:
  /// **'▲ {count} auditeurs cette semaine'**
  String rankingsMetricRising(String count);

  /// No description provided for @rankingsTheme.
  ///
  /// In fr, this message translates to:
  /// **'Thème'**
  String get rankingsTheme;

  /// No description provided for @rankingsAllThemes.
  ///
  /// In fr, this message translates to:
  /// **'Tous les thèmes'**
  String get rankingsAllThemes;

  /// No description provided for @rankingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Classements'**
  String get rankingsTitle;

  /// No description provided for @rankingsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Auditeurs uniques qualifiés, J’aime et partages ouverts'**
  String get rankingsSubtitle;

  /// No description provided for @rankingsDays.
  ///
  /// In fr, this message translates to:
  /// **'{days} j'**
  String rankingsDays(int days);

  /// No description provided for @rankingsThemeAll.
  ///
  /// In fr, this message translates to:
  /// **'Thème : Tout ▾'**
  String get rankingsThemeAll;

  /// No description provided for @rankingsMediaAll.
  ///
  /// In fr, this message translates to:
  /// **'Audio + vidéo'**
  String get rankingsMediaAll;

  /// No description provided for @rankingsMediaAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio'**
  String get rankingsMediaAudio;

  /// No description provided for @rankingsMediaVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get rankingsMediaVideo;

  /// No description provided for @rankingsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de classement'**
  String get rankingsEmpty;

  /// No description provided for @rankingsEmptyMessage.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message ne correspond à ces filtres pour cette période.'**
  String get rankingsEmptyMessage;

  /// No description provided for @rankingsProvisional.
  ///
  /// In fr, this message translates to:
  /// **'Classement provisoire, établi sur les messages récents : les mesures d’écoute arrivent avec la prochaine mise à jour du serveur.'**
  String get rankingsProvisional;

  /// No description provided for @rankingsFootnote.
  ///
  /// In fr, this message translates to:
  /// **'Une écoute compte si plus de 25 % du message ou 10 min sont écoutés · un compte = une écoute par message · partages comptés s’ils sont ouverts par quelqu’un d’autre.'**
  String get rankingsFootnote;

  /// No description provided for @orgPageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Église'**
  String get orgPageTitle;

  /// No description provided for @orgTabMessages.
  ///
  /// In fr, this message translates to:
  /// **'Messages'**
  String get orgTabMessages;

  /// No description provided for @orgTabSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries'**
  String get orgTabSeries;

  /// No description provided for @orgTabPastors.
  ///
  /// In fr, this message translates to:
  /// **'Pasteurs'**
  String get orgTabPastors;

  /// No description provided for @orgTabAbout.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get orgTabAbout;

  /// No description provided for @orgNoMessages.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message publié pour le moment'**
  String get orgNoMessages;

  /// No description provided for @orgChurchCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 église} =1{1 église} other{{count} églises}}'**
  String orgChurchCount(int count);

  /// No description provided for @orgUpcomingLive.
  ///
  /// In fr, this message translates to:
  /// **'Direct · {date}'**
  String orgUpcomingLive(String date);

  /// No description provided for @orgListen.
  ///
  /// In fr, this message translates to:
  /// **'Écouter'**
  String get orgListen;

  /// No description provided for @orgMyChurch.
  ///
  /// In fr, this message translates to:
  /// **'Mon église'**
  String get orgMyChurch;

  /// No description provided for @orgChoose.
  ///
  /// In fr, this message translates to:
  /// **'Choisir'**
  String get orgChoose;

  /// No description provided for @orgChurchesHeader.
  ///
  /// In fr, this message translates to:
  /// **'Églises ({count})'**
  String orgChurchesHeader(int count);

  /// No description provided for @orgSeedsFooter.
  ///
  /// In fr, this message translates to:
  /// **'Les dons vont au compte vérifié de l’église, jamais à une personne.'**
  String get orgSeedsFooter;

  /// No description provided for @channelFollowers.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{{formatted} abonné} =1{{formatted} abonné} other{{formatted} abonnés}}'**
  String channelFollowers(int count, String formatted);

  /// No description provided for @channelMessages.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 message} =1{1 message} other{{count} messages}}'**
  String channelMessages(int count);

  /// No description provided for @channelSeries.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 série} other{{count} séries}}'**
  String channelSeries(int count);

  /// No description provided for @preacherPageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pasteur'**
  String get preacherPageTitle;

  /// No description provided for @preacherSow.
  ///
  /// In fr, this message translates to:
  /// **'Faire un don'**
  String get preacherSow;

  /// No description provided for @preacherSeedsNote.
  ///
  /// In fr, this message translates to:
  /// **'Les dons vont à {church}, jamais au pasteur à titre personnel.'**
  String preacherSeedsNote(String church);

  /// No description provided for @preacherChurches.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Église} other{Églises}}'**
  String preacherChurches(int count);

  /// No description provided for @seriesPageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Série'**
  String get seriesPageTitle;

  /// No description provided for @seriesKindPodcast.
  ///
  /// In fr, this message translates to:
  /// **'Podcast'**
  String get seriesKindPodcast;

  /// No description provided for @seriesKindSeries.
  ///
  /// In fr, this message translates to:
  /// **'Série'**
  String get seriesKindSeries;

  /// No description provided for @seriesEpisodeCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 épisode} =1{1 épisode} other{{count} épisodes}}'**
  String seriesEpisodeCount(int count);

  /// No description provided for @seriesResume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get seriesResume;

  /// No description provided for @seriesPlay.
  ///
  /// In fr, this message translates to:
  /// **'Lire'**
  String get seriesPlay;

  /// No description provided for @seriesFollowing.
  ///
  /// In fr, this message translates to:
  /// **'Suivie'**
  String get seriesFollowing;

  /// No description provided for @seriesFollow.
  ///
  /// In fr, this message translates to:
  /// **'Suivre'**
  String get seriesFollow;

  /// No description provided for @seriesFollowLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'suivre cette série'**
  String get seriesFollowLoginReason;

  /// No description provided for @seriesDownloadAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout télécharger'**
  String get seriesDownloadAll;

  /// No description provided for @seriesDownloadLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'télécharger cette série'**
  String get seriesDownloadLoginReason;

  /// No description provided for @seriesDownloading.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargement de {count} épisodes…'**
  String seriesDownloading(int count);

  /// No description provided for @seriesAvailableOffline.
  ///
  /// In fr, this message translates to:
  /// **'Série disponible hors ligne.'**
  String get seriesAvailableOffline;

  /// No description provided for @seriesEpisodeShort.
  ///
  /// In fr, this message translates to:
  /// **'Ép. {number}'**
  String seriesEpisodeShort(int number);

  /// No description provided for @seriesEpisodeDone.
  ///
  /// In fr, this message translates to:
  /// **'terminé'**
  String get seriesEpisodeDone;

  /// No description provided for @seriesPlayFromStart.
  ///
  /// In fr, this message translates to:
  /// **'Lire depuis le début'**
  String get seriesPlayFromStart;

  /// No description provided for @seriesEpisodesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Épisodes'**
  String get seriesEpisodesTitle;

  /// No description provided for @seriesDescriptionMore.
  ///
  /// In fr, this message translates to:
  /// **'Plus'**
  String get seriesDescriptionMore;

  /// No description provided for @seriesAboutTitle.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get seriesAboutTitle;

  /// No description provided for @liveSoon.
  ///
  /// In fr, this message translates to:
  /// **'Bientôt'**
  String get liveSoon;

  /// No description provided for @liveToday.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd’hui'**
  String get liveToday;

  /// No description provided for @liveTomorrow.
  ///
  /// In fr, this message translates to:
  /// **'Demain'**
  String get liveTomorrow;

  /// No description provided for @liveDateTime.
  ///
  /// In fr, this message translates to:
  /// **'{day} · {time}'**
  String liveDateTime(String day, String time);

  /// No description provided for @liveOnAir.
  ///
  /// In fr, this message translates to:
  /// **'En direct'**
  String get liveOnAir;

  /// No description provided for @liveUpcoming.
  ///
  /// In fr, this message translates to:
  /// **'À venir'**
  String get liveUpcoming;

  /// No description provided for @liveReminderSet.
  ///
  /// In fr, this message translates to:
  /// **'Rappel prévu'**
  String get liveReminderSet;

  /// No description provided for @liveRemindMe.
  ///
  /// In fr, this message translates to:
  /// **'Me prévenir'**
  String get liveRemindMe;

  /// No description provided for @liveFollowingReminder.
  ///
  /// In fr, this message translates to:
  /// **'Vous suivez {church} : un rappel est prévu 10 min avant le direct.'**
  String liveFollowingReminder(String church);

  /// No description provided for @liveReminderConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'C’est noté : rappel 10 min avant le direct.'**
  String get liveReminderConfirmed;

  /// No description provided for @liveReminderNeedsPermission.
  ///
  /// In fr, this message translates to:
  /// **'Autorisez les notifications d’Eclesify dans les réglages du téléphone pour recevoir le rappel.'**
  String get liveReminderNeedsPermission;

  /// No description provided for @liveNowSemantics.
  ///
  /// In fr, this message translates to:
  /// **'En direct maintenant : {title}. Regarder'**
  String liveNowSemantics(String title);

  /// No description provided for @liveBadgeLabel.
  ///
  /// In fr, this message translates to:
  /// **'EN DIRECT'**
  String get liveBadgeLabel;

  /// No description provided for @liveWatchAction.
  ///
  /// In fr, this message translates to:
  /// **'Regarder'**
  String get liveWatchAction;

  /// No description provided for @liveOrgOnAirSemantics.
  ///
  /// In fr, this message translates to:
  /// **'{church}, en direct'**
  String liveOrgOnAirSemantics(String church);

  /// No description provided for @liveNow.
  ///
  /// In fr, this message translates to:
  /// **'En direct maintenant'**
  String get liveNow;

  /// No description provided for @liveEnded.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get liveEnded;

  /// No description provided for @liveEndedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ce direct est terminé'**
  String get liveEndedTitle;

  /// No description provided for @liveEndedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Merci d’avoir été là. Il est peut-être disponible en rediffusion.'**
  String get liveEndedMessage;

  /// No description provided for @liveReplayOn.
  ///
  /// In fr, this message translates to:
  /// **'Revoir sur {platform}'**
  String liveReplayOn(String platform);

  /// No description provided for @liveStartsSoon.
  ///
  /// In fr, this message translates to:
  /// **'Le direct commence bientôt'**
  String get liveStartsSoon;

  /// No description provided for @liveOnTikTok.
  ///
  /// In fr, this message translates to:
  /// **'Ce direct se regarde sur TikTok'**
  String get liveOnTikTok;

  /// No description provided for @liveJoinTikTok.
  ///
  /// In fr, this message translates to:
  /// **'Rejoindre le live sur TikTok'**
  String get liveJoinTikTok;

  /// No description provided for @liveEmbedFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le lecteur ne s’est pas lancé ici'**
  String get liveEmbedFailed;

  /// No description provided for @liveWatchedOn.
  ///
  /// In fr, this message translates to:
  /// **'Ce direct se regarde sur {platform}'**
  String liveWatchedOn(String platform);

  /// No description provided for @liveEmbedFailedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Pas d’inquiétude : il continue sur {platform}.'**
  String liveEmbedFailedMessage(String platform);

  /// No description provided for @liveWatchOn.
  ///
  /// In fr, this message translates to:
  /// **'Regarder sur {platform}'**
  String liveWatchOn(String platform);

  /// No description provided for @liveOrgPageUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La page de {church} n’est pas encore disponible.'**
  String liveOrgPageUnavailable(String church);

  /// No description provided for @liveShareIsLive.
  ///
  /// In fr, this message translates to:
  /// **'{church} est en direct'**
  String liveShareIsLive(String church);

  /// No description provided for @liveShareScheduled.
  ///
  /// In fr, this message translates to:
  /// **'{church} en direct{when}'**
  String liveShareScheduled(String church, String when);

  /// No description provided for @liveShareText.
  ///
  /// In fr, this message translates to:
  /// **'{lead} : {title}\n{url}'**
  String liveShareText(String lead, String title, String url);

  /// No description provided for @liveStarted.
  ///
  /// In fr, this message translates to:
  /// **'Commencé {ago}'**
  String liveStarted(String ago);

  /// No description provided for @liveOnPlatform.
  ///
  /// In fr, this message translates to:
  /// **'Sur {platform}'**
  String liveOnPlatform(String platform);

  /// No description provided for @liveSeeChurch.
  ///
  /// In fr, this message translates to:
  /// **'{church}, voir l’église'**
  String liveSeeChurch(String church);

  /// No description provided for @liveOpenIn.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir dans {platform}'**
  String liveOpenIn(String platform);

  /// No description provided for @liveChannelName.
  ///
  /// In fr, this message translates to:
  /// **'Directs des églises'**
  String get liveChannelName;

  /// No description provided for @liveChannelDescription.
  ///
  /// In fr, this message translates to:
  /// **'Quand vos églises passent en direct, et 10 min avant un direct prévu'**
  String get liveChannelDescription;

  /// No description provided for @liveNotificationStarted.
  ///
  /// In fr, this message translates to:
  /// **'{church} est en direct'**
  String liveNotificationStarted(String church);

  /// No description provided for @liveNotificationReminder.
  ///
  /// In fr, this message translates to:
  /// **'{church} : direct dans 10 min'**
  String liveNotificationReminder(String church);

  /// No description provided for @formatSeconds.
  ///
  /// In fr, this message translates to:
  /// **'{seconds} s'**
  String formatSeconds(int seconds);

  /// No description provided for @formatHoursMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{hours} h {minutes} min'**
  String formatHoursMinutes(int hours, String minutes);

  /// No description provided for @formatMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{minutes} min'**
  String formatMinutes(int minutes);

  /// No description provided for @formatThousands.
  ///
  /// In fr, this message translates to:
  /// **'{value} k'**
  String formatThousands(String value);

  /// No description provided for @formatMillions.
  ///
  /// In fr, this message translates to:
  /// **'{value} M'**
  String formatMillions(String value);

  /// No description provided for @formatKilobytes.
  ///
  /// In fr, this message translates to:
  /// **'{value} Ko'**
  String formatKilobytes(String value);

  /// No description provided for @formatMegabytes.
  ///
  /// In fr, this message translates to:
  /// **'{value} Mo'**
  String formatMegabytes(String value);

  /// No description provided for @formatGigabytes.
  ///
  /// In fr, this message translates to:
  /// **'{value} Go'**
  String formatGigabytes(String value);

  /// No description provided for @timeJustNow.
  ///
  /// In fr, this message translates to:
  /// **'à l’instant'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} min'**
  String timeMinutesAgo(int count);

  /// No description provided for @timeHoursAgo.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} h'**
  String timeHoursAgo(int count);

  /// No description provided for @timeDaysAgo.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} j'**
  String timeDaysAgo(int count);

  /// No description provided for @timeWeeksAgo.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} sem.'**
  String timeWeeksAgo(int count);

  /// No description provided for @uiLogoOfPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Logo de '**
  String get uiLogoOfPrefix;

  /// No description provided for @uiPhotoOfPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Photo de '**
  String get uiPhotoOfPrefix;

  /// No description provided for @uiVerified.
  ///
  /// In fr, this message translates to:
  /// **'Vérifié'**
  String get uiVerified;

  /// No description provided for @uiVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get uiVideo;

  /// No description provided for @uiAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio'**
  String get uiAudio;

  /// No description provided for @uiVideoSuffix.
  ///
  /// In fr, this message translates to:
  /// **', vidéo'**
  String get uiVideoSuffix;

  /// No description provided for @uiFollowing.
  ///
  /// In fr, this message translates to:
  /// **'Abonné'**
  String get uiFollowing;

  /// No description provided for @uiFollow.
  ///
  /// In fr, this message translates to:
  /// **'Suivre'**
  String get uiFollow;

  /// No description provided for @uiPause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get uiPause;

  /// No description provided for @uiPlay.
  ///
  /// In fr, this message translates to:
  /// **'Lecture'**
  String get uiPlay;

  /// No description provided for @uiLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement'**
  String get uiLoading;

  /// No description provided for @uiCountry.
  ///
  /// In fr, this message translates to:
  /// **'Pays'**
  String get uiCountry;

  /// No description provided for @uiPhoneNumber.
  ///
  /// In fr, this message translates to:
  /// **'Numéro'**
  String get uiPhoneNumber;

  /// No description provided for @uiPhoneDigits.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 chiffre} other{{count} chiffres}}'**
  String uiPhoneDigits(int count);

  /// No description provided for @uiRefreshing.
  ///
  /// In fr, this message translates to:
  /// **'Actualisation en cours'**
  String get uiRefreshing;

  /// No description provided for @uiPullToRefresh.
  ///
  /// In fr, this message translates to:
  /// **'Tirer pour actualiser'**
  String get uiPullToRefresh;

  /// No description provided for @uiPodcast.
  ///
  /// In fr, this message translates to:
  /// **'Podcast'**
  String get uiPodcast;

  /// No description provided for @uiSeries.
  ///
  /// In fr, this message translates to:
  /// **'Série'**
  String get uiSeries;

  /// No description provided for @uiPodcastLower.
  ///
  /// In fr, this message translates to:
  /// **'podcast'**
  String get uiPodcastLower;

  /// No description provided for @uiSeriesLower.
  ///
  /// In fr, this message translates to:
  /// **'série'**
  String get uiSeriesLower;

  /// No description provided for @errorTitleOffline.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion'**
  String get errorTitleOffline;

  /// No description provided for @errorTitleNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Ce contenu a pris congé'**
  String get errorTitleNotFound;

  /// No description provided for @errorTitleSession.
  ///
  /// In fr, this message translates to:
  /// **'Reconnectez-vous'**
  String get errorTitleSession;

  /// No description provided for @errorTitleWait.
  ///
  /// In fr, this message translates to:
  /// **'Un petit instant'**
  String get errorTitleWait;

  /// No description provided for @uiListenToDownloads.
  ///
  /// In fr, this message translates to:
  /// **'Écouter mes téléchargements'**
  String get uiListenToDownloads;

  /// No description provided for @shellPlaybackStopped.
  ///
  /// In fr, this message translates to:
  /// **'Lecture arrêtée'**
  String get shellPlaybackStopped;

  /// No description provided for @shellUndo.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get shellUndo;

  /// No description provided for @shellTabHome.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get shellTabHome;

  /// No description provided for @shellTabExplore.
  ///
  /// In fr, this message translates to:
  /// **'Explorer'**
  String get shellTabExplore;

  /// No description provided for @shellTabTrending.
  ///
  /// In fr, this message translates to:
  /// **'Tendances'**
  String get shellTabTrending;

  /// No description provided for @shellTabLibrary.
  ///
  /// In fr, this message translates to:
  /// **'Bibliothèque'**
  String get shellTabLibrary;

  /// No description provided for @shellClosePlayer.
  ///
  /// In fr, this message translates to:
  /// **'Fermer la lecture'**
  String get shellClosePlayer;

  /// No description provided for @themeModeAutomatic.
  ///
  /// In fr, this message translates to:
  /// **'Automatique'**
  String get themeModeAutomatic;

  /// No description provided for @themeModeLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get themeModeLight;

  /// No description provided for @themeModeDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get themeModeDark;

  /// No description provided for @historyClearTitle.
  ///
  /// In fr, this message translates to:
  /// **'Effacer l’historique ?'**
  String get historyClearTitle;

  /// No description provided for @historyClearBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos écoutes récentes et les positions de reprise seront effacées de cet appareil et de votre compte.'**
  String get historyClearBody;

  /// No description provided for @historyClear.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get historyClear;

  /// No description provided for @historyCleared.
  ///
  /// In fr, this message translates to:
  /// **'Historique effacé.'**
  String get historyCleared;

  /// No description provided for @historyRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get historyRemove;

  /// No description provided for @historyRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Retiré de l’historique.'**
  String get historyRemoved;

  /// No description provided for @historySwipeHint.
  ///
  /// In fr, this message translates to:
  /// **'Glisser vers la gauche pour retirer'**
  String get historySwipeHint;

  /// No description provided for @historyResumeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre {title}, {status}'**
  String historyResumeLabel(String title, String status);

  /// No description provided for @historyContinueTitle.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre la lecture'**
  String get historyContinueTitle;

  /// No description provided for @seeAllButton.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout'**
  String get seeAllButton;

  /// No description provided for @seeAllButtonCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Voir tout, 1 élément} other{Voir tout, {count} éléments}}'**
  String seeAllButtonCount(int count);

  /// No description provided for @seeAllPreachers.
  ///
  /// In fr, this message translates to:
  /// **'Pasteurs à découvrir'**
  String get seeAllPreachers;

  /// No description provided for @seeAllChurches.
  ///
  /// In fr, this message translates to:
  /// **'Églises à découvrir'**
  String get seeAllChurches;

  /// No description provided for @seeAllFollowed.
  ///
  /// In fr, this message translates to:
  /// **'Nouveautés de vos abonnements'**
  String get seeAllFollowed;

  /// No description provided for @seeAllSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries & podcasts'**
  String get seeAllSeries;

  /// No description provided for @seeAllShort.
  ///
  /// In fr, this message translates to:
  /// **'Courts messages'**
  String get seeAllShort;

  /// No description provided for @seeAllShortTitle.
  ///
  /// In fr, this message translates to:
  /// **'Courts messages (< 10 min)'**
  String get seeAllShortTitle;

  /// No description provided for @seeAllEmptyDefault.
  ///
  /// In fr, this message translates to:
  /// **'Rien pour le moment'**
  String get seeAllEmptyDefault;

  /// No description provided for @seeAllEmptyPreachers.
  ///
  /// In fr, this message translates to:
  /// **'Aucun pasteur pour le moment'**
  String get seeAllEmptyPreachers;

  /// No description provided for @seeAllEmptyChurches.
  ///
  /// In fr, this message translates to:
  /// **'Aucune église pour le moment'**
  String get seeAllEmptyChurches;

  /// No description provided for @seeAllEmptyFollowed.
  ///
  /// In fr, this message translates to:
  /// **'Suivez des églises ou des serviteurs pour voir leurs nouveaux messages'**
  String get seeAllEmptyFollowed;

  /// No description provided for @seeAllEmptyShort.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message court pour le moment'**
  String get seeAllEmptyShort;

  /// No description provided for @seeAllEmptySeries.
  ///
  /// In fr, this message translates to:
  /// **'Aucune série pour le moment'**
  String get seeAllEmptySeries;

  /// No description provided for @sheetLoginTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour {reason}'**
  String sheetLoginTitle(String reason);

  /// No description provided for @sheetLoginBody.
  ///
  /// In fr, this message translates to:
  /// **'Avec un compte, vous recevez les nouveaux messages de vos églises, vous téléchargez pour écouter hors ligne et vous pouvez faire des dons.'**
  String get sheetLoginBody;

  /// No description provided for @sheetLoginPhoneOnly.
  ///
  /// In fr, this message translates to:
  /// **'Juste votre numéro : pas de mot de passe à retenir.'**
  String get sheetLoginPhoneOnly;

  /// No description provided for @sheetLoginContinue.
  ///
  /// In fr, this message translates to:
  /// **'Continuer avec mon numéro'**
  String get sheetLoginContinue;

  /// No description provided for @sheetLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get sheetLater;

  /// No description provided for @sheetLocalChurchTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre église locale'**
  String get sheetLocalChurchTitle;

  /// No description provided for @sheetLocalChurchBody.
  ///
  /// In fr, this message translates to:
  /// **'{org} compte {count} églises. Choisissez celle que vous fréquentez : ses messages et annonces passeront en premier.'**
  String sheetLocalChurchBody(String org, int count);

  /// No description provided for @sheetAttachedTo.
  ///
  /// In fr, this message translates to:
  /// **'Rattachée à {name}'**
  String sheetAttachedTo(String name);

  /// No description provided for @teachingLikeReason.
  ///
  /// In fr, this message translates to:
  /// **'aimer ce message'**
  String get teachingLikeReason;

  /// No description provided for @teachingDownloadReason.
  ///
  /// In fr, this message translates to:
  /// **'télécharger ce message'**
  String get teachingDownloadReason;

  /// No description provided for @teachingQuotedTitle.
  ///
  /// In fr, this message translates to:
  /// **'« {title} »'**
  String teachingQuotedTitle(String title);

  /// No description provided for @teachingShareListen.
  ///
  /// In fr, this message translates to:
  /// **'À écouter sur Eclesify.'**
  String get teachingShareListen;

  /// No description provided for @seriesShareUrl.
  ///
  /// In fr, this message translates to:
  /// **'Découvrez cette série sur Eclesify : {url}'**
  String seriesShareUrl(String url);

  /// No description provided for @teachingShareListenUrl.
  ///
  /// In fr, this message translates to:
  /// **'À écouter sur Eclesify : {url}'**
  String teachingShareListenUrl(String url);

  /// No description provided for @teachingShareTitle.
  ///
  /// In fr, this message translates to:
  /// **'Partager ce message'**
  String get teachingShareTitle;

  /// No description provided for @teachingCopyLink.
  ///
  /// In fr, this message translates to:
  /// **'Copier le lien'**
  String get teachingCopyLink;

  /// No description provided for @teachingOtherApps.
  ///
  /// In fr, this message translates to:
  /// **'Autres applications…'**
  String get teachingOtherApps;

  /// No description provided for @teachingTextCopied.
  ///
  /// In fr, this message translates to:
  /// **'Texte copié.'**
  String get teachingTextCopied;

  /// No description provided for @teachingLinkCopied.
  ///
  /// In fr, this message translates to:
  /// **'Lien copié.'**
  String get teachingLinkCopied;

  /// No description provided for @teachingAlreadyOffline.
  ///
  /// In fr, this message translates to:
  /// **'Déjà disponible hors ligne.'**
  String get teachingAlreadyOffline;

  /// No description provided for @teachingWifiOnlyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Wi-Fi uniquement'**
  String get teachingWifiOnlyTitle;

  /// No description provided for @teachingWifiOnlyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les téléchargements se font en Wi-Fi pour préserver vos données mobiles. Connectez-vous à un Wi-Fi, ou changez ce réglage dans Profil.'**
  String get teachingWifiOnlyBody;

  /// No description provided for @teachingDownloadConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger ce message ?'**
  String get teachingDownloadConfirm;

  /// No description provided for @teachingDownloadConfirmSize.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger ({size}) ?'**
  String teachingDownloadConfirmSize(String size);

  /// No description provided for @teachingDownloadConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » sera disponible sans connexion.'**
  String teachingDownloadConfirmBody(String title);

  /// No description provided for @teachingDownload.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger'**
  String get teachingDownload;

  /// No description provided for @teachingDownloading.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargement en cours…'**
  String get teachingDownloading;

  /// No description provided for @teachingAvailableOffline.
  ///
  /// In fr, this message translates to:
  /// **'Disponible hors ligne.'**
  String get teachingAvailableOffline;

  /// No description provided for @teachingPlay.
  ///
  /// In fr, this message translates to:
  /// **'Lire'**
  String get teachingPlay;

  /// No description provided for @teachingLike.
  ///
  /// In fr, this message translates to:
  /// **'J’aime'**
  String get teachingLike;

  /// No description provided for @teachingUnlike.
  ///
  /// In fr, this message translates to:
  /// **'Je n’aime plus'**
  String get teachingUnlike;

  /// No description provided for @teachingLiked.
  ///
  /// In fr, this message translates to:
  /// **'Aimé'**
  String get teachingLiked;

  /// No description provided for @teachingViewPastor.
  ///
  /// In fr, this message translates to:
  /// **'Voir le pasteur'**
  String get teachingViewPastor;

  /// No description provided for @teachingViewChurch.
  ///
  /// In fr, this message translates to:
  /// **'Voir l’église'**
  String get teachingViewChurch;

  /// No description provided for @tileListens.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{formatted} écoute} other{{formatted} écoutes}}'**
  String tileListens(int count, String formatted);

  /// No description provided for @tileLongPressHint.
  ///
  /// In fr, this message translates to:
  /// **'Appui long pour plus d’actions'**
  String get tileLongPressHint;

  /// No description provided for @tileMoreActions.
  ///
  /// In fr, this message translates to:
  /// **'Plus d’actions'**
  String get tileMoreActions;

  /// No description provided for @tileFeatured.
  ///
  /// In fr, this message translates to:
  /// **'À LA UNE'**
  String get tileFeatured;

  /// Rang d'un message dans un classement, lu par VoiceOver avant son titre
  ///
  /// In fr, this message translates to:
  /// **'N° {rank}'**
  String tileRankSemantics(int rank);

  /// No description provided for @rankingTrending.
  ///
  /// In fr, this message translates to:
  /// **'Tendances'**
  String get rankingTrending;

  /// No description provided for @rankingMostLiked.
  ///
  /// In fr, this message translates to:
  /// **'Plus aimés'**
  String get rankingMostLiked;

  /// No description provided for @rankingMostShared.
  ///
  /// In fr, this message translates to:
  /// **'Plus partagés'**
  String get rankingMostShared;

  /// No description provided for @rankingRising.
  ///
  /// In fr, this message translates to:
  /// **'En progression'**
  String get rankingRising;

  /// No description provided for @themeDefaultFaith.
  ///
  /// In fr, this message translates to:
  /// **'Foi'**
  String get themeDefaultFaith;

  /// No description provided for @themeDefaultPrayer.
  ///
  /// In fr, this message translates to:
  /// **'Prière'**
  String get themeDefaultPrayer;

  /// No description provided for @themeDefaultFamily.
  ///
  /// In fr, this message translates to:
  /// **'Famille & couple'**
  String get themeDefaultFamily;

  /// No description provided for @themeDefaultHealing.
  ///
  /// In fr, this message translates to:
  /// **'Guérison & délivrance'**
  String get themeDefaultHealing;

  /// No description provided for @themeDefaultFinance.
  ///
  /// In fr, this message translates to:
  /// **'Finances & travail'**
  String get themeDefaultFinance;

  /// No description provided for @themeDefaultYouth.
  ///
  /// In fr, this message translates to:
  /// **'Jeunesse'**
  String get themeDefaultYouth;

  /// No description provided for @themeDefaultWorship.
  ///
  /// In fr, this message translates to:
  /// **'Louange & adoration'**
  String get themeDefaultWorship;

  /// No description provided for @themeDefaultEvangelism.
  ///
  /// In fr, this message translates to:
  /// **'Évangélisation'**
  String get themeDefaultEvangelism;

  /// No description provided for @themeDefaultHolySpirit.
  ///
  /// In fr, this message translates to:
  /// **'Saint-Esprit'**
  String get themeDefaultHolySpirit;

  /// No description provided for @themeDefaultHope.
  ///
  /// In fr, this message translates to:
  /// **'Espérance & consolation'**
  String get themeDefaultHope;

  /// No description provided for @themeDefaultWisdom.
  ///
  /// In fr, this message translates to:
  /// **'Sagesse'**
  String get themeDefaultWisdom;

  /// No description provided for @themeDefaultChristianLife.
  ///
  /// In fr, this message translates to:
  /// **'Vie chrétienne'**
  String get themeDefaultChristianLife;

  /// No description provided for @errorPastorNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Pasteur introuvable.'**
  String get errorPastorNotFound;

  /// No description provided for @modelPreacherFallback.
  ///
  /// In fr, this message translates to:
  /// **'Prédicateur'**
  String get modelPreacherFallback;

  /// No description provided for @modelMyAccount.
  ///
  /// In fr, this message translates to:
  /// **'Mon compte'**
  String get modelMyAccount;

  /// No description provided for @errorOffline.
  ///
  /// In fr, this message translates to:
  /// **'Vous semblez hors connexion. Vos messages téléchargés restent disponibles.'**
  String get errorOffline;

  /// No description provided for @errorSlow.
  ///
  /// In fr, this message translates to:
  /// **'La connexion est un peu lente. Réessayez dans un instant.'**
  String get errorSlow;

  /// No description provided for @errorServer.
  ///
  /// In fr, this message translates to:
  /// **'Petit contretemps de notre côté. Réessayez dans un instant.'**
  String get errorServer;

  /// No description provided for @errorMaintenance.
  ///
  /// In fr, this message translates to:
  /// **'Eclesify fait une courte pause. Réessayez dans un instant.'**
  String get errorMaintenance;

  /// No description provided for @errorGeneric.
  ///
  /// In fr, this message translates to:
  /// **'Ça n’a pas fonctionné cette fois-ci. Réessayez dans un instant.'**
  String get errorGeneric;

  /// No description provided for @errorBadRequest.
  ///
  /// In fr, this message translates to:
  /// **'Certaines informations sont à vérifier. Corrigez-les puis réessayez.'**
  String get errorBadRequest;

  /// No description provided for @errorSession.
  ///
  /// In fr, this message translates to:
  /// **'Pour continuer, reconnectez-vous en un instant.'**
  String get errorSession;

  /// No description provided for @errorForbidden.
  ///
  /// In fr, this message translates to:
  /// **'Cet espace ne vous est pas encore ouvert.'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Ce message n’est plus disponible, découvrez d’autres prédications.'**
  String get errorNotFound;

  /// No description provided for @errorConflict.
  ///
  /// In fr, this message translates to:
  /// **'C’est déjà fait : rien à changer.'**
  String get errorConflict;

  /// No description provided for @errorTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Ce fichier est un peu lourd (max 300 Mo). Essayez une version plus légère.'**
  String get errorTooLarge;

  /// No description provided for @errorUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'Ce format n’est pas pris en charge. Essayez avec un autre fichier.'**
  String get errorUnsupported;

  /// No description provided for @errorRateLimited.
  ///
  /// In fr, this message translates to:
  /// **'Doucement 🙂 Patientez quelques secondes avant de réessayer.'**
  String get errorRateLimited;

  /// No description provided for @errorPlayback.
  ///
  /// In fr, this message translates to:
  /// **'La lecture n’a pas pu démarrer. Vérifiez votre connexion et réessayez.'**
  String get errorPlayback;

  /// No description provided for @errorDownload.
  ///
  /// In fr, this message translates to:
  /// **'Le téléchargement n’a pas pu aboutir. Réessayez une fois connecté au Wi-Fi ou au réseau mobile.'**
  String get errorDownload;

  /// No description provided for @errorCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Action annulée. Vous pouvez la relancer quand vous voulez.'**
  String get errorCancelled;

  /// No description provided for @homeGreetingMorning.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour'**
  String get homeGreetingMorning;

  /// No description provided for @homeGreetingAfternoon.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour'**
  String get homeGreetingAfternoon;

  /// No description provided for @homeGreetingEvening.
  ///
  /// In fr, this message translates to:
  /// **'Bonsoir'**
  String get homeGreetingEvening;

  /// No description provided for @homeGreetingNamed.
  ///
  /// In fr, this message translates to:
  /// **'{greeting}, {name}'**
  String homeGreetingNamed(String greeting, String name);

  /// No description provided for @homeGreetingLead.
  ///
  /// In fr, this message translates to:
  /// **'{greeting},'**
  String homeGreetingLead(String greeting);

  /// No description provided for @homeSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get homeSearch;

  /// No description provided for @homeVerseSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Verset du jour, {reference} : {text}'**
  String homeVerseSemantics(String reference, String text);

  /// No description provided for @homeVerseHint.
  ///
  /// In fr, this message translates to:
  /// **'Lire le verset en entier'**
  String get homeVerseHint;

  /// No description provided for @homeFilterAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout'**
  String get homeFilterAll;

  /// No description provided for @homeFilterAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio'**
  String get homeFilterAudio;

  /// No description provided for @homeFilterVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get homeFilterVideo;

  /// No description provided for @homeThemeEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de message'**
  String get homeThemeEmptyTitle;

  /// No description provided for @homeThemeEmptyMessage.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message n’est encore classé dans ce thème.'**
  String get homeThemeEmptyMessage;

  /// No description provided for @homeFeatured.
  ///
  /// In fr, this message translates to:
  /// **'À la une'**
  String get homeFeatured;

  /// No description provided for @homeFeaturedLabel.
  ///
  /// In fr, this message translates to:
  /// **'{kind, select, podcast{À LA UNE · PODCAST} series{À LA UNE · SÉRIE} other{À LA UNE}}'**
  String homeFeaturedLabel(String kind);

  /// No description provided for @homeTestimonies.
  ///
  /// In fr, this message translates to:
  /// **'Ce message a touché des vies'**
  String get homeTestimonies;

  /// No description provided for @homeTestimoniesSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Ce que des fidèles disent avoir reçu'**
  String get homeTestimoniesSubtitle;

  /// No description provided for @homeNewsFollowed.
  ///
  /// In fr, this message translates to:
  /// **'Nouveautés de vos abonnements'**
  String get homeNewsFollowed;

  /// No description provided for @homeNews.
  ///
  /// In fr, this message translates to:
  /// **'Nouveautés'**
  String get homeNews;

  /// No description provided for @homeSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries & podcasts'**
  String get homeSeries;

  /// No description provided for @homeSeriesKind.
  ///
  /// In fr, this message translates to:
  /// **'{kind, select, podcast{Podcast} other{Série}}'**
  String homeSeriesKind(String kind);

  /// No description provided for @homeShort.
  ///
  /// In fr, this message translates to:
  /// **'Courts messages (< 10 min)'**
  String get homeShort;

  /// No description provided for @homeDiscoverChurches.
  ///
  /// In fr, this message translates to:
  /// **'Découvrir une église'**
  String get homeDiscoverChurches;

  /// No description provided for @homeDiscoverChurchesSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Une sélection différente chaque jour'**
  String get homeDiscoverChurchesSubtitle;

  /// No description provided for @homeTrending.
  ///
  /// In fr, this message translates to:
  /// **'Tendances'**
  String get homeTrending;

  /// No description provided for @homeTrendingSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Les plus écoutés cette semaine'**
  String get homeTrendingSubtitle;

  /// No description provided for @homeMyProfile.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get homeMyProfile;

  /// No description provided for @homeBackToTop.
  ///
  /// In fr, this message translates to:
  /// **'Revenir en haut'**
  String get homeBackToTop;

  /// No description provided for @homeFollowTitle.
  ///
  /// In fr, this message translates to:
  /// **'Suivez vos églises'**
  String get homeFollowTitle;

  /// No description provided for @homeFollowMessage.
  ///
  /// In fr, this message translates to:
  /// **'Leurs nouveaux messages apparaîtront ici.'**
  String get homeFollowMessage;

  /// No description provided for @homeFollowAction.
  ///
  /// In fr, this message translates to:
  /// **'Choisir'**
  String get homeFollowAction;

  /// No description provided for @needsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pour ce que vous vivez'**
  String get needsTitle;

  /// No description provided for @needsTabsSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Besoins'**
  String get needsTabsSemantics;

  /// No description provided for @needsLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger ces messages.'**
  String get needsLoadError;

  /// No description provided for @needsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de message pour ce besoin.'**
  String get needsEmpty;

  /// No description provided for @verseTitle.
  ///
  /// In fr, this message translates to:
  /// **'Verset du jour'**
  String get verseTitle;

  /// No description provided for @verseTitleUpper.
  ///
  /// In fr, this message translates to:
  /// **'VERSET DU JOUR'**
  String get verseTitleUpper;

  /// No description provided for @verseQuoted.
  ///
  /// In fr, this message translates to:
  /// **'« {text} »'**
  String verseQuoted(String text);

  /// No description provided for @verseQuoteOpen.
  ///
  /// In fr, this message translates to:
  /// **'« '**
  String get verseQuoteOpen;

  /// No description provided for @verseQuoteClose.
  ///
  /// In fr, this message translates to:
  /// **' »'**
  String get verseQuoteClose;

  /// No description provided for @verseShareText.
  ///
  /// In fr, this message translates to:
  /// **'« {text} » — {reference} ({version})'**
  String verseShareText(String text, String reference, String version);

  /// No description provided for @verseShareSubject.
  ///
  /// In fr, this message translates to:
  /// **'Verset du jour — {reference}'**
  String verseShareSubject(String reference);

  /// No description provided for @verseImageFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’image n’a pas pu être préparée : le verset est partagé en texte.'**
  String get verseImageFailed;

  /// No description provided for @verseImageShareFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’image n’a pas pu être partagée : le verset est partagé en texte.'**
  String get verseImageShareFailed;

  /// No description provided for @verseShareFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le partage n’a pas pu s’ouvrir. Réessayez ou copiez le verset.'**
  String get verseShareFailed;

  /// No description provided for @verseCopied.
  ///
  /// In fr, this message translates to:
  /// **'Verset copié.'**
  String get verseCopied;

  /// No description provided for @verseImageToShare.
  ///
  /// In fr, this message translates to:
  /// **'Image à partager'**
  String get verseImageToShare;

  /// No description provided for @versePreviewSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu de l’image à partager, format {format}'**
  String versePreviewSemantics(String format);

  /// No description provided for @versePreviewUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu indisponible.\nLe verset sera partagé en texte.'**
  String get versePreviewUnavailable;

  /// No description provided for @verseFormatChat.
  ///
  /// In fr, this message translates to:
  /// **'Discussion'**
  String get verseFormatChat;

  /// No description provided for @verseFormatStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statut WhatsApp'**
  String get verseFormatStatus;

  /// No description provided for @storeTagline.
  ///
  /// In fr, this message translates to:
  /// **'Écoutez les prédications de vos églises sur Eclesify'**
  String get storeTagline;

  /// No description provided for @storeComingSoon.
  ///
  /// In fr, this message translates to:
  /// **'Bientôt sur l’App Store et Google Play'**
  String get storeComingSoon;

  /// No description provided for @storeDownloadLine.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargez l’app : {url}'**
  String storeDownloadLine(String url);

  /// No description provided for @storeMeanwhileLine.
  ///
  /// In fr, this message translates to:
  /// **'En attendant : {url}'**
  String storeMeanwhileLine(String url);

  /// No description provided for @storeShareComingSoon.
  ///
  /// In fr, this message translates to:
  /// **'{tagline} — bientôt sur l’App Store et Google Play. En attendant : {url}'**
  String storeShareComingSoon(String tagline, String url);

  /// No description provided for @storeShareAvailable.
  ///
  /// In fr, this message translates to:
  /// **'{tagline} — téléchargez l’app : {links}'**
  String storeShareAvailable(String tagline, String links);

  /// No description provided for @welcomeSeeAll.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout'**
  String get welcomeSeeAll;

  /// No description provided for @welcomeAllChurches.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les églises'**
  String get welcomeAllChurches;

  /// No description provided for @welcomeDone.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get welcomeDone;

  /// No description provided for @welcomeSkip.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get welcomeSkip;

  /// No description provided for @welcomeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quelles églises voulez-vous suivre ?'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous recevrez leurs nouveaux messages sur votre accueil. Vous pourrez changer à tout moment.'**
  String get welcomeSubtitle;

  /// No description provided for @welcomeSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher une église'**
  String get welcomeSearch;

  /// No description provided for @welcomeNoResult.
  ///
  /// In fr, this message translates to:
  /// **'Aucune église trouvée.'**
  String get welcomeNoResult;

  /// No description provided for @welcomeChooseOne.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez au moins une église'**
  String get welcomeChooseOne;

  /// No description provided for @welcomeFollowAndContinue.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Suivre 1 église et continuer} other{Suivre {count} églises et continuer}}'**
  String welcomeFollowAndContinue(int count);

  /// No description provided for @themeBackExplore.
  ///
  /// In fr, this message translates to:
  /// **'Explorer'**
  String get themeBackExplore;

  /// No description provided for @themeStatsMessages.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 message} =1{1 message} other{{count} messages}}'**
  String themeStatsMessages(int count);

  /// No description provided for @themeStatsPastors.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 pasteur} =1{1 pasteur} other{{count} pasteurs}}'**
  String themeStatsPastors(int count);

  /// No description provided for @themeStatsSeries.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 série} other{{count} séries}}'**
  String themeStatsSeries(int count);

  /// No description provided for @themeEmptyMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les églises n’ont pas encore classé de message dans ce thème.'**
  String get themeEmptyMessage;

  /// No description provided for @themeFormatSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries & podcasts'**
  String get themeFormatSeries;

  /// No description provided for @themeFormatShort.
  ///
  /// In fr, this message translates to:
  /// **'Courts messages'**
  String get themeFormatShort;

  /// No description provided for @themeFormatEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message pour le moment'**
  String get themeFormatEmpty;

  /// No description provided for @storeAppStoreLink.
  ///
  /// In fr, this message translates to:
  /// **'App Store : {url}'**
  String storeAppStoreLink(String url);

  /// No description provided for @storePlayStoreLink.
  ///
  /// In fr, this message translates to:
  /// **'Google Play : {url}'**
  String storePlayStoreLink(String url);

  /// No description provided for @impactReasonConsoledLabel.
  ///
  /// In fr, this message translates to:
  /// **'M’a consolé'**
  String get impactReasonConsoledLabel;

  /// No description provided for @impactReasonStrengthenedLabel.
  ///
  /// In fr, this message translates to:
  /// **'M’a fortifié'**
  String get impactReasonStrengthenedLabel;

  /// No description provided for @impactReasonFreedLabel.
  ///
  /// In fr, this message translates to:
  /// **'M’a libéré'**
  String get impactReasonFreedLabel;

  /// No description provided for @impactReasonMovedForwardLabel.
  ///
  /// In fr, this message translates to:
  /// **'M’a fait avancer'**
  String get impactReasonMovedForwardLabel;

  /// No description provided for @impactReasonAnsweredLabel.
  ///
  /// In fr, this message translates to:
  /// **'A répondu à ma question'**
  String get impactReasonAnsweredLabel;

  /// No description provided for @impactReasonConsoledShort.
  ///
  /// In fr, this message translates to:
  /// **'Consolé'**
  String get impactReasonConsoledShort;

  /// No description provided for @impactReasonStrengthenedShort.
  ///
  /// In fr, this message translates to:
  /// **'Fortifié'**
  String get impactReasonStrengthenedShort;

  /// No description provided for @impactReasonFreedShort.
  ///
  /// In fr, this message translates to:
  /// **'Libéré'**
  String get impactReasonFreedShort;

  /// No description provided for @impactReasonMovedForwardShort.
  ///
  /// In fr, this message translates to:
  /// **'A avancé'**
  String get impactReasonMovedForwardShort;

  /// No description provided for @impactReasonAnsweredShort.
  ///
  /// In fr, this message translates to:
  /// **'Réponse trouvée'**
  String get impactReasonAnsweredShort;

  /// No description provided for @impactReasonConsoledCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{count} consolé} other{{count} consolés}}'**
  String impactReasonConsoledCount(int count);

  /// No description provided for @impactReasonStrengthenedCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{count} fortifié} other{{count} fortifiés}}'**
  String impactReasonStrengthenedCount(int count);

  /// No description provided for @impactReasonFreedCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{count} libéré} other{{count} libérés}}'**
  String impactReasonFreedCount(int count);

  /// No description provided for @impactReasonMovedForwardCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{count} a avancé} other{{count} ont avancé}}'**
  String impactReasonMovedForwardCount(int count);

  /// No description provided for @impactReasonAnsweredCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{count} réponse trouvée} other{{count} réponses trouvées}}'**
  String impactReasonAnsweredCount(int count);

  /// No description provided for @impactProblemMinReasons.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez au moins une raison.'**
  String get impactProblemMinReasons;

  /// No description provided for @impactProblemMaxReasons.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez {max} raisons au plus.'**
  String impactProblemMaxReasons(int max);

  /// No description provided for @impactProblemTooShort.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Encore {count} caractère pour partager votre témoignage, ou laissez la zone vide.} other{Encore {count} caractères pour partager votre témoignage, ou laissez la zone vide.}}'**
  String impactProblemTooShort(int count);

  /// No description provided for @impactProblemTooLong.
  ///
  /// In fr, this message translates to:
  /// **'{max} caractères au plus.'**
  String impactProblemTooLong(int max);

  /// No description provided for @testimonyAnonymousName.
  ///
  /// In fr, this message translates to:
  /// **'Un fidèle'**
  String get testimonyAnonymousName;

  /// No description provided for @impactHelpedLabelNone.
  ///
  /// In fr, this message translates to:
  /// **'Ce message m’a aidé'**
  String get impactHelpedLabelNone;

  /// No description provided for @impactHelpedLabelCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Ce message m’a aidé, {digits} personne} other{Ce message m’a aidé, {digits} personnes}}'**
  String impactHelpedLabelCount(int count, String digits);

  /// No description provided for @impactHelpedTitle.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Ce message a aidé {count} personne} other{Ce message a aidé {count} personnes}}'**
  String impactHelpedTitle(int count);

  /// No description provided for @testimonyStatusHiddenTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mis en retrait'**
  String get testimonyStatusHiddenTitle;

  /// No description provided for @testimonyStatusHiddenDetail.
  ///
  /// In fr, this message translates to:
  /// **'Votre témoignage n’est plus affiché pour le moment. Vous pouvez le reformuler ou le retirer.'**
  String get testimonyStatusHiddenDetail;

  /// No description provided for @testimonyStatusApprovedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Publié'**
  String get testimonyStatusApprovedTitle;

  /// No description provided for @testimonyStatusApprovedDetail.
  ///
  /// In fr, this message translates to:
  /// **'Votre témoignage est visible sous ce message. Merci de l’avoir partagé.'**
  String get testimonyStatusApprovedDetail;

  /// No description provided for @testimonyStatusRejectedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Non retenu'**
  String get testimonyStatusRejectedTitle;

  /// No description provided for @testimonyStatusRejectedDetail.
  ///
  /// In fr, this message translates to:
  /// **'L’église ne l’a pas publié cette fois. Vous pouvez le reformuler.'**
  String get testimonyStatusRejectedDetail;

  /// No description provided for @testimonyStatusRejectedDetailReason.
  ///
  /// In fr, this message translates to:
  /// **'L’église ne l’a pas publié : {reason} Vous pouvez le reformuler.'**
  String testimonyStatusRejectedDetailReason(String reason);

  /// No description provided for @testimonyStatusPendingTitle.
  ///
  /// In fr, this message translates to:
  /// **'En relecture'**
  String get testimonyStatusPendingTitle;

  /// No description provided for @testimonyStatusPendingDetail.
  ///
  /// In fr, this message translates to:
  /// **'L’église relit votre témoignage avant de le publier.'**
  String get testimonyStatusPendingDetail;

  /// No description provided for @impactThanksTestimony.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Votre témoignage sera relu par l’église avant d’être publié.'**
  String get impactThanksTestimony;

  /// No description provided for @impactThanksNoTestimony.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Votre retour encourage l’église et ceux qui écouteront ce message.'**
  String get impactThanksNoTestimony;

  /// No description provided for @impactMessageLogin.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour dire ce que ce message a fait pour vous.'**
  String get impactMessageLogin;

  /// No description provided for @impactMessageStaff.
  ///
  /// In fr, this message translates to:
  /// **'Vous faites partie de l’équipe de cette église : ce sont les fidèles qui disent ici ce que le message a fait pour eux. Merci pour votre service !'**
  String get impactMessageStaff;

  /// No description provided for @impactMessageRateLimited.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà beaucoup partagé aujourd’hui, merci ! Réessayez un peu plus tard.'**
  String get impactMessageRateLimited;

  /// No description provided for @impactMessageReported.
  ///
  /// In fr, this message translates to:
  /// **'Merci, l’équipe de l’église va regarder ce témoignage.'**
  String get impactMessageReported;

  /// No description provided for @impactMessageRemoved.
  ///
  /// In fr, this message translates to:
  /// **'C’est retiré. Vous pourrez revenir quand vous voulez.'**
  String get impactMessageRemoved;

  /// No description provided for @testimonyCharterFallback.
  ///
  /// In fr, this message translates to:
  /// **'Les témoignages sont là pour encourager. Avant de publier, gardez en tête ces quelques repères :\n• Parlez de ce que le message a fait pour vous, avec vos mots, simplement.\n• Respectez la vie privée : pas de nom, de numéro ni de détail qui permettrait de reconnaître quelqu’un.\n• Pas de publicité, de lien, ni de propos blessants envers qui que ce soit.\n• L’église relit chaque témoignage avant de le publier ; elle peut ne pas le retenir et vous en dira la raison.\n• Vous pouvez publier anonymement : seul « Un fidèle » apparaîtra.\n• Vous gardez la main : modifiez ou retirez votre témoignage à tout moment.'**
  String get testimonyCharterFallback;

  /// No description provided for @testimonyCharterReminder.
  ///
  /// In fr, this message translates to:
  /// **'Parlez de ce que le message a fait pour vous, sans nom ni détail qui permettrait de reconnaître quelqu’un. L’église relit avant de publier.'**
  String get testimonyCharterReminder;

  /// No description provided for @impactLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'dire ce que ce message a fait pour vous'**
  String get impactLoginReason;

  /// No description provided for @impactSheetTitle.
  ///
  /// In fr, this message translates to:
  /// **'Qu’est-ce que ce message a fait pour vous ?'**
  String get impactSheetTitle;

  /// No description provided for @impactReasonsMax.
  ///
  /// In fr, this message translates to:
  /// **'Trois raisons au plus.'**
  String get impactReasonsMax;

  /// No description provided for @impactReasonsChoose.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une à trois raisons.'**
  String get impactReasonsChoose;

  /// No description provided for @impactTestimonyPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Racontez en quelques mots (facultatif)'**
  String get impactTestimonyPrompt;

  /// No description provided for @impactTestimonyPlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Ce que ce message a changé pour vous…'**
  String get impactTestimonyPlaceholder;

  /// No description provided for @impactTestimonyMinHint.
  ///
  /// In fr, this message translates to:
  /// **'Au moins {min} caractères'**
  String impactTestimonyMinHint(int min);

  /// No description provided for @impactTestimonyRangeHint.
  ///
  /// In fr, this message translates to:
  /// **'Entre {min} et {max} caractères'**
  String impactTestimonyRangeHint(int min, int max);

  /// No description provided for @impactTestimonyCounterSemantics.
  ///
  /// In fr, this message translates to:
  /// **'{count} caractères sur {max}'**
  String impactTestimonyCounterSemantics(int count, int max);

  /// No description provided for @impactAnonymous.
  ///
  /// In fr, this message translates to:
  /// **'Publier anonymement'**
  String get impactAnonymous;

  /// No description provided for @impactAnonymousHint.
  ///
  /// In fr, this message translates to:
  /// **'Seul « Un fidèle » apparaîtra.'**
  String get impactAnonymousHint;

  /// No description provided for @impactReadCharter.
  ///
  /// In fr, this message translates to:
  /// **'Lire la charte'**
  String get impactReadCharter;

  /// No description provided for @impactSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get impactSend;

  /// No description provided for @impactRemoveMine.
  ///
  /// In fr, this message translates to:
  /// **'Retirer mon « m’a aidé »'**
  String get impactRemoveMine;

  /// No description provided for @impactRemoveConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Retirer votre « m’a aidé » ?'**
  String get impactRemoveConfirmTitle;

  /// No description provided for @impactRemoveConfirmMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre témoignage sera retiré lui aussi. Vous pourrez revenir quand vous voulez.'**
  String get impactRemoveConfirmMessage;

  /// No description provided for @impactRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get impactRemove;

  /// No description provided for @testimonyCharterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Charte des témoignages'**
  String get testimonyCharterTitle;

  /// No description provided for @testimonyReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get testimonyReport;

  /// No description provided for @testimonyReportLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'signaler ce témoignage'**
  String get testimonyReportLoginReason;

  /// No description provided for @testimonyReportReasonPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Il dévoile la vie privée de quelqu’un'**
  String get testimonyReportReasonPrivacy;

  /// No description provided for @testimonyReportReasonHurtful.
  ///
  /// In fr, this message translates to:
  /// **'Propos blessants'**
  String get testimonyReportReasonHurtful;

  /// No description provided for @testimonyReportReasonSpam.
  ///
  /// In fr, this message translates to:
  /// **'Publicité ou spam'**
  String get testimonyReportReasonSpam;

  /// No description provided for @testimonyReportReasonOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre raison'**
  String get testimonyReportReasonOther;

  /// No description provided for @testimonyReportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce témoignage'**
  String get testimonyReportTitle;

  /// No description provided for @testimonyReportMessage.
  ///
  /// In fr, this message translates to:
  /// **'L’équipe de l’église le relira.'**
  String get testimonyReportMessage;

  /// No description provided for @impactDidItHelpYou.
  ///
  /// In fr, this message translates to:
  /// **'Ce message vous a aidé ?'**
  String get impactDidItHelpYou;

  /// No description provided for @impactHelpedMe.
  ///
  /// In fr, this message translates to:
  /// **'Ce message m’a aidé'**
  String get impactHelpedMe;

  /// No description provided for @testimoniesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Témoignages'**
  String get testimoniesTitle;

  /// No description provided for @testimoniesEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun témoignage publié pour l’instant. Le vôtre pourrait encourager quelqu’un.'**
  String get testimoniesEmpty;

  /// No description provided for @testimoniesLoadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Les témoignages n’ont pas pu s’afficher. Tirez vers le bas ou réessayez dans un instant.'**
  String get testimoniesLoadFailed;

  /// No description provided for @testimoniesSeeMore.
  ///
  /// In fr, this message translates to:
  /// **'Voir plus'**
  String get testimoniesSeeMore;

  /// No description provided for @impactItHelpedYou.
  ///
  /// In fr, this message translates to:
  /// **'Ce message vous a aidé'**
  String get impactItHelpedYou;

  /// No description provided for @impactAddTestimony.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un témoignage'**
  String get impactAddTestimony;

  /// No description provided for @impactEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get impactEdit;

  /// No description provided for @testimonySemantics.
  ///
  /// In fr, this message translates to:
  /// **'Témoignage de {name} : {text}'**
  String testimonySemantics(String name, String text);

  /// No description provided for @testimonySemanticsWhen.
  ///
  /// In fr, this message translates to:
  /// **'Témoignage de {name}, {when} : {text}'**
  String testimonySemanticsWhen(String name, String when, String text);

  /// No description provided for @testimonyMessageSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Message : {title}, {preacher}'**
  String testimonyMessageSemantics(String title, String preacher);

  /// No description provided for @testimonyMoreOptions.
  ///
  /// In fr, this message translates to:
  /// **'Plus d’options sur ce témoignage'**
  String get testimonyMoreOptions;

  /// No description provided for @impactSeeTestimonies.
  ///
  /// In fr, this message translates to:
  /// **'Voir les témoignages'**
  String get impactSeeTestimonies;

  /// No description provided for @testimonyQuote.
  ///
  /// In fr, this message translates to:
  /// **'« {text} »'**
  String testimonyQuote(String text);

  /// No description provided for @commentsBadgePreacher.
  ///
  /// In fr, this message translates to:
  /// **'Pasteur'**
  String get commentsBadgePreacher;

  /// No description provided for @commentsBadgeChurchStaff.
  ///
  /// In fr, this message translates to:
  /// **'Équipe de l’église'**
  String get commentsBadgeChurchStaff;

  /// No description provided for @commentsSortTop.
  ///
  /// In fr, this message translates to:
  /// **'Top'**
  String get commentsSortTop;

  /// No description provided for @commentsSortRecent.
  ///
  /// In fr, this message translates to:
  /// **'Récents'**
  String get commentsSortRecent;

  /// No description provided for @commentsReportSpam.
  ///
  /// In fr, this message translates to:
  /// **'Spam ou publicité'**
  String get commentsReportSpam;

  /// No description provided for @commentsReportAbuse.
  ///
  /// In fr, this message translates to:
  /// **'Insulte ou harcèlement'**
  String get commentsReportAbuse;

  /// No description provided for @commentsReportHate.
  ///
  /// In fr, this message translates to:
  /// **'Propos haineux'**
  String get commentsReportHate;

  /// No description provided for @commentsReportOffTopic.
  ///
  /// In fr, this message translates to:
  /// **'Hors sujet'**
  String get commentsReportOffTopic;

  /// No description provided for @commentsReportOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre raison'**
  String get commentsReportOther;

  /// No description provided for @commentsAuthorFallback.
  ///
  /// In fr, this message translates to:
  /// **'Fidèle'**
  String get commentsAuthorFallback;

  /// No description provided for @commentsErrorTooLong.
  ///
  /// In fr, this message translates to:
  /// **'Un commentaire compte jusqu’à {max} caractères et 2 liens. Ajustez-le puis réessayez.'**
  String commentsErrorTooLong(int max);

  /// No description provided for @commentsErrorClosed.
  ///
  /// In fr, this message translates to:
  /// **'Les commentaires ne sont pas ouverts ici, mais vous pouvez toujours écouter et partager ce message.'**
  String get commentsErrorClosed;

  /// No description provided for @commentsErrorGone.
  ///
  /// In fr, this message translates to:
  /// **'Ce commentaire n’est plus disponible.'**
  String get commentsErrorGone;

  /// No description provided for @commentsErrorDuplicate.
  ///
  /// In fr, this message translates to:
  /// **'C’est noté : ce commentaire est déjà publié.'**
  String get commentsErrorDuplicate;

  /// No description provided for @commentsErrorRateLimited.
  ///
  /// In fr, this message translates to:
  /// **'Doucement 🙂 Patientez quelques minutes avant de commenter à nouveau.'**
  String get commentsErrorRateLimited;

  /// No description provided for @commentsMe.
  ///
  /// In fr, this message translates to:
  /// **'Moi'**
  String get commentsMe;

  /// No description provided for @commentsGuest.
  ///
  /// In fr, this message translates to:
  /// **'Invité'**
  String get commentsGuest;

  /// No description provided for @commentsLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'commenter'**
  String get commentsLoginReason;

  /// No description provided for @commentsPosted.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire publié.'**
  String get commentsPosted;

  /// No description provided for @commentsReplyPosted.
  ///
  /// In fr, this message translates to:
  /// **'Réponse publiée.'**
  String get commentsReplyPosted;

  /// No description provided for @commentsEdited.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire modifié.'**
  String get commentsEdited;

  /// No description provided for @commentsLikeLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'aimer ce commentaire'**
  String get commentsLikeLoginReason;

  /// No description provided for @commentsDeleteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce commentaire ?'**
  String get commentsDeleteTitle;

  /// No description provided for @commentsDeleteMine.
  ///
  /// In fr, this message translates to:
  /// **'Il sera retiré pour tout le monde.'**
  String get commentsDeleteMine;

  /// No description provided for @commentsDeleteOther.
  ///
  /// In fr, this message translates to:
  /// **'Le commentaire de {name} sera retiré pour tout le monde.'**
  String commentsDeleteOther(String name);

  /// No description provided for @commentsDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire supprimé.'**
  String get commentsDeleted;

  /// No description provided for @commentsReportLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'signaler un commentaire'**
  String get commentsReportLoginReason;

  /// No description provided for @commentsReportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce commentaire'**
  String get commentsReportTitle;

  /// No description provided for @commentsReportMessage.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi ce commentaire pose-t-il problème ? L’équipe de l’église sera prévenue.'**
  String get commentsReportMessage;

  /// No description provided for @commentsReported.
  ///
  /// In fr, this message translates to:
  /// **'Merci, le commentaire a été signalé.'**
  String get commentsReported;

  /// No description provided for @commentsEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get commentsEdit;

  /// No description provided for @commentsReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get commentsReport;

  /// No description provided for @commentsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires'**
  String get commentsTitle;

  /// No description provided for @commentsCloseSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Fermer les commentaires'**
  String get commentsCloseSemantics;

  /// No description provided for @commentsSoonTitle.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires bientôt disponibles'**
  String get commentsSoonTitle;

  /// No description provided for @commentsSoonMessage.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez bientôt réagir à ce message.'**
  String get commentsSoonMessage;

  /// No description provided for @commentsLoadingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Les commentaires arrivent dans un instant'**
  String get commentsLoadingTitle;

  /// No description provided for @commentsDisabledTitle.
  ///
  /// In fr, this message translates to:
  /// **'Les commentaires sont désactivés'**
  String get commentsDisabledTitle;

  /// No description provided for @commentsDisabledMessage.
  ///
  /// In fr, this message translates to:
  /// **'L’église a désactivé les commentaires pour ce message.'**
  String get commentsDisabledMessage;

  /// No description provided for @commentsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Soyez le premier à commenter'**
  String get commentsEmptyTitle;

  /// No description provided for @commentsEmptyMessage.
  ///
  /// In fr, this message translates to:
  /// **'Partagez ce que ce message vous a apporté.'**
  String get commentsEmptyMessage;

  /// No description provided for @commentsHideReplies.
  ///
  /// In fr, this message translates to:
  /// **'Masquer les réponses'**
  String get commentsHideReplies;

  /// No description provided for @commentsShowReplies.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Voir 1 réponse} other{Voir {count} réponses}}'**
  String commentsShowReplies(int count);

  /// No description provided for @commentsEditing.
  ///
  /// In fr, this message translates to:
  /// **'Modification du commentaire'**
  String get commentsEditing;

  /// No description provided for @commentsReplyingTo.
  ///
  /// In fr, this message translates to:
  /// **'Réponse à {name}'**
  String commentsReplyingTo(String name);

  /// No description provided for @commentsInputGuest.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour commenter'**
  String get commentsInputGuest;

  /// No description provided for @commentsInputPlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un commentaire…'**
  String get commentsInputPlaceholder;

  /// No description provided for @commentsSaveEdit.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer la modification'**
  String get commentsSaveEdit;

  /// No description provided for @commentsPublish.
  ///
  /// In fr, this message translates to:
  /// **'Publier le commentaire'**
  String get commentsPublish;

  /// No description provided for @commentsDeletedBody.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire supprimé'**
  String get commentsDeletedBody;

  /// No description provided for @commentsEditedTag.
  ///
  /// In fr, this message translates to:
  /// **'modifié'**
  String get commentsEditedTag;

  /// No description provided for @commentsPinned.
  ///
  /// In fr, this message translates to:
  /// **'Épinglé'**
  String get commentsPinned;

  /// No description provided for @commentsSending.
  ///
  /// In fr, this message translates to:
  /// **'Envoi…'**
  String get commentsSending;

  /// No description provided for @commentsLess.
  ///
  /// In fr, this message translates to:
  /// **'Moins'**
  String get commentsLess;

  /// No description provided for @commentsReadMore.
  ///
  /// In fr, this message translates to:
  /// **'Lire la suite'**
  String get commentsReadMore;

  /// No description provided for @commentsUnlike.
  ///
  /// In fr, this message translates to:
  /// **'Je n’aime plus ce commentaire'**
  String get commentsUnlike;

  /// No description provided for @commentsLike.
  ///
  /// In fr, this message translates to:
  /// **'J’aime ce commentaire'**
  String get commentsLike;

  /// No description provided for @commentsReply.
  ///
  /// In fr, this message translates to:
  /// **'Répondre'**
  String get commentsReply;

  /// No description provided for @commentsActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions du commentaire'**
  String get commentsActions;

  /// No description provided for @commentsCountSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires, {count}'**
  String commentsCountSemantics(int count);

  /// No description provided for @seedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Faire un don'**
  String get seedTitle;

  /// No description provided for @seedReceiptAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant'**
  String get seedReceiptAmount;

  /// No description provided for @seedReceiptRecipient.
  ///
  /// In fr, this message translates to:
  /// **'Bénéficiaire'**
  String get seedReceiptRecipient;

  /// No description provided for @seedReceiptFor.
  ///
  /// In fr, this message translates to:
  /// **'Pour'**
  String get seedReceiptFor;

  /// No description provided for @seedReceiptDate.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get seedReceiptDate;

  /// No description provided for @seedReceiptReference.
  ///
  /// In fr, this message translates to:
  /// **'Référence'**
  String get seedReceiptReference;

  /// No description provided for @seedReceiptDateTime.
  ///
  /// In fr, this message translates to:
  /// **'{date} à {time}'**
  String seedReceiptDateTime(String date, String time);

  /// No description provided for @seedSuccessTitle.
  ///
  /// In fr, this message translates to:
  /// **'Merci, votre don est reçu'**
  String get seedSuccessTitle;

  /// No description provided for @seedSuccessBlessing.
  ///
  /// In fr, this message translates to:
  /// **'Que Dieu vous bénisse. Votre reçu est aussi envoyé par e-mail si votre compte a une adresse.'**
  String get seedSuccessBlessing;

  /// No description provided for @seedShareReceipt.
  ///
  /// In fr, this message translates to:
  /// **'Partager le reçu'**
  String get seedShareReceipt;

  /// No description provided for @seedResumeListening.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre l’écoute'**
  String get seedResumeListening;

  /// No description provided for @seedFailedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre don n’est pas encore parti'**
  String get seedFailedTitle;

  /// No description provided for @seedFailedNoCharge.
  ///
  /// In fr, this message translates to:
  /// **'Aucun montant n’a été débité.'**
  String get seedFailedNoCharge;

  /// No description provided for @seedFailedAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez votre solde puis réessayez. Vous pourrez choisir un autre moyen de paiement sur la page FineoPay.'**
  String get seedFailedAdvice;

  /// No description provided for @seedDuringLive.
  ///
  /// In fr, this message translates to:
  /// **'Faire un don pendant ce direct'**
  String get seedDuringLive;

  /// No description provided for @seedForMessage.
  ///
  /// In fr, this message translates to:
  /// **'Faire un don pour ce message'**
  String get seedForMessage;

  /// No description provided for @seedAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant'**
  String get seedAmount;

  /// No description provided for @seedSecureNote.
  ///
  /// In fr, this message translates to:
  /// **'Paiement sécurisé'**
  String get seedSecureNote;

  /// No description provided for @seedAddWord.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un mot pour le prédicateur'**
  String get seedAddWord;

  /// No description provided for @seedFeeLine.
  ///
  /// In fr, this message translates to:
  /// **'+ {fee} de frais de service'**
  String seedFeeLine(String fee);

  /// No description provided for @seedOtherAmount.
  ///
  /// In fr, this message translates to:
  /// **'Autre montant'**
  String get seedOtherAmount;

  /// No description provided for @seedAmountRange.
  ///
  /// In fr, this message translates to:
  /// **'Entre {min} et {max}.'**
  String seedAmountRange(String min, String max);

  /// No description provided for @seedMessagePlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Un mot pour le prédicateur (facultatif)'**
  String get seedMessagePlaceholder;

  /// No description provided for @seedSowAmount.
  ///
  /// In fr, this message translates to:
  /// **'Donner {amount}'**
  String seedSowAmount(String amount);

  /// No description provided for @seedLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'faire un don'**
  String get seedLoginReason;

  /// No description provided for @seedSecureFooter.
  ///
  /// In fr, this message translates to:
  /// **'Paiement sécurisé par FineoPay. Un reçu vous est envoyé.\nVotre don va à : {church}.'**
  String seedSecureFooter(String church);

  /// No description provided for @mySeedsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes dons'**
  String get mySeedsTitle;

  /// No description provided for @mySeedsTotalMonth.
  ///
  /// In fr, this message translates to:
  /// **'Total donné en {month}'**
  String mySeedsTotalMonth(String month);

  /// No description provided for @mySeedsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 don} =1{1 don} other{{count} dons}}'**
  String mySeedsCount(int count);

  /// No description provided for @mySeedsChurches.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{0 église} =1{1 église} other{{count} églises}}'**
  String mySeedsChurches(int count);

  /// No description provided for @mySeedsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun don ce mois-ci. Vos dons du mois et leurs reçus apparaîtront ici.'**
  String get mySeedsEmpty;

  /// No description provided for @mySeedsReceived.
  ///
  /// In fr, this message translates to:
  /// **'Reçu'**
  String get mySeedsReceived;

  /// No description provided for @mySeedsFailed.
  ///
  /// In fr, this message translates to:
  /// **'Non aboutie'**
  String get mySeedsFailed;

  /// No description provided for @mySeedsDemo.
  ///
  /// In fr, this message translates to:
  /// **'Vos reçus sont aussi envoyés par e-mail si votre compte a une adresse e-mail.'**
  String get mySeedsDemo;

  /// No description provided for @playerHeaderNowPlaying.
  ///
  /// In fr, this message translates to:
  /// **'EN LECTURE'**
  String get playerHeaderNowPlaying;

  /// No description provided for @playerHeaderPodcast.
  ///
  /// In fr, this message translates to:
  /// **'PODCAST'**
  String get playerHeaderPodcast;

  /// No description provided for @playerHeaderSeries.
  ///
  /// In fr, this message translates to:
  /// **'SÉRIE'**
  String get playerHeaderSeries;

  /// No description provided for @playerCollapse.
  ///
  /// In fr, this message translates to:
  /// **'Réduire le lecteur'**
  String get playerCollapse;

  /// No description provided for @playerStop.
  ///
  /// In fr, this message translates to:
  /// **'Fermer la lecture'**
  String get playerStop;

  /// No description provided for @playerPreviousEpisode.
  ///
  /// In fr, this message translates to:
  /// **'Épisode précédent'**
  String get playerPreviousEpisode;

  /// No description provided for @playerNextEpisode.
  ///
  /// In fr, this message translates to:
  /// **'Épisode suivant'**
  String get playerNextEpisode;

  /// No description provided for @playerSkipBack.
  ///
  /// In fr, this message translates to:
  /// **'Reculer de {seconds} secondes'**
  String playerSkipBack(int seconds);

  /// No description provided for @playerSkipForward.
  ///
  /// In fr, this message translates to:
  /// **'Avancer de {seconds} secondes'**
  String playerSkipForward(int seconds);

  /// No description provided for @playerPause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get playerPause;

  /// No description provided for @playerPlay.
  ///
  /// In fr, this message translates to:
  /// **'Lecture'**
  String get playerPlay;

  /// No description provided for @playerReplay.
  ///
  /// In fr, this message translates to:
  /// **'Revoir'**
  String get playerReplay;

  /// No description provided for @playerSpeedShort.
  ///
  /// In fr, this message translates to:
  /// **'Vitesse'**
  String get playerSpeedShort;

  /// No description provided for @playerSpeedSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Vitesse de lecture : {speed}'**
  String playerSpeedSemantics(String speed);

  /// No description provided for @playerSpeedValueSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Vitesse {speed}'**
  String playerSpeedValueSemantics(String speed);

  /// No description provided for @playerSleepEndShort.
  ///
  /// In fr, this message translates to:
  /// **'Fin épisode'**
  String get playerSleepEndShort;

  /// No description provided for @playerSleepSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Minuteur de sommeil : {state}'**
  String playerSleepSemantics(String state);

  /// No description provided for @playerSleepOffSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Minuteur de sommeil : désactivé'**
  String get playerSleepOffSemantics;

  /// No description provided for @playerSleepShort.
  ///
  /// In fr, this message translates to:
  /// **'Minuteur'**
  String get playerSleepShort;

  /// No description provided for @playerLoopShort.
  ///
  /// In fr, this message translates to:
  /// **'Boucle'**
  String get playerLoopShort;

  /// No description provided for @playerLoopOnSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Lecture en boucle : activée'**
  String get playerLoopOnSemantics;

  /// No description provided for @playerLoopOffSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Lecture en boucle : désactivée'**
  String get playerLoopOffSemantics;

  /// No description provided for @playerUpNextShort.
  ///
  /// In fr, this message translates to:
  /// **'À suivre'**
  String get playerUpNextShort;

  /// No description provided for @playerQueue.
  ///
  /// In fr, this message translates to:
  /// **'File d’attente'**
  String get playerQueue;

  /// No description provided for @playerMoreShort.
  ///
  /// In fr, this message translates to:
  /// **'Plus'**
  String get playerMoreShort;

  /// No description provided for @playerMoreOptions.
  ///
  /// In fr, this message translates to:
  /// **'Plus d’options'**
  String get playerMoreOptions;

  /// No description provided for @playerSow.
  ///
  /// In fr, this message translates to:
  /// **'Faire un don'**
  String get playerSow;

  /// No description provided for @playerSowHint.
  ///
  /// In fr, this message translates to:
  /// **'Ce message m’a touché : faire un don'**
  String get playerSowHint;

  /// No description provided for @playerUnlike.
  ///
  /// In fr, this message translates to:
  /// **'Je n’aime plus'**
  String get playerUnlike;

  /// No description provided for @playerLike.
  ///
  /// In fr, this message translates to:
  /// **'J’aime'**
  String get playerLike;

  /// No description provided for @playerLikeOne.
  ///
  /// In fr, this message translates to:
  /// **'mention J’aime'**
  String get playerLikeOne;

  /// No description provided for @playerLikeMany.
  ///
  /// In fr, this message translates to:
  /// **'mentions J’aime'**
  String get playerLikeMany;

  /// No description provided for @playerFollowReason.
  ///
  /// In fr, this message translates to:
  /// **'suivre {name}'**
  String playerFollowReason(String name);

  /// No description provided for @playerShareOne.
  ///
  /// In fr, this message translates to:
  /// **'partage'**
  String get playerShareOne;

  /// No description provided for @playerShareMany.
  ///
  /// In fr, this message translates to:
  /// **'partages'**
  String get playerShareMany;

  /// No description provided for @playerAvailableOffline.
  ///
  /// In fr, this message translates to:
  /// **'Disponible hors ligne'**
  String get playerAvailableOffline;

  /// No description provided for @playerDownload.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger'**
  String get playerDownload;

  /// No description provided for @playerDownloadWithSize.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger, {size}'**
  String playerDownloadWithSize(String size);

  /// No description provided for @playerDownloadOne.
  ///
  /// In fr, this message translates to:
  /// **'téléchargement'**
  String get playerDownloadOne;

  /// No description provided for @playerDownloadMany.
  ///
  /// In fr, this message translates to:
  /// **'téléchargements'**
  String get playerDownloadMany;

  /// No description provided for @playerDownloadedOffline.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargé, disponible hors ligne'**
  String get playerDownloadedOffline;

  /// No description provided for @playerViewMinistry.
  ///
  /// In fr, this message translates to:
  /// **'{name}, voir le ministère'**
  String playerViewMinistry(String name);

  /// No description provided for @playerViewPastor.
  ///
  /// In fr, this message translates to:
  /// **'{name}, voir le pasteur'**
  String playerViewPastor(String name);

  /// No description provided for @playerReadLess.
  ///
  /// In fr, this message translates to:
  /// **'Moins'**
  String get playerReadLess;

  /// No description provided for @playerReadMore.
  ///
  /// In fr, this message translates to:
  /// **'Plus'**
  String get playerReadMore;

  /// No description provided for @playerUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Ce message n’est plus disponible.'**
  String get playerUnavailable;

  /// No description provided for @playerEpisodeNumber.
  ///
  /// In fr, this message translates to:
  /// **'Épisode {number}'**
  String playerEpisodeNumber(int number);

  /// No description provided for @playerVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get playerVideo;

  /// No description provided for @playerAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio'**
  String get playerAudio;

  /// No description provided for @playerCurrent.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get playerCurrent;

  /// No description provided for @playerCurrentMeta.
  ///
  /// In fr, this message translates to:
  /// **'En cours · {meta}'**
  String playerCurrentMeta(String meta);

  /// No description provided for @playbackSpeedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vitesse de lecture'**
  String get playbackSpeedTitle;

  /// No description provided for @playbackSpeedSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Mémorisée pour l’audio et la vidéo'**
  String get playbackSpeedSubtitle;

  /// No description provided for @playbackSpeedSlower.
  ///
  /// In fr, this message translates to:
  /// **'Plus lent'**
  String get playbackSpeedSlower;

  /// No description provided for @playbackSpeedFaster.
  ///
  /// In fr, this message translates to:
  /// **'Plus rapide'**
  String get playbackSpeedFaster;

  /// No description provided for @playbackSpeedNormal.
  ///
  /// In fr, this message translates to:
  /// **'Normale'**
  String get playbackSpeedNormal;

  /// No description provided for @playbackSkipTitle.
  ///
  /// In fr, this message translates to:
  /// **'Durée des sauts'**
  String get playbackSkipTitle;

  /// No description provided for @playbackSkipSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Boutons du lecteur et double-touche sur la vidéo'**
  String get playbackSkipSubtitle;

  /// No description provided for @playbackSkipBackBy.
  ///
  /// In fr, this message translates to:
  /// **'Reculer de'**
  String get playbackSkipBackBy;

  /// No description provided for @playbackSkipForwardBy.
  ///
  /// In fr, this message translates to:
  /// **'Avancer de'**
  String get playbackSkipForwardBy;

  /// No description provided for @sleepTimerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Minuteur de sommeil'**
  String get sleepTimerTitle;

  /// No description provided for @sleepStopEndOfEpisode.
  ///
  /// In fr, this message translates to:
  /// **'Arrêt à la fin de l’épisode'**
  String get sleepStopEndOfEpisode;

  /// No description provided for @sleepStopEndOfEpisodeIn.
  ///
  /// In fr, this message translates to:
  /// **'Arrêt à la fin de l’épisode, dans {time}'**
  String sleepStopEndOfEpisodeIn(String time);

  /// No description provided for @sleepStopIn.
  ///
  /// In fr, this message translates to:
  /// **'Arrêt dans {time}'**
  String sleepStopIn(String time);

  /// No description provided for @sleepHint.
  ///
  /// In fr, this message translates to:
  /// **'La lecture se mettra en pause toute seule.'**
  String get sleepHint;

  /// No description provided for @sleepMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{minutes} minutes'**
  String sleepMinutes(int minutes);

  /// No description provided for @sleepEndOfEpisode.
  ///
  /// In fr, this message translates to:
  /// **'Fin de l’épisode'**
  String get sleepEndOfEpisode;

  /// No description provided for @sleepTurnOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactiver le minuteur'**
  String get sleepTurnOff;

  /// No description provided for @sleepOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivé'**
  String get sleepOff;

  /// No description provided for @playbackAutoplay.
  ///
  /// In fr, this message translates to:
  /// **'Lecture automatique'**
  String get playbackAutoplay;

  /// No description provided for @playbackAutoplayDetail.
  ///
  /// In fr, this message translates to:
  /// **'Enchaîne l’épisode suivant de la série'**
  String get playbackAutoplayDetail;

  /// No description provided for @playbackQueueNoSeries.
  ///
  /// In fr, this message translates to:
  /// **'Ce message ne fait pas partie d’une série : rien à enchaîner.'**
  String get playbackQueueNoSeries;

  /// No description provided for @playbackQueueOffline.
  ///
  /// In fr, this message translates to:
  /// **'Les épisodes s’afficheront dès le retour de la connexion.'**
  String get playbackQueueOffline;

  /// No description provided for @playbackSettingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réglages de lecture'**
  String get playbackSettingsTitle;

  /// No description provided for @playbackQuality.
  ///
  /// In fr, this message translates to:
  /// **'Qualité'**
  String get playbackQuality;

  /// No description provided for @playbackLoop.
  ///
  /// In fr, this message translates to:
  /// **'Lecture en boucle'**
  String get playbackLoop;

  /// No description provided for @playbackLoopDetail.
  ///
  /// In fr, this message translates to:
  /// **'Reprend le message au début à la fin'**
  String get playbackLoopDetail;

  /// No description provided for @playbackCloseVideo.
  ///
  /// In fr, this message translates to:
  /// **'Fermer la vidéo'**
  String get playbackCloseVideo;

  /// No description provided for @playbackStop.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter la lecture'**
  String get playbackStop;

  /// No description provided for @playbackLabelValue.
  ///
  /// In fr, this message translates to:
  /// **'{label} : {value}'**
  String playbackLabelValue(String label, String value);

  /// No description provided for @playbackQualityTitle.
  ///
  /// In fr, this message translates to:
  /// **'Qualité de la vidéo'**
  String get playbackQualityTitle;

  /// No description provided for @playbackQualityMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les prédications sont diffusées en 480p, une qualité adaptée aux données mobiles. Aucune autre qualité n’est proposée pour l’instant.'**
  String get playbackQualityMessage;

  /// No description provided for @playbackTestimonies.
  ///
  /// In fr, this message translates to:
  /// **'Témoignages'**
  String get playbackTestimonies;

  /// No description provided for @playbackHelpedCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{formatted} aidé} other{{formatted} aidés}}'**
  String playbackHelpedCount(int count, String formatted);

  /// No description provided for @playbackRemoveFromPhone.
  ///
  /// In fr, this message translates to:
  /// **'Retirer du téléphone'**
  String get playbackRemoveFromPhone;

  /// No description provided for @playbackOffline.
  ///
  /// In fr, this message translates to:
  /// **'Hors ligne'**
  String get playbackOffline;

  /// No description provided for @playbackViewMinistry.
  ///
  /// In fr, this message translates to:
  /// **'Voir le ministère'**
  String get playbackViewMinistry;

  /// No description provided for @playbackViewSeries.
  ///
  /// In fr, this message translates to:
  /// **'Voir la série'**
  String get playbackViewSeries;

  /// No description provided for @playbackRemovedFromPhone.
  ///
  /// In fr, this message translates to:
  /// **'Retiré du téléphone.'**
  String get playbackRemovedFromPhone;

  /// No description provided for @videoListens.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{formatted} écoute} other{{formatted} écoutes}}'**
  String videoListens(int count, String formatted);

  /// No description provided for @videoDescription.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get videoDescription;

  /// No description provided for @videoNoDescription.
  ///
  /// In fr, this message translates to:
  /// **'Aucune description.'**
  String get videoNoDescription;

  /// No description provided for @videoPosterOf.
  ///
  /// In fr, this message translates to:
  /// **'Affiche de « {title} »'**
  String videoPosterOf(String title);

  /// No description provided for @videoSettings.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get videoSettings;

  /// No description provided for @videoExitFullscreen.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le plein écran'**
  String get videoExitFullscreen;

  /// No description provided for @videoFullscreen.
  ///
  /// In fr, this message translates to:
  /// **'Plein écran'**
  String get videoFullscreen;

  /// No description provided for @videoUnlockOrientation.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller l’orientation'**
  String get videoUnlockOrientation;

  /// No description provided for @videoLockOrientation.
  ///
  /// In fr, this message translates to:
  /// **'Verrouiller l’orientation'**
  String get videoLockOrientation;

  /// No description provided for @videoPosition.
  ///
  /// In fr, this message translates to:
  /// **'Position de lecture'**
  String get videoPosition;

  /// No description provided for @videoPositionValue.
  ///
  /// In fr, this message translates to:
  /// **'{position} sur {duration}'**
  String videoPositionValue(String position, String duration);

  /// No description provided for @videoAudioOnlyOnBack.
  ///
  /// In fr, this message translates to:
  /// **'Audio seul activé : revenir à la vidéo'**
  String get videoAudioOnlyOnBack;

  /// No description provided for @videoPip.
  ///
  /// In fr, this message translates to:
  /// **'Image dans l\'image'**
  String get videoPip;

  /// No description provided for @videoPipActive.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo en image dans l\'image'**
  String get videoPipActive;

  /// No description provided for @videoListenAudioOnly.
  ///
  /// In fr, this message translates to:
  /// **'Écouter en audio seul'**
  String get videoListenAudioOnly;

  /// No description provided for @videoNoAudioTrack.
  ///
  /// In fr, this message translates to:
  /// **'Cette vidéo n’a pas de son à écouter seul.'**
  String get videoNoAudioTrack;

  /// No description provided for @videoSleepTimer.
  ///
  /// In fr, this message translates to:
  /// **'Minuteur de sommeil'**
  String get videoSleepTimer;

  /// No description provided for @videoAudioOnly.
  ///
  /// In fr, this message translates to:
  /// **'Audio seul'**
  String get videoAudioOnly;

  /// No description provided for @videoAudioOnlyHint.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo coupée pour économiser vos données. L’écoute continue écran verrouillé.'**
  String get videoAudioOnlyHint;

  /// No description provided for @videoUpNext.
  ///
  /// In fr, this message translates to:
  /// **'À suivre'**
  String get videoUpNext;

  /// No description provided for @videoSeriesEpisodes.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{{title} · 1 épisode} other{{title} · {count} épisodes}}'**
  String videoSeriesEpisodes(String title, int count);

  /// No description provided for @videoAutoplayShort.
  ///
  /// In fr, this message translates to:
  /// **'Lecture auto'**
  String get videoAutoplayShort;

  /// No description provided for @videoOrientationLocked.
  ///
  /// In fr, this message translates to:
  /// **'Orientation verrouillée.'**
  String get videoOrientationLocked;

  /// No description provided for @videoOrientationFollows.
  ///
  /// In fr, this message translates to:
  /// **'L’image suit la rotation du téléphone.'**
  String get videoOrientationFollows;

  /// No description provided for @historyCompleted.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get historyCompleted;

  /// No description provided for @historyLessThanMinuteLeft.
  ///
  /// In fr, this message translates to:
  /// **'Il reste moins d’une minute'**
  String get historyLessThanMinuteLeft;

  /// No description provided for @historyTimeLeft.
  ///
  /// In fr, this message translates to:
  /// **'Il reste {duration}'**
  String historyTimeLeft(String duration);

  /// No description provided for @historyResumeAt.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre à {time}'**
  String historyResumeAt(String time);

  /// No description provided for @historyHoursMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{hours} h {minutes} min'**
  String historyHoursMinutes(int hours, String minutes);

  /// No description provided for @historyMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{minutes} min'**
  String historyMinutes(int minutes);

  /// No description provided for @playbackResumedAt.
  ///
  /// In fr, this message translates to:
  /// **'Reprise à {time}'**
  String playbackResumedAt(String time);

  /// No description provided for @playbackShareText.
  ///
  /// In fr, this message translates to:
  /// **'« {title} »'**
  String playbackShareText(String title);

  /// No description provided for @playbackShareTextBy.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » — {by}'**
  String playbackShareTextBy(String title, String by);

  /// No description provided for @prayerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Demander la prière'**
  String get prayerTitle;

  /// No description provided for @prayerFormLead.
  ///
  /// In fr, this message translates to:
  /// **'Confiez ce que vous portez. Une personne de l’église priera pour vous.'**
  String get prayerFormLead;

  /// No description provided for @prayerFormTrust.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande n’est vue que par {who}. Elle n’est jamais publiée sans votre accord.'**
  String prayerFormTrust(String who);

  /// No description provided for @prayerWhoPastor.
  ///
  /// In fr, this message translates to:
  /// **'le pasteur et les administrateurs de l’église'**
  String get prayerWhoPastor;

  /// No description provided for @prayerWhoTeam.
  ///
  /// In fr, this message translates to:
  /// **'le pasteur, les administrateurs et l’équipe de prière de l’église'**
  String get prayerWhoTeam;

  /// No description provided for @prayerChurch.
  ///
  /// In fr, this message translates to:
  /// **'Église destinataire'**
  String get prayerChurch;

  /// No description provided for @prayerNoChurch.
  ///
  /// In fr, this message translates to:
  /// **'Suivez une église pour lui adresser une demande de prière.'**
  String get prayerNoChurch;

  /// No description provided for @prayerFindChurch.
  ///
  /// In fr, this message translates to:
  /// **'Trouver une église'**
  String get prayerFindChurch;

  /// No description provided for @prayerSubject.
  ///
  /// In fr, this message translates to:
  /// **'Sujet'**
  String get prayerSubject;

  /// No description provided for @prayerOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get prayerOther;

  /// No description provided for @prayerText.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande'**
  String get prayerText;

  /// No description provided for @prayerTextPlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez simplement ce que vous souhaitez confier…'**
  String get prayerTextPlaceholder;

  /// No description provided for @prayerCounter.
  ///
  /// In fr, this message translates to:
  /// **'{count} / {max}'**
  String prayerCounter(int count, int max);

  /// No description provided for @prayerCounterSemantics.
  ///
  /// In fr, this message translates to:
  /// **'{count} caractères sur {max}'**
  String prayerCounterSemantics(int count, int max);

  /// No description provided for @prayerVisibility.
  ///
  /// In fr, this message translates to:
  /// **'Qui peut la lire ?'**
  String get prayerVisibility;

  /// No description provided for @prayerPastorOnly.
  ///
  /// In fr, this message translates to:
  /// **'Le pasteur et les administrateurs'**
  String get prayerPastorOnly;

  /// No description provided for @prayerPastorOnlyHint.
  ///
  /// In fr, this message translates to:
  /// **'Le plus confidentiel.'**
  String get prayerPastorOnlyHint;

  /// No description provided for @prayerTeam.
  ///
  /// In fr, this message translates to:
  /// **'L’équipe de prière aussi'**
  String get prayerTeam;

  /// No description provided for @prayerTeamHint.
  ///
  /// In fr, this message translates to:
  /// **'Le pasteur, les administrateurs et l’équipe de prière.'**
  String get prayerTeamHint;

  /// No description provided for @prayerAnonymous.
  ///
  /// In fr, this message translates to:
  /// **'Rester anonyme'**
  String get prayerAnonymous;

  /// No description provided for @prayerAnonymousHint.
  ///
  /// In fr, this message translates to:
  /// **'L’église verra « Un fidèle », sans votre nom, votre numéro ni votre photo.'**
  String get prayerAnonymousHint;

  /// No description provided for @prayerContactMe.
  ///
  /// In fr, this message translates to:
  /// **'Recontactez-moi'**
  String get prayerContactMe;

  /// No description provided for @prayerContactMeHint.
  ///
  /// In fr, this message translates to:
  /// **'L’église ne voit votre numéro que si vous l’activez.'**
  String get prayerContactMeHint;

  /// No description provided for @prayerContactMeOff.
  ///
  /// In fr, this message translates to:
  /// **'Indisponible en mode anonyme.'**
  String get prayerContactMeOff;

  /// No description provided for @prayerChannel.
  ///
  /// In fr, this message translates to:
  /// **'Comment ?'**
  String get prayerChannel;

  /// No description provided for @prayerCall.
  ///
  /// In fr, this message translates to:
  /// **'Par appel'**
  String get prayerCall;

  /// No description provided for @prayerWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'Par WhatsApp'**
  String get prayerWhatsapp;

  /// No description provided for @prayerShareOnWall.
  ///
  /// In fr, this message translates to:
  /// **'Partager aussi sur le mur de prière'**
  String get prayerShareOnWall;

  /// No description provided for @prayerShareOnWallHint.
  ///
  /// In fr, this message translates to:
  /// **'Version courte et publique, affichée tout de suite sur le mur.'**
  String get prayerShareOnWallHint;

  /// No description provided for @prayerWallText.
  ///
  /// In fr, this message translates to:
  /// **'Version publique'**
  String get prayerWallText;

  /// No description provided for @prayerWallTextHint.
  ///
  /// In fr, this message translates to:
  /// **'Seul ce texte sera publié. Modifiez-le librement ({max} caractères au plus).'**
  String prayerWallTextHint(int max);

  /// No description provided for @prayerWallAnonymous.
  ///
  /// In fr, this message translates to:
  /// **'Afficher « Anonyme » à la place de mon prénom'**
  String get prayerWallAnonymous;

  /// No description provided for @prayerSubmit.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer ma demande'**
  String get prayerSubmit;

  /// No description provided for @prayerSignInTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour envoyer une demande'**
  String get prayerSignInTitle;

  /// No description provided for @prayerSignInText.
  ///
  /// In fr, this message translates to:
  /// **'Un compte protège votre demande. Le mur de prière reste lisible sans compte.'**
  String get prayerSignInText;

  /// No description provided for @prayerSignIn.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get prayerSignIn;

  /// No description provided for @prayerErrChurchRequired.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez l’église qui recevra votre demande.'**
  String get prayerErrChurchRequired;

  /// No description provided for @prayerErrTextRequired.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez votre demande de prière (3 caractères au moins).'**
  String get prayerErrTextRequired;

  /// No description provided for @prayerErrWallRequired.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez la version publique de votre demande.'**
  String get prayerErrWallRequired;

  /// No description provided for @prayerErrDailyLimit.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà envoyé 3 demandes aujourd’hui. Vous pourrez en envoyer une nouvelle demain.'**
  String get prayerErrDailyLimit;

  /// No description provided for @prayerSentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande a été envoyée'**
  String get prayerSentTitle;

  /// No description provided for @prayerSentText.
  ///
  /// In fr, this message translates to:
  /// **'{church} l’a reçue. Vous pourrez suivre ce qui en est fait dans « Mes demandes de prière ».'**
  String prayerSentText(String church);

  /// No description provided for @prayerSentWallPending.
  ///
  /// In fr, this message translates to:
  /// **'Votre version publique apparaîtra sur le mur après vérification par l’église.'**
  String get prayerSentWallPending;

  /// No description provided for @prayerSentMine.
  ///
  /// In fr, this message translates to:
  /// **'Mes demandes de prière'**
  String get prayerSentMine;

  /// No description provided for @prayerSentDone.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get prayerSentDone;

  /// No description provided for @prayerDistressTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’êtes pas seul(e)'**
  String get prayerDistressTitle;

  /// No description provided for @prayerDistressText.
  ///
  /// In fr, this message translates to:
  /// **'Ce que vous traversez compte, et vous méritez d’être soutenu(e). Si vous pensez à vous faire du mal, parlez-en maintenant à une personne de confiance.'**
  String get prayerDistressText;

  /// No description provided for @prayerDistressLines.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez aussi appeler :'**
  String get prayerDistressLines;

  /// No description provided for @prayerDistressNone.
  ///
  /// In fr, this message translates to:
  /// **'Si vous êtes en danger, appelez dès maintenant les urgences de votre pays ou une personne de confiance.'**
  String get prayerDistressNone;

  /// No description provided for @prayerDistressCall.
  ///
  /// In fr, this message translates to:
  /// **'Appeler {label} : {phone}'**
  String prayerDistressCall(String label, String phone);

  /// No description provided for @prayerMineTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes demandes de prière'**
  String get prayerMineTitle;

  /// No description provided for @prayerMineLead.
  ///
  /// In fr, this message translates to:
  /// **'Suivez ce que l’église fait de vos demandes. Vous pouvez les supprimer à tout moment.'**
  String get prayerMineLead;

  /// No description provided for @prayerMineGuestTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour retrouver vos demandes'**
  String get prayerMineGuestTitle;

  /// No description provided for @prayerMineNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle demande'**
  String get prayerMineNew;

  /// No description provided for @prayerMineEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune demande pour le moment'**
  String get prayerMineEmpty;

  /// No description provided for @prayerMineEmptyText.
  ///
  /// In fr, this message translates to:
  /// **'Quand vous confierez une prière, vous la retrouverez ici.'**
  String get prayerMineEmptyText;

  /// No description provided for @prayerStatusReceived.
  ///
  /// In fr, this message translates to:
  /// **'Reçue'**
  String get prayerStatusReceived;

  /// No description provided for @prayerStatusPrayed.
  ///
  /// In fr, this message translates to:
  /// **'L’église a prié'**
  String get prayerStatusPrayed;

  /// No description provided for @prayerStatusAnswered.
  ///
  /// In fr, this message translates to:
  /// **'Exaucée'**
  String get prayerStatusAnswered;

  /// No description provided for @prayerStatusClosed.
  ///
  /// In fr, this message translates to:
  /// **'Close'**
  String get prayerStatusClosed;

  /// No description provided for @prayerPrayedTimes.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Pas encore portée en prière} =1{Portée en prière 1 fois} other{Portée en prière {count} fois}}'**
  String prayerPrayedTimes(int count);

  /// No description provided for @prayerLastPrayed.
  ///
  /// In fr, this message translates to:
  /// **'Dernière prière : {date}'**
  String prayerLastPrayed(String date);

  /// No description provided for @prayerMarkAnswered.
  ///
  /// In fr, this message translates to:
  /// **'Marquer comme exaucée'**
  String get prayerMarkAnswered;

  /// No description provided for @prayerCloseRequest.
  ///
  /// In fr, this message translates to:
  /// **'Clore'**
  String get prayerCloseRequest;

  /// No description provided for @prayerDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get prayerDelete;

  /// No description provided for @prayerConfirmDeleteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cette demande ?'**
  String get prayerConfirmDeleteTitle;

  /// No description provided for @prayerConfirmDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement cette demande ? Elle sera effacée pour toujours.'**
  String get prayerConfirmDelete;

  /// No description provided for @prayerConfirmYes.
  ///
  /// In fr, this message translates to:
  /// **'Oui, supprimer'**
  String get prayerConfirmYes;

  /// No description provided for @prayerDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Demande supprimée.'**
  String get prayerDeleted;

  /// No description provided for @prayerAnsweredThanks.
  ///
  /// In fr, this message translates to:
  /// **'Quelle joie ! Demande marquée comme exaucée.'**
  String get prayerAnsweredThanks;

  /// No description provided for @prayerClosedDone.
  ///
  /// In fr, this message translates to:
  /// **'Demande close.'**
  String get prayerClosedDone;

  /// No description provided for @prayerAnonymousName.
  ///
  /// In fr, this message translates to:
  /// **'Anonyme'**
  String get prayerAnonymousName;

  /// No description provided for @prayerContactLine.
  ///
  /// In fr, this message translates to:
  /// **'Recontactez-moi : {channel}'**
  String prayerContactLine(String channel);

  /// No description provided for @prayerChannelCall.
  ///
  /// In fr, this message translates to:
  /// **'appel'**
  String get prayerChannelCall;

  /// No description provided for @prayerChannelWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp'**
  String get prayerChannelWhatsapp;

  /// No description provided for @prayerVisibilityPastor.
  ///
  /// In fr, this message translates to:
  /// **'Pasteur et administrateurs'**
  String get prayerVisibilityPastor;

  /// No description provided for @prayerVisibilityTeam.
  ///
  /// In fr, this message translates to:
  /// **'Équipe de prière'**
  String get prayerVisibilityTeam;

  /// No description provided for @prayerWallLine.
  ///
  /// In fr, this message translates to:
  /// **'Mur de prière : {status}'**
  String prayerWallLine(String status);

  /// No description provided for @prayerPostPending.
  ///
  /// In fr, this message translates to:
  /// **'en attente de validation'**
  String get prayerPostPending;

  /// No description provided for @prayerPostApproved.
  ///
  /// In fr, this message translates to:
  /// **'publiée'**
  String get prayerPostApproved;

  /// No description provided for @prayerPostRejected.
  ///
  /// In fr, this message translates to:
  /// **'refusée'**
  String get prayerPostRejected;

  /// No description provided for @prayerPostHidden.
  ///
  /// In fr, this message translates to:
  /// **'masquée'**
  String get prayerPostHidden;

  /// No description provided for @prayerReason.
  ///
  /// In fr, this message translates to:
  /// **'Motif : {reason}'**
  String prayerReason(String reason);

  /// No description provided for @prayerRetention.
  ///
  /// In fr, this message translates to:
  /// **'Les demandes terminées sont supprimées automatiquement 6 mois après leur dernière activité.'**
  String get prayerRetention;

  /// No description provided for @prayerMineLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Vos demandes n’ont pas pu se charger.'**
  String get prayerMineLoadError;

  /// No description provided for @prayerRemoveFromWall.
  ///
  /// In fr, this message translates to:
  /// **'Retirer du mur'**
  String get prayerRemoveFromWall;

  /// No description provided for @prayerDetailTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ma demande'**
  String get prayerDetailTitle;

  /// No description provided for @prayerYourRequest.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande'**
  String get prayerYourRequest;

  /// No description provided for @prayerWallTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mur de prière'**
  String get prayerWallTitle;

  /// No description provided for @prayerWallLead.
  ///
  /// In fr, this message translates to:
  /// **'Des fidèles confient leurs prières. Priez avec eux.'**
  String get prayerWallLead;

  /// No description provided for @prayerWallEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Le mur est calme pour le moment'**
  String get prayerWallEmpty;

  /// No description provided for @prayerWallEmptyText.
  ///
  /// In fr, this message translates to:
  /// **'Les prières partagées apparaîtront ici.'**
  String get prayerWallEmptyText;

  /// No description provided for @prayerPray.
  ///
  /// In fr, this message translates to:
  /// **'Je prie 🙏'**
  String get prayerPray;

  /// No description provided for @prayerPraySemantics.
  ///
  /// In fr, this message translates to:
  /// **'Je prie pour cette demande'**
  String get prayerPraySemantics;

  /// No description provided for @prayerPrayedSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Vous priez pour cette demande'**
  String get prayerPrayedSemantics;

  /// No description provided for @prayerPrayCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Soyez le premier à prier} =1{1 personne prie} other{{count} personnes prient}}'**
  String prayerPrayCount(int count);

  /// No description provided for @prayerLoginPray.
  ///
  /// In fr, this message translates to:
  /// **'prier avec eux'**
  String get prayerLoginPray;

  /// No description provided for @prayerLoginReport.
  ///
  /// In fr, this message translates to:
  /// **'signaler une publication'**
  String get prayerLoginReport;

  /// No description provided for @prayerLoginRequest.
  ///
  /// In fr, this message translates to:
  /// **'envoyer une demande de prière'**
  String get prayerLoginRequest;

  /// No description provided for @prayerReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get prayerReport;

  /// No description provided for @prayerReportConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler cette publication ?'**
  String get prayerReportConfirmTitle;

  /// No description provided for @prayerReportConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Elle sera examinée par l’équipe. Merci de veiller sur la communauté.'**
  String get prayerReportConfirmBody;

  /// No description provided for @prayerReported.
  ///
  /// In fr, this message translates to:
  /// **'Merci, votre signalement a bien été reçu.'**
  String get prayerReported;

  /// No description provided for @prayerMoreActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions pour la publication de {who}'**
  String prayerMoreActions(String who);

  /// No description provided for @prayerOwn.
  ///
  /// In fr, this message translates to:
  /// **'Votre publication'**
  String get prayerOwn;

  /// No description provided for @prayerOwnPray.
  ///
  /// In fr, this message translates to:
  /// **'Les autres fidèles peuvent prier pour vous.'**
  String get prayerOwnPray;

  /// No description provided for @prayerRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get prayerRemove;

  /// No description provided for @prayerRemoveConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Retirer cette publication ?'**
  String get prayerRemoveConfirmTitle;

  /// No description provided for @prayerRemoveConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Elle disparaîtra du mur. Votre demande privée n’est pas supprimée.'**
  String get prayerRemoveConfirmBody;

  /// No description provided for @prayerRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Publication retirée.'**
  String get prayerRemoved;

  /// No description provided for @prayerWallLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Le mur n’a pas pu se charger. Réessayez dans un instant.'**
  String get prayerWallLoadError;

  /// No description provided for @prayerThanks.
  ///
  /// In fr, this message translates to:
  /// **'Merci de prier.'**
  String get prayerThanks;

  /// No description provided for @prayerFilterAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout le mur'**
  String get prayerFilterAll;

  /// No description provided for @prayerFilterMyChurch.
  ///
  /// In fr, this message translates to:
  /// **'Mon église'**
  String get prayerFilterMyChurch;

  /// No description provided for @prayerFilterMine.
  ///
  /// In fr, this message translates to:
  /// **'Mes publications'**
  String get prayerFilterMine;

  /// No description provided for @prayerFilterSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Filtrer le mur de prière'**
  String get prayerFilterSemantics;

  /// No description provided for @prayerForChurch.
  ///
  /// In fr, this message translates to:
  /// **'Pour {church}'**
  String prayerForChurch(String church);

  /// No description provided for @prayerMineEmptyPosts.
  ///
  /// In fr, this message translates to:
  /// **'Aucune publication'**
  String get prayerMineEmptyPosts;

  /// No description provided for @prayerMineEmptyPostsText.
  ///
  /// In fr, this message translates to:
  /// **'Vos prières partagées sur le mur apparaîtront ici.'**
  String get prayerMineEmptyPostsText;

  /// No description provided for @prayerHomeEntryAction.
  ///
  /// In fr, this message translates to:
  /// **'Demander la prière'**
  String get prayerHomeEntryAction;

  /// No description provided for @prayerHomeKicker.
  ///
  /// In fr, this message translates to:
  /// **'Prière'**
  String get prayerHomeKicker;

  /// No description provided for @prayerHomeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’êtes pas seul.'**
  String get prayerHomeTitle;

  /// No description provided for @prayerHomeLead.
  ///
  /// In fr, this message translates to:
  /// **'Confiez votre intention : votre église et des intercesseurs prient pour vous.'**
  String get prayerHomeLead;

  /// No description provided for @prayerHomeIntercessors.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 intercesseur prie pour les fidèles} other{{count} intercesseurs prient pour les fidèles}}'**
  String prayerHomeIntercessors(int count);

  /// No description provided for @prayerHomeTabPrayer.
  ///
  /// In fr, this message translates to:
  /// **'Prière'**
  String get prayerHomeTabPrayer;

  /// No description provided for @prayerHomeAnswered.
  ///
  /// In fr, this message translates to:
  /// **'Prières exaucées'**
  String get prayerHomeAnswered;

  /// No description provided for @prayerHomeAnsweredBadge.
  ///
  /// In fr, this message translates to:
  /// **'Prière exaucée'**
  String get prayerHomeAnsweredBadge;

  /// No description provided for @prayerHomeCarriedBy.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{portée par 1 intercesseur} other{portée par {count} intercesseurs}}'**
  String prayerHomeCarriedBy(int count);

  /// No description provided for @prayerHomeTestimonySemantics.
  ///
  /// In fr, this message translates to:
  /// **'Prière exaucée. Témoignage de {name} : {text}'**
  String prayerHomeTestimonySemantics(String name, String text);

  /// No description provided for @prayerHomeWallLink.
  ///
  /// In fr, this message translates to:
  /// **'Prier pour les autres sur le mur de prière'**
  String get prayerHomeWallLink;

  /// No description provided for @prayerHomeAnsweredEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Les premiers témoignages des fidèles apparaîtront ici.'**
  String get prayerHomeAnsweredEmpty;

  /// No description provided for @prayerHomeTestifyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre prière a été exaucée ?'**
  String get prayerHomeTestifyTitle;

  /// No description provided for @prayerHomeTestifyText.
  ///
  /// In fr, this message translates to:
  /// **'Racontez ce que Dieu a fait : votre témoignage encouragera d’autres fidèles.'**
  String get prayerHomeTestifyText;

  /// No description provided for @prayerHomeTestifyAction.
  ///
  /// In fr, this message translates to:
  /// **'Témoigner'**
  String get prayerHomeTestifyAction;

  /// No description provided for @prayerHomeQuote.
  ///
  /// In fr, this message translates to:
  /// **'« {text} »'**
  String prayerHomeQuote(String text);

  /// No description provided for @answeredTestimoniesLead.
  ///
  /// In fr, this message translates to:
  /// **'Les témoignages des fidèles dont la prière a été exaucée.'**
  String get answeredTestimoniesLead;

  /// No description provided for @testimonyCityLabel.
  ///
  /// In fr, this message translates to:
  /// **'Votre ville (facultatif)'**
  String get testimonyCityLabel;

  /// No description provided for @testimonyCityHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Abidjan'**
  String get testimonyCityHint;

  /// No description provided for @testimonyCityHelp.
  ///
  /// In fr, this message translates to:
  /// **'Affichée sous votre témoignage s’il est publié.'**
  String get testimonyCityHelp;

  /// No description provided for @prayerFollowKicker.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande de prière'**
  String get prayerFollowKicker;

  /// No description provided for @prayerFollowReceived.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande est bien reçue'**
  String get prayerFollowReceived;

  /// No description provided for @prayerFollowReceivedInter.
  ///
  /// In fr, this message translates to:
  /// **'Des intercesseurs vont la porter dans la prière.'**
  String get prayerFollowReceivedInter;

  /// No description provided for @prayerFollowReceivedChurch.
  ///
  /// In fr, this message translates to:
  /// **'Votre église va prier pour vous.'**
  String get prayerFollowReceivedChurch;

  /// No description provided for @prayerFollowChurch.
  ///
  /// In fr, this message translates to:
  /// **'Votre église a prié pour vous'**
  String get prayerFollowChurch;

  /// No description provided for @prayerFollowInter.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 intercesseur a prié pour vous} other{{count} intercesseurs ont prié pour vous}}'**
  String prayerFollowInter(int count);

  /// No description provided for @prayerFollowChurchAndInter.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Votre église et 1 intercesseur ont prié pour vous} other{Votre église et {count} intercesseurs ont prié pour vous}}'**
  String prayerFollowChurchAndInter(int count);

  /// No description provided for @prayerFollowCommitted.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 intercesseur s’est engagé à prier pour vous} other{{count} intercesseurs se sont engagés à prier pour vous}}'**
  String prayerFollowCommitted(int count);

  /// No description provided for @prayerFollowSent.
  ///
  /// In fr, this message translates to:
  /// **'envoyée {ago} {to}'**
  String prayerFollowSent(String ago, String to);

  /// No description provided for @prayerFollowLast.
  ///
  /// In fr, this message translates to:
  /// **'Dernière prière {ago}'**
  String prayerFollowLast(String ago);

  /// No description provided for @prayerFollowSee.
  ///
  /// In fr, this message translates to:
  /// **'Voir le journal'**
  String get prayerFollowSee;

  /// No description provided for @prayerFollowNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle demande'**
  String get prayerFollowNew;

  /// No description provided for @prayerFollowNeed.
  ///
  /// In fr, this message translates to:
  /// **'« {need} »'**
  String prayerFollowNeed(String need);

  /// No description provided for @prayerFollowToChurch.
  ///
  /// In fr, this message translates to:
  /// **'à votre église'**
  String get prayerFollowToChurch;

  /// No description provided for @prayerFollowToInter.
  ///
  /// In fr, this message translates to:
  /// **'aux intercesseurs'**
  String get prayerFollowToInter;

  /// No description provided for @prayerFollowToBoth.
  ///
  /// In fr, this message translates to:
  /// **'à votre église et aux intercesseurs'**
  String get prayerFollowToBoth;

  /// No description provided for @prayerTestifyHomeAction.
  ///
  /// In fr, this message translates to:
  /// **'Votre prière a été exaucée ? Témoignez'**
  String get prayerTestifyHomeAction;

  /// No description provided for @prayerFollowMore.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{+ 1 autre demande en cours} other{+ {count} autres demandes en cours}}'**
  String prayerFollowMore(int count);

  /// No description provided for @prayerTestifyAction.
  ///
  /// In fr, this message translates to:
  /// **'Témoigner'**
  String get prayerTestifyAction;

  /// No description provided for @prayerTestifyPickTitle.
  ///
  /// In fr, this message translates to:
  /// **'De quelle prière voulez-vous témoigner ?'**
  String get prayerTestifyPickTitle;

  /// No description provided for @prayerTestifyPickLead.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez la demande que Dieu a exaucée. Vous seul voyez cette liste.'**
  String get prayerTestifyPickLead;

  /// No description provided for @prayerTestifyEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune demande pour l’instant'**
  String get prayerTestifyEmptyTitle;

  /// No description provided for @prayerTestifyEmptyText.
  ///
  /// In fr, this message translates to:
  /// **'On témoigne d’une prière exaucée. Confiez d’abord votre intention : votre église et des intercesseurs prieront pour vous.'**
  String get prayerTestifyEmptyText;

  /// No description provided for @prayerTestifySeeAll.
  ///
  /// In fr, this message translates to:
  /// **'Voir toutes mes demandes'**
  String get prayerTestifySeeAll;

  /// No description provided for @prayerTestifyLoadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Vos demandes n’ont pas pu s’afficher.'**
  String get prayerTestifyLoadFailed;

  /// No description provided for @prayerTestifyMarksAnswered.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande sera aussi marquée comme exaucée.'**
  String get prayerTestifyMarksAnswered;

  /// No description provided for @prayerTestifySubmit.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer mon témoignage'**
  String get prayerTestifySubmit;

  /// No description provided for @prayerTestifyThanks.
  ///
  /// In fr, this message translates to:
  /// **'Merci pour votre témoignage !'**
  String get prayerTestifyThanks;

  /// No description provided for @prayerTestifyLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'témoigner d’une prière exaucée'**
  String get prayerTestifyLoginReason;

  /// No description provided for @prayerTestifyProfile.
  ///
  /// In fr, this message translates to:
  /// **'Témoigner d’une prière exaucée'**
  String get prayerTestifyProfile;

  /// No description provided for @prayerTestifyAnsweredTag.
  ///
  /// In fr, this message translates to:
  /// **'Exaucée'**
  String get prayerTestifyAnsweredTag;

  /// No description provided for @prayerTestifyOpenTag.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get prayerTestifyOpenTag;

  /// No description provided for @prayerProfileMine.
  ///
  /// In fr, this message translates to:
  /// **'Mes demandes de prière'**
  String get prayerProfileMine;

  /// No description provided for @prayerProfileWall.
  ///
  /// In fr, this message translates to:
  /// **'Mur de prière'**
  String get prayerProfileWall;

  /// No description provided for @prayerExploreHeader.
  ///
  /// In fr, this message translates to:
  /// **'Prière'**
  String get prayerExploreHeader;

  /// No description provided for @prayerWallRowSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Priez avec d’autres fidèles'**
  String get prayerWallRowSubtitle;

  /// No description provided for @prayerAskRowSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Confiez une intention à votre église'**
  String get prayerAskRowSubtitle;

  /// No description provided for @prayerChannelName.
  ///
  /// In fr, this message translates to:
  /// **'Prière'**
  String get prayerChannelName;

  /// No description provided for @prayerChannelDescription.
  ///
  /// In fr, this message translates to:
  /// **'Quand votre église a prié pour vous'**
  String get prayerChannelDescription;

  /// No description provided for @prayerNotificationTitle.
  ///
  /// In fr, this message translates to:
  /// **'{church} a prié pour vous 🙏'**
  String prayerNotificationTitle(String church);

  /// No description provided for @prayerNotificationBody.
  ///
  /// In fr, this message translates to:
  /// **'Touchez pour voir votre demande.'**
  String get prayerNotificationBody;

  /// No description provided for @prayerInAppNoticeView.
  ///
  /// In fr, this message translates to:
  /// **'Voir'**
  String get prayerInAppNoticeView;

  /// No description provided for @prayerClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get prayerClose;

  /// No description provided for @prayerNotificationTitleNoName.
  ///
  /// In fr, this message translates to:
  /// **'Votre église a prié pour vous 🙏'**
  String get prayerNotificationTitleNoName;

  /// No description provided for @profileBlurAuto.
  ///
  /// In fr, this message translates to:
  /// **'Affichage : automatique'**
  String get profileBlurAuto;

  /// No description provided for @profileBlurLight.
  ///
  /// In fr, this message translates to:
  /// **'Mode léger activé (sans flou)'**
  String get profileBlurLight;

  /// No description provided for @profileBlurFull.
  ///
  /// In fr, this message translates to:
  /// **'Flou toujours actif'**
  String get profileBlurFull;

  /// No description provided for @testifyAction.
  ///
  /// In fr, this message translates to:
  /// **'Témoigner'**
  String get testifyAction;

  /// No description provided for @testifyActionLabel.
  ///
  /// In fr, this message translates to:
  /// **'Témoigner : ce message vous a parlé'**
  String get testifyActionLabel;

  /// No description provided for @testifyPromptTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ce message vous a parlé ? 🙏'**
  String get testifyPromptTitle;

  /// No description provided for @testifyPromptBody.
  ///
  /// In fr, this message translates to:
  /// **'Racontez en quelques mots ce qu’il a changé pour vous : cela encourage d’autres fidèles.'**
  String get testifyPromptBody;

  /// No description provided for @testifyPromptLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get testifyPromptLater;

  /// No description provided for @testifyPromptRegion.
  ///
  /// In fr, this message translates to:
  /// **'Invitation à témoigner'**
  String get testifyPromptRegion;

  /// No description provided for @testifyFormatGroup.
  ///
  /// In fr, this message translates to:
  /// **'Comment voulez-vous témoigner ?'**
  String get testifyFormatGroup;

  /// No description provided for @testifyFormatText.
  ///
  /// In fr, this message translates to:
  /// **'Écrire'**
  String get testifyFormatText;

  /// No description provided for @testifyFormatVoice.
  ///
  /// In fr, this message translates to:
  /// **'Note vocale'**
  String get testifyFormatVoice;

  /// No description provided for @testifyFormatVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get testifyFormatVideo;

  /// No description provided for @testifyChecking.
  ///
  /// In fr, this message translates to:
  /// **'Vérification de votre écoute…'**
  String get testifyChecking;

  /// No description provided for @testifyLockedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Encore {percent} % à écouter pour témoigner'**
  String testifyLockedTitle(int percent);

  /// No description provided for @testifyLockedBody.
  ///
  /// In fr, this message translates to:
  /// **'Pour que chaque témoignage soit sincère, il faut avoir écouté au moins 80 % du message. Vous en avez écouté {listened} %. Votre « m’a aidé » reste possible dès maintenant.'**
  String testifyLockedBody(int listened);

  /// No description provided for @testifyLockedStaff.
  ///
  /// In fr, this message translates to:
  /// **'Comme vous faites partie de l’équipe de cette église, vous ne pouvez pas publier de témoignage sur ses messages. Votre « m’a aidé » reste possible.'**
  String get testifyLockedStaff;

  /// No description provided for @testifyAttendedLink.
  ///
  /// In fr, this message translates to:
  /// **'J’étais présent(e) au culte'**
  String get testifyAttendedLink;

  /// No description provided for @testifyAttendedNote.
  ///
  /// In fr, this message translates to:
  /// **'Vous étiez présent(e) au culte : votre témoignage est débloqué. L’église le verra en le relisant, avant toute publication.'**
  String get testifyAttendedNote;

  /// No description provided for @testifyAttendedUndo.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get testifyAttendedUndo;

  /// No description provided for @testifyAttendedMeter.
  ///
  /// In fr, this message translates to:
  /// **'Part du message écoutée : {listened} %'**
  String testifyAttendedMeter(int listened);

  /// No description provided for @testifySeriesMention.
  ///
  /// In fr, this message translates to:
  /// **'Votre témoignage sera rattaché à la série, avec l’épisode « {title} ».'**
  String testifySeriesMention(String title);

  /// No description provided for @testifySeriesLocked.
  ///
  /// In fr, this message translates to:
  /// **'Écoutez un épisode de la série jusqu’à 80 % pour pouvoir témoigner.'**
  String get testifySeriesLocked;

  /// No description provided for @testifyLimitVoice.
  ///
  /// In fr, this message translates to:
  /// **'Note vocale de 2 minutes au maximum.'**
  String get testifyLimitVoice;

  /// No description provided for @testifyLimitVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo verticale de 90 secondes au maximum : tenez votre téléphone debout.'**
  String get testifyLimitVideo;

  /// No description provided for @testifyRecord.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get testifyRecord;

  /// No description provided for @testifyRecStarting.
  ///
  /// In fr, this message translates to:
  /// **'Ouverture du micro ou de la caméra…'**
  String get testifyRecStarting;

  /// No description provided for @testifyRecStop.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get testifyRecStop;

  /// No description provided for @testifyRecTooShort.
  ///
  /// In fr, this message translates to:
  /// **'C’est un peu court : enregistrez au moins {min} secondes.'**
  String testifyRecTooShort(int min);

  /// No description provided for @testifyRecDenied.
  ///
  /// In fr, this message translates to:
  /// **'Nous n’avons pas accès au micro ou à la caméra. Autorisez-le dans les réglages du téléphone, puis réessayez.'**
  String get testifyRecDenied;

  /// No description provided for @testifyRecUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'Ce téléphone ne permet pas d’enregistrer ici. Écrivez plutôt votre témoignage.'**
  String get testifyRecUnsupported;

  /// No description provided for @testifyRecFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’enregistrement n’a pas abouti. Réessayez dans un instant.'**
  String get testifyRecFailed;

  /// No description provided for @testifyRecTimeUp.
  ///
  /// In fr, this message translates to:
  /// **'Durée maximale atteinte : l’enregistrement s’est arrêté.'**
  String get testifyRecTimeUp;

  /// No description provided for @testifyRecording.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrement en cours'**
  String get testifyRecording;

  /// No description provided for @testifyLivePreview.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu de la caméra'**
  String get testifyLivePreview;

  /// No description provided for @testifySwitchCamera.
  ///
  /// In fr, this message translates to:
  /// **'Changer de caméra'**
  String get testifySwitchCamera;

  /// No description provided for @testifyReviewVoice.
  ///
  /// In fr, this message translates to:
  /// **'Réécoutez votre note vocale avant de l’envoyer.'**
  String get testifyReviewVoice;

  /// No description provided for @testifyReviewVideo.
  ///
  /// In fr, this message translates to:
  /// **'Regardez votre vidéo avant de l’envoyer.'**
  String get testifyReviewVideo;

  /// No description provided for @testifyRetake.
  ///
  /// In fr, this message translates to:
  /// **'Recommencer'**
  String get testifyRetake;

  /// No description provided for @testifyPlay.
  ///
  /// In fr, this message translates to:
  /// **'Lire'**
  String get testifyPlay;

  /// No description provided for @testifyPause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get testifyPause;

  /// No description provided for @testifyConsentVoice.
  ///
  /// In fr, this message translates to:
  /// **'Ma voix pourra être entendue par les fidèles si l’église publie mon témoignage.'**
  String get testifyConsentVoice;

  /// No description provided for @testifyConsentVideo.
  ///
  /// In fr, this message translates to:
  /// **'Mon visage pourra être vu par les fidèles si l’église publie mon témoignage.'**
  String get testifyConsentVideo;

  /// No description provided for @testifyNoAnonymous.
  ///
  /// In fr, this message translates to:
  /// **'Pas d’anonymat pour la note vocale ni la vidéo : on vous reconnaîtrait. L’écrit reste possible en anonyme.'**
  String get testifyNoAnonymous;

  /// No description provided for @testifyProblemNoMedia.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrez d’abord votre note vocale ou votre vidéo.'**
  String get testifyProblemNoMedia;

  /// No description provided for @testifyProblemConsent.
  ///
  /// In fr, this message translates to:
  /// **'Cochez la case pour accepter que votre voix ou votre visage soit montré.'**
  String get testifyProblemConsent;

  /// No description provided for @testifyTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Cet enregistrement est trop lourd pour être envoyé. Recommencez avec un enregistrement plus court.'**
  String get testifyTooLarge;

  /// No description provided for @testifyUploading.
  ///
  /// In fr, this message translates to:
  /// **'Envoi de votre enregistrement… {percent} %'**
  String testifyUploading(int percent);

  /// No description provided for @testifyUploadFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’envoi n’a pas abouti, peut-être à cause du réseau. Votre enregistrement est gardé : réessayez sans le refaire.'**
  String get testifyUploadFailed;

  /// No description provided for @testifyRetry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer l’envoi'**
  String get testifyRetry;

  /// No description provided for @testifyKeptVoice.
  ///
  /// In fr, this message translates to:
  /// **'Votre note vocale est enregistrée. Enregistrez-en une autre pour la remplacer.'**
  String get testifyKeptVoice;

  /// No description provided for @testifyKeptVideo.
  ///
  /// In fr, this message translates to:
  /// **'Votre vidéo est enregistrée. Enregistrez-en une autre pour la remplacer.'**
  String get testifyKeptVideo;

  /// No description provided for @testifyThanksMedia.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Votre enregistrement sera relu par l’église avant d’être publié.'**
  String get testifyThanksMedia;

  /// No description provided for @testifyOfferLogin.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour dire ce que ce message a fait pour vous.'**
  String get testifyOfferLogin;

  /// No description provided for @testifyDuration.
  ///
  /// In fr, this message translates to:
  /// **'{elapsed} sur {total}'**
  String testifyDuration(String elapsed, String total);

  /// No description provided for @testimonyVoiceSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Note vocale de {name}, {duration}'**
  String testimonyVoiceSemantics(String name, String duration);

  /// No description provided for @testimonyVideoSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Témoignage vidéo de {name}, {duration}. Ouvrir en plein écran'**
  String testimonyVideoSemantics(String name, String duration);

  /// No description provided for @testimonyVoiceLabel.
  ///
  /// In fr, this message translates to:
  /// **'Note vocale'**
  String get testimonyVoiceLabel;

  /// No description provided for @testimonyVideoLabel.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get testimonyVideoLabel;

  /// No description provided for @testimonyVideoOpen.
  ///
  /// In fr, this message translates to:
  /// **'Voir la vidéo'**
  String get testimonyVideoOpen;

  /// No description provided for @testimonyVideoClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer la vidéo'**
  String get testimonyVideoClose;

  /// No description provided for @testimonyVideoFailed.
  ///
  /// In fr, this message translates to:
  /// **'La vidéo ne peut pas être lue pour le moment.'**
  String get testimonyVideoFailed;

  /// No description provided for @testimonyVoiceFailed.
  ///
  /// In fr, this message translates to:
  /// **'La note vocale ne peut pas être lue pour le moment.'**
  String get testimonyVoiceFailed;

  /// No description provided for @testimonyFromSeries.
  ///
  /// In fr, this message translates to:
  /// **'Série « {title} »'**
  String testimonyFromSeries(String title);

  /// No description provided for @seedMethodsAtCheckout.
  ///
  /// In fr, this message translates to:
  /// **'Vous choisirez Orange Money, MTN MoMo, Moov, Wave ou votre carte sur la page de paiement sécurisée.'**
  String get seedMethodsAtCheckout;

  /// No description provided for @seedPaymentUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’est pas disponible pour le moment. Réessayez dans un instant.'**
  String get seedPaymentUnavailable;

  /// No description provided for @seedStepPageOpened.
  ///
  /// In fr, this message translates to:
  /// **'Page de paiement ouverte'**
  String get seedStepPageOpened;

  /// No description provided for @seedStepPayOnPage.
  ///
  /// In fr, this message translates to:
  /// **'Payez sur la page FineoPay'**
  String get seedStepPayOnPage;

  /// No description provided for @seedStepReceipt.
  ///
  /// In fr, this message translates to:
  /// **'Reçu dans Mes dons'**
  String get seedStepReceipt;

  /// No description provided for @seedPayTitle.
  ///
  /// In fr, this message translates to:
  /// **'Terminez votre paiement'**
  String get seedPayTitle;

  /// No description provided for @seedPayRequestBefore.
  ///
  /// In fr, this message translates to:
  /// **'Payez '**
  String get seedPayRequestBefore;

  /// No description provided for @seedPayRequestAfter.
  ///
  /// In fr, this message translates to:
  /// **' à {church} sur la page sécurisée de FineoPay, puis revenez ici.'**
  String seedPayRequestAfter(String church);

  /// No description provided for @seedWaitingConfirmation.
  ///
  /// In fr, this message translates to:
  /// **'En attente de la confirmation du paiement…'**
  String get seedWaitingConfirmation;

  /// No description provided for @seedStillWaitingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Toujours en attente'**
  String get seedStillWaitingTitle;

  /// No description provided for @seedStillWaitingText.
  ///
  /// In fr, this message translates to:
  /// **'FineoPay n’a pas encore confirmé. Si vous avez payé, votre reçu arrivera dans Mes dons.'**
  String get seedStillWaitingText;

  /// No description provided for @seedCheckAgain.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier maintenant'**
  String get seedCheckAgain;

  /// No description provided for @seedReopenPayment.
  ///
  /// In fr, this message translates to:
  /// **'Rouvrir la page de paiement'**
  String get seedReopenPayment;

  /// No description provided for @seedReceiptNumber.
  ///
  /// In fr, this message translates to:
  /// **'Reçu n°'**
  String get seedReceiptNumber;

  /// No description provided for @seedFailedReason.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’a pas abouti. '**
  String get seedFailedReason;

  /// No description provided for @seedExpiredReason.
  ///
  /// In fr, this message translates to:
  /// **'La demande a expiré. '**
  String get seedExpiredReason;

  /// No description provided for @seedShareReceiptText.
  ///
  /// In fr, this message translates to:
  /// **'Reçu Eclesify {number} : {amount} pour {church} ({date}).'**
  String seedShareReceiptText(
    String number,
    String amount,
    String church,
    String date,
  );

  /// No description provided for @pushChannelName.
  ///
  /// In fr, this message translates to:
  /// **'Annonces'**
  String get pushChannelName;

  /// No description provided for @pushChannelDescription.
  ///
  /// In fr, this message translates to:
  /// **'Nouveautés, annonces et invitations de vos églises'**
  String get pushChannelDescription;

  /// No description provided for @pushPromptTitle.
  ///
  /// In fr, this message translates to:
  /// **'Restez proche de votre église'**
  String get pushPromptTitle;

  /// No description provided for @pushPromptBody.
  ///
  /// In fr, this message translates to:
  /// **'Activez les notifications pour savoir quand vos églises passent en direct, publient un nouveau message ou partagent une annonce. Vous pouvez les désactiver à tout moment dans votre profil.'**
  String get pushPromptBody;

  /// No description provided for @pushPromptAllow.
  ///
  /// In fr, this message translates to:
  /// **'Activer les notifications'**
  String get pushPromptAllow;

  /// No description provided for @pushDeniedHint.
  ///
  /// In fr, this message translates to:
  /// **'Les notifications sont désactivées pour Eclesify. Activez-les dans les réglages de votre téléphone.'**
  String get pushDeniedHint;

  /// No description provided for @loginTermsAcceptPrefix.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte les '**
  String get loginTermsAcceptPrefix;

  /// No description provided for @loginTermsLink.
  ///
  /// In fr, this message translates to:
  /// **'conditions générales d’utilisation'**
  String get loginTermsLink;

  /// No description provided for @loginTermsAnd.
  ///
  /// In fr, this message translates to:
  /// **' et la '**
  String get loginTermsAnd;

  /// No description provided for @loginPrivacyLink.
  ///
  /// In fr, this message translates to:
  /// **'politique de confidentialité'**
  String get loginPrivacyLink;

  /// No description provided for @profileNotificationsPhone.
  ///
  /// In fr, this message translates to:
  /// **'Notifications du téléphone'**
  String get profileNotificationsPhone;

  /// No description provided for @profileNotificationsOn.
  ///
  /// In fr, this message translates to:
  /// **'Autorisées'**
  String get profileNotificationsOn;

  /// No description provided for @profileNotificationsOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivées'**
  String get profileNotificationsOff;

  /// No description provided for @profileNotificationsOffFooter.
  ///
  /// In fr, this message translates to:
  /// **'Les notifications sont désactivées sur ce téléphone : touchez la ligne pour les activer et recevoir les directs, nouveaux messages et annonces de vos églises.'**
  String get profileNotificationsOffFooter;

  /// No description provided for @pushReminderBody.
  ///
  /// In fr, this message translates to:
  /// **'Activez les notifications pour ne rien manquer des messages et directs de vos églises.'**
  String get pushReminderBody;

  /// No description provided for @pushReminderEnable.
  ///
  /// In fr, this message translates to:
  /// **'Activer'**
  String get pushReminderEnable;

  /// No description provided for @seedPrice.
  ///
  /// In fr, this message translates to:
  /// **'Don'**
  String get seedPrice;

  /// No description provided for @seedServiceFee.
  ///
  /// In fr, this message translates to:
  /// **'Frais de service'**
  String get seedServiceFee;

  /// No description provided for @seedTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get seedTotal;

  /// No description provided for @seedTotalPaid.
  ///
  /// In fr, this message translates to:
  /// **'Total payé'**
  String get seedTotalPaid;

  /// No description provided for @seedFeeExplain.
  ///
  /// In fr, this message translates to:
  /// **'Les frais de service couvrent le paiement mobile et le fonctionnement d’Eclesify.'**
  String get seedFeeExplain;

  /// No description provided for @seedFeeByChurch.
  ///
  /// In fr, this message translates to:
  /// **'Les frais sont pris en charge par l’église.'**
  String get seedFeeByChurch;

  /// No description provided for @seedProviderFeeNote.
  ///
  /// In fr, this message translates to:
  /// **'Des frais de l’opérateur de paiement peuvent s’ajouter sur la page de paiement.'**
  String get seedProviderFeeNote;

  /// No description provided for @seedQuoteLoading.
  ///
  /// In fr, this message translates to:
  /// **'Calcul du total…'**
  String get seedQuoteLoading;

  /// No description provided for @mySeedsFeeIncluded.
  ///
  /// In fr, this message translates to:
  /// **'dont {fee} de frais'**
  String mySeedsFeeIncluded(String fee);

  /// No description provided for @orgTabShop.
  ///
  /// In fr, this message translates to:
  /// **'Boutique'**
  String get orgTabShop;

  /// No description provided for @profileMyPurchases.
  ///
  /// In fr, this message translates to:
  /// **'Mes achats'**
  String get profileMyPurchases;

  /// No description provided for @profileMyPurchasesValue.
  ///
  /// In fr, this message translates to:
  /// **'Codes de retrait'**
  String get profileMyPurchasesValue;

  /// No description provided for @shopSearchHint.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un produit'**
  String get shopSearchHint;

  /// No description provided for @shopAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout'**
  String get shopAll;

  /// No description provided for @shopCatBook.
  ///
  /// In fr, this message translates to:
  /// **'Livres'**
  String get shopCatBook;

  /// No description provided for @shopCatMagazine.
  ///
  /// In fr, this message translates to:
  /// **'Magazines'**
  String get shopCatMagazine;

  /// No description provided for @shopCatMusic.
  ///
  /// In fr, this message translates to:
  /// **'Musique'**
  String get shopCatMusic;

  /// No description provided for @shopCatBible.
  ///
  /// In fr, this message translates to:
  /// **'Bibles'**
  String get shopCatBible;

  /// No description provided for @shopCatClothing.
  ///
  /// In fr, this message translates to:
  /// **'Vêtements'**
  String get shopCatClothing;

  /// No description provided for @shopCatOther.
  ///
  /// In fr, this message translates to:
  /// **'Autres'**
  String get shopCatOther;

  /// No description provided for @shopFromPrice.
  ///
  /// In fr, this message translates to:
  /// **'À partir de {price}'**
  String shopFromPrice(String price);

  /// No description provided for @shopSoldOut.
  ///
  /// In fr, this message translates to:
  /// **'Épuisé'**
  String get shopSoldOut;

  /// No description provided for @shopNoResults.
  ///
  /// In fr, this message translates to:
  /// **'Aucun produit ne correspond.'**
  String get shopNoResults;

  /// No description provided for @shopProductUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Ce produit n’est plus disponible pour le moment.'**
  String get shopProductUnavailable;

  /// No description provided for @shopChooseVariant.
  ///
  /// In fr, this message translates to:
  /// **'Choix'**
  String get shopChooseVariant;

  /// No description provided for @shopPickupBranch.
  ///
  /// In fr, this message translates to:
  /// **'Retrait à l’église'**
  String get shopPickupBranch;

  /// No description provided for @shopPickupHelp.
  ///
  /// In fr, this message translates to:
  /// **'Vous retirez votre commande à l’église choisie, avec un code, après le paiement.'**
  String get shopPickupHelp;

  /// No description provided for @shopQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité'**
  String get shopQuantity;

  /// No description provided for @shopQuantityLeft.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 disponible} other{{count} disponibles}}'**
  String shopQuantityLeft(int count);

  /// No description provided for @shopQuantityLess.
  ///
  /// In fr, this message translates to:
  /// **'Diminuer la quantité'**
  String get shopQuantityLess;

  /// No description provided for @shopQuantityMore.
  ///
  /// In fr, this message translates to:
  /// **'Augmenter la quantité'**
  String get shopQuantityMore;

  /// No description provided for @shopUnitPrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix'**
  String get shopUnitPrice;

  /// No description provided for @shopServiceFee.
  ///
  /// In fr, this message translates to:
  /// **'Frais de service'**
  String get shopServiceFee;

  /// No description provided for @shopTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get shopTotal;

  /// No description provided for @shopProviderFeeNote.
  ///
  /// In fr, this message translates to:
  /// **'Des frais de l’opérateur de paiement peuvent s’ajouter sur la page de paiement.'**
  String get shopProviderFeeNote;

  /// No description provided for @shopQuoteLoading.
  ///
  /// In fr, this message translates to:
  /// **'Calcul du total…'**
  String get shopQuoteLoading;

  /// No description provided for @shopBuy.
  ///
  /// In fr, this message translates to:
  /// **'Acheter {total}'**
  String shopBuy(String total);

  /// No description provided for @shopLoginReason.
  ///
  /// In fr, this message translates to:
  /// **'acheter ce produit'**
  String get shopLoginReason;

  /// No description provided for @shopLinkedHeader.
  ///
  /// In fr, this message translates to:
  /// **'Liés à ce produit'**
  String get shopLinkedHeader;

  /// No description provided for @shopUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La boutique est indisponible pour le moment. Réessayez dans quelques instants.'**
  String get shopUnavailable;

  /// No description provided for @shopPayTitle.
  ///
  /// In fr, this message translates to:
  /// **'Terminez votre paiement'**
  String get shopPayTitle;

  /// No description provided for @shopPayRequestBefore.
  ///
  /// In fr, this message translates to:
  /// **'Une page de paiement sécurisée s’est ouverte pour '**
  String get shopPayRequestBefore;

  /// No description provided for @shopPayRequestAfter.
  ///
  /// In fr, this message translates to:
  /// **' pour votre commande chez {org}.'**
  String shopPayRequestAfter(String org);

  /// No description provided for @shopStepPageOpened.
  ///
  /// In fr, this message translates to:
  /// **'Page de paiement ouverte'**
  String get shopStepPageOpened;

  /// No description provided for @shopStepPayOnPage.
  ///
  /// In fr, this message translates to:
  /// **'Payez sur la page de paiement'**
  String get shopStepPayOnPage;

  /// No description provided for @shopStepCode.
  ///
  /// In fr, this message translates to:
  /// **'Recevez votre code de retrait'**
  String get shopStepCode;

  /// No description provided for @shopWaitingConfirmation.
  ///
  /// In fr, this message translates to:
  /// **'En attente de la confirmation…'**
  String get shopWaitingConfirmation;

  /// No description provided for @shopStillWaitingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Toujours en attente'**
  String get shopStillWaitingTitle;

  /// No description provided for @shopStillWaitingText.
  ///
  /// In fr, this message translates to:
  /// **'Si vous avez payé, la confirmation peut prendre un instant.'**
  String get shopStillWaitingText;

  /// No description provided for @shopCheckAgain.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier le paiement'**
  String get shopCheckAgain;

  /// No description provided for @shopReopenPayment.
  ///
  /// In fr, this message translates to:
  /// **'Rouvrir la page de paiement'**
  String get shopReopenPayment;

  /// No description provided for @shopStockHeld.
  ///
  /// In fr, this message translates to:
  /// **'Votre commande est réservée jusqu’à {time}.'**
  String shopStockHeld(String time);

  /// No description provided for @shopPaidTitle.
  ///
  /// In fr, this message translates to:
  /// **'Commande payée'**
  String get shopPaidTitle;

  /// No description provided for @shopReadyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Commande prête au retrait'**
  String get shopReadyTitle;

  /// No description provided for @shopPickedUpTitle.
  ///
  /// In fr, this message translates to:
  /// **'Commande retirée'**
  String get shopPickedUpTitle;

  /// No description provided for @shopCancelledTitle.
  ///
  /// In fr, this message translates to:
  /// **'Commande annulée'**
  String get shopCancelledTitle;

  /// No description provided for @shopCancelledBody.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’a pas abouti. Vous n’avez pas été débité.'**
  String get shopCancelledBody;

  /// No description provided for @shopExpiredTitle.
  ///
  /// In fr, this message translates to:
  /// **'Commande expirée'**
  String get shopExpiredTitle;

  /// No description provided for @shopExpiredBody.
  ///
  /// In fr, this message translates to:
  /// **'Le délai de paiement est dépassé. Vous pouvez recommencer votre achat.'**
  String get shopExpiredBody;

  /// No description provided for @shopOrderNumber.
  ///
  /// In fr, this message translates to:
  /// **'Commande n° {number}'**
  String shopOrderNumber(String number);

  /// No description provided for @shopPickupCode.
  ///
  /// In fr, this message translates to:
  /// **'Code de retrait'**
  String get shopPickupCode;

  /// No description provided for @shopPickupInstruction.
  ///
  /// In fr, this message translates to:
  /// **'Présentez ce code au comptoir de l’église.'**
  String get shopPickupInstruction;

  /// No description provided for @shopQrSemantics.
  ///
  /// In fr, this message translates to:
  /// **'QR code de retrait'**
  String get shopQrSemantics;

  /// No description provided for @shopPickupPlace.
  ///
  /// In fr, this message translates to:
  /// **'Retrait'**
  String get shopPickupPlace;

  /// No description provided for @shopOrderedItems.
  ///
  /// In fr, this message translates to:
  /// **'Articles'**
  String get shopOrderedItems;

  /// No description provided for @shopOrderDate.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get shopOrderDate;

  /// No description provided for @shopTotalPaid.
  ///
  /// In fr, this message translates to:
  /// **'Total payé'**
  String get shopTotalPaid;

  /// No description provided for @shopOfflineCopy.
  ///
  /// In fr, this message translates to:
  /// **'Dernière version enregistrée sur votre téléphone. Votre code reste utilisable sans connexion.'**
  String get shopOfflineCopy;

  /// No description provided for @shopSeeShop.
  ///
  /// In fr, this message translates to:
  /// **'Voir la boutique'**
  String get shopSeeShop;

  /// No description provided for @shopStatusPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente de paiement'**
  String get shopStatusPending;

  /// No description provided for @shopStatusPaid.
  ///
  /// In fr, this message translates to:
  /// **'Payée'**
  String get shopStatusPaid;

  /// No description provided for @shopStatusReady.
  ///
  /// In fr, this message translates to:
  /// **'Prête au retrait'**
  String get shopStatusReady;

  /// No description provided for @shopStatusPickedUp.
  ///
  /// In fr, this message translates to:
  /// **'Retirée'**
  String get shopStatusPickedUp;

  /// No description provided for @shopStatusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get shopStatusCancelled;

  /// No description provided for @shopStatusExpired.
  ///
  /// In fr, this message translates to:
  /// **'Expirée'**
  String get shopStatusExpired;

  /// No description provided for @shopMyOrdersTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes achats'**
  String get shopMyOrdersTitle;

  /// No description provided for @shopMyOrdersEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun achat pour le moment. Les produits des églises apparaissent dans l’onglet Boutique de leur page.'**
  String get shopMyOrdersEmpty;

  /// No description provided for @shopMyOrdersMore.
  ///
  /// In fr, this message translates to:
  /// **'Voir plus'**
  String get shopMyOrdersMore;

  /// No description provided for @shopOrderMore.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{+ 1 autre article} other{+ {count} autres articles}}'**
  String shopOrderMore(int count);

  /// No description provided for @shopBookOfMessage.
  ///
  /// In fr, this message translates to:
  /// **'📖 Le livre de ce message — {price}'**
  String shopBookOfMessage(String price);

  /// No description provided for @shopSeeShopLinked.
  ///
  /// In fr, this message translates to:
  /// **'📖 Voir la boutique'**
  String get shopSeeShopLinked;

  /// No description provided for @payMethodTitle.
  ///
  /// In fr, this message translates to:
  /// **'Moyen de paiement'**
  String get payMethodTitle;

  /// No description provided for @payChooseMethod.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un moyen de paiement'**
  String get payChooseMethod;

  /// No description provided for @payTypeMobileMoney.
  ///
  /// In fr, this message translates to:
  /// **'Mobile Money'**
  String get payTypeMobileMoney;

  /// No description provided for @payTypeCard.
  ///
  /// In fr, this message translates to:
  /// **'Carte bancaire'**
  String get payTypeCard;

  /// No description provided for @payInstructionsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Validez le paiement'**
  String get payInstructionsTitle;

  /// No description provided for @payInstructionsIntro.
  ///
  /// In fr, this message translates to:
  /// **'Suivez ces étapes pour terminer le paiement.'**
  String get payInstructionsIntro;

  /// No description provided for @payInstructionUssd.
  ///
  /// In fr, this message translates to:
  /// **'Composez ce code sur votre téléphone'**
  String get payInstructionUssd;

  /// No description provided for @payInstructionLink.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez la page pour valider le paiement'**
  String get payInstructionLink;

  /// No description provided for @payInstructionCode.
  ///
  /// In fr, this message translates to:
  /// **'Votre code'**
  String get payInstructionCode;

  /// No description provided for @payInstructionOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir'**
  String get payInstructionOpen;

  /// No description provided for @payCopied.
  ///
  /// In fr, this message translates to:
  /// **'Copié'**
  String get payCopied;

  /// No description provided for @payWaitingValidation.
  ///
  /// In fr, this message translates to:
  /// **'En attente de votre validation…'**
  String get payWaitingValidation;

  /// No description provided for @payInstructionsHint.
  ///
  /// In fr, this message translates to:
  /// **'Si vous ne voyez rien, vérifiez votre téléphone : une demande de confirmation peut s’y afficher.'**
  String get payInstructionsHint;

  /// No description provided for @payInstructionsRequest.
  ///
  /// In fr, this message translates to:
  /// **'Payez {amount} à {org} en suivant les étapes ci-dessous.'**
  String payInstructionsRequest(String amount, String org);

  /// No description provided for @prayerDestTitle.
  ///
  /// In fr, this message translates to:
  /// **'À qui l’adresser ?'**
  String get prayerDestTitle;

  /// No description provided for @prayerDestChurch.
  ///
  /// In fr, this message translates to:
  /// **'Mon église'**
  String get prayerDestChurch;

  /// No description provided for @prayerDestChurchHint.
  ///
  /// In fr, this message translates to:
  /// **'Le pasteur et son équipe la reçoivent.'**
  String get prayerDestChurchHint;

  /// No description provided for @prayerDestInter.
  ///
  /// In fr, this message translates to:
  /// **'Les intercesseurs'**
  String get prayerDestInter;

  /// No description provided for @prayerDestInterHint.
  ///
  /// In fr, this message translates to:
  /// **'Des fidèles validés par Eclesify prient pour vous.'**
  String get prayerDestInterHint;

  /// No description provided for @prayerDestBoth.
  ///
  /// In fr, this message translates to:
  /// **'Les deux'**
  String get prayerDestBoth;

  /// No description provided for @prayerDestBothHint.
  ///
  /// In fr, this message translates to:
  /// **'Votre église et les intercesseurs.'**
  String get prayerDestBothHint;

  /// No description provided for @prayerConsent.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte que des intercesseurs validés par Eclesify lisent le texte complet de ma demande. Mon numéro n’est jamais partagé ; si je reste anonyme, mon nom n’apparaît pas.'**
  String get prayerConsent;

  /// No description provided for @prayerErrConsent.
  ///
  /// In fr, this message translates to:
  /// **'Cochez la case pour accepter que les intercesseurs lisent votre demande.'**
  String get prayerErrConsent;

  /// No description provided for @prayerNeedsChurchHint.
  ///
  /// In fr, this message translates to:
  /// **'Disponible quand la demande est adressée à une église.'**
  String get prayerNeedsChurchHint;

  /// No description provided for @prayerFormTrustInter.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande n’est lue que par des intercesseurs validés par Eclesify, avec votre accord. Votre numéro n’est jamais partagé.'**
  String get prayerFormTrustInter;

  /// No description provided for @prayerNoChurchInter.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne suivez aucune église : votre demande sera adressée aux intercesseurs. Suivez une église pour pouvoir aussi la lui adresser.'**
  String get prayerNoChurchInter;

  /// No description provided for @prayerSentTextInter.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande a été transmise aux intercesseurs. Dès que l’un d’eux s’engage à prier, vous le verrez dans « Mes demandes de prière ».'**
  String get prayerSentTextInter;

  /// No description provided for @prayerSentTextBoth.
  ///
  /// In fr, this message translates to:
  /// **'{church} l’a reçue et elle a été transmise aux intercesseurs. Vous verrez ceux qui prient dans « Mes demandes de prière ».'**
  String prayerSentTextBoth(String church);

  /// No description provided for @prayerMineToIntercessors.
  ///
  /// In fr, this message translates to:
  /// **'Intercesseurs'**
  String get prayerMineToIntercessors;

  /// No description provided for @prayerMineChurchAndIntercessors.
  ///
  /// In fr, this message translates to:
  /// **'{church} + intercesseurs'**
  String prayerMineChurchAndIntercessors(String church);

  /// No description provided for @interAnd.
  ///
  /// In fr, this message translates to:
  /// **'et'**
  String get interAnd;

  /// No description provided for @interSpaceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Espace intercesseur'**
  String get interSpaceTitle;

  /// No description provided for @interSpaceLink.
  ///
  /// In fr, this message translates to:
  /// **'Espace intercesseur'**
  String get interSpaceLink;

  /// No description provided for @interSpaceLead.
  ///
  /// In fr, this message translates to:
  /// **'Priez pour les demandes que d’autres fidèles vous confient.'**
  String get interSpaceLead;

  /// No description provided for @interIntroTitle.
  ///
  /// In fr, this message translates to:
  /// **'Devenir intercesseur'**
  String get interIntroTitle;

  /// No description provided for @interIntroText.
  ///
  /// In fr, this message translates to:
  /// **'Les intercesseurs sont des fidèles validés par Eclesify qui prient pour les demandes que d’autres fidèles leur confient. Présentez-vous : votre candidature sera examinée avant d’être activée.'**
  String get interIntroText;

  /// No description provided for @interFieldName.
  ///
  /// In fr, this message translates to:
  /// **'Nom affiché'**
  String get interFieldName;

  /// No description provided for @interFieldNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : Sœur Marie'**
  String get interFieldNameHint;

  /// No description provided for @interFieldBio.
  ///
  /// In fr, this message translates to:
  /// **'Présentation'**
  String get interFieldBio;

  /// No description provided for @interFieldBioHint.
  ///
  /// In fr, this message translates to:
  /// **'Quelques mots sur vous et votre vie de prière'**
  String get interFieldBioHint;

  /// No description provided for @interFieldChurch.
  ///
  /// In fr, this message translates to:
  /// **'Votre église (facultatif)'**
  String get interFieldChurch;

  /// No description provided for @interNoChurch.
  ///
  /// In fr, this message translates to:
  /// **'Aucune'**
  String get interNoChurch;

  /// No description provided for @interSubmitApply.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer ma candidature'**
  String get interSubmitApply;

  /// No description provided for @interSaveProfile.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get interSaveProfile;

  /// No description provided for @interResubmit.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer ma candidature'**
  String get interResubmit;

  /// No description provided for @interEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil d’intercesseur'**
  String get interEditTitle;

  /// No description provided for @interEditProfile.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon profil'**
  String get interEditProfile;

  /// No description provided for @interEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get interEdit;

  /// No description provided for @interErrName.
  ///
  /// In fr, this message translates to:
  /// **'Le nom affiché doit comporter entre 2 et 80 caractères.'**
  String get interErrName;

  /// No description provided for @interErrConflict.
  ///
  /// In fr, this message translates to:
  /// **'Cette action n’est plus possible pour le moment.'**
  String get interErrConflict;

  /// No description provided for @interSaved.
  ///
  /// In fr, this message translates to:
  /// **'Profil enregistré.'**
  String get interSaved;

  /// No description provided for @interApplied.
  ///
  /// In fr, this message translates to:
  /// **'Candidature envoyée. Merci !'**
  String get interApplied;

  /// No description provided for @interPendingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Candidature en cours d’examen'**
  String get interPendingTitle;

  /// No description provided for @interPendingText.
  ///
  /// In fr, this message translates to:
  /// **'Eclesify examine votre candidature. Vous serez prévenu dès qu’elle sera validée.'**
  String get interPendingText;

  /// No description provided for @interRejectedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Candidature non retenue'**
  String get interRejectedTitle;

  /// No description provided for @interRejectedText.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez corriger votre présentation puis la renvoyer.'**
  String get interRejectedText;

  /// No description provided for @interSuspendedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Espace suspendu'**
  String get interSuspendedTitle;

  /// No description provided for @interSuspendedText.
  ///
  /// In fr, this message translates to:
  /// **'Votre espace d’intercesseur est suspendu pour le moment.'**
  String get interSuspendedText;

  /// No description provided for @interReason.
  ///
  /// In fr, this message translates to:
  /// **'Motif : {note}'**
  String interReason(String note);

  /// No description provided for @interStats.
  ///
  /// In fr, this message translates to:
  /// **'{active} en cours · {checkIns} prières pointées'**
  String interStats(int active, int checkIns);

  /// No description provided for @interTabSubjects.
  ///
  /// In fr, this message translates to:
  /// **'Sujets à porter'**
  String get interTabSubjects;

  /// No description provided for @interTabCommitments.
  ///
  /// In fr, this message translates to:
  /// **'Mes engagements'**
  String get interTabCommitments;

  /// No description provided for @interNeedAll.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get interNeedAll;

  /// No description provided for @interSubjectsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun sujet pour le moment'**
  String get interSubjectsEmpty;

  /// No description provided for @interSubjectsEmptyText.
  ///
  /// In fr, this message translates to:
  /// **'Revenez bientôt : de nouvelles demandes arrivent régulièrement.'**
  String get interSubjectsEmptyText;

  /// No description provided for @interSubjectBy.
  ///
  /// In fr, this message translates to:
  /// **'Confiée par {name}'**
  String interSubjectBy(String name);

  /// No description provided for @interCapacity.
  ///
  /// In fr, this message translates to:
  /// **'{count} / {max} intercesseurs'**
  String interCapacity(int count, int max);

  /// No description provided for @interFull.
  ///
  /// In fr, this message translates to:
  /// **'Complet'**
  String get interFull;

  /// No description provided for @interGo.
  ///
  /// In fr, this message translates to:
  /// **'Je vais prier'**
  String get interGo;

  /// No description provided for @interYouPray.
  ///
  /// In fr, this message translates to:
  /// **'Vous priez pour ce sujet'**
  String get interYouPray;

  /// No description provided for @interCommitTitle.
  ///
  /// In fr, this message translates to:
  /// **'Je vais prier'**
  String get interCommitTitle;

  /// No description provided for @interCommitEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon engagement'**
  String get interCommitEditTitle;

  /// No description provided for @interModeOnce.
  ///
  /// In fr, this message translates to:
  /// **'Une fois'**
  String get interModeOnce;

  /// No description provided for @interModeDaily.
  ///
  /// In fr, this message translates to:
  /// **'Chaque jour'**
  String get interModeDaily;

  /// No description provided for @interDaysLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de jours'**
  String get interDaysLabel;

  /// No description provided for @interDaysValue.
  ///
  /// In fr, this message translates to:
  /// **'{days, plural, =1{1 jour} other{{days} jours}}'**
  String interDaysValue(int days);

  /// No description provided for @interTimesLabel.
  ///
  /// In fr, this message translates to:
  /// **'Heures de prière'**
  String get interTimesLabel;

  /// No description provided for @interTimesHint.
  ///
  /// In fr, this message translates to:
  /// **'1 à 3 heures, à votre heure locale.'**
  String get interTimesHint;

  /// No description provided for @interAddTime.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une heure'**
  String get interAddTime;

  /// No description provided for @interRemoveTime.
  ///
  /// In fr, this message translates to:
  /// **'Retirer {time}'**
  String interRemoveTime(String time);

  /// No description provided for @interNoteLabel.
  ///
  /// In fr, this message translates to:
  /// **'Un mot pour le fidèle (facultatif)'**
  String get interNoteLabel;

  /// No description provided for @interNoteHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : Je prierai avec foi pour vous.'**
  String get interNoteHint;

  /// No description provided for @interCommitConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer mon engagement'**
  String get interCommitConfirm;

  /// No description provided for @interCommitSave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get interCommitSave;

  /// No description provided for @interCommitted.
  ///
  /// In fr, this message translates to:
  /// **'Merci, vous priez pour ce sujet.'**
  String get interCommitted;

  /// No description provided for @interCommitUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Engagement mis à jour.'**
  String get interCommitUpdated;

  /// No description provided for @interErrTimes.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez au moins une heure de prière.'**
  String get interErrTimes;

  /// No description provided for @interScheduleOnce.
  ///
  /// In fr, this message translates to:
  /// **'Une fois, à {times}'**
  String interScheduleOnce(String times);

  /// No description provided for @interScheduleDaily.
  ///
  /// In fr, this message translates to:
  /// **'Chaque jour pendant {days, plural, =1{1 jour} other{{days} jours}} à {times}'**
  String interScheduleDaily(int days, String times);

  /// No description provided for @interCommitmentsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun engagement'**
  String get interCommitmentsEmpty;

  /// No description provided for @interCommitmentsEmptyText.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un sujet dans l’onglet « Sujets à porter ».'**
  String get interCommitmentsEmptyText;

  /// No description provided for @interSectionActive.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get interSectionActive;

  /// No description provided for @interSectionDone.
  ///
  /// In fr, this message translates to:
  /// **'Terminés'**
  String get interSectionDone;

  /// No description provided for @interStatusActive.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get interStatusActive;

  /// No description provided for @interStatusCompleted.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get interStatusCompleted;

  /// No description provided for @interStatusWithdrawn.
  ///
  /// In fr, this message translates to:
  /// **'Retiré'**
  String get interStatusWithdrawn;

  /// No description provided for @interCheckInsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucune prière pointée} =1{1 prière pointée} other{{count} prières pointées}}'**
  String interCheckInsCount(int count);

  /// No description provided for @interCheckIn.
  ///
  /// In fr, this message translates to:
  /// **'J’ai prié aujourd’hui'**
  String get interCheckIn;

  /// No description provided for @interCheckedToday.
  ///
  /// In fr, this message translates to:
  /// **'Prière pointée aujourd’hui'**
  String get interCheckedToday;

  /// No description provided for @interCheckedThanks.
  ///
  /// In fr, this message translates to:
  /// **'Merci, prière pointée.'**
  String get interCheckedThanks;

  /// No description provided for @interWithdraw.
  ///
  /// In fr, this message translates to:
  /// **'Me retirer'**
  String get interWithdraw;

  /// No description provided for @interWithdrawTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous retirer de ce sujet ?'**
  String get interWithdrawTitle;

  /// No description provided for @interWithdrawBody.
  ///
  /// In fr, this message translates to:
  /// **'Le fidèle ne verra plus votre nom parmi ceux qui prient pour lui.'**
  String get interWithdrawBody;

  /// No description provided for @interWithdrawYes.
  ///
  /// In fr, this message translates to:
  /// **'Me retirer'**
  String get interWithdrawYes;

  /// No description provided for @interWithdrawn.
  ///
  /// In fr, this message translates to:
  /// **'Vous vous êtes retiré de ce sujet.'**
  String get interWithdrawn;

  /// No description provided for @interAnsweredBanner.
  ///
  /// In fr, this message translates to:
  /// **'Prière exaucée, gloire à Dieu !'**
  String get interAnsweredBanner;

  /// No description provided for @interYoursTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ils prient pour vous'**
  String get interYoursTitle;

  /// No description provided for @interYoursEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore d’intercesseur. Dès qu’un intercesseur s’engage, vous le verrez ici.'**
  String get interYoursEmpty;

  /// No description provided for @interReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get interReport;

  /// No description provided for @interReportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler {name}'**
  String interReportTitle(String name);

  /// No description provided for @interReportBody.
  ///
  /// In fr, this message translates to:
  /// **'Dites-nous ce qui ne va pas. Eclesify examinera votre message.'**
  String get interReportBody;

  /// No description provided for @interReportHint.
  ///
  /// In fr, this message translates to:
  /// **'Votre message (3 caractères au moins)'**
  String get interReportHint;

  /// No description provided for @interReportSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get interReportSend;

  /// No description provided for @interReported.
  ///
  /// In fr, this message translates to:
  /// **'Merci, votre signalement a été transmis.'**
  String get interReported;

  /// No description provided for @interReportedAlready.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà signalé cet intercesseur.'**
  String get interReportedAlready;

  /// No description provided for @interErrReason.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez une raison (3 caractères au moins).'**
  String get interErrReason;

  /// No description provided for @prayerFormLeadInter.
  ///
  /// In fr, this message translates to:
  /// **'Confiez ce que vous portez. Des intercesseurs validés par Eclesify prieront pour vous.'**
  String get prayerFormLeadInter;

  /// No description provided for @prayerFormLeadBoth.
  ///
  /// In fr, this message translates to:
  /// **'Confiez ce que vous portez. Votre église et des intercesseurs validés par Eclesify prieront pour vous.'**
  String get prayerFormLeadBoth;

  /// No description provided for @prayerFormTrustBoth.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande est vue par {who} et, avec votre accord, par des intercesseurs validés par Eclesify. Elle n’est jamais publiée sans votre accord.'**
  String prayerFormTrustBoth(String who);

  /// No description provided for @prayerBlockedUntil.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez envoyer une nouvelle demande le {date}.'**
  String prayerBlockedUntil(String date);

  /// No description provided for @prayerDeletedBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Demande supprimée. Vous pourrez envoyer une nouvelle demande le {date}.'**
  String prayerDeletedBlocked(String date);

  /// No description provided for @prayerDeleteAnyway.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer quand même'**
  String get prayerDeleteAnyway;

  /// No description provided for @prayerDeleteWarningTitle.
  ///
  /// In fr, this message translates to:
  /// **'Des intercesseurs prient pour vous'**
  String get prayerDeleteWarningTitle;

  /// No description provided for @interPrayingCount.
  ///
  /// In fr, this message translates to:
  /// **'{count}/{max} intercesseurs prient pour vous'**
  String interPrayingCount(int count, int max);

  /// No description provided for @interPrayingCountNoMax.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 intercesseur prie pour vous} other{{count} intercesseurs prient pour vous}}'**
  String interPrayingCountNoMax(int count);

  /// No description provided for @interAttendance.
  ///
  /// In fr, this message translates to:
  /// **'{prayed} prières sur {planned} prévues'**
  String interAttendance(int prayed, int planned);

  /// No description provided for @interAttendanceRate.
  ///
  /// In fr, this message translates to:
  /// **'{prayed} prières sur {planned} prévues ({rate} %)'**
  String interAttendanceRate(int prayed, int planned, int rate);

  /// No description provided for @interAttendanceMissed.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 manquée} other{{count} manquées}}'**
  String interAttendanceMissed(int count);

  /// No description provided for @interAttendanceNone.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de créneau échu.'**
  String get interAttendanceNone;

  /// No description provided for @interAttendanceShow.
  ///
  /// In fr, this message translates to:
  /// **'Voir le détail jour par jour'**
  String get interAttendanceShow;

  /// No description provided for @interAttendanceHide.
  ///
  /// In fr, this message translates to:
  /// **'Masquer le détail'**
  String get interAttendanceHide;

  /// No description provided for @interSlotPrayed.
  ///
  /// In fr, this message translates to:
  /// **'Prié'**
  String get interSlotPrayed;

  /// No description provided for @interSlotMissed.
  ///
  /// In fr, this message translates to:
  /// **'Manqué'**
  String get interSlotMissed;

  /// No description provided for @interSlotUpcoming.
  ///
  /// In fr, this message translates to:
  /// **'À venir'**
  String get interSlotUpcoming;

  /// No description provided for @interAttendancePct.
  ///
  /// In fr, this message translates to:
  /// **'{rate} % d’assiduité'**
  String interAttendancePct(int rate);

  /// No description provided for @interPrayedSlot.
  ///
  /// In fr, this message translates to:
  /// **'J’ai prié'**
  String get interPrayedSlot;

  /// No description provided for @interRequestRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Sujet retiré par le fidèle'**
  String get interRequestRemoved;

  /// No description provided for @interEndAnswered.
  ///
  /// In fr, this message translates to:
  /// **'Prière exaucée'**
  String get interEndAnswered;

  /// No description provided for @interEndClosed.
  ///
  /// In fr, this message translates to:
  /// **'Demande close'**
  String get interEndClosed;

  /// No description provided for @interEndDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Demande supprimée par le fidèle'**
  String get interEndDeleted;

  /// No description provided for @interEndExpired.
  ///
  /// In fr, this message translates to:
  /// **'Période terminée'**
  String get interEndExpired;

  /// No description provided for @interEndWithdrawn.
  ///
  /// In fr, this message translates to:
  /// **'Engagement retiré'**
  String get interEndWithdrawn;

  /// No description provided for @interEndSuspended.
  ///
  /// In fr, this message translates to:
  /// **'Intercession suspendue'**
  String get interEndSuspended;

  /// No description provided for @interSlotOpensSoon.
  ///
  /// In fr, this message translates to:
  /// **'À venir · ouvre 30 min avant {time}'**
  String interSlotOpensSoon(String time);

  /// No description provided for @testimonyLeadAnswer.
  ///
  /// In fr, this message translates to:
  /// **'Gloire à Dieu ! Racontez ce que Dieu a fait : votre témoignage encouragera d’autres fidèles. Vous pouvez aussi marquer la prière exaucée sans témoignage.'**
  String get testimonyLeadAnswer;

  /// No description provided for @testimonySkipAnswer.
  ///
  /// In fr, this message translates to:
  /// **'Marquer exaucée sans témoignage'**
  String get testimonySkipAnswer;

  /// No description provided for @testimonyLead.
  ///
  /// In fr, this message translates to:
  /// **'Racontez ce que Dieu a fait pour vous.'**
  String get testimonyLead;

  /// No description provided for @testimonyPlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Mon témoignage (10 caractères au moins)…'**
  String get testimonyPlaceholder;

  /// No description provided for @testimonyErrText.
  ///
  /// In fr, this message translates to:
  /// **'Votre témoignage doit comporter au moins {min} caractères.'**
  String testimonyErrText(int min);

  /// No description provided for @testimonyThanks.
  ///
  /// In fr, this message translates to:
  /// **'Un mot de remerciement pour les intercesseurs (facultatif)'**
  String get testimonyThanks;

  /// No description provided for @testimonyThanksHint.
  ///
  /// In fr, this message translates to:
  /// **'Merci d’avoir prié pour moi…'**
  String get testimonyThanksHint;

  /// No description provided for @testimonyAnonymous.
  ///
  /// In fr, this message translates to:
  /// **'Rester anonyme'**
  String get testimonyAnonymous;

  /// No description provided for @testimonyConsent.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte que mon témoignage soit publié dans l’app Eclesify (accueil et page des intercesseurs qui ont prié). Je peux le retirer à tout moment.'**
  String get testimonyConsent;

  /// No description provided for @testimonyConsentVoice.
  ///
  /// In fr, this message translates to:
  /// **'Ma voix pourra être entendue par les intercesseurs qui ont prié pour moi, et dans l’app si mon témoignage est publié.'**
  String get testimonyConsentVoice;

  /// No description provided for @testimonyConsentVideo.
  ///
  /// In fr, this message translates to:
  /// **'Mon visage pourra être vu par les intercesseurs qui ont prié pour moi, et dans l’app si mon témoignage est publié.'**
  String get testimonyConsentVideo;

  /// No description provided for @testimonyMediaPending.
  ///
  /// In fr, this message translates to:
  /// **'Votre enregistrement est en cours de préparation. Il sera disponible dans un instant.'**
  String get testimonyMediaPending;

  /// No description provided for @testimonyFormatLabelVoice.
  ///
  /// In fr, this message translates to:
  /// **'Note vocale'**
  String get testimonyFormatLabelVoice;

  /// No description provided for @testimonyFormatLabelVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get testimonyFormatLabelVideo;

  /// No description provided for @testimonyConfirmAnswer.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer l’exaucement'**
  String get testimonyConfirmAnswer;

  /// No description provided for @testimonySave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get testimonySave;

  /// No description provided for @testimonyWrite.
  ///
  /// In fr, this message translates to:
  /// **'Écrire mon témoignage'**
  String get testimonyWrite;

  /// No description provided for @testimonyEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon témoignage'**
  String get testimonyEditTitle;

  /// No description provided for @testimonyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mon témoignage'**
  String get testimonyTitle;

  /// No description provided for @testimonyThanksLine.
  ///
  /// In fr, this message translates to:
  /// **'Remerciement : {note}'**
  String testimonyThanksLine(String note);

  /// No description provided for @testimonyDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get testimonyDelete;

  /// No description provided for @testimonyDeleteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer votre témoignage ?'**
  String get testimonyDeleteTitle;

  /// No description provided for @testimonyDeleteBody.
  ///
  /// In fr, this message translates to:
  /// **'Il ne sera plus visible, y compris sur la page des intercesseurs.'**
  String get testimonyDeleteBody;

  /// No description provided for @testimonyDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Témoignage supprimé.'**
  String get testimonyDeleted;

  /// No description provided for @testimonySaved.
  ///
  /// In fr, this message translates to:
  /// **'Témoignage enregistré.'**
  String get testimonySaved;

  /// No description provided for @testimonyPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente de validation'**
  String get testimonyPending;

  /// No description provided for @testimonyPublished.
  ///
  /// In fr, this message translates to:
  /// **'Publié'**
  String get testimonyPublished;

  /// No description provided for @testimonyRejected.
  ///
  /// In fr, this message translates to:
  /// **'Refusé'**
  String get testimonyRejected;

  /// No description provided for @testimonyHidden.
  ///
  /// In fr, this message translates to:
  /// **'Masqué'**
  String get testimonyHidden;

  /// No description provided for @testimonyPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Privé : vous seul le voyez'**
  String get testimonyPrivate;

  /// No description provided for @interDiscover.
  ///
  /// In fr, this message translates to:
  /// **'Découvrir les intercesseurs'**
  String get interDiscover;

  /// No description provided for @interDirectoryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Intercesseurs'**
  String get interDirectoryTitle;

  /// No description provided for @interDirectoryLead.
  ///
  /// In fr, this message translates to:
  /// **'Des fidèles validés par Eclesify qui prient pour les autres.'**
  String get interDirectoryLead;

  /// No description provided for @interDirectorySearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un intercesseur'**
  String get interDirectorySearch;

  /// No description provided for @interSortAnswered.
  ///
  /// In fr, this message translates to:
  /// **'Les plus exaucés'**
  String get interSortAnswered;

  /// No description provided for @interSortRecent.
  ///
  /// In fr, this message translates to:
  /// **'Récents'**
  String get interSortRecent;

  /// No description provided for @interDirectoryEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun intercesseur trouvé'**
  String get interDirectoryEmpty;

  /// No description provided for @interPublicStats.
  ///
  /// In fr, this message translates to:
  /// **'{carried} sujets portés · {answered} exaucés'**
  String interPublicStats(int carried, int answered);

  /// No description provided for @interPublicSince.
  ///
  /// In fr, this message translates to:
  /// **'Intercesseur depuis {date}'**
  String interPublicSince(String date);

  /// No description provided for @interPublicCarried.
  ///
  /// In fr, this message translates to:
  /// **'Sujets portés'**
  String get interPublicCarried;

  /// No description provided for @interPublicAnswered.
  ///
  /// In fr, this message translates to:
  /// **'Exaucés'**
  String get interPublicAnswered;

  /// No description provided for @interPublicAttendance.
  ///
  /// In fr, this message translates to:
  /// **'Assiduité'**
  String get interPublicAttendance;

  /// No description provided for @interPublicTestimonies.
  ///
  /// In fr, this message translates to:
  /// **'Témoignages'**
  String get interPublicTestimonies;

  /// No description provided for @interPublicNoTestimonies.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de témoignage publié.'**
  String get interPublicNoTestimonies;

  /// No description provided for @interPublicMore.
  ///
  /// In fr, this message translates to:
  /// **'Voir plus de témoignages'**
  String get interPublicMore;

  /// No description provided for @interPublicPage.
  ///
  /// In fr, this message translates to:
  /// **'Voir ma page publique'**
  String get interPublicPage;

  /// No description provided for @interPublicChurch.
  ///
  /// In fr, this message translates to:
  /// **'Église : {name}'**
  String interPublicChurch(String name);

  /// No description provided for @interCommitTestimony.
  ///
  /// In fr, this message translates to:
  /// **'Témoignage'**
  String get interCommitTestimony;

  /// No description provided for @interCommitThanks.
  ///
  /// In fr, this message translates to:
  /// **'Mot de remerciement'**
  String get interCommitThanks;

  /// No description provided for @offerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Faire une offrande'**
  String get offerTitle;

  /// No description provided for @offerTo.
  ///
  /// In fr, this message translates to:
  /// **'Pour {name}'**
  String offerTo(String name);

  /// No description provided for @offerNote.
  ///
  /// In fr, this message translates to:
  /// **'Une offrande est un remerciement libre, jamais une condition de la prière. Elle va directement à {name}.'**
  String offerNote(String name);

  /// No description provided for @offerAlreadyGiven.
  ///
  /// In fr, this message translates to:
  /// **'Déjà donné : {amount}'**
  String offerAlreadyGiven(String amount);

  /// No description provided for @offerMessage.
  ///
  /// In fr, this message translates to:
  /// **'Un mot (facultatif)'**
  String get offerMessage;

  /// No description provided for @offerMessageHint.
  ///
  /// In fr, this message translates to:
  /// **'Merci d’avoir prié pour moi…'**
  String get offerMessageHint;

  /// No description provided for @offerAnonymous.
  ///
  /// In fr, this message translates to:
  /// **'Rester anonyme'**
  String get offerAnonymous;

  /// No description provided for @offerAnonymousHint.
  ///
  /// In fr, this message translates to:
  /// **'L’intercesseur verra « Un fidèle ».'**
  String get offerAnonymousHint;

  /// No description provided for @offerGive.
  ///
  /// In fr, this message translates to:
  /// **'Offrir {amount}'**
  String offerGive(String amount);

  /// No description provided for @offerSecureFooter.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement se fait sur la page sécurisée FineoPay. Les frais de service sont à votre charge ; l’intercesseur reçoit le montant choisi en entier.'**
  String get offerSecureFooter;

  /// No description provided for @offerReceives.
  ///
  /// In fr, this message translates to:
  /// **'L’intercesseur reçoit'**
  String get offerReceives;

  /// No description provided for @offerFeeExplain.
  ///
  /// In fr, this message translates to:
  /// **'Les frais de service servent au fonctionnement d’Eclesify.'**
  String get offerFeeExplain;

  /// No description provided for @offerThanksTitle.
  ///
  /// In fr, this message translates to:
  /// **'Merci pour votre offrande'**
  String get offerThanksTitle;

  /// No description provided for @offerThanksText.
  ///
  /// In fr, this message translates to:
  /// **'Vos {amount} ont été transmis à {name}.'**
  String offerThanksText(String amount, String name);

  /// No description provided for @offerFailedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paiement non abouti'**
  String get offerFailedTitle;

  /// No description provided for @offerFailedText.
  ///
  /// In fr, this message translates to:
  /// **'Aucun montant n’a été prélevé. Vous pouvez réessayer quand vous le souhaitez.'**
  String get offerFailedText;

  /// No description provided for @offerPayRequest.
  ///
  /// In fr, this message translates to:
  /// **'Payez {amount} pour votre offrande à {name} en suivant la page de paiement.'**
  String offerPayRequest(String amount, String name);

  /// No description provided for @offeringsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes offrandes'**
  String get offeringsTitle;

  /// No description provided for @offeringsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune offrande'**
  String get offeringsEmpty;

  /// No description provided for @offeringsEmptyText.
  ///
  /// In fr, this message translates to:
  /// **'Vos offrandes aux intercesseurs apparaîtront ici.'**
  String get offeringsEmptyText;

  /// No description provided for @offerStatusDone.
  ///
  /// In fr, this message translates to:
  /// **'Reçue'**
  String get offerStatusDone;

  /// No description provided for @offerStatusFailed.
  ///
  /// In fr, this message translates to:
  /// **'Non aboutie'**
  String get offerStatusFailed;

  /// No description provided for @offerStatusRefunded.
  ///
  /// In fr, this message translates to:
  /// **'Remboursée'**
  String get offerStatusRefunded;

  /// No description provided for @offerStatusPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get offerStatusPending;

  /// No description provided for @interOfferAction.
  ///
  /// In fr, this message translates to:
  /// **'Faire une offrande'**
  String get interOfferAction;

  /// No description provided for @interOfferNeedTestimony.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez votre témoignage pour pouvoir faire une offrande.'**
  String get interOfferNeedTestimony;

  /// No description provided for @interWalletLink.
  ///
  /// In fr, this message translates to:
  /// **'Mon portefeuille'**
  String get interWalletLink;

  /// No description provided for @walletTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mon portefeuille'**
  String get walletTitle;

  /// No description provided for @walletBalance.
  ///
  /// In fr, this message translates to:
  /// **'Solde'**
  String get walletBalance;

  /// No description provided for @walletAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Disponible'**
  String get walletAvailable;

  /// No description provided for @walletPending.
  ///
  /// In fr, this message translates to:
  /// **'En cours de retrait'**
  String get walletPending;

  /// No description provided for @walletTotalReceived.
  ///
  /// In fr, this message translates to:
  /// **'Total reçu'**
  String get walletTotalReceived;

  /// No description provided for @walletOfferings.
  ///
  /// In fr, this message translates to:
  /// **'Offrandes reçues'**
  String get walletOfferings;

  /// No description provided for @walletNoOfferings.
  ///
  /// In fr, this message translates to:
  /// **'Aucune offrande reçue pour le moment.'**
  String get walletNoOfferings;

  /// No description provided for @walletFrom.
  ///
  /// In fr, this message translates to:
  /// **'De {name}'**
  String walletFrom(String name);

  /// No description provided for @walletWithdrawals.
  ///
  /// In fr, this message translates to:
  /// **'Retraits'**
  String get walletWithdrawals;

  /// No description provided for @withdrawRequest.
  ///
  /// In fr, this message translates to:
  /// **'Demander un retrait'**
  String get withdrawRequest;

  /// No description provided for @withdrawManualNote.
  ///
  /// In fr, this message translates to:
  /// **'Chaque retrait est validé manuellement par Eclesify avant le versement.'**
  String get withdrawManualNote;

  /// No description provided for @withdrawCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler ce retrait'**
  String get withdrawCancel;

  /// No description provided for @withdrawCancelTitle.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette demande de retrait ?'**
  String get withdrawCancelTitle;

  /// No description provided for @withdrawCancelYes.
  ///
  /// In fr, this message translates to:
  /// **'Annuler le retrait'**
  String get withdrawCancelYes;

  /// No description provided for @withdrawCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Retrait annulé.'**
  String get withdrawCancelled;

  /// No description provided for @withdrawStatusRequested.
  ///
  /// In fr, this message translates to:
  /// **'En attente de validation'**
  String get withdrawStatusRequested;

  /// No description provided for @withdrawStatusApproved.
  ///
  /// In fr, this message translates to:
  /// **'Approuvé'**
  String get withdrawStatusApproved;

  /// No description provided for @withdrawStatusPaid.
  ///
  /// In fr, this message translates to:
  /// **'Versé'**
  String get withdrawStatusPaid;

  /// No description provided for @withdrawStatusRejected.
  ///
  /// In fr, this message translates to:
  /// **'Refusé'**
  String get withdrawStatusRejected;

  /// No description provided for @withdrawStatusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get withdrawStatusCancelled;

  /// No description provided for @withdrawStatusFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échec'**
  String get withdrawStatusFailed;

  /// No description provided for @withdrawBlockNotVerified.
  ///
  /// In fr, this message translates to:
  /// **'Votre espace intercesseur doit être validé pour retirer de l’argent.'**
  String get withdrawBlockNotVerified;

  /// No description provided for @withdrawBlockKycRequired.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez votre identité pour pouvoir demander un retrait.'**
  String get withdrawBlockKycRequired;

  /// No description provided for @withdrawBlockKycPending.
  ///
  /// In fr, this message translates to:
  /// **'Votre identité est en cours de vérification par Eclesify.'**
  String get withdrawBlockKycPending;

  /// No description provided for @withdrawBlockKycRejected.
  ///
  /// In fr, this message translates to:
  /// **'Votre identité n’a pas été validée : corrigez-la pour demander un retrait.'**
  String get withdrawBlockKycRejected;

  /// No description provided for @withdrawBlockActive.
  ///
  /// In fr, this message translates to:
  /// **'Un retrait est déjà en cours : attendez son traitement.'**
  String get withdrawBlockActive;

  /// No description provided for @withdrawBlockOther.
  ///
  /// In fr, this message translates to:
  /// **'Le retrait n’est pas disponible pour le moment (solde ou minimum insuffisant).'**
  String get withdrawBlockOther;

  /// No description provided for @kycVerified.
  ///
  /// In fr, this message translates to:
  /// **'Identité vérifiée'**
  String get kycVerified;

  /// No description provided for @kycPending.
  ///
  /// In fr, this message translates to:
  /// **'Identité en cours de vérification'**
  String get kycPending;

  /// No description provided for @kycRejected.
  ///
  /// In fr, this message translates to:
  /// **'Identité non validée'**
  String get kycRejected;

  /// No description provided for @kycNone.
  ///
  /// In fr, this message translates to:
  /// **'Identité à vérifier'**
  String get kycNone;

  /// No description provided for @kycVerifyCta.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier mon identité'**
  String get kycVerifyCta;

  /// No description provided for @kycTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier mon identité'**
  String get kycTitle;

  /// No description provided for @kycLead.
  ///
  /// In fr, this message translates to:
  /// **'Nécessaire avant votre premier retrait. Eclesify vérifie ces informations à la main.'**
  String get kycLead;

  /// No description provided for @kycFullName.
  ///
  /// In fr, this message translates to:
  /// **'Nom et prénoms'**
  String get kycFullName;

  /// No description provided for @kycFullNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Comme sur votre pièce d’identité'**
  String get kycFullNameHint;

  /// No description provided for @kycIdType.
  ///
  /// In fr, this message translates to:
  /// **'Type de pièce (facultatif)'**
  String get kycIdType;

  /// No description provided for @kycIdTypeHint.
  ///
  /// In fr, this message translates to:
  /// **'Carte nationale, passeport…'**
  String get kycIdTypeHint;

  /// No description provided for @kycIdNumber.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de pièce'**
  String get kycIdNumber;

  /// No description provided for @kycIdNumberHint.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de votre pièce'**
  String get kycIdNumberHint;

  /// No description provided for @kycSelfie.
  ///
  /// In fr, this message translates to:
  /// **'Selfie'**
  String get kycSelfie;

  /// No description provided for @kycSelfieHint.
  ///
  /// In fr, this message translates to:
  /// **'Prenez-vous en photo maintenant, visage bien visible. La galerie n’est pas acceptée.'**
  String get kycSelfieHint;

  /// No description provided for @kycTakeSelfie.
  ///
  /// In fr, this message translates to:
  /// **'Prendre mon selfie'**
  String get kycTakeSelfie;

  /// No description provided for @kycRetake.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre mon selfie'**
  String get kycRetake;

  /// No description provided for @kycPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Votre numéro de pièce est chiffré et votre selfie n’est jamais public : seul le Super Admin Eclesify peut les consulter.'**
  String get kycPrivacy;

  /// No description provided for @kycSubmit.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer pour vérification'**
  String get kycSubmit;

  /// No description provided for @kycSent.
  ///
  /// In fr, this message translates to:
  /// **'Informations envoyées. Eclesify les vérifie.'**
  String get kycSent;

  /// No description provided for @kycErrName.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez vos nom et prénoms (3 caractères au moins).'**
  String get kycErrName;

  /// No description provided for @kycErrNumber.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez le numéro de votre pièce (4 caractères au moins).'**
  String get kycErrNumber;

  /// No description provided for @kycErrSelfie.
  ///
  /// In fr, this message translates to:
  /// **'Prenez votre selfie avec la caméra.'**
  String get kycErrSelfie;

  /// No description provided for @kycErrSelfieSize.
  ///
  /// In fr, this message translates to:
  /// **'Cette photo est trop lourde (5 Mo au plus). Reprenez-la.'**
  String get kycErrSelfieSize;

  /// No description provided for @withdrawErrMin.
  ///
  /// In fr, this message translates to:
  /// **'Le montant minimum d’un retrait est {min}.'**
  String withdrawErrMin(String min);

  /// No description provided for @withdrawErrAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez retirer {available} au plus.'**
  String withdrawErrAvailable(String available);

  /// No description provided for @withdrawErrPhone.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez un numéro Mobile Money au format +225…'**
  String get withdrawErrPhone;

  /// No description provided for @withdrawSent.
  ///
  /// In fr, this message translates to:
  /// **'Demande de retrait envoyée.'**
  String get withdrawSent;

  /// No description provided for @withdrawAvailableLine.
  ///
  /// In fr, this message translates to:
  /// **'Disponible : {amount}'**
  String withdrawAvailableLine(String amount);

  /// No description provided for @withdrawAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant à retirer'**
  String get withdrawAmount;

  /// No description provided for @withdrawAmountHint.
  ///
  /// In fr, this message translates to:
  /// **'Minimum {min}'**
  String withdrawAmountHint(String min);

  /// No description provided for @withdrawPhone.
  ///
  /// In fr, this message translates to:
  /// **'Numéro Mobile Money'**
  String get withdrawPhone;

  /// No description provided for @withdrawOperator.
  ///
  /// In fr, this message translates to:
  /// **'Opérateur'**
  String get withdrawOperator;

  /// No description provided for @withdrawQuoteAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant demandé'**
  String get withdrawQuoteAmount;

  /// No description provided for @withdrawQuoteFee.
  ///
  /// In fr, this message translates to:
  /// **'Frais de retrait'**
  String get withdrawQuoteFee;

  /// No description provided for @withdrawQuoteNet.
  ///
  /// In fr, this message translates to:
  /// **'Vous recevrez'**
  String get withdrawQuoteNet;

  /// No description provided for @withdrawContinue.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get withdrawContinue;

  /// No description provided for @withdrawConfirmText.
  ///
  /// In fr, this message translates to:
  /// **'Vous allez demander le versement de {net} sur le {operator} {phone}. Eclesify validera la demande à la main.'**
  String withdrawConfirmText(String net, String operator, String phone);

  /// No description provided for @withdrawConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer la demande'**
  String get withdrawConfirm;

  /// No description provided for @profileMyOfferings.
  ///
  /// In fr, this message translates to:
  /// **'Mes offrandes'**
  String get profileMyOfferings;

  /// No description provided for @interTimezoneNote.
  ///
  /// In fr, this message translates to:
  /// **'heure de {tz}'**
  String interTimezoneNote(String tz);

  /// No description provided for @interNextPrayer.
  ///
  /// In fr, this message translates to:
  /// **'Prochaine prière : {when}'**
  String interNextPrayer(String when);

  /// No description provided for @interWhenToday.
  ///
  /// In fr, this message translates to:
  /// **'aujourd’hui à {time}'**
  String interWhenToday(String time);

  /// No description provided for @interWhenTomorrow.
  ///
  /// In fr, this message translates to:
  /// **'demain à {time}'**
  String interWhenTomorrow(String time);

  /// No description provided for @interWhenDate.
  ///
  /// In fr, this message translates to:
  /// **'le {date} à {time}'**
  String interWhenDate(String date, String time);

  /// No description provided for @prayerNotifyEach.
  ///
  /// In fr, this message translates to:
  /// **'Me notifier à chaque prière'**
  String get prayerNotifyEach;

  /// No description provided for @prayerNotifyEachHint.
  ///
  /// In fr, this message translates to:
  /// **'Vous recevez une notification quand un intercesseur pointe une prière.'**
  String get prayerNotifyEachHint;

  /// No description provided for @prayerLogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Historique des prières'**
  String get prayerLogTitle;

  /// No description provided for @prayerLogLead.
  ///
  /// In fr, this message translates to:
  /// **'Les engagements et les prières des intercesseurs pour votre demande.'**
  String get prayerLogLead;

  /// No description provided for @prayerLogEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore d’historique'**
  String get prayerLogEmpty;

  /// No description provided for @prayerLogEmptyText.
  ///
  /// In fr, this message translates to:
  /// **'Dès qu’un intercesseur s’engage ou prie, vous le verrez ici.'**
  String get prayerLogEmptyText;

  /// No description provided for @prayerLogAt.
  ///
  /// In fr, this message translates to:
  /// **'à'**
  String get prayerLogAt;

  /// No description provided for @prayerLogPrayed.
  ///
  /// In fr, this message translates to:
  /// **'{name} a prié · {when}'**
  String prayerLogPrayed(String name, String when);

  /// No description provided for @prayerLogPrayedSlot.
  ///
  /// In fr, this message translates to:
  /// **'{name} a prié · {when} (créneau de {slot})'**
  String prayerLogPrayedSlot(String name, String when, String slot);

  /// No description provided for @prayerLogCommitted.
  ///
  /// In fr, this message translates to:
  /// **'{name} a commencé à porter ce sujet · {when}'**
  String prayerLogCommitted(String name, String when);

  /// No description provided for @prayerLogEnded.
  ///
  /// In fr, this message translates to:
  /// **'{name} a arrêté de porter ce sujet · {when}'**
  String prayerLogEnded(String name, String when);

  /// No description provided for @prayerShareOnWallInterHint.
  ///
  /// In fr, this message translates to:
  /// **'Seul ce résumé est publié. Sans lien ni numéro de téléphone, il apparaît tout de suite ; sinon, après vérification par Eclesify. Le texte complet reste réservé aux intercesseurs.'**
  String get prayerShareOnWallInterHint;

  /// No description provided for @prayerEntrustedToIntercessors.
  ///
  /// In fr, this message translates to:
  /// **'Confiée aux intercesseurs'**
  String get prayerEntrustedToIntercessors;

  /// No description provided for @prayerFilterIntercessors.
  ///
  /// In fr, this message translates to:
  /// **'Intercesseurs'**
  String get prayerFilterIntercessors;

  /// No description provided for @wallIntercessorsPraying.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 intercesseur prie} other{{count} intercesseurs prient}}'**
  String wallIntercessorsPraying(int count);

  /// No description provided for @prayerPostPendingEclesify.
  ///
  /// In fr, this message translates to:
  /// **'en attente de validation par Eclesify'**
  String get prayerPostPendingEclesify;

  /// No description provided for @prayerShareOnWallInterShort.
  ///
  /// In fr, this message translates to:
  /// **'Version courte et publique, sans lien ni numéro de téléphone.'**
  String get prayerShareOnWallInterShort;

  /// No description provided for @prayerAnonymousHintInter.
  ///
  /// In fr, this message translates to:
  /// **'Les intercesseurs verront « Un fidèle », sans votre nom, votre numéro ni votre photo.'**
  String get prayerAnonymousHintInter;

  /// No description provided for @prayerAnonymousHintBoth.
  ///
  /// In fr, this message translates to:
  /// **'L’église et les intercesseurs verront « Un fidèle », sans votre nom, votre numéro ni votre photo.'**
  String get prayerAnonymousHintBoth;

  /// No description provided for @prayerSentWallPendingInter.
  ///
  /// In fr, this message translates to:
  /// **'Votre version publique apparaîtra sur le mur après vérification par l’équipe Eclesify.'**
  String get prayerSentWallPendingInter;

  /// No description provided for @prayerSentWallPublished.
  ///
  /// In fr, this message translates to:
  /// **'Votre version publique est déjà sur le mur de prière.'**
  String get prayerSentWallPublished;

  /// No description provided for @subtitlesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sous-titres'**
  String get subtitlesTitle;

  /// No description provided for @subtitlesOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivés'**
  String get subtitlesOff;

  /// No description provided for @subtitlesAutoNote.
  ///
  /// In fr, this message translates to:
  /// **'Sous-titres générés automatiquement.'**
  String get subtitlesAutoNote;

  /// No description provided for @subtitlesAutoTranslation.
  ///
  /// In fr, this message translates to:
  /// **'traduction automatique'**
  String get subtitlesAutoTranslation;

  /// No description provided for @subtitlesBadge.
  ///
  /// In fr, this message translates to:
  /// **'Sous-titres {codes}'**
  String subtitlesBadge(String codes);

  /// No description provided for @subtitlesBadgeSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Sous-titres disponibles : {codes}'**
  String subtitlesBadgeSemantics(String codes);

  /// No description provided for @transcriptShort.
  ///
  /// In fr, this message translates to:
  /// **'Texte'**
  String get transcriptShort;

  /// No description provided for @transcriptTitle.
  ///
  /// In fr, this message translates to:
  /// **'Transcription'**
  String get transcriptTitle;

  /// No description provided for @transcriptUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La transcription n’est pas disponible pour le moment.'**
  String get transcriptUnavailable;

  /// No description provided for @audioLanguageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Langue audio'**
  String get audioLanguageTitle;

  /// No description provided for @audioLanguageNote.
  ///
  /// In fr, this message translates to:
  /// **'Choix mémorisé pour tous les messages. Les versions doublées sont fournies par l’église ; un doublage automatique est lu par une voix de synthèse.'**
  String get audioLanguageNote;

  /// No description provided for @audioLanguageOriginal.
  ///
  /// In fr, this message translates to:
  /// **'{language} (original)'**
  String audioLanguageOriginal(String language);

  /// No description provided for @audioLanguageDubbed.
  ///
  /// In fr, this message translates to:
  /// **'{language} (doublé)'**
  String audioLanguageDubbed(String language);

  /// No description provided for @audioLanguageOffline.
  ///
  /// In fr, this message translates to:
  /// **'Ce message est téléchargé en {language}. Connectez-vous à internet pour l’écouter dans une autre langue.'**
  String audioLanguageOffline(String language);

  /// No description provided for @dubbedBadge.
  ///
  /// In fr, this message translates to:
  /// **'Doublé {codes}'**
  String dubbedBadge(String codes);

  /// No description provided for @dubbedBadgeSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Version doublée disponible : {codes}'**
  String dubbedBadgeSemantics(String codes);

  /// No description provided for @audioLanguageAutomatic.
  ///
  /// In fr, this message translates to:
  /// **'{language} (doublage automatique)'**
  String audioLanguageAutomatic(String language);

  /// No description provided for @dubbedBadgeAutomatic.
  ///
  /// In fr, this message translates to:
  /// **'Doublage automatique {codes}'**
  String dubbedBadgeAutomatic(String codes);

  /// No description provided for @dubbedBadgeAutomaticSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Doublage automatique disponible, voix de synthèse : {codes}'**
  String dubbedBadgeAutomaticSemantics(String codes);

  /// No description provided for @shellTabSpace.
  ///
  /// In fr, this message translates to:
  /// **'Mon espace'**
  String get shellTabSpace;

  /// No description provided for @servantProfileBecome.
  ///
  /// In fr, this message translates to:
  /// **'Devenir serviteur de Dieu'**
  String get servantProfileBecome;

  /// No description provided for @servantProfileSpace.
  ///
  /// In fr, this message translates to:
  /// **'Mon espace serviteur'**
  String get servantProfileSpace;

  /// No description provided for @servantProfileStatus.
  ///
  /// In fr, this message translates to:
  /// **'Ma demande de serviteur'**
  String get servantProfileStatus;

  /// No description provided for @servantApplyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Serviteur de Dieu'**
  String get servantApplyTitle;

  /// No description provided for @servantApplyLead.
  ///
  /// In fr, this message translates to:
  /// **'Une page à vous et des fidèles qui vous suivent, pour celles et ceux qui servent Dieu sans église.'**
  String get servantApplyLead;

  /// No description provided for @servantChurchTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre ministère passe par votre église'**
  String get servantChurchTitle;

  /// No description provided for @servantChurchBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous dirigez ou prêchez dans l’église {church} : votre ministère passe par cette église, sur le web. Vous y gérez vos messages et vos fidèles.'**
  String servantChurchBody(String church);

  /// No description provided for @servantChurchCta.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir pro.eclesify.com'**
  String get servantChurchCta;

  /// No description provided for @servantChurchYesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Inscrivez votre ministère sur le web'**
  String get servantChurchYesTitle;

  /// No description provided for @servantChurchYesBody.
  ///
  /// In fr, this message translates to:
  /// **'Si vous dirigez une église ou y prêchez, votre ministère s’inscrit sur pro.eclesify.com. Vous y gérez votre église, vos messages et vos fidèles.'**
  String get servantChurchYesBody;

  /// No description provided for @servantQuestionTitle.
  ///
  /// In fr, this message translates to:
  /// **'Dirigez-vous une église, ou y prêchez-vous ?'**
  String get servantQuestionTitle;

  /// No description provided for @servantQuestionHint.
  ///
  /// In fr, this message translates to:
  /// **'Les serviteurs de Dieu sont des personnes sans église. Si vous en avez une, votre ministère se gère sur le web.'**
  String get servantQuestionHint;

  /// No description provided for @servantQuestionYes.
  ///
  /// In fr, this message translates to:
  /// **'Oui, j’ai une église'**
  String get servantQuestionYes;

  /// No description provided for @servantQuestionNo.
  ///
  /// In fr, this message translates to:
  /// **'Non, je n’ai pas d’église'**
  String get servantQuestionNo;

  /// No description provided for @servantStepOf.
  ///
  /// In fr, this message translates to:
  /// **'Étape {n} sur {total}'**
  String servantStepOf(int n, int total);

  /// No description provided for @servantTypeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quel est votre ministère ?'**
  String get servantTypeTitle;

  /// No description provided for @servantTypeLead.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez ce qui vous décrit le mieux.'**
  String get servantTypeLead;

  /// No description provided for @servantTypesEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun ministère n’est proposé pour le moment. Revenez bientôt.'**
  String get servantTypesEmpty;

  /// No description provided for @servantFormTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre page'**
  String get servantFormTitle;

  /// No description provided for @servantFormLead.
  ///
  /// In fr, this message translates to:
  /// **'Voici ce que les fidèles verront sur votre page.'**
  String get servantFormLead;

  /// No description provided for @servantFieldType.
  ///
  /// In fr, this message translates to:
  /// **'Ministère'**
  String get servantFieldType;

  /// No description provided for @servantFieldName.
  ///
  /// In fr, this message translates to:
  /// **'Nom public'**
  String get servantFieldName;

  /// No description provided for @servantFieldNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : Prophète Jean K.'**
  String get servantFieldNameHint;

  /// No description provided for @servantFieldBio.
  ///
  /// In fr, this message translates to:
  /// **'Présentation'**
  String get servantFieldBio;

  /// No description provided for @servantFieldBioHint.
  ///
  /// In fr, this message translates to:
  /// **'Parlez de votre ministère en quelques mots.'**
  String get servantFieldBioHint;

  /// No description provided for @servantFieldCity.
  ///
  /// In fr, this message translates to:
  /// **'Ville (facultatif)'**
  String get servantFieldCity;

  /// No description provided for @servantFieldCityHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : Abidjan'**
  String get servantFieldCityHint;

  /// No description provided for @servantFieldLinks.
  ///
  /// In fr, this message translates to:
  /// **'Vos réseaux (facultatif)'**
  String get servantFieldLinks;

  /// No description provided for @servantLinkWebsite.
  ///
  /// In fr, this message translates to:
  /// **'Site web'**
  String get servantLinkWebsite;

  /// No description provided for @servantErrType.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez votre ministère.'**
  String get servantErrType;

  /// No description provided for @servantErrName.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez votre nom public (2 caractères au moins).'**
  String get servantErrName;

  /// No description provided for @servantErrBio.
  ///
  /// In fr, this message translates to:
  /// **'Présentez votre ministère en quelques mots.'**
  String get servantErrBio;

  /// No description provided for @servantErrLink.
  ///
  /// In fr, this message translates to:
  /// **'Le lien {network} doit commencer par https://'**
  String servantErrLink(String network);

  /// No description provided for @servantDeclTitle.
  ///
  /// In fr, this message translates to:
  /// **'Une déclaration sincère'**
  String get servantDeclTitle;

  /// No description provided for @servantDeclLead.
  ///
  /// In fr, this message translates to:
  /// **'Avant d’envoyer votre demande, confirmez ceci.'**
  String get servantDeclLead;

  /// No description provided for @servantDeclCheck.
  ///
  /// In fr, this message translates to:
  /// **'Je déclare sur l’honneur que je ne dirige aucune église et que je n’y prêche pas.'**
  String get servantDeclCheck;

  /// No description provided for @servantDeclNote.
  ///
  /// In fr, this message translates to:
  /// **'Si cette déclaration est fausse, votre page pourra être suspendue.'**
  String get servantDeclNote;

  /// No description provided for @servantErrDecl.
  ///
  /// In fr, this message translates to:
  /// **'Cochez la déclaration pour continuer.'**
  String get servantErrDecl;

  /// No description provided for @servantSubmit.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer ma demande'**
  String get servantSubmit;

  /// No description provided for @servantApplied.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée.'**
  String get servantApplied;

  /// No description provided for @servantBack.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get servantBack;

  /// No description provided for @servantKycTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre identité'**
  String get servantKycTitle;

  /// No description provided for @servantKycLead.
  ///
  /// In fr, this message translates to:
  /// **'Eclesify vérifie l’identité de chaque serviteur avant de publier sa page. C’est fait à la main, avec soin.'**
  String get servantKycLead;

  /// No description provided for @servantKycAlreadyVerified.
  ///
  /// In fr, this message translates to:
  /// **'Votre identité est déjà vérifiée : rien de plus à envoyer.'**
  String get servantKycAlreadyVerified;

  /// No description provided for @servantKycFromIntercessor.
  ///
  /// In fr, this message translates to:
  /// **'Nous reprenons l’identité déjà vérifiée de votre profil d’intercesseur : rien de plus à envoyer.'**
  String get servantKycFromIntercessor;

  /// No description provided for @servantKycLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get servantKycLater;

  /// No description provided for @servantStatusTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ma demande'**
  String get servantStatusTitle;

  /// No description provided for @servantPendingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande est en cours de vérification'**
  String get servantPendingTitle;

  /// No description provided for @servantPendingText.
  ///
  /// In fr, this message translates to:
  /// **'Eclesify examine votre demande. Vous recevrez une notification dès qu’elle sera traitée.'**
  String get servantPendingText;

  /// No description provided for @servantRejectedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande n’a pas été validée'**
  String get servantRejectedTitle;

  /// No description provided for @servantRejectedText.
  ///
  /// In fr, this message translates to:
  /// **'Corrigez-la selon le motif ci-dessous, puis renvoyez-la.'**
  String get servantRejectedText;

  /// No description provided for @servantReason.
  ///
  /// In fr, this message translates to:
  /// **'Motif : {note}'**
  String servantReason(String note);

  /// No description provided for @servantFix.
  ///
  /// In fr, this message translates to:
  /// **'Corriger ma demande'**
  String get servantFix;

  /// No description provided for @servantIdVerified.
  ///
  /// In fr, this message translates to:
  /// **'Identité vérifiée'**
  String get servantIdVerified;

  /// No description provided for @servantIdFromIntercessor.
  ///
  /// In fr, this message translates to:
  /// **'Identité reprise de votre profil d’intercesseur'**
  String get servantIdFromIntercessor;

  /// No description provided for @servantIdPending.
  ///
  /// In fr, this message translates to:
  /// **'Identité en cours de vérification'**
  String get servantIdPending;

  /// No description provided for @servantIdRejected.
  ///
  /// In fr, this message translates to:
  /// **'Identité non validée'**
  String get servantIdRejected;

  /// No description provided for @servantIdMissing.
  ///
  /// In fr, this message translates to:
  /// **'Identité à envoyer'**
  String get servantIdMissing;

  /// No description provided for @servantIdSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer mon identité'**
  String get servantIdSend;

  /// No description provided for @servantIdResend.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer mon identité'**
  String get servantIdResend;

  /// No description provided for @servantOpenSpace.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir mon espace'**
  String get servantOpenSpace;

  /// No description provided for @servantApprovedText.
  ///
  /// In fr, this message translates to:
  /// **'Votre page est validée et visible des fidèles.'**
  String get servantApprovedText;

  /// No description provided for @servantEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon profil'**
  String get servantEditTitle;

  /// No description provided for @servantEditWarning.
  ///
  /// In fr, this message translates to:
  /// **'Changer votre nom public ou votre ministère remet votre page en vérification : elle reste masquée le temps de la vérification. Le reste (présentation, photo, ville, réseaux) se modifie sans vérification.'**
  String get servantEditWarning;

  /// No description provided for @servantEditConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Remettre votre page en vérification ?'**
  String get servantEditConfirmTitle;

  /// No description provided for @servantEditConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre page sera masquée jusqu’à ce qu’Eclesify valide ce changement.'**
  String get servantEditConfirmBody;

  /// No description provided for @servantEditConfirmOk.
  ///
  /// In fr, this message translates to:
  /// **'Modifier quand même'**
  String get servantEditConfirmOk;

  /// No description provided for @servantSaved.
  ///
  /// In fr, this message translates to:
  /// **'Profil enregistré.'**
  String get servantSaved;

  /// No description provided for @servantSavedPending.
  ///
  /// In fr, this message translates to:
  /// **'Changement envoyé. Votre page est masquée le temps de la vérification.'**
  String get servantSavedPending;

  /// No description provided for @servantResubmit.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer ma demande'**
  String get servantResubmit;

  /// No description provided for @servantResubmitted.
  ///
  /// In fr, this message translates to:
  /// **'Demande renvoyée.'**
  String get servantResubmitted;

  /// No description provided for @servantSpaceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mon espace'**
  String get servantSpaceTitle;

  /// No description provided for @servantVerified.
  ///
  /// In fr, this message translates to:
  /// **'Vérifié'**
  String get servantVerified;

  /// No description provided for @servantFollowers.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun abonné} =1{1 abonné} other{{count} abonnés}}'**
  String servantFollowers(int count);

  /// No description provided for @servantViewPage.
  ///
  /// In fr, this message translates to:
  /// **'Voir ma page publique'**
  String get servantViewPage;

  /// No description provided for @servantEditProfile.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon profil'**
  String get servantEditProfile;

  /// No description provided for @servantSuspendedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre page est suspendue'**
  String get servantSuspendedTitle;

  /// No description provided for @servantSuspendedHidden.
  ///
  /// In fr, this message translates to:
  /// **'Les fidèles ne la voient plus.'**
  String get servantSuspendedHidden;

  /// No description provided for @servantSuspendedChurch.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes maintenant responsable ou prédicateur d’une église : votre ministère passe par cette église. Si ce n’est plus le cas, vous pouvez demander la réactivation.'**
  String get servantSuspendedChurch;

  /// No description provided for @servantReactivate.
  ///
  /// In fr, this message translates to:
  /// **'Demander la réactivation'**
  String get servantReactivate;

  /// No description provided for @servantReactivateBody.
  ///
  /// In fr, this message translates to:
  /// **'Eclesify revérifiera votre profil. Votre page reste masquée jusqu’à la validation.'**
  String get servantReactivateBody;

  /// No description provided for @servantReactivated.
  ///
  /// In fr, this message translates to:
  /// **'Demande de réactivation envoyée.'**
  String get servantReactivated;

  /// No description provided for @servantSectionTitle.
  ///
  /// In fr, this message translates to:
  /// **'Serviteurs de Dieu'**
  String get servantSectionTitle;

  /// No description provided for @servantFilterAll.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get servantFilterAll;

  /// No description provided for @servantDirectoryLead.
  ///
  /// In fr, this message translates to:
  /// **'Pasteurs, prophètes et serviteurs sans église, à suivre.'**
  String get servantDirectoryLead;

  /// No description provided for @servantDirectorySearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un serviteur'**
  String get servantDirectorySearch;

  /// No description provided for @servantDirectoryEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun serviteur pour le moment.'**
  String get servantDirectoryEmpty;

  /// No description provided for @servantDirectoryNoResult.
  ///
  /// In fr, this message translates to:
  /// **'Aucun serviteur ne correspond.'**
  String get servantDirectoryNoResult;

  /// No description provided for @servantMine.
  ///
  /// In fr, this message translates to:
  /// **'C’est votre page'**
  String get servantMine;

  /// No description provided for @servantFollowReason.
  ///
  /// In fr, this message translates to:
  /// **'suivre {name}'**
  String servantFollowReason(String name);

  /// No description provided for @servantReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get servantReport;

  /// No description provided for @servantReportedAlready.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà signalé cette page.'**
  String get servantReportedAlready;

  /// No description provided for @servantNetworks.
  ///
  /// In fr, this message translates to:
  /// **'Ses réseaux'**
  String get servantNetworks;

  /// No description provided for @servantPageUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Cette page n’est pas disponible.'**
  String get servantPageUnavailable;

  /// No description provided for @cityChoose.
  ///
  /// In fr, this message translates to:
  /// **'Choisir votre ville'**
  String get cityChoose;

  /// No description provided for @cityChooseTitle.
  ///
  /// In fr, this message translates to:
  /// **'Choisir votre ville'**
  String get cityChooseTitle;

  /// No description provided for @citySearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher une ville'**
  String get citySearch;

  /// No description provided for @cityNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune'**
  String get cityNone;

  /// No description provided for @cityNoResult.
  ///
  /// In fr, this message translates to:
  /// **'Aucune ville trouvée. Utilisez « Autre ville… ».'**
  String get cityNoResult;

  /// No description provided for @cityOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre ville…'**
  String get cityOther;

  /// No description provided for @cityOtherHint.
  ///
  /// In fr, this message translates to:
  /// **'Nom de votre ville'**
  String get cityOtherHint;

  /// No description provided for @cityOtherUse.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser cette ville'**
  String get cityOtherUse;

  /// No description provided for @idTypeChoose.
  ///
  /// In fr, this message translates to:
  /// **'Choisir le type de pièce'**
  String get idTypeChoose;

  /// No description provided for @idTypeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Type de pièce'**
  String get idTypeTitle;

  /// No description provided for @servantSectionTitleSingle.
  ///
  /// In fr, this message translates to:
  /// **'Serviteur de Dieu'**
  String get servantSectionTitleSingle;

  /// No description provided for @servantReportTeachingReason.
  ///
  /// In fr, this message translates to:
  /// **'signaler ce message'**
  String get servantReportTeachingReason;

  /// No description provided for @servantReportTeachingAlready.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà signalé ce message.'**
  String get servantReportTeachingAlready;

  /// No description provided for @teachingViewServant.
  ///
  /// In fr, this message translates to:
  /// **'Voir la page de {name}'**
  String teachingViewServant(String name);

  /// No description provided for @servantReportTeaching.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce message'**
  String get servantReportTeaching;

  /// No description provided for @playbackViewServant.
  ///
  /// In fr, this message translates to:
  /// **'Voir la page du serviteur'**
  String get playbackViewServant;

  /// No description provided for @libraryServants.
  ///
  /// In fr, this message translates to:
  /// **'Serviteurs de Dieu'**
  String get libraryServants;

  /// No description provided for @servantSeriesHeader.
  ///
  /// In fr, this message translates to:
  /// **'Ses séries'**
  String get servantSeriesHeader;

  /// No description provided for @servantPodcastsHeader.
  ///
  /// In fr, this message translates to:
  /// **'Ses podcasts'**
  String get servantPodcastsHeader;

  /// No description provided for @servantMessagesHeader.
  ///
  /// In fr, this message translates to:
  /// **'Ses messages'**
  String get servantMessagesHeader;

  /// No description provided for @servantNoMessages.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message pour le moment.'**
  String get servantNoMessages;

  /// No description provided for @servantEpisodeCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun message} =1{1 message} other{{count} messages}}'**
  String servantEpisodeCount(int count);

  /// No description provided for @servantStatFollowers.
  ///
  /// In fr, this message translates to:
  /// **'Abonnés'**
  String get servantStatFollowers;

  /// No description provided for @servantStatListens.
  ///
  /// In fr, this message translates to:
  /// **'Écoutes'**
  String get servantStatListens;

  /// No description provided for @servantStatMessages.
  ///
  /// In fr, this message translates to:
  /// **'Messages'**
  String get servantStatMessages;

  /// No description provided for @servantStatSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries'**
  String get servantStatSeries;

  /// No description provided for @servantStatPodcasts.
  ///
  /// In fr, this message translates to:
  /// **'Podcasts'**
  String get servantStatPodcasts;

  /// No description provided for @servantReadOnlyDefault.
  ///
  /// In fr, this message translates to:
  /// **'Votre espace est en lecture seule : vous ne pouvez pas publier pour le moment.'**
  String get servantReadOnlyDefault;

  /// No description provided for @servantPublishMessage.
  ///
  /// In fr, this message translates to:
  /// **'Publier un message'**
  String get servantPublishMessage;

  /// No description provided for @servantTabMessages.
  ///
  /// In fr, this message translates to:
  /// **'Messages'**
  String get servantTabMessages;

  /// No description provided for @servantTabSeries.
  ///
  /// In fr, this message translates to:
  /// **'Séries'**
  String get servantTabSeries;

  /// No description provided for @servantTabPodcasts.
  ///
  /// In fr, this message translates to:
  /// **'Podcasts'**
  String get servantTabPodcasts;

  /// No description provided for @servantNoMessagesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message pour le moment'**
  String get servantNoMessagesTitle;

  /// No description provided for @servantNoMessagesBody.
  ///
  /// In fr, this message translates to:
  /// **'Publiez votre premier enseignement : un audio ou une vidéo.'**
  String get servantNoMessagesBody;

  /// No description provided for @servantNoSeries.
  ///
  /// In fr, this message translates to:
  /// **'Aucune série'**
  String get servantNoSeries;

  /// No description provided for @servantNoPodcasts.
  ///
  /// In fr, this message translates to:
  /// **'Aucun podcast'**
  String get servantNoPodcasts;

  /// No description provided for @servantSeriesHint.
  ///
  /// In fr, this message translates to:
  /// **'Rangez vos messages dans une série ou un podcast au moment de publier, ou créez-les ici.'**
  String get servantSeriesHint;

  /// No description provided for @servantNewSeries.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle série'**
  String get servantNewSeries;

  /// No description provided for @servantNewPodcast.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau podcast'**
  String get servantNewPodcast;

  /// No description provided for @servantCreate.
  ///
  /// In fr, this message translates to:
  /// **'Créer'**
  String get servantCreate;

  /// No description provided for @servantSeriesCreated.
  ///
  /// In fr, this message translates to:
  /// **'Créé.'**
  String get servantSeriesCreated;

  /// No description provided for @servantSeriesRenamed.
  ///
  /// In fr, this message translates to:
  /// **'Titre modifié.'**
  String get servantSeriesRenamed;

  /// No description provided for @servantSeriesDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Supprimé.'**
  String get servantSeriesDeleted;

  /// No description provided for @servantSeriesTitleHint.
  ///
  /// In fr, this message translates to:
  /// **'Titre'**
  String get servantSeriesTitleHint;

  /// No description provided for @servantErrSeriesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un titre d’au moins 2 caractères.'**
  String get servantErrSeriesTitle;

  /// No description provided for @servantActionEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get servantActionEdit;

  /// No description provided for @servantActionPublish.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get servantActionPublish;

  /// No description provided for @servantActionRepublish.
  ///
  /// In fr, this message translates to:
  /// **'Publier à nouveau'**
  String get servantActionRepublish;

  /// No description provided for @servantActionArchive.
  ///
  /// In fr, this message translates to:
  /// **'Retirer de la publication'**
  String get servantActionArchive;

  /// No description provided for @servantActionDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get servantActionDelete;

  /// No description provided for @servantActionRename.
  ///
  /// In fr, this message translates to:
  /// **'Renommer'**
  String get servantActionRename;

  /// No description provided for @servantPublishedDone.
  ///
  /// In fr, this message translates to:
  /// **'Message publié.'**
  String get servantPublishedDone;

  /// No description provided for @servantArchivedDone.
  ///
  /// In fr, this message translates to:
  /// **'Message retiré de la publication.'**
  String get servantArchivedDone;

  /// No description provided for @servantDeletedDone.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon supprimé.'**
  String get servantDeletedDone;

  /// No description provided for @servantDeleteDraftTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce brouillon ?'**
  String get servantDeleteDraftTitle;

  /// No description provided for @servantDeleteDraftBody.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » sera supprimé définitivement.'**
  String servantDeleteDraftBody(String title);

  /// No description provided for @servantDeleteSeriesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ?'**
  String get servantDeleteSeriesTitle;

  /// No description provided for @servantDeleteSeriesBody.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » est vide : il sera supprimé définitivement.'**
  String servantDeleteSeriesBody(String title);

  /// No description provided for @servantSeriesNotEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Seul un élément vide peut être supprimé.'**
  String get servantSeriesNotEmpty;

  /// No description provided for @servantStateOnline.
  ///
  /// In fr, this message translates to:
  /// **'En ligne'**
  String get servantStateOnline;

  /// No description provided for @servantStateProcessing.
  ///
  /// In fr, this message translates to:
  /// **'En traitement'**
  String get servantStateProcessing;

  /// No description provided for @servantStateFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échec'**
  String get servantStateFailed;

  /// No description provided for @servantStateDraft.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon'**
  String get servantStateDraft;

  /// No description provided for @servantStateArchived.
  ///
  /// In fr, this message translates to:
  /// **'Archivé'**
  String get servantStateArchived;

  /// No description provided for @servantStateHidden.
  ///
  /// In fr, this message translates to:
  /// **'Masqué par Eclesify'**
  String get servantStateHidden;

  /// No description provided for @servantStateSuspended.
  ///
  /// In fr, this message translates to:
  /// **'Masqué (profil non validé)'**
  String get servantStateSuspended;

  /// No description provided for @servantKindAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio'**
  String get servantKindAudio;

  /// No description provided for @servantKindVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get servantKindVideo;

  /// No description provided for @servantEditMessageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le message'**
  String get servantEditMessageTitle;

  /// No description provided for @servantMessageSaved.
  ///
  /// In fr, this message translates to:
  /// **'Message enregistré.'**
  String get servantMessageSaved;

  /// No description provided for @servantPublishedProcessing.
  ///
  /// In fr, this message translates to:
  /// **'Message publié. Il apparaîtra dès la fin de la conversion.'**
  String get servantPublishedProcessing;

  /// No description provided for @servantDraftSaved.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon enregistré.'**
  String get servantDraftSaved;

  /// No description provided for @servantErrTitle.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un titre d’au moins 2 caractères.'**
  String get servantErrTitle;

  /// No description provided for @servantErrNeedFile.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez d’abord un fichier audio ou vidéo et attendez la fin de l’envoi.'**
  String get servantErrNeedFile;

  /// No description provided for @servantErrCoverBusy.
  ///
  /// In fr, this message translates to:
  /// **'La pochette est en cours d’envoi.'**
  String get servantErrCoverBusy;

  /// No description provided for @servantErrPickSeries.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une série ou un podcast.'**
  String get servantErrPickSeries;

  /// No description provided for @servantStepFile.
  ///
  /// In fr, this message translates to:
  /// **'Votre message'**
  String get servantStepFile;

  /// No description provided for @servantFieldMessageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Titre'**
  String get servantFieldMessageTitle;

  /// No description provided for @servantFieldMessageTitleHint.
  ///
  /// In fr, this message translates to:
  /// **'Titre de votre message'**
  String get servantFieldMessageTitleHint;

  /// No description provided for @servantFieldMessageDescription.
  ///
  /// In fr, this message translates to:
  /// **'Description (facultatif)'**
  String get servantFieldMessageDescription;

  /// No description provided for @servantFieldMessageDescriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'De quoi parle ce message ?'**
  String get servantFieldMessageDescriptionHint;

  /// No description provided for @servantFieldLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue du message'**
  String get servantFieldLanguage;

  /// No description provided for @servantLangFr.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get servantLangFr;

  /// No description provided for @servantLangEn.
  ///
  /// In fr, this message translates to:
  /// **'English'**
  String get servantLangEn;

  /// No description provided for @servantFieldThemes.
  ///
  /// In fr, this message translates to:
  /// **'Thèmes (jusqu’à {max})'**
  String servantFieldThemes(int max);

  /// No description provided for @servantNoThemes.
  ///
  /// In fr, this message translates to:
  /// **'Aucun thème disponible.'**
  String get servantNoThemes;

  /// No description provided for @servantFieldCover.
  ///
  /// In fr, this message translates to:
  /// **'Pochette (facultatif)'**
  String get servantFieldCover;

  /// No description provided for @servantCoverNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune : une image sera choisie pour vous.'**
  String get servantCoverNone;

  /// No description provided for @servantCoverKept.
  ///
  /// In fr, this message translates to:
  /// **'Pochette actuelle'**
  String get servantCoverKept;

  /// No description provided for @servantAddCover.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get servantAddCover;

  /// No description provided for @servantRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get servantRemove;

  /// No description provided for @servantFieldSeries.
  ///
  /// In fr, this message translates to:
  /// **'Série ou podcast'**
  String get servantFieldSeries;

  /// No description provided for @servantSeriesNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune'**
  String get servantSeriesNone;

  /// No description provided for @servantSeriesExisting.
  ///
  /// In fr, this message translates to:
  /// **'Existante'**
  String get servantSeriesExisting;

  /// No description provided for @servantSeriesNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle'**
  String get servantSeriesNew;

  /// No description provided for @servantSeriesEmptyPick.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’avez pas encore de série ni de podcast : choisissez « Nouvelle ».'**
  String get servantSeriesEmptyPick;

  /// No description provided for @servantNewKindSeries.
  ///
  /// In fr, this message translates to:
  /// **'Série'**
  String get servantNewKindSeries;

  /// No description provided for @servantNewKindPodcast.
  ///
  /// In fr, this message translates to:
  /// **'Podcast'**
  String get servantNewKindPodcast;

  /// No description provided for @servantCommentsOn.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser les commentaires'**
  String get servantCommentsOn;

  /// No description provided for @servantProcessingNote.
  ///
  /// In fr, this message translates to:
  /// **'Votre fichier est en cours de conversion. Si vous publiez maintenant, le message apparaîtra dès la fin de la conversion.'**
  String get servantProcessingNote;

  /// No description provided for @servantPublishNow.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get servantPublishNow;

  /// No description provided for @servantSaveDraft.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer en brouillon'**
  String get servantSaveDraft;

  /// No description provided for @servantPublishExplain.
  ///
  /// In fr, this message translates to:
  /// **'Un message publié pendant le traitement apparaîtra dès la fin de la conversion. Un brouillon n’est visible que de vous.'**
  String get servantPublishExplain;

  /// No description provided for @servantPickAudio.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un fichier audio'**
  String get servantPickAudio;

  /// No description provided for @servantPickVideo.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une vidéo'**
  String get servantPickVideo;

  /// No description provided for @servantRecordAudio.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer un audio'**
  String get servantRecordAudio;

  /// No description provided for @servantMaxMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{minutes} min maximum'**
  String servantMaxMinutes(int minutes);

  /// No description provided for @servantFileChecking.
  ///
  /// In fr, this message translates to:
  /// **'Vérification du fichier…'**
  String get servantFileChecking;

  /// No description provided for @servantFileUploading.
  ///
  /// In fr, this message translates to:
  /// **'Envoi en cours… {percent} %'**
  String servantFileUploading(int percent);

  /// No description provided for @servantFileProcessing.
  ///
  /// In fr, this message translates to:
  /// **'Conversion en cours : vous pouvez déjà remplir le message.'**
  String get servantFileProcessing;

  /// No description provided for @servantFileReady.
  ///
  /// In fr, this message translates to:
  /// **'Fichier prêt.'**
  String get servantFileReady;

  /// No description provided for @servantChangeFile.
  ///
  /// In fr, this message translates to:
  /// **'Changer'**
  String get servantChangeFile;

  /// No description provided for @servantErrMediaFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le traitement du fichier a échoué. Choisissez-en un autre.'**
  String get servantErrMediaFailed;

  /// No description provided for @servantErrTooHeavy.
  ///
  /// In fr, this message translates to:
  /// **'Ce fichier est trop lourd (maximum {size}).'**
  String servantErrTooHeavy(String size);

  /// No description provided for @servantErrUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Ce fichier est illisible. Choisissez-en un autre.'**
  String get servantErrUnreadable;

  /// No description provided for @servantErrVideoTooLong.
  ///
  /// In fr, this message translates to:
  /// **'Votre vidéo dépasse {minutes} minutes.'**
  String servantErrVideoTooLong(int minutes);

  /// No description provided for @servantErrAudioTooLong.
  ///
  /// In fr, this message translates to:
  /// **'Votre audio dépasse {minutes} minutes.'**
  String servantErrAudioTooLong(int minutes);

  /// No description provided for @servantViewPageShort.
  ///
  /// In fr, this message translates to:
  /// **'Ma page publique'**
  String get servantViewPageShort;

  /// No description provided for @servantEditProfileShort.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le profil'**
  String get servantEditProfileShort;

  /// No description provided for @servantDraftShort.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon'**
  String get servantDraftShort;

  /// No description provided for @servantDraftOnlyYou.
  ///
  /// In fr, this message translates to:
  /// **'Un brouillon n’est visible que de vous. Vous pourrez le publier plus tard depuis Mon espace.'**
  String get servantDraftOnlyYou;

  /// No description provided for @sbatchNewSeriesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle série'**
  String get sbatchNewSeriesTitle;

  /// No description provided for @sbatchNewPodcastTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau podcast'**
  String get sbatchNewPodcastTitle;

  /// No description provided for @sbatchAddTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des épisodes'**
  String get sbatchAddTitle;

  /// No description provided for @sbatchStepOf.
  ///
  /// In fr, this message translates to:
  /// **'Étape {n} sur 3 · {label}'**
  String sbatchStepOf(int n, String label);

  /// No description provided for @sbatchStepSeries.
  ///
  /// In fr, this message translates to:
  /// **'La série'**
  String get sbatchStepSeries;

  /// No description provided for @sbatchStepPodcast.
  ///
  /// In fr, this message translates to:
  /// **'Le podcast'**
  String get sbatchStepPodcast;

  /// No description provided for @sbatchStepEpisodes.
  ///
  /// In fr, this message translates to:
  /// **'Les épisodes'**
  String get sbatchStepEpisodes;

  /// No description provided for @sbatchStepReview.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier et publier'**
  String get sbatchStepReview;

  /// No description provided for @sbatchSeriesIntro.
  ///
  /// In fr, this message translates to:
  /// **'Ces informations valent pour tous les épisodes : vous ne les saisissez qu’une fois.'**
  String get sbatchSeriesIntro;

  /// No description provided for @sbatchKind.
  ///
  /// In fr, this message translates to:
  /// **'Type'**
  String get sbatchKind;

  /// No description provided for @sbatchFieldTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get sbatchFieldTitle;

  /// No description provided for @sbatchTitleHintSeries.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : La foi qui agit'**
  String get sbatchTitleHintSeries;

  /// No description provided for @sbatchTitleHintPodcast.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Une parole pour aujourd’hui'**
  String get sbatchTitleHintPodcast;

  /// No description provided for @sbatchFieldDescription.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get sbatchFieldDescription;

  /// No description provided for @sbatchDescriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'En quelques mots, de quoi parle-t-elle ?'**
  String get sbatchDescriptionHint;

  /// No description provided for @sbatchCoverNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune image : une pochette est créée automatiquement.'**
  String get sbatchCoverNone;

  /// No description provided for @sbatchNextEpisodes.
  ///
  /// In fr, this message translates to:
  /// **'Suivant : les épisodes'**
  String get sbatchNextEpisodes;

  /// No description provided for @sbatchNextReview.
  ///
  /// In fr, this message translates to:
  /// **'Suivant : vérifier'**
  String get sbatchNextReview;

  /// No description provided for @sbatchBack.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get sbatchBack;

  /// No description provided for @sbatchEpisodesIntro.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez tous vos fichiers d’un coup. Pendant l’envoi, donnez à chaque épisode son titre et une courte description.'**
  String get sbatchEpisodesIntro;

  /// No description provided for @sbatchAddAudios.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des audios'**
  String get sbatchAddAudios;

  /// No description provided for @sbatchAddVideos.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des vidéos'**
  String get sbatchAddVideos;

  /// No description provided for @sbatchAddMore.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter d’autres épisodes'**
  String get sbatchAddMore;

  /// No description provided for @sbatchOnline.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 épisode déjà en ligne : les nouveaux viennent à la suite.} other{{count} épisodes déjà en ligne : les nouveaux viennent à la suite.}}'**
  String sbatchOnline(int count);

  /// No description provided for @sbatchEpisodeN.
  ///
  /// In fr, this message translates to:
  /// **'Épisode {n}'**
  String sbatchEpisodeN(int n);

  /// No description provided for @sbatchEpisodeTitleHint.
  ///
  /// In fr, this message translates to:
  /// **'Titre de l’épisode'**
  String get sbatchEpisodeTitleHint;

  /// No description provided for @sbatchEpisodeDescHint.
  ///
  /// In fr, this message translates to:
  /// **'Description (conseillée)'**
  String get sbatchEpisodeDescHint;

  /// No description provided for @sbatchToComplete.
  ///
  /// In fr, this message translates to:
  /// **'À compléter'**
  String get sbatchToComplete;

  /// No description provided for @sbatchWaiting.
  ///
  /// In fr, this message translates to:
  /// **'En attente d’envoi…'**
  String get sbatchWaiting;

  /// No description provided for @sbatchSaved.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé et enregistré en brouillon.'**
  String get sbatchSaved;

  /// No description provided for @sbatchSavedProcessing.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé et enregistré ; conversion en cours.'**
  String get sbatchSavedProcessing;

  /// No description provided for @sbatchRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get sbatchRemove;

  /// No description provided for @sbatchRemoveTitle.
  ///
  /// In fr, this message translates to:
  /// **'Retirer cet épisode ?'**
  String get sbatchRemoveTitle;

  /// No description provided for @sbatchRemoveBody.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » sera retiré de la série.'**
  String sbatchRemoveBody(String title);

  /// No description provided for @sbatchRetry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get sbatchRetry;

  /// No description provided for @sbatchDragHint.
  ///
  /// In fr, this message translates to:
  /// **'Maintenez ≡ et glissez pour changer l’ordre.'**
  String get sbatchDragHint;

  /// No description provided for @sbatchErrNoEpisode.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez au moins un fichier audio ou vidéo.'**
  String get sbatchErrNoEpisode;

  /// No description provided for @sbatchErrUploading.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 fichier est encore en cours d’envoi : patientez, le bouton s’activera tout seul.} other{{count} fichiers sont encore en cours d’envoi : patientez, le bouton s’activera tout seul.}}'**
  String sbatchErrUploading(int count);

  /// No description provided for @sbatchErrNoTitle.
  ///
  /// In fr, this message translates to:
  /// **'Épisode {n} : ajoutez un titre.'**
  String sbatchErrNoTitle(int n);

  /// No description provided for @sbatchErrFailed.
  ///
  /// In fr, this message translates to:
  /// **'Épisode {n} : le fichier n’a pas pu être envoyé ou lu. Réessayez ou retirez-le.'**
  String sbatchErrFailed(int n);

  /// No description provided for @sbatchReviewIntro.
  ///
  /// In fr, this message translates to:
  /// **'Dernier coup d’œil : les épisodes seront publiés dans cet ordre. Touchez un épisode pour le modifier.'**
  String get sbatchReviewIntro;

  /// No description provided for @sbatchSummary.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 nouvel épisode · {duration}} other{{count} nouveaux épisodes · {duration}}}'**
  String sbatchSummary(int count, String duration);

  /// No description provided for @sbatchNoTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sans titre'**
  String get sbatchNoTitle;

  /// No description provided for @sbatchNoDescription.
  ///
  /// In fr, this message translates to:
  /// **'sans description'**
  String get sbatchNoDescription;

  /// No description provided for @sbatchPublishAll.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Publier l’épisode} other{Publier les {count} épisodes}}'**
  String sbatchPublishAll(int count);

  /// No description provided for @sbatchKeepDraft.
  ///
  /// In fr, this message translates to:
  /// **'Garder en brouillon'**
  String get sbatchKeepDraft;

  /// No description provided for @sbatchPublished.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Épisode publié.} other{{count} épisodes publiés.}}'**
  String sbatchPublished(int count);

  /// No description provided for @sbatchPublishedProcessing.
  ///
  /// In fr, this message translates to:
  /// **'Publié : les épisodes encore en conversion apparaîtront dès qu’ils seront prêts.'**
  String get sbatchPublishedProcessing;

  /// No description provided for @sbatchDraftKept.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon enregistré. Reprenez-le quand vous voulez depuis Mon espace.'**
  String get sbatchDraftKept;

  /// No description provided for @sbatchLeaveTitle.
  ///
  /// In fr, this message translates to:
  /// **'Des fichiers sont encore en cours d’envoi'**
  String get sbatchLeaveTitle;

  /// No description provided for @sbatchLeaveBody.
  ///
  /// In fr, this message translates to:
  /// **'Si vous quittez maintenant, ces envois s’arrêtent. Les épisodes déjà envoyés restent enregistrés en brouillon.'**
  String get sbatchLeaveBody;

  /// No description provided for @sbatchLeaveConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Quitter quand même'**
  String get sbatchLeaveConfirm;

  /// No description provided for @sbatchLeaveStay.
  ///
  /// In fr, this message translates to:
  /// **'Rester'**
  String get sbatchLeaveStay;

  /// No description provided for @sbatchChooseTitle.
  ///
  /// In fr, this message translates to:
  /// **'Que voulez-vous publier ?'**
  String get sbatchChooseTitle;

  /// No description provided for @sbatchChooseMessage.
  ///
  /// In fr, this message translates to:
  /// **'Un message seul'**
  String get sbatchChooseMessage;

  /// No description provided for @sbatchChooseSeries.
  ///
  /// In fr, this message translates to:
  /// **'Une série (plusieurs épisodes)'**
  String get sbatchChooseSeries;

  /// No description provided for @sbatchChoosePodcast.
  ///
  /// In fr, this message translates to:
  /// **'Un podcast (plusieurs épisodes)'**
  String get sbatchChoosePodcast;

  /// No description provided for @sbatchPublishCta.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get sbatchPublishCta;

  /// No description provided for @sbatchInProgress.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{« {title} » : 1 épisode en brouillon} other{« {title} » : {count} épisodes en brouillon}}'**
  String sbatchInProgress(int count, String title);

  /// No description provided for @sbatchResume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get sbatchResume;

  /// No description provided for @sbatchDrafts.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 brouillon} other{{count} brouillons}}'**
  String sbatchDrafts(int count);

  /// No description provided for @shelfEpisodesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Épisodes'**
  String get shelfEpisodesTitle;

  /// No description provided for @shelfEpisodes.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun épisode} =1{1 épisode} other{{count} épisodes}}'**
  String shelfEpisodes(int count);

  /// No description provided for @shelfOnline.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 en ligne} other{{count} en ligne}}'**
  String shelfOnline(int count);

  /// No description provided for @shelfEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get shelfEdit;

  /// No description provided for @shelfReorder.
  ///
  /// In fr, this message translates to:
  /// **'Ordre'**
  String get shelfReorder;

  /// No description provided for @shelfDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get shelfDelete;

  /// No description provided for @shelfReorderHint.
  ///
  /// In fr, this message translates to:
  /// **'Maintenez ≡ et glissez les épisodes, puis enregistrez.'**
  String get shelfReorderHint;

  /// No description provided for @shelfSaveOrder.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer l’ordre'**
  String get shelfSaveOrder;

  /// No description provided for @shelfOrderSaved.
  ///
  /// In fr, this message translates to:
  /// **'Ordre enregistré.'**
  String get shelfOrderSaved;

  /// No description provided for @shelfDraftsBanner.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 épisode attend en brouillon.} other{{count} épisodes attendent en brouillon.}}'**
  String shelfDraftsBanner(int count);

  /// No description provided for @shelfPublishDrafts.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Publier} other{Tout publier}}'**
  String shelfPublishDrafts(int count);

  /// No description provided for @shelfEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun épisode pour le moment'**
  String get shelfEmptyTitle;

  /// No description provided for @shelfEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez vos fichiers : chacun aura son titre et sa description.'**
  String get shelfEmptyBody;

  /// No description provided for @shelfNotEmptyNote.
  ///
  /// In fr, this message translates to:
  /// **'Pour supprimer cette série, retirez d’abord ses épisodes.'**
  String get shelfNotEmptyNote;

  /// No description provided for @shelfEditSeriesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la série'**
  String get shelfEditSeriesTitle;

  /// No description provided for @shelfEditPodcastTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le podcast'**
  String get shelfEditPodcastTitle;

  /// No description provided for @shelfSaved.
  ///
  /// In fr, this message translates to:
  /// **'Modifications enregistrées.'**
  String get shelfSaved;

  /// No description provided for @shelfNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Cette série n’existe plus.'**
  String get shelfNotFound;

  /// No description provided for @publishSectionTitle.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get publishSectionTitle;

  /// No description provided for @publishTileMessage.
  ///
  /// In fr, this message translates to:
  /// **'Message'**
  String get publishTileMessage;

  /// No description provided for @publishTileMessageSub.
  ///
  /// In fr, this message translates to:
  /// **'Un seul fichier'**
  String get publishTileMessageSub;

  /// No description provided for @publishTileSeries.
  ///
  /// In fr, this message translates to:
  /// **'Série'**
  String get publishTileSeries;

  /// No description provided for @publishTilePodcast.
  ///
  /// In fr, this message translates to:
  /// **'Podcast'**
  String get publishTilePodcast;

  /// No description provided for @publishTileManySub.
  ///
  /// In fr, this message translates to:
  /// **'Plusieurs épisodes'**
  String get publishTileManySub;

  /// No description provided for @allTestimoniesEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun témoignage publié pour le moment.'**
  String get allTestimoniesEmpty;

  /// No description provided for @welcomeFollowTitle.
  ///
  /// In fr, this message translates to:
  /// **'Qui voulez-vous suivre ?'**
  String get welcomeFollowTitle;

  /// No description provided for @welcomeTabChurches.
  ///
  /// In fr, this message translates to:
  /// **'Églises'**
  String get welcomeTabChurches;

  /// No description provided for @welcomeTabServants.
  ///
  /// In fr, this message translates to:
  /// **'Serviteurs'**
  String get welcomeTabServants;

  /// No description provided for @welcomeSearchServant.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un serviteur'**
  String get welcomeSearchServant;

  /// No description provided for @welcomeNoServants.
  ///
  /// In fr, this message translates to:
  /// **'Aucun serviteur pour le moment.'**
  String get welcomeNoServants;

  /// No description provided for @welcomeNoServantResult.
  ///
  /// In fr, this message translates to:
  /// **'Aucun serviteur trouvé.'**
  String get welcomeNoServantResult;

  /// No description provided for @welcomeAllServants.
  ///
  /// In fr, this message translates to:
  /// **'Tous les serviteurs'**
  String get welcomeAllServants;

  /// No description provided for @welcomeContinue.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get welcomeContinue;

  /// No description provided for @welcomeFollowCountAndContinue.
  ///
  /// In fr, this message translates to:
  /// **'Suivre {count} et continuer'**
  String welcomeFollowCountAndContinue(int count);

  /// No description provided for @welcomeNeedsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Que vivez-vous en ce moment ?'**
  String get welcomeNeedsTitle;

  /// No description provided for @welcomeNeedsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Si vous le souhaitez, choisissez : votre accueil vous proposera des messages pour vous accompagner.'**
  String get welcomeNeedsSubtitle;

  /// No description provided for @welcomeNeedsPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Ce choix reste sur votre téléphone. Vous pourrez le changer depuis l’accueil.'**
  String get welcomeNeedsPrivate;

  /// No description provided for @welcomeStart.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get welcomeStart;

  /// No description provided for @welcomeStepSemantics.
  ///
  /// In fr, this message translates to:
  /// **'Étape {step} sur {total}'**
  String welcomeStepSemantics(int step, int total);

  /// No description provided for @homeFollowCardTitle.
  ///
  /// In fr, this message translates to:
  /// **'Suivez vos églises et serviteurs'**
  String get homeFollowCardTitle;

  /// No description provided for @homeFollowCardMessage.
  ///
  /// In fr, this message translates to:
  /// **'Leurs nouveaux messages arriveront ici, en premier.'**
  String get homeFollowCardMessage;

  /// No description provided for @homeFollowCardAction.
  ///
  /// In fr, this message translates to:
  /// **'Choisir qui suivre'**
  String get homeFollowCardAction;

  /// No description provided for @homeNeedsCardTitle.
  ///
  /// In fr, this message translates to:
  /// **'Que vivez-vous en ce moment ?'**
  String get homeNeedsCardTitle;

  /// No description provided for @homeNeedsCardMessage.
  ///
  /// In fr, this message translates to:
  /// **'Un toucher suffit : votre accueil s’adapte. Ce choix reste sur votre téléphone.'**
  String get homeNeedsCardMessage;

  /// No description provided for @homeNeedsCardAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout voir'**
  String get homeNeedsCardAll;

  /// No description provided for @homeNeedsReviewTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vivez-vous toujours ceci ?'**
  String get homeNeedsReviewTitle;

  /// No description provided for @homeNeedsReviewKeep.
  ///
  /// In fr, this message translates to:
  /// **'Oui, toujours'**
  String get homeNeedsReviewKeep;

  /// No description provided for @homeNeedsReviewChange.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get homeNeedsReviewChange;

  /// No description provided for @homeCardClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get homeCardClose;

  /// No description provided for @homeNeedsEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get homeNeedsEdit;

  /// No description provided for @homeForYou.
  ///
  /// In fr, this message translates to:
  /// **'Pour vous'**
  String get homeForYou;

  /// No description provided for @homeForYouSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Selon ce que vous vivez et ce que vous écoutez'**
  String get homeForYouSubtitle;

  /// No description provided for @homeForYouBecauseNeed.
  ///
  /// In fr, this message translates to:
  /// **'Vous vivez : {need}'**
  String homeForYouBecauseNeed(String need);

  /// No description provided for @homeForYouBecauseListened.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez écouté {name}'**
  String homeForYouBecauseListened(String name);

  /// No description provided for @homeDiscoverForYou.
  ///
  /// In fr, this message translates to:
  /// **'Églises et serviteurs pour vous'**
  String get homeDiscoverForYou;

  /// No description provided for @homeDiscoverForYouSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Que vous ne suivez pas encore'**
  String get homeDiscoverForYouSubtitle;

  /// No description provided for @homeDiscoverServant.
  ///
  /// In fr, this message translates to:
  /// **'Serviteur'**
  String get homeDiscoverServant;

  /// No description provided for @companionChannelName.
  ///
  /// In fr, this message translates to:
  /// **'Suggestions'**
  String get companionChannelName;

  /// No description provided for @companionChannelDescription.
  ///
  /// In fr, this message translates to:
  /// **'Un message à reprendre ou pour ce que vous vivez, une fois de temps en temps'**
  String get companionChannelDescription;

  /// No description provided for @companionResumeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Reprenez votre écoute'**
  String get companionResumeTitle;

  /// No description provided for @companionResumeBody.
  ///
  /// In fr, this message translates to:
  /// **'Il vous reste {duration} de « {title} »'**
  String companionResumeBody(String duration, String title);

  /// No description provided for @companionResumeBodyShort.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez pas fini « {title} »'**
  String companionResumeBodyShort(String title);

  /// No description provided for @companionNeedsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Un message pour ce que vous vivez'**
  String get companionNeedsTitle;

  /// No description provided for @companionNeedsBody.
  ///
  /// In fr, this message translates to:
  /// **'Des messages choisis pour vous, à écouter quand vous le souhaitez.'**
  String get companionNeedsBody;

  /// No description provided for @profileSuggestions.
  ///
  /// In fr, this message translates to:
  /// **'Suggestions'**
  String get profileSuggestions;

  /// No description provided for @profileSuggestionsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Une notification de temps en temps, jamais la nuit'**
  String get profileSuggestionsSubtitle;

  /// No description provided for @companionSettingsPhone.
  ///
  /// In fr, this message translates to:
  /// **'Sur ce téléphone'**
  String get companionSettingsPhone;

  /// No description provided for @companionSettingsPhoneFooter.
  ///
  /// In fr, this message translates to:
  /// **'Au plus une suggestion par jour, entre 7 h et 20 h. Ce que vous vivez reste sur ce téléphone.'**
  String get companionSettingsPhoneFooter;

  /// No description provided for @companionSettingsAccount.
  ///
  /// In fr, this message translates to:
  /// **'Avec votre compte'**
  String get companionSettingsAccount;

  /// No description provided for @companionSettingsAccountFooter.
  ///
  /// In fr, this message translates to:
  /// **'Envoyées selon les églises et serviteurs que vous suivez et ce que vous écoutez.'**
  String get companionSettingsAccountFooter;

  /// No description provided for @companionSettingsLoginFooter.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour recevoir aussi ces suggestions.'**
  String get companionSettingsLoginFooter;

  /// No description provided for @companionSettingsOffFooter.
  ///
  /// In fr, this message translates to:
  /// **'Activez « Notifications Eclesify » dans le Profil pour recevoir les suggestions.'**
  String get companionSettingsOffFooter;

  /// No description provided for @companionResume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre l\'écoute'**
  String get companionResume;

  /// No description provided for @companionResumeSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Un message commencé et pas fini'**
  String get companionResumeSubtitle;

  /// No description provided for @companionNeeds.
  ///
  /// In fr, this message translates to:
  /// **'Pour ce que vous vivez'**
  String get companionNeeds;

  /// No description provided for @companionNeedsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Des messages sur ce que vous avez choisi'**
  String get companionNeedsSubtitle;

  /// No description provided for @companionPopular.
  ///
  /// In fr, this message translates to:
  /// **'Populaire chez vous'**
  String get companionPopular;

  /// No description provided for @companionPopularSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Le message le plus écouté de vos églises'**
  String get companionPopularSubtitle;

  /// No description provided for @companionTestimony.
  ///
  /// In fr, this message translates to:
  /// **'Témoignages'**
  String get companionTestimony;

  /// No description provided for @companionTestimonySubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Quand un message écouté touche des vies'**
  String get companionTestimonySubtitle;

  /// No description provided for @companionNeedsTeachingBody.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » · {author}'**
  String companionNeedsTeachingBody(String title, String author);

  /// No description provided for @offlineTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes hors connexion'**
  String get offlineTitle;

  /// No description provided for @offlineMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les pages déjà visitées restent consultables, et vos messages téléchargés s’écoutent sans réseau.'**
  String get offlineMessage;

  /// No description provided for @offlineOpenDownloads.
  ///
  /// In fr, this message translates to:
  /// **'Accéder à mes téléchargements'**
  String get offlineOpenDownloads;

  /// No description provided for @offlineDownloadsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun message téléchargé pour l’instant} =1{1 message téléchargé} other{{count} messages téléchargés}}'**
  String offlineDownloadsCount(int count);

  /// No description provided for @offlineAutoRetry.
  ///
  /// In fr, this message translates to:
  /// **'La page se recharge d’elle-même au retour du réseau.'**
  String get offlineAutoRetry;

  /// No description provided for @offlineBanner.
  ///
  /// In fr, this message translates to:
  /// **'Hors connexion · pages enregistrées'**
  String get offlineBanner;

  /// No description provided for @onlineBanner.
  ///
  /// In fr, this message translates to:
  /// **'Connexion rétablie'**
  String get onlineBanner;

  /// Lecteur d'un message YouTube : vidéo illisible dans l'app (privée, supprimée, intégration interdite)
  ///
  /// In fr, this message translates to:
  /// **'Cette vidéo YouTube ne peut pas être lue dans Eclesify.'**
  String get youtubeUnavailable;

  /// No description provided for @youtubeOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir dans YouTube'**
  String get youtubeOpen;

  /// No description provided for @homeFilterFilms.
  ///
  /// In fr, this message translates to:
  /// **'Films'**
  String get homeFilterFilms;

  /// No description provided for @homeFilterDocumentaries.
  ///
  /// In fr, this message translates to:
  /// **'Documentaires'**
  String get homeFilterDocumentaries;

  /// No description provided for @homeFilterDramas.
  ///
  /// In fr, this message translates to:
  /// **'Dramas'**
  String get homeFilterDramas;

  /// No description provided for @homeFilms.
  ///
  /// In fr, this message translates to:
  /// **'Films et séries'**
  String get homeFilms;

  /// No description provided for @homeFilmsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Films, documentaires et dramas des ministères'**
  String get homeFilmsSubtitle;

  /// No description provided for @homeGenreEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Rien pour l’instant'**
  String get homeGenreEmptyTitle;

  /// No description provided for @homeGenreEmptyMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les ministères n’ont encore rien publié ici. Revenez bientôt.'**
  String get homeGenreEmptyMessage;

  /// No description provided for @filmGenre.
  ///
  /// In fr, this message translates to:
  /// **'{genre, select, FILM{Film} DOCUMENTARY{Documentaire} DRAMA{Drama} other{Vidéo}}'**
  String filmGenre(String genre);

  /// No description provided for @filmAgeBadge.
  ///
  /// In fr, this message translates to:
  /// **'{rating, select, AGE_12{12+} AGE_16{16+} other{Tous publics}}'**
  String filmAgeBadge(String rating);

  /// No description provided for @filmAgeLong.
  ///
  /// In fr, this message translates to:
  /// **'{rating, select, AGE_12{Déconseillé aux moins de 12 ans} AGE_16{Déconseillé aux moins de 16 ans} other{Tout public}}'**
  String filmAgeLong(String rating);

  /// No description provided for @filmEpisodes.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 épisode} other{{count} épisodes}}'**
  String filmEpisodes(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
