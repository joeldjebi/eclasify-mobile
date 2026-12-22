// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get commonOk => 'OK';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonClose => 'Close';

  @override
  String get commonRetry => 'Try again';

  @override
  String get commonSave => 'Save';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonShare => 'Share';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonSeeAll => 'See all';

  @override
  String get commonBack => 'Back';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageAutomatic => 'Automatic (phone language)';

  @override
  String get languageAutomaticShort => 'Automatic';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSheetHint =>
      'The app and its content are shown in this language. Messages published in another language stay visible.';

  @override
  String get languageSyncFailed =>
      'Language changed on this phone. It will be saved to your account next time you’re online.';

  @override
  String contentLanguageBadgeSemantics(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'fr': 'Message in French',
      'en': 'Message in English',
      'other': 'Message in another language',
    });
    return '$_temp0';
  }

  @override
  String get contentLanguageFilterAll => 'All languages';

  @override
  String get contentLanguageFilterLabel => 'Message language';

  @override
  String get appTitle => 'Eclesify';

  @override
  String liveInAppNotice(String church, String title) {
    return '$church is live: $title';
  }

  @override
  String get liveInAppNoticeWatch => 'Watch';

  @override
  String loginNewCodeSent(String phone) {
    return 'New code sent to $phone.';
  }

  @override
  String get loginLater => 'Later';

  @override
  String get loginTagline => 'Hear the Word, wherever you are.';

  @override
  String get loginIntro =>
      'Sign in to follow your churches, download teachings and donate.';

  @override
  String get loginPhoneLabel => 'Phone number';

  @override
  String get loginGetCode => 'Get a code';

  @override
  String get loginContinueWithoutAccount => 'Continue without an account';

  @override
  String get loginCodeSentTo => 'Code sent by text to ';

  @override
  String get authDeletionCancelledWelcome =>
      'Welcome back! Your account deletion has been cancelled.';

  @override
  String loginResendIn(String time) {
    return 'Resend code in $time';
  }

  @override
  String get loginResend => 'Resend code';

  @override
  String get loginCodeTitle => 'Enter the code';

  @override
  String get loginEditNumber => 'Edit';

  @override
  String get loginChangeNumber => 'Change number';

  @override
  String get loginCodeNotReceived => 'Didn’t get the code?';

  @override
  String get codeHelpResendSms => 'Resend the text';

  @override
  String get codeHelpResendFromLogin =>
      'Go back to the sign-in screen and request a new code';

  @override
  String codeHelpAvailableIn(String time) {
    return 'Available in $time';
  }

  @override
  String get codeHelpResendSameNumber => 'Get a new code on the same number';

  @override
  String get codeHelpVoiceTag => 'CALL';

  @override
  String get codeHelpVoiceTitle => 'Get a voice call';

  @override
  String get codeHelpVoiceDesc => 'An automated call reads the code to you';

  @override
  String get codeHelpVoiceUnavailable =>
      'Voice calls aren’t available yet. Resend the text or use your recovery email.';

  @override
  String get codeHelpEmailTitle => 'Get a code by email';

  @override
  String get codeHelpEmailDesc =>
      'Sent to your recovery email, if you’ve added one';

  @override
  String get codeHelpCheckNumberTitle => 'Check the number you entered';

  @override
  String get codeHelpCheckNumberDesc => 'A wrong digit is easy to type';

  @override
  String get codeHelpTitle => 'Didn’t get the code?';

  @override
  String get codeHelpLead => 'Choose another way to receive it.';

  @override
  String codeHelpLeadWithPhone(String phone) {
    return 'It was sent to $phone. Choose another way to receive it.';
  }

  @override
  String get codeHelpLostNumber => 'No longer have access to this number?';

  @override
  String get codeHelpChangedNumber => 'I’ve changed my number';

  @override
  String get recoverInvalidEmail => 'Please enter a valid email address.';

  @override
  String get recoverEmailResent => 'New email sent.';

  @override
  String get recoverDone =>
      'Account recovered: your new number has been saved.';

  @override
  String get recoverTitle => 'Recover my account';

  @override
  String get recoverEmailLead =>
      'Enter the recovery email you added to your profile. We’ll send a code there.';

  @override
  String get recoverCheckEmailTitle => 'Check your email';

  @override
  String recoverCheckEmailLead(String email) {
    return 'Enter the code sent to $email. It’s valid for 15 minutes.';
  }

  @override
  String get recoverNewNumberTitle => 'Your new number';

  @override
  String get recoverNewNumberLead =>
      'It will replace the old one for signing in.';

  @override
  String get recoverSmsTitle => 'Text message code';

  @override
  String recoverSmsLead(String phone) {
    return 'Enter the code sent to $phone.';
  }

  @override
  String get recoverSmsNewNumber => 'your new number';

  @override
  String recoverStep(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get recoverEmailLabel => 'Recovery email';

  @override
  String get recoverEmailPlaceholder => 'awa@example.com';

  @override
  String get recoverNoEmail =>
      'No recovery email? Contact support: we’ll confirm your identity with your church.';

  @override
  String recoverResendEmailIn(String time) {
    return 'Resend email in $time';
  }

  @override
  String get recoverResendEmail => 'Resend email';

  @override
  String get recoverNothingReceived =>
      'Nothing yet? Check your spam folder, or double-check the address you entered.';

  @override
  String get recoverNewNumberLabel => 'New number';

  @override
  String get recoverNewNumberHint =>
      'One last text code will confirm this number. You’ll then get back your churches, downloads and donations.';

  @override
  String recoverResendSmsIn(String time) {
    return 'Resend text in $time';
  }

  @override
  String get recoverGetSmsCode => 'Get a text code';

  @override
  String get avatarUnsupportedFormat =>
      'This format isn’t supported: please choose a JPEG, PNG or WebP photo.';

  @override
  String get avatarTooLarge => 'This photo is too large: 5 MB maximum.';

  @override
  String get avatarTitle => 'Profile photo';

  @override
  String get avatarTakePhoto => 'Take a selfie';

  @override
  String get avatarSheetMessage =>
      'Your photo is a selfie: it also appears on your intercessor and servant profiles.';

  @override
  String get avatarSelfieLabel => 'Your photo';

  @override
  String get avatarSelfieTake => 'Take my selfie';

  @override
  String get avatarSelfieChange => 'Change my selfie';

  @override
  String get avatarSelfieNote =>
      'It’s the same photo everywhere: your selfie. Optional.';

  @override
  String get avatarRemovePhoto => 'Remove photo';

  @override
  String get avatarRemoved => 'Profile photo removed.';

  @override
  String get avatarPermissionDenied =>
      'To choose a photo, allow Eclesify in your phone’s settings.';

  @override
  String get avatarCameraUnavailable =>
      'The camera won’t open right now. Please try again in a moment.';

  @override
  String get avatarUpdated => 'Profile photo updated.';

  @override
  String get avatarInitialsSemantics => 'Profile photo: initials';

  @override
  String get avatarUploading => 'Uploading photo';

  @override
  String get avatarChange => 'Change profile photo';

  @override
  String get avatarMyProfile => 'My profile';

  @override
  String get editProfileSaved => 'Profile saved.';

  @override
  String get profileEdit => 'Edit profile';

  @override
  String get editProfileUploadingPhoto => 'Uploading photo…';

  @override
  String get editProfileAddPhoto => 'Add a photo';

  @override
  String get editProfileChangePhoto => 'Change photo';

  @override
  String get editProfileFirstName => 'First name';

  @override
  String get editProfileLastName => 'Last name';

  @override
  String get editProfileRecoveryEmail => 'Recovery email (optional)';

  @override
  String get editProfileRecoveryEmailHint =>
      'If you lose your number, it lets you recover your account and your downloads.';

  @override
  String get profileNoPhone => 'None';

  @override
  String get editProfileChange => 'Change';

  @override
  String get deleteAccountTitle => 'Delete my account';

  @override
  String get phoneChangeLead =>
      'The churches you follow, your downloads and your donations stay on your account.';

  @override
  String get phoneChangeCurrent => 'Current number';

  @override
  String get phoneChangeHint =>
      'We’ll text a code to this new number to confirm it’s yours.';

  @override
  String get phoneChangeCodeSentTo => 'Code sent to ';

  @override
  String get phoneChangeConfirmed => 'New number confirmed.';

  @override
  String get phoneChangeEditNumber => 'Edit number';

  @override
  String get deleteNewCodeSent => 'New code sent.';

  @override
  String get deleteImmediateConfirmTitle => 'Delete right away?';

  @override
  String get deleteImmediateConfirmBody =>
      'Your account will be erased immediately. This can’t be undone.';

  @override
  String get deleteIntroLead =>
      'This can’t be undone. You can still listen without an account.';

  @override
  String get deleteCodeWillBeSent => 'We’ll text you a confirmation code.';

  @override
  String get deleteWillBeDeleted => 'WILL BE DELETED';

  @override
  String get deleteItemProfile => 'Your profile, photo and phone number';

  @override
  String get deleteItemFollows =>
      'The churches and preachers you follow, your likes';

  @override
  String get deleteItemHistory => 'Your listening history and resume points';

  @override
  String get deleteItemComments =>
      'Your comments (replaced with “Comment deleted”)';

  @override
  String get deleteWillBeKept => 'WILL BE KEPT';

  @override
  String get deleteKeptReceipts =>
      'Receipts for your donations, without your name or number, for the churches’ accounts.';

  @override
  String get deleteWhyLeaving => 'Why are you leaving? (optional)';

  @override
  String get deleteUnderstand => 'I understand that deletion is permanent.';

  @override
  String get deleteConfirmTitle => 'Confirm deletion';

  @override
  String deleteEnterSmsCode(String phone) {
    return 'Enter the code we texted to $phone.';
  }

  @override
  String get deleteAccountNumber => 'your account’s number';

  @override
  String get deleteEnterPassword => 'Enter your account password.';

  @override
  String deleteInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Delete in $days days',
      one: 'Delete in 1 day',
    );
    return '$_temp0';
  }

  @override
  String get deleteImmediately => 'Delete right away';

  @override
  String get deletePassword => 'Password';

  @override
  String deleteScheduledInfo(String date) {
    return 'You’ll be signed out everywhere. Changed your mind? Sign back in before $date and the deletion will be cancelled.';
  }

  @override
  String get deleteImmediateInfo =>
      'Your account is erased immediately, with no way back.';

  @override
  String get deleteDoneDeleted => 'Your account has been deleted';

  @override
  String get deleteDoneScheduled => 'Deletion scheduled';

  @override
  String get deleteDoneDeletedBody =>
      'Your personal data has been erased. Thank you for listening to the Word with Eclesify. You can keep listening without an account.';

  @override
  String deleteDoneScheduledBody(String date) {
    return 'Your account will be deleted on $date. You’ve been signed out of all your devices. To cancel, simply sign back in with your number before that date.';
  }

  @override
  String get deleteDoneScheduledBodyNoDate =>
      'Your account will be deleted in 30 days. You’ve been signed out of all your devices. To cancel, simply sign back in with your number before then.';

  @override
  String get deleteFinish => 'Done';

  @override
  String get deleteBlockedTitle => 'One step before deleting your account';

  @override
  String deleteBlockedSoleAdmin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'these ministries',
      one: 'this ministry',
    );
    return 'You’re the only administrator of $_temp0. First appoint another administrator from the back office (Team), then try again.';
  }

  @override
  String get deleteReasonNotUseful => 'I don’t use the app anymore';

  @override
  String get deleteReasonPrivacy => 'I’m worried about my data';

  @override
  String get deleteReasonNotifications => 'Too many notifications';

  @override
  String get deleteReasonOtherAccount => 'I have another account';

  @override
  String get deleteReasonTechnical => 'The app doesn’t work well';

  @override
  String get deleteReasonOther => 'Another reason';

  @override
  String get audioNotificationChannelName => 'Eclesify playback';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileBackHome => 'Home';

  @override
  String get profileWelcome => 'Welcome';

  @override
  String get profileListeningWithoutAccount => 'Listening without an account';

  @override
  String profileFollowedChurches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count churches followed',
      one: '1 church followed',
      zero: 'No churches followed',
    );
    return '$_temp0';
  }

  @override
  String get profileSignInWithNumber => 'Sign in with my number';

  @override
  String get profileMyChurch => 'My church';

  @override
  String get profileAppearance => 'Appearance';

  @override
  String get profileAppearanceFooter =>
      'Automatic follows your phone’s setting (light by day, dark in the evening if enabled).';

  @override
  String get profileAppearanceAutomatic => 'Automatic';

  @override
  String get profileAppearanceLight => 'Light';

  @override
  String get profileAppearanceDark => 'Dark';

  @override
  String get profileDownloads => 'Downloads';

  @override
  String profileDownloadsUsed(String size) {
    return '$size used on this phone.';
  }

  @override
  String get profileDownloadsFooter =>
      'Each message’s size is shown before you download it.';

  @override
  String get profileWifiOnly => 'Wi-Fi only';

  @override
  String get profileWifiOnlySubtitle => 'Saves your mobile data';

  @override
  String get profileAutoDownload => 'Download new messages';

  @override
  String get profilePlayback => 'Playback';

  @override
  String get profileMySpace => 'My space';

  @override
  String get profilePlaybackData => 'Playback & data';

  @override
  String get profilePreferences => 'Preferences';

  @override
  String get profileLiveReminderFooter =>
      'A reminder 10 min before scheduled lives.';

  @override
  String get profileDataSaver => 'Data saver';

  @override
  String get profileDataAuto => 'Auto';

  @override
  String get profileDataEco => 'Saver';

  @override
  String get profileDataMax => 'Max';

  @override
  String get profileDataAutoFooter =>
      'Auto: quality adapts to your network. On mobile data, audio is light and video is capped at 360p.';

  @override
  String get profileDataEcoFooter =>
      'Saver: light audio and 240p video on every network. The next episode is not preloaded.';

  @override
  String get profileDataMaxFooter =>
      'Max quality: best audio and video quality on any network. Uses more data.';

  @override
  String get profileVideoAudioMobile => 'Video as audio only';

  @override
  String get profileVideoAudioMobileSubtitle =>
      'On mobile data, videos start without the picture';

  @override
  String get profileAutoDownloadSubtitle =>
      'The latest messages from your churches';

  @override
  String get profileNotifications => 'Notifications';

  @override
  String get profileNotificationsFooter =>
      'A reminder 10 min before scheduled lives. On iPhone, the “live now” alert arrives when Eclesify is open or was just closed.';

  @override
  String get profileLiveAlerts => 'Eclesify notifications';

  @override
  String get profileLiveAlertsSubtitle =>
      'Lives, news, announcements and suggestions';

  @override
  String get profileMySeeds => 'My donations';

  @override
  String get profileReceipts => 'Receipts';

  @override
  String get profileHelp => 'Help & contact';

  @override
  String get profileAbout => 'About';

  @override
  String get profileSignOut => 'Sign out';

  @override
  String get profileSignOutConfirmTitle => 'Sign out?';

  @override
  String get profileSignOutConfirmBody => 'Your downloads stay on this phone.';

  @override
  String get exploreTitle => 'Explore';

  @override
  String get exploreSearch => 'Search';

  @override
  String get exploreSearchPlaceholder => 'A need, a pastor, a church…';

  @override
  String get exploreByNeed => 'By need';

  @override
  String get exploreByFormat => 'By format';

  @override
  String get exploreFormatAudio => 'Audio';

  @override
  String get exploreFormatVideo => 'Video';

  @override
  String get exploreFormatSeries => 'Series & podcasts';

  @override
  String get exploreFormatShort => 'Short (< 10 min)';

  @override
  String get explorePastors => 'Pastors';

  @override
  String get exploreMostLiked => 'Most loved';

  @override
  String get exploreMostShared => 'Most shared';

  @override
  String get exploreRising => 'Rising';

  @override
  String get exploreVerifiedChurches => 'Verified churches';

  @override
  String exploreThemeSemantics(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ', $count messages',
      one: ', 1 message',
      zero: '',
    );
    return '$name$_temp0';
  }

  @override
  String get exploreThemeSoon => 'Coming soon';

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
  String get orgVerifiedMinistry => 'Verified ministry';

  @override
  String orgFollowers(String count) {
    return '$count followers';
  }

  @override
  String orgFollowLoginReason(String name) {
    return 'follow $name';
  }

  @override
  String get searchPlaceholder => 'Search';

  @override
  String get searchTabAll => 'All';

  @override
  String get searchTabTeachings => 'Sermons';

  @override
  String get searchTabPreachers => 'Pastors';

  @override
  String get searchTabChurches => 'Churches';

  @override
  String get searchEmptyTitle => 'Search';

  @override
  String get searchEmptyMessage =>
      'A need, a pastor, a church or the title of a message.';

  @override
  String get searchRecent => 'RECENT';

  @override
  String get searchClear => 'Clear';

  @override
  String get searchNoResults => 'No results';

  @override
  String searchNoResultsMessage(String query) {
    return 'Nothing matches “$query”.';
  }

  @override
  String searchResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String searchSeeAllTeachings(int count) {
    return 'See all $count sermons';
  }

  @override
  String get searchLanguageAll => 'All';

  @override
  String searchLanguageSemantics(String label, String value) {
    return '$label: $value';
  }

  @override
  String preacherTileFollowers(String count) {
    return '$count followers';
  }

  @override
  String preacherTileMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String get libraryTitle => 'Library';

  @override
  String get libraryMyProfile => 'My profile';

  @override
  String get libraryTabRecent => 'Recent';

  @override
  String get libraryTabFavorites => 'Favorites';

  @override
  String get libraryTabDownloads => 'Downloads';

  @override
  String get libraryTabSubscriptions => 'Following';

  @override
  String get libraryNoFavorites => 'No favorites yet';

  @override
  String get libraryNoFavoritesMessage => 'Tap ♥ on a message to find it here.';

  @override
  String libraryFavoritesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count loved messages',
      one: '1 loved message',
    );
    return '$_temp0';
  }

  @override
  String get libraryUnlike => 'Unlike';

  @override
  String get libraryNoDownloads => 'No downloads yet';

  @override
  String get libraryNoDownloadsMessage =>
      'Download a message from the player to listen offline. You’ll see its size first.';

  @override
  String libraryDownloadsSummary(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0 · $size on this phone';
  }

  @override
  String get libraryDownloadsWifiHint =>
      'Downloads on Wi-Fi only (you can change this in Profile). Swipe a row to free up space.';

  @override
  String get libraryDownloadsHint => 'Swipe a row to free up space.';

  @override
  String get libraryNoSubscriptions => 'Not following anyone yet';

  @override
  String get libraryNoSubscriptionsMessage =>
      'Follow pastors and churches from Explore.';

  @override
  String get libraryPastors => 'Pastors';

  @override
  String get libraryChurches => 'Churches';

  @override
  String get libraryFollowedSeries => 'Followed series';

  @override
  String get libraryNoHistory => 'Nothing played yet';

  @override
  String get libraryNoHistoryMessage =>
      'Messages you listen to will show up here, and playback will pick up right where you left off.';

  @override
  String libraryHistoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages played recently',
      one: '1 message played recently',
    );
    return '$_temp0';
  }

  @override
  String get libraryClear => 'Clear';

  @override
  String get libraryDelete => 'Delete';

  @override
  String get libraryRemovedFromPhone => 'Removed from this phone.';

  @override
  String get libraryAvailableOffline => 'Available offline';

  @override
  String rankingsMetricTrending(String count) {
    return '$count qualified listeners';
  }

  @override
  String rankingsMetricLikes(String count) {
    return '♥ $count likes';
  }

  @override
  String rankingsMetricShares(String count) {
    return '↗ $count shares opened';
  }

  @override
  String rankingsMetricRising(String count) {
    return '▲ $count listeners this week';
  }

  @override
  String get rankingsTheme => 'Theme';

  @override
  String get rankingsAllThemes => 'All themes';

  @override
  String get rankingsTitle => 'Charts';

  @override
  String get rankingsSubtitle =>
      'Unique qualified listeners, likes and opened shares';

  @override
  String rankingsDays(int days) {
    return '$days days';
  }

  @override
  String get rankingsThemeAll => 'Theme: All ▾';

  @override
  String get rankingsMediaAll => 'Audio + video';

  @override
  String get rankingsMediaAudio => 'Audio';

  @override
  String get rankingsMediaVideo => 'Video';

  @override
  String get rankingsEmpty => 'No rankings yet';

  @override
  String get rankingsEmptyMessage =>
      'No messages match these filters for this period.';

  @override
  String get rankingsProvisional =>
      'Provisional ranking based on recent messages: listening stats will arrive with the next server update.';

  @override
  String get rankingsFootnote =>
      'A listen counts once more than 25% of the message or 10 minutes has been played · one account = one listen per message · shares count when someone else opens them.';

  @override
  String get orgPageTitle => 'Church';

  @override
  String get orgTabMessages => 'Messages';

  @override
  String get orgTabSeries => 'Series';

  @override
  String get orgTabPastors => 'Pastors';

  @override
  String get orgTabAbout => 'About';

  @override
  String get orgNoMessages => 'No messages published yet';

  @override
  String orgChurchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count churches',
      one: '1 church',
    );
    return '$_temp0';
  }

  @override
  String orgUpcomingLive(String date) {
    return 'Live · $date';
  }

  @override
  String get orgListen => 'Listen';

  @override
  String get orgMyChurch => 'My church';

  @override
  String get orgChoose => 'Choose';

  @override
  String orgChurchesHeader(int count) {
    return 'Churches ($count)';
  }

  @override
  String get orgSeedsFooter =>
      'Donations go to the church’s verified account, never to an individual.';

  @override
  String channelFollowers(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted followers',
      one: '$formatted follower',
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
    );
    return '$_temp0';
  }

  @override
  String channelSeries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count series',
      one: '1 series',
    );
    return '$_temp0';
  }

  @override
  String get preacherPageTitle => 'Pastor';

  @override
  String get preacherSow => 'Donate';

  @override
  String preacherSeedsNote(String church) {
    return 'Donations go to $church, never to the pastor personally.';
  }

  @override
  String preacherChurches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Churches',
      one: 'Church',
    );
    return '$_temp0';
  }

  @override
  String get seriesPageTitle => 'Series';

  @override
  String get seriesKindPodcast => 'Podcast';

  @override
  String get seriesKindSeries => 'Series';

  @override
  String seriesEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String get seriesResume => 'Resume';

  @override
  String get seriesPlay => 'Play';

  @override
  String get seriesFollowing => 'Following';

  @override
  String get seriesFollow => 'Follow';

  @override
  String get seriesFollowLoginReason => 'follow this series';

  @override
  String get seriesDownloadAll => 'Download all';

  @override
  String get seriesDownloadLoginReason => 'download this series';

  @override
  String seriesDownloading(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Downloading $count episodes…',
      one: 'Downloading 1 episode…',
    );
    return '$_temp0';
  }

  @override
  String get seriesAvailableOffline => 'Series available offline.';

  @override
  String seriesEpisodeShort(int number) {
    return 'Ep. $number';
  }

  @override
  String get seriesEpisodeDone => 'finished';

  @override
  String get seriesPlayFromStart => 'Play from the start';

  @override
  String get seriesEpisodesTitle => 'Episodes';

  @override
  String get seriesDescriptionMore => 'More';

  @override
  String get seriesAboutTitle => 'About';

  @override
  String get liveSoon => 'Soon';

  @override
  String get liveToday => 'Today';

  @override
  String get liveTomorrow => 'Tomorrow';

  @override
  String liveDateTime(String day, String time) {
    return '$day · $time';
  }

  @override
  String get liveOnAir => 'Live';

  @override
  String get liveUpcoming => 'Coming up';

  @override
  String get liveReminderSet => 'Reminder set';

  @override
  String get liveRemindMe => 'Remind me';

  @override
  String liveFollowingReminder(String church) {
    return 'You follow $church, so you’ll get a reminder 10 minutes before the live.';
  }

  @override
  String get liveReminderConfirmed =>
      'Got it! We’ll remind you 10 minutes before the live.';

  @override
  String get liveReminderNeedsPermission =>
      'Allow Eclesify notifications in your phone settings to get the reminder.';

  @override
  String liveNowSemantics(String title) {
    return 'Live now: $title. Watch';
  }

  @override
  String get liveBadgeLabel => 'LIVE';

  @override
  String get liveWatchAction => 'Watch';

  @override
  String liveOrgOnAirSemantics(String church) {
    return '$church, live';
  }

  @override
  String get liveNow => 'Live now';

  @override
  String get liveEnded => 'Ended';

  @override
  String get liveEndedTitle => 'This live has ended';

  @override
  String get liveEndedMessage =>
      'Thanks for being there. It may be available as a replay.';

  @override
  String liveReplayOn(String platform) {
    return 'Watch again on $platform';
  }

  @override
  String get liveStartsSoon => 'The live starts soon';

  @override
  String get liveOnTikTok => 'This live is on TikTok';

  @override
  String get liveJoinTikTok => 'Join the live on TikTok';

  @override
  String get liveEmbedFailed => 'The player couldn’t start here';

  @override
  String liveWatchedOn(String platform) {
    return 'This live is on $platform';
  }

  @override
  String liveEmbedFailedMessage(String platform) {
    return 'Don’t worry, it’s still going on $platform.';
  }

  @override
  String liveWatchOn(String platform) {
    return 'Watch on $platform';
  }

  @override
  String liveOrgPageUnavailable(String church) {
    return '$church’s page isn’t available yet.';
  }

  @override
  String liveShareIsLive(String church) {
    return '$church is live';
  }

  @override
  String liveShareScheduled(String church, String when) {
    return '$church live$when';
  }

  @override
  String liveShareText(String lead, String title, String url) {
    return '$lead: $title\n$url';
  }

  @override
  String liveStarted(String ago) {
    return 'Started $ago';
  }

  @override
  String liveOnPlatform(String platform) {
    return 'On $platform';
  }

  @override
  String liveSeeChurch(String church) {
    return '$church, view church';
  }

  @override
  String liveOpenIn(String platform) {
    return 'Open in $platform';
  }

  @override
  String get liveChannelName => 'Church lives';

  @override
  String get liveChannelDescription =>
      'When your churches go live, and 10 minutes before a scheduled live';

  @override
  String liveNotificationStarted(String church) {
    return '$church is live';
  }

  @override
  String liveNotificationReminder(String church) {
    return '$church: live in 10 minutes';
  }

  @override
  String formatSeconds(int seconds) {
    return '$seconds sec';
  }

  @override
  String formatHoursMinutes(int hours, String minutes) {
    return '$hours hr $minutes min';
  }

  @override
  String formatMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String formatThousands(String value) {
    return '${value}K';
  }

  @override
  String formatMillions(String value) {
    return '${value}M';
  }

  @override
  String formatKilobytes(String value) {
    return '$value KB';
  }

  @override
  String formatMegabytes(String value) {
    return '$value MB';
  }

  @override
  String formatGigabytes(String value) {
    return '$value GB';
  }

  @override
  String get timeJustNow => 'just now';

  @override
  String timeMinutesAgo(int count) {
    return '$count min ago';
  }

  @override
  String timeHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String timeDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String timeWeeksAgo(int count) {
    return '${count}w ago';
  }

  @override
  String get uiLogoOfPrefix => 'Logo of ';

  @override
  String get uiPhotoOfPrefix => 'Photo of ';

  @override
  String get uiVerified => 'Verified';

  @override
  String get uiVideo => 'Video';

  @override
  String get uiAudio => 'Audio';

  @override
  String get uiVideoSuffix => ', video';

  @override
  String get uiFollowing => 'Following';

  @override
  String get uiFollow => 'Follow';

  @override
  String get uiPause => 'Pause';

  @override
  String get uiPlay => 'Play';

  @override
  String get uiLoading => 'Loading';

  @override
  String get uiCountry => 'Country';

  @override
  String get uiPhoneNumber => 'Phone number';

  @override
  String uiPhoneDigits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count digits',
      one: '1 digit',
    );
    return '$_temp0';
  }

  @override
  String get uiRefreshing => 'Refreshing';

  @override
  String get uiPullToRefresh => 'Pull to refresh';

  @override
  String get uiPodcast => 'Podcast';

  @override
  String get uiSeries => 'Series';

  @override
  String get uiPodcastLower => 'podcast';

  @override
  String get uiSeriesLower => 'series';

  @override
  String get errorTitleOffline => 'No connection';

  @override
  String get errorTitleNotFound => 'This content has stepped away';

  @override
  String get errorTitleSession => 'Please sign in again';

  @override
  String get errorTitleWait => 'Just a moment';

  @override
  String get uiListenToDownloads => 'Listen to my downloads';

  @override
  String get shellPlaybackStopped => 'Playback stopped';

  @override
  String get shellUndo => 'Undo';

  @override
  String get shellTabHome => 'Home';

  @override
  String get shellTabExplore => 'Explore';

  @override
  String get shellTabTrending => 'Trending';

  @override
  String get shellTabLibrary => 'Library';

  @override
  String get shellClosePlayer => 'Close player';

  @override
  String get themeModeAutomatic => 'Automatic';

  @override
  String get themeModeLight => 'Light';

  @override
  String get themeModeDark => 'Dark';

  @override
  String get historyClearTitle => 'Clear your history?';

  @override
  String get historyClearBody =>
      'Your recent listens and resume points will be cleared from this device and your account.';

  @override
  String get historyClear => 'Clear';

  @override
  String get historyCleared => 'History cleared.';

  @override
  String get historyRemove => 'Remove';

  @override
  String get historyRemoved => 'Removed from your history.';

  @override
  String get historySwipeHint => 'Swipe left to remove';

  @override
  String historyResumeLabel(String title, String status) {
    return 'Resume $title, $status';
  }

  @override
  String get historyContinueTitle => 'Continue listening';

  @override
  String get seeAllButton => 'See all';

  @override
  String seeAllButtonCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'See all, $count items',
      one: 'See all, 1 item',
    );
    return '$_temp0';
  }

  @override
  String get seeAllPreachers => 'Pastors to discover';

  @override
  String get seeAllChurches => 'Churches to discover';

  @override
  String get seeAllFollowed => 'New from your subscriptions';

  @override
  String get seeAllSeries => 'Series & podcasts';

  @override
  String get seeAllShort => 'Short messages';

  @override
  String get seeAllShortTitle => 'Short messages (< 10 min)';

  @override
  String get seeAllEmptyDefault => 'Nothing here yet';

  @override
  String get seeAllEmptyPreachers => 'No pastors yet';

  @override
  String get seeAllEmptyChurches => 'No churches yet';

  @override
  String get seeAllEmptyFollowed =>
      'Follow churches or servants to see their latest messages';

  @override
  String get seeAllEmptyShort => 'No short messages yet';

  @override
  String get seeAllEmptySeries => 'No series yet';

  @override
  String sheetLoginTitle(String reason) {
    return 'Sign in to $reason';
  }

  @override
  String get sheetLoginBody =>
      'With an account, you get new messages from your churches, can download them to listen offline, and can donate.';

  @override
  String get sheetLoginPhoneOnly =>
      'Just your phone number — no password to remember.';

  @override
  String get sheetLoginContinue => 'Continue with my number';

  @override
  String get sheetLater => 'Not now';

  @override
  String get sheetLocalChurchTitle => 'Your local church';

  @override
  String sheetLocalChurchBody(String org, int count) {
    return '$org has $count churches. Pick the one you attend: its messages and announcements will come first.';
  }

  @override
  String sheetAttachedTo(String name) {
    return 'Part of $name';
  }

  @override
  String get teachingLikeReason => 'like this message';

  @override
  String get teachingDownloadReason => 'download this message';

  @override
  String teachingQuotedTitle(String title) {
    return '“$title”';
  }

  @override
  String get teachingShareListen => 'Listen on Eclesify.';

  @override
  String seriesShareUrl(String url) {
    return 'Discover this series on Eclesify: $url';
  }

  @override
  String teachingShareListenUrl(String url) {
    return 'Listen on Eclesify: $url';
  }

  @override
  String get teachingShareTitle => 'Share this message';

  @override
  String get teachingCopyLink => 'Copy link';

  @override
  String get teachingOtherApps => 'Other apps…';

  @override
  String get teachingTextCopied => 'Text copied.';

  @override
  String get teachingLinkCopied => 'Link copied.';

  @override
  String get teachingAlreadyOffline => 'Already available offline.';

  @override
  String get teachingWifiOnlyTitle => 'Wi-Fi only';

  @override
  String get teachingWifiOnlyBody =>
      'Downloads only happen over Wi-Fi to save your mobile data. Connect to Wi-Fi, or change this setting in Profile.';

  @override
  String get teachingDownloadConfirm => 'Download this message?';

  @override
  String teachingDownloadConfirmSize(String size) {
    return 'Download ($size)?';
  }

  @override
  String teachingDownloadConfirmBody(String title) {
    return '“$title” will be available offline.';
  }

  @override
  String get teachingDownload => 'Download';

  @override
  String get teachingDownloading => 'Downloading…';

  @override
  String get teachingAvailableOffline => 'Available offline.';

  @override
  String get teachingPlay => 'Play';

  @override
  String get teachingLike => 'Like';

  @override
  String get teachingUnlike => 'Unlike';

  @override
  String get teachingLiked => 'Liked';

  @override
  String get teachingViewPastor => 'View pastor';

  @override
  String get teachingViewChurch => 'View church';

  @override
  String tileListens(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted listens',
      one: '$formatted listen',
    );
    return '$_temp0';
  }

  @override
  String get tileLongPressHint => 'Long press for more actions';

  @override
  String get tileMoreActions => 'More actions';

  @override
  String get tileFeatured => 'FEATURED';

  @override
  String tileRankSemantics(int rank) {
    return 'No. $rank';
  }

  @override
  String get rankingTrending => 'Trending';

  @override
  String get rankingMostLiked => 'Most liked';

  @override
  String get rankingMostShared => 'Most shared';

  @override
  String get rankingRising => 'Rising';

  @override
  String get themeDefaultFaith => 'Faith';

  @override
  String get themeDefaultPrayer => 'Prayer';

  @override
  String get themeDefaultFamily => 'Family & marriage';

  @override
  String get themeDefaultHealing => 'Healing & deliverance';

  @override
  String get themeDefaultFinance => 'Money & work';

  @override
  String get themeDefaultYouth => 'Youth';

  @override
  String get themeDefaultWorship => 'Praise & worship';

  @override
  String get themeDefaultEvangelism => 'Evangelism';

  @override
  String get themeDefaultHolySpirit => 'Holy Spirit';

  @override
  String get themeDefaultHope => 'Hope & comfort';

  @override
  String get themeDefaultWisdom => 'Wisdom';

  @override
  String get themeDefaultChristianLife => 'Christian living';

  @override
  String get errorPastorNotFound => 'We couldn’t find this pastor.';

  @override
  String get modelPreacherFallback => 'Preacher';

  @override
  String get modelMyAccount => 'My account';

  @override
  String get errorOffline =>
      'You seem to be offline. Your downloaded messages are still available.';

  @override
  String get errorSlow =>
      'The connection is a little slow. Try again in a moment.';

  @override
  String get errorServer =>
      'A small hiccup on our side. Try again in a moment.';

  @override
  String get errorMaintenance =>
      'Eclesify is taking a short break. Try again in a moment.';

  @override
  String get errorGeneric =>
      'That didn’t work this time. Try again in a moment.';

  @override
  String get errorBadRequest =>
      'Some details need checking. Fix them and try again.';

  @override
  String get errorSession => 'To continue, just sign in again.';

  @override
  String get errorForbidden => 'This space isn’t open to you yet.';

  @override
  String get errorNotFound =>
      'This message is no longer available. Discover other sermons.';

  @override
  String get errorConflict => 'Already done — nothing to change.';

  @override
  String get errorTooLarge =>
      'This file is a bit large (300 MB max). Try a lighter version.';

  @override
  String get errorUnsupported =>
      'This format isn’t supported. Try another file.';

  @override
  String get errorRateLimited =>
      'Easy does it 🙂 Wait a few seconds before trying again.';

  @override
  String get errorPlayback =>
      'Playback couldn’t start. Check your connection and try again.';

  @override
  String get errorDownload =>
      'The download couldn’t finish. Try again once you’re on Wi-Fi or mobile data.';

  @override
  String get errorCancelled =>
      'Action cancelled. You can try again whenever you like.';

  @override
  String get homeGreetingMorning => 'Good morning';

  @override
  String get homeGreetingAfternoon => 'Good afternoon';

  @override
  String get homeGreetingEvening => 'Good evening';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String homeGreetingLead(String greeting) {
    return '$greeting,';
  }

  @override
  String get homeSearch => 'Search';

  @override
  String homeVerseSemantics(String reference, String text) {
    return 'Verse of the day, $reference: $text';
  }

  @override
  String get homeVerseHint => 'Read the whole verse';

  @override
  String get homeFilterAll => 'All';

  @override
  String get homeFilterAudio => 'Audio';

  @override
  String get homeFilterVideo => 'Video';

  @override
  String get homeThemeEmptyTitle => 'No messages yet';

  @override
  String get homeThemeEmptyMessage =>
      'No messages have been added to this topic yet.';

  @override
  String get homeFeatured => 'Featured';

  @override
  String homeFeaturedLabel(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'podcast': 'FEATURED · PODCAST',
      'series': 'FEATURED · SERIES',
      'other': 'FEATURED',
    });
    return '$_temp0';
  }

  @override
  String get homeTestimonies => 'Messages that touched lives';

  @override
  String get homeTestimoniesSubtitle => 'What believers say they’ve received';

  @override
  String get homeNewsFollowed => 'New from your subscriptions';

  @override
  String get homeNews => 'Latest';

  @override
  String get homeSeries => 'Series & podcasts';

  @override
  String homeSeriesKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'podcast': 'Podcast',
      'other': 'Series',
    });
    return '$_temp0';
  }

  @override
  String get homeShort => 'Short messages (under 10 min)';

  @override
  String get homeDiscoverChurches => 'Discover a church';

  @override
  String get homeDiscoverChurchesSubtitle => 'A fresh selection every day';

  @override
  String get homeTrending => 'Trending';

  @override
  String get homeTrendingSubtitle => 'Most listened to this week';

  @override
  String get homeMyProfile => 'My profile';

  @override
  String get homeBackToTop => 'Back to top';

  @override
  String get homeFollowTitle => 'Follow your churches';

  @override
  String get homeFollowMessage => 'Their new messages will show up here.';

  @override
  String get homeFollowAction => 'Choose';

  @override
  String get needsTitle => 'For what you’re going through';

  @override
  String get needsTabsSemantics => 'Needs';

  @override
  String get needsLoadError => 'We couldn’t load these messages.';

  @override
  String get needsEmpty => 'No messages for this need yet.';

  @override
  String get verseTitle => 'Verse of the day';

  @override
  String get verseTitleUpper => 'VERSE OF THE DAY';

  @override
  String verseQuoted(String text) {
    return '“$text”';
  }

  @override
  String get verseQuoteOpen => '“';

  @override
  String get verseQuoteClose => '”';

  @override
  String verseShareText(String text, String reference, String version) {
    return '“$text” — $reference ($version)';
  }

  @override
  String verseShareSubject(String reference) {
    return 'Verse of the day — $reference';
  }

  @override
  String get verseImageFailed =>
      'We couldn’t prepare the image, so the verse is shared as text.';

  @override
  String get verseImageShareFailed =>
      'We couldn’t share the image, so the verse is shared as text.';

  @override
  String get verseShareFailed =>
      'Sharing couldn’t open. Try again or copy the verse.';

  @override
  String get verseCopied => 'Verse copied.';

  @override
  String get verseImageToShare => 'Image to share';

  @override
  String versePreviewSemantics(String format) {
    return 'Preview of the image to share, $format format';
  }

  @override
  String get versePreviewUnavailable =>
      'Preview unavailable.\nThe verse will be shared as text.';

  @override
  String get verseFormatChat => 'Chat';

  @override
  String get verseFormatStatus => 'WhatsApp Status';

  @override
  String get storeTagline => 'Listen to sermons from your churches on Eclesify';

  @override
  String get storeComingSoon => 'Coming soon to the App Store and Google Play';

  @override
  String storeDownloadLine(String url) {
    return 'Get the app: $url';
  }

  @override
  String storeMeanwhileLine(String url) {
    return 'In the meantime: $url';
  }

  @override
  String storeShareComingSoon(String tagline, String url) {
    return '$tagline — coming soon to the App Store and Google Play. In the meantime: $url';
  }

  @override
  String storeShareAvailable(String tagline, String links) {
    return '$tagline — get the app: $links';
  }

  @override
  String get welcomeSeeAll => 'See all';

  @override
  String get welcomeAllChurches => 'All churches';

  @override
  String get welcomeDone => 'Done';

  @override
  String get welcomeSkip => 'Skip';

  @override
  String get welcomeTitle => 'Which churches would you like to follow?';

  @override
  String get welcomeSubtitle =>
      'Their new messages will appear on your Home screen. You can change this anytime.';

  @override
  String get welcomeSearch => 'Search for a church';

  @override
  String get welcomeNoResult => 'No churches found.';

  @override
  String get welcomeChooseOne => 'Choose at least one church';

  @override
  String welcomeFollowAndContinue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Follow $count churches and continue',
      one: 'Follow 1 church and continue',
    );
    return '$_temp0';
  }

  @override
  String get themeBackExplore => 'Explore';

  @override
  String themeStatsMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String themeStatsPastors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pastors',
      one: '1 pastor',
    );
    return '$_temp0';
  }

  @override
  String themeStatsSeries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count series',
      one: '1 series',
    );
    return '$_temp0';
  }

  @override
  String get themeEmptyMessage =>
      'Churches haven’t added any messages to this topic yet.';

  @override
  String get themeFormatSeries => 'Series & podcasts';

  @override
  String get themeFormatShort => 'Short messages';

  @override
  String get themeFormatEmpty => 'No messages yet';

  @override
  String storeAppStoreLink(String url) {
    return 'App Store: $url';
  }

  @override
  String storePlayStoreLink(String url) {
    return 'Google Play: $url';
  }

  @override
  String get impactReasonConsoledLabel => 'Comforted me';

  @override
  String get impactReasonStrengthenedLabel => 'Strengthened me';

  @override
  String get impactReasonFreedLabel => 'Set me free';

  @override
  String get impactReasonMovedForwardLabel => 'Helped me move forward';

  @override
  String get impactReasonAnsweredLabel => 'Answered my question';

  @override
  String get impactReasonConsoledShort => 'Comforted';

  @override
  String get impactReasonStrengthenedShort => 'Strengthened';

  @override
  String get impactReasonFreedShort => 'Set free';

  @override
  String get impactReasonMovedForwardShort => 'Moved forward';

  @override
  String get impactReasonAnsweredShort => 'Found an answer';

  @override
  String impactReasonConsoledCount(int count) {
    return '$count comforted';
  }

  @override
  String impactReasonStrengthenedCount(int count) {
    return '$count strengthened';
  }

  @override
  String impactReasonFreedCount(int count) {
    return '$count set free';
  }

  @override
  String impactReasonMovedForwardCount(int count) {
    return '$count moved forward';
  }

  @override
  String impactReasonAnsweredCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count found answers',
      one: '$count found an answer',
    );
    return '$_temp0';
  }

  @override
  String get impactProblemMinReasons => 'Choose at least one reason.';

  @override
  String impactProblemMaxReasons(int max) {
    return 'Choose up to $max reasons.';
  }

  @override
  String impactProblemTooShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Just $count more characters to share your testimony, or leave the box empty.',
      one:
          'Just $count more character to share your testimony, or leave the box empty.',
    );
    return '$_temp0';
  }

  @override
  String impactProblemTooLong(int max) {
    return '$max characters maximum.';
  }

  @override
  String get testimonyAnonymousName => 'A believer';

  @override
  String get impactHelpedLabelNone => 'This message helped me';

  @override
  String impactHelpedLabelCount(int count, String digits) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This message helped me, $digits people',
      one: 'This message helped me, $digits person',
    );
    return '$_temp0';
  }

  @override
  String impactHelpedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This message helped $count people',
      one: 'This message helped $count person',
    );
    return '$_temp0';
  }

  @override
  String get testimonyStatusHiddenTitle => 'Set aside';

  @override
  String get testimonyStatusHiddenDetail =>
      'Your testimony isn’t showing for now. You can reword it or remove it.';

  @override
  String get testimonyStatusApprovedTitle => 'Published';

  @override
  String get testimonyStatusApprovedDetail =>
      'Your testimony is showing under this message. Thank you for sharing it.';

  @override
  String get testimonyStatusRejectedTitle => 'Not published';

  @override
  String get testimonyStatusRejectedDetail =>
      'The church didn’t publish it this time. You can reword it.';

  @override
  String testimonyStatusRejectedDetailReason(String reason) {
    return 'The church didn’t publish it: $reason You can reword it.';
  }

  @override
  String get testimonyStatusPendingTitle => 'Under review';

  @override
  String get testimonyStatusPendingDetail =>
      'The church is reading your testimony before publishing it.';

  @override
  String get impactThanksTestimony =>
      'Thank you! The church will read your testimony before it’s published.';

  @override
  String get impactThanksNoTestimony =>
      'Thank you! Your feedback encourages the church and everyone who will listen to this message.';

  @override
  String get impactMessageLogin =>
      'Sign in to share what this message did for you.';

  @override
  String get impactMessageStaff =>
      'You’re part of this church’s team: this is where members share what the message did for them. Thank you for your service!';

  @override
  String get impactMessageRateLimited =>
      'You’ve already shared a lot today, thank you! Try again a little later.';

  @override
  String get impactMessageReported =>
      'Thank you, the church team will take a look at this testimony.';

  @override
  String get impactMessageRemoved =>
      'It’s been removed. You can come back whenever you like.';

  @override
  String get testimonyCharterFallback =>
      'Testimonies are here to encourage. Before you post, keep these few pointers in mind:\n• Share what the message did for you, simply, in your own words.\n• Respect people’s privacy: no names, phone numbers or details that could identify anyone.\n• No ads, links or hurtful words toward anyone.\n• The church reads every testimony before publishing it; it may decide not to, and will tell you why.\n• You can post anonymously: only “A believer” will appear.\n• You stay in control: edit or remove your testimony at any time.';

  @override
  String get testimonyCharterReminder =>
      'Share what the message did for you, without names or details that could identify anyone. The church reads it before publishing.';

  @override
  String get impactLoginReason => 'share what this message did for you';

  @override
  String get impactSheetTitle => 'What did this message do for you?';

  @override
  String get impactReasonsMax => 'Three reasons at most.';

  @override
  String get impactReasonsChoose => 'Choose one to three reasons.';

  @override
  String get impactTestimonyPrompt => 'Tell us in a few words (optional)';

  @override
  String get impactTestimonyPlaceholder => 'What this message changed for you…';

  @override
  String impactTestimonyMinHint(int min) {
    return 'At least $min characters';
  }

  @override
  String impactTestimonyRangeHint(int min, int max) {
    return 'Between $min and $max characters';
  }

  @override
  String impactTestimonyCounterSemantics(int count, int max) {
    return '$count of $max characters';
  }

  @override
  String get impactAnonymous => 'Post anonymously';

  @override
  String get impactAnonymousHint => 'Only “A believer” will appear.';

  @override
  String get impactReadCharter => 'Read the guidelines';

  @override
  String get impactSend => 'Send';

  @override
  String get impactRemoveMine => 'Remove my “helped me”';

  @override
  String get impactRemoveConfirmTitle => 'Remove your “helped me”?';

  @override
  String get impactRemoveConfirmMessage =>
      'Your testimony will be removed too. You can come back whenever you like.';

  @override
  String get impactRemove => 'Remove';

  @override
  String get testimonyCharterTitle => 'Testimony guidelines';

  @override
  String get testimonyReport => 'Report';

  @override
  String get testimonyReportLoginReason => 'report this testimony';

  @override
  String get testimonyReportReasonPrivacy =>
      'It reveals someone’s private life';

  @override
  String get testimonyReportReasonHurtful => 'Hurtful words';

  @override
  String get testimonyReportReasonSpam => 'Advertising or spam';

  @override
  String get testimonyReportReasonOther => 'Another reason';

  @override
  String get testimonyReportTitle => 'Report this testimony';

  @override
  String get testimonyReportMessage => 'The church team will review it.';

  @override
  String get impactDidItHelpYou => 'Did this message help you?';

  @override
  String get impactHelpedMe => 'This message helped me';

  @override
  String get testimoniesTitle => 'Testimonies';

  @override
  String get testimoniesEmpty =>
      'No testimonies yet. Yours could encourage someone.';

  @override
  String get testimoniesLoadFailed =>
      'We couldn’t show the testimonies. Pull down or try again in a moment.';

  @override
  String get testimoniesSeeMore => 'See more';

  @override
  String get impactItHelpedYou => 'This message helped you';

  @override
  String get impactAddTestimony => 'Add a testimony';

  @override
  String get impactEdit => 'Edit';

  @override
  String testimonySemantics(String name, String text) {
    return 'Testimony from $name: $text';
  }

  @override
  String testimonySemanticsWhen(String name, String when, String text) {
    return 'Testimony from $name, $when: $text';
  }

  @override
  String testimonyMessageSemantics(String title, String preacher) {
    return 'Message: $title, $preacher';
  }

  @override
  String get testimonyMoreOptions => 'More options for this testimony';

  @override
  String get impactSeeTestimonies => 'See testimonies';

  @override
  String testimonyQuote(String text) {
    return '“$text”';
  }

  @override
  String get commentsBadgePreacher => 'Pastor';

  @override
  String get commentsBadgeChurchStaff => 'Church team';

  @override
  String get commentsSortTop => 'Top';

  @override
  String get commentsSortRecent => 'Recent';

  @override
  String get commentsReportSpam => 'Spam or advertising';

  @override
  String get commentsReportAbuse => 'Insults or harassment';

  @override
  String get commentsReportHate => 'Hate speech';

  @override
  String get commentsReportOffTopic => 'Off topic';

  @override
  String get commentsReportOther => 'Another reason';

  @override
  String get commentsAuthorFallback => 'Member';

  @override
  String commentsErrorTooLong(int max) {
    return 'A comment can have up to $max characters and 2 links. Adjust it and try again.';
  }

  @override
  String get commentsErrorClosed =>
      'Comments aren’t open here, but you can still listen to and share this message.';

  @override
  String get commentsErrorGone => 'This comment is no longer available.';

  @override
  String get commentsErrorDuplicate =>
      'Got it: this comment is already posted.';

  @override
  String get commentsErrorRateLimited =>
      'Easy does it 🙂 Please wait a few minutes before commenting again.';

  @override
  String get commentsMe => 'Me';

  @override
  String get commentsGuest => 'Guest';

  @override
  String get commentsLoginReason => 'comment';

  @override
  String get commentsPosted => 'Comment posted.';

  @override
  String get commentsReplyPosted => 'Reply posted.';

  @override
  String get commentsEdited => 'Comment updated.';

  @override
  String get commentsLikeLoginReason => 'like this comment';

  @override
  String get commentsDeleteTitle => 'Delete this comment?';

  @override
  String get commentsDeleteMine => 'It will be removed for everyone.';

  @override
  String commentsDeleteOther(String name) {
    return '$name’s comment will be removed for everyone.';
  }

  @override
  String get commentsDeleted => 'Comment deleted.';

  @override
  String get commentsReportLoginReason => 'report a comment';

  @override
  String get commentsReportTitle => 'Report this comment';

  @override
  String get commentsReportMessage =>
      'What’s wrong with this comment? The church team will be notified.';

  @override
  String get commentsReported => 'Thank you, the comment has been reported.';

  @override
  String get commentsEdit => 'Edit';

  @override
  String get commentsReport => 'Report';

  @override
  String get commentsTitle => 'Comments';

  @override
  String get commentsCloseSemantics => 'Close comments';

  @override
  String get commentsSoonTitle => 'Comments coming soon';

  @override
  String get commentsSoonMessage =>
      'You’ll soon be able to respond to this message.';

  @override
  String get commentsLoadingTitle => 'Comments will be here in a moment';

  @override
  String get commentsDisabledTitle => 'Comments are turned off';

  @override
  String get commentsDisabledMessage =>
      'The church has turned off comments for this message.';

  @override
  String get commentsEmptyTitle => 'Be the first to comment';

  @override
  String get commentsEmptyMessage => 'Share what this message meant to you.';

  @override
  String get commentsHideReplies => 'Hide replies';

  @override
  String commentsShowReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View $count replies',
      one: 'View 1 reply',
    );
    return '$_temp0';
  }

  @override
  String get commentsEditing => 'Editing comment';

  @override
  String commentsReplyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get commentsInputGuest => 'Sign in to comment';

  @override
  String get commentsInputPlaceholder => 'Add a comment…';

  @override
  String get commentsSaveEdit => 'Save changes';

  @override
  String get commentsPublish => 'Post comment';

  @override
  String get commentsDeletedBody => 'Comment deleted';

  @override
  String get commentsEditedTag => 'edited';

  @override
  String get commentsPinned => 'Pinned';

  @override
  String get commentsSending => 'Sending…';

  @override
  String get commentsLess => 'Less';

  @override
  String get commentsReadMore => 'Read more';

  @override
  String get commentsUnlike => 'Unlike this comment';

  @override
  String get commentsLike => 'Like this comment';

  @override
  String get commentsReply => 'Reply';

  @override
  String get commentsActions => 'Comment actions';

  @override
  String commentsCountSemantics(int count) {
    return 'Comments, $count';
  }

  @override
  String get seedTitle => 'Donate';

  @override
  String get seedReceiptAmount => 'Amount';

  @override
  String get seedReceiptRecipient => 'Recipient';

  @override
  String get seedReceiptFor => 'For';

  @override
  String get seedReceiptDate => 'Date';

  @override
  String get seedReceiptReference => 'Reference';

  @override
  String seedReceiptDateTime(String date, String time) {
    return '$date at $time';
  }

  @override
  String get seedSuccessTitle => 'Thank you, your donation has been received';

  @override
  String get seedSuccessBlessing =>
      'God bless you. Your receipt is also sent by email if your account has an email address.';

  @override
  String get seedShareReceipt => 'Share receipt';

  @override
  String get seedResumeListening => 'Back to listening';

  @override
  String get seedFailedTitle => 'Your donation hasn’t gone through yet';

  @override
  String get seedFailedNoCharge => 'No money has been taken.';

  @override
  String get seedFailedAdvice =>
      'Check your balance and try again. You can pick another payment method on the FineoPay page.';

  @override
  String get seedDuringLive => 'Donate during this live';

  @override
  String get seedForMessage => 'Donate for this message';

  @override
  String get seedAmount => 'Amount';

  @override
  String get seedSecureNote => 'Secure payment';

  @override
  String get seedAddWord => 'Add a word for the preacher';

  @override
  String seedFeeLine(String fee) {
    return '+ $fee service fee';
  }

  @override
  String get seedOtherAmount => 'Other amount';

  @override
  String seedAmountRange(String min, String max) {
    return 'Between $min and $max.';
  }

  @override
  String get seedMessagePlaceholder => 'A word for the preacher (optional)';

  @override
  String seedSowAmount(String amount) {
    return 'Give $amount';
  }

  @override
  String get seedLoginReason => 'donate';

  @override
  String seedSecureFooter(String church) {
    return 'Secure payment by FineoPay. A receipt will be sent to you.\nYour donation goes to: $church.';
  }

  @override
  String get mySeedsTitle => 'My donations';

  @override
  String mySeedsTotalMonth(String month) {
    return 'Total given in $month';
  }

  @override
  String mySeedsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count donations',
      one: '1 donation',
    );
    return '$_temp0';
  }

  @override
  String mySeedsChurches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count churches',
      one: '1 church',
    );
    return '$_temp0';
  }

  @override
  String get mySeedsEmpty =>
      'No donations this month. This month’s donations and their receipts will appear here.';

  @override
  String get mySeedsReceived => 'Received';

  @override
  String get mySeedsFailed => 'Didn’t go through';

  @override
  String get mySeedsDemo =>
      'Your receipts are also sent by email if your account has an email address.';

  @override
  String get playerHeaderNowPlaying => 'NOW PLAYING';

  @override
  String get playerHeaderPodcast => 'PODCAST';

  @override
  String get playerHeaderSeries => 'SERIES';

  @override
  String get playerCollapse => 'Minimize player';

  @override
  String get playerStop => 'Stop playback';

  @override
  String get playerPreviousEpisode => 'Previous episode';

  @override
  String get playerNextEpisode => 'Next episode';

  @override
  String playerSkipBack(int seconds) {
    return 'Back $seconds seconds';
  }

  @override
  String playerSkipForward(int seconds) {
    return 'Forward $seconds seconds';
  }

  @override
  String get playerPause => 'Pause';

  @override
  String get playerPlay => 'Play';

  @override
  String get playerReplay => 'Watch again';

  @override
  String get playerSpeedShort => 'Speed';

  @override
  String playerSpeedSemantics(String speed) {
    return 'Playback speed: $speed';
  }

  @override
  String playerSpeedValueSemantics(String speed) {
    return 'Speed $speed';
  }

  @override
  String get playerSleepEndShort => 'End of ep.';

  @override
  String playerSleepSemantics(String state) {
    return 'Sleep timer: $state';
  }

  @override
  String get playerSleepOffSemantics => 'Sleep timer: off';

  @override
  String get playerSleepShort => 'Timer';

  @override
  String get playerLoopShort => 'Repeat';

  @override
  String get playerLoopOnSemantics => 'Repeat: on';

  @override
  String get playerLoopOffSemantics => 'Repeat: off';

  @override
  String get playerUpNextShort => 'Up next';

  @override
  String get playerQueue => 'Queue';

  @override
  String get playerMoreShort => 'More';

  @override
  String get playerMoreOptions => 'More options';

  @override
  String get playerSow => 'Donate';

  @override
  String get playerSowHint => 'This message touched me: donate';

  @override
  String get playerUnlike => 'Unlike';

  @override
  String get playerLike => 'Like';

  @override
  String get playerLikeOne => 'like';

  @override
  String get playerLikeMany => 'likes';

  @override
  String playerFollowReason(String name) {
    return 'follow $name';
  }

  @override
  String get playerShareOne => 'share';

  @override
  String get playerShareMany => 'shares';

  @override
  String get playerAvailableOffline => 'Available offline';

  @override
  String get playerDownload => 'Download';

  @override
  String playerDownloadWithSize(String size) {
    return 'Download, $size';
  }

  @override
  String get playerDownloadOne => 'download';

  @override
  String get playerDownloadMany => 'downloads';

  @override
  String get playerDownloadedOffline => 'Downloaded, available offline';

  @override
  String playerViewMinistry(String name) {
    return '$name, view ministry';
  }

  @override
  String playerViewPastor(String name) {
    return '$name, view pastor';
  }

  @override
  String get playerReadLess => 'Less';

  @override
  String get playerReadMore => 'More';

  @override
  String get playerUnavailable => 'This message is no longer available.';

  @override
  String playerEpisodeNumber(int number) {
    return 'Episode $number';
  }

  @override
  String get playerVideo => 'Video';

  @override
  String get playerAudio => 'Audio';

  @override
  String get playerCurrent => 'Now playing';

  @override
  String playerCurrentMeta(String meta) {
    return 'Now playing · $meta';
  }

  @override
  String get playbackSpeedTitle => 'Playback speed';

  @override
  String get playbackSpeedSubtitle => 'Remembered for audio and video';

  @override
  String get playbackSpeedSlower => 'Slower';

  @override
  String get playbackSpeedFaster => 'Faster';

  @override
  String get playbackSpeedNormal => 'Normal';

  @override
  String get playbackSkipTitle => 'Skip duration';

  @override
  String get playbackSkipSubtitle => 'Player buttons and double-tap on video';

  @override
  String get playbackSkipBackBy => 'Skip back';

  @override
  String get playbackSkipForwardBy => 'Skip forward';

  @override
  String get sleepTimerTitle => 'Sleep timer';

  @override
  String get sleepStopEndOfEpisode => 'Stops at the end of the episode';

  @override
  String sleepStopEndOfEpisodeIn(String time) {
    return 'Stops at the end of the episode, in $time';
  }

  @override
  String sleepStopIn(String time) {
    return 'Stops in $time';
  }

  @override
  String get sleepHint => 'Playback will pause on its own.';

  @override
  String sleepMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get sleepEndOfEpisode => 'End of episode';

  @override
  String get sleepTurnOff => 'Turn off timer';

  @override
  String get sleepOff => 'Off';

  @override
  String get playbackAutoplay => 'Autoplay';

  @override
  String get playbackAutoplayDetail => 'Plays the next episode in the series';

  @override
  String get playbackQueueNoSeries =>
      'This message isn’t part of a series, so there’s nothing to play next.';

  @override
  String get playbackQueueOffline =>
      'Episodes will show up as soon as you’re back online.';

  @override
  String get playbackSettingsTitle => 'Playback settings';

  @override
  String get playbackQuality => 'Quality';

  @override
  String get playbackLoop => 'Repeat';

  @override
  String get playbackLoopDetail => 'Starts the message over when it ends';

  @override
  String get playbackCloseVideo => 'Close video';

  @override
  String get playbackStop => 'Stop playback';

  @override
  String playbackLabelValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get playbackQualityTitle => 'Video quality';

  @override
  String get playbackQualityMessage =>
      'Sermons stream in 480p, a quality that’s easy on mobile data. No other quality is available for now.';

  @override
  String get playbackTestimonies => 'Testimonies';

  @override
  String playbackHelpedCount(int count, String formatted) {
    return '$formatted helped';
  }

  @override
  String get playbackRemoveFromPhone => 'Remove from phone';

  @override
  String get playbackOffline => 'Offline';

  @override
  String get playbackViewMinistry => 'View ministry';

  @override
  String get playbackViewSeries => 'View series';

  @override
  String get playbackRemovedFromPhone => 'Removed from your phone.';

  @override
  String videoListens(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted listens',
      one: '$formatted listen',
    );
    return '$_temp0';
  }

  @override
  String get videoDescription => 'Description';

  @override
  String get videoNoDescription => 'No description.';

  @override
  String videoPosterOf(String title) {
    return 'Poster for “$title”';
  }

  @override
  String get videoSettings => 'Settings';

  @override
  String get videoExitFullscreen => 'Exit full screen';

  @override
  String get videoFullscreen => 'Full screen';

  @override
  String get videoUnlockOrientation => 'Unlock orientation';

  @override
  String get videoLockOrientation => 'Lock orientation';

  @override
  String get videoPosition => 'Playback position';

  @override
  String videoPositionValue(String position, String duration) {
    return '$position of $duration';
  }

  @override
  String get videoAudioOnlyOnBack => 'Audio only is on: back to video';

  @override
  String get videoPip => 'Picture in picture';

  @override
  String get videoPipActive => 'Video playing in picture in picture';

  @override
  String get videoListenAudioOnly => 'Listen to audio only';

  @override
  String get videoNoAudioTrack => 'This video has no sound to play on its own.';

  @override
  String get videoSleepTimer => 'Sleep timer';

  @override
  String get videoAudioOnly => 'Audio only';

  @override
  String get videoAudioOnlyHint =>
      'Video turned off to save your data. Listening continues with the screen locked.';

  @override
  String get videoUpNext => 'Up next';

  @override
  String videoSeriesEpisodes(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$title · $count episodes',
      one: '$title · 1 episode',
    );
    return '$_temp0';
  }

  @override
  String get videoAutoplayShort => 'Autoplay';

  @override
  String get videoOrientationLocked => 'Orientation locked.';

  @override
  String get videoOrientationFollows =>
      'The picture follows your phone’s rotation.';

  @override
  String get historyCompleted => 'Finished';

  @override
  String get historyLessThanMinuteLeft => 'Less than a minute left';

  @override
  String historyTimeLeft(String duration) {
    return '$duration left';
  }

  @override
  String historyResumeAt(String time) {
    return 'Resume at $time';
  }

  @override
  String historyHoursMinutes(int hours, String minutes) {
    return '$hours hr $minutes min';
  }

  @override
  String historyMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String playbackResumedAt(String time) {
    return 'Resuming at $time';
  }

  @override
  String playbackShareText(String title) {
    return '“$title”';
  }

  @override
  String playbackShareTextBy(String title, String by) {
    return '“$title” — $by';
  }

  @override
  String get prayerTitle => 'Request prayer';

  @override
  String get prayerFormLead =>
      'Share what you’re carrying. Someone from the church will pray for you.';

  @override
  String prayerFormTrust(String who) {
    return 'Your request is only seen by $who. It is never published without your consent.';
  }

  @override
  String get prayerWhoPastor => 'the pastor and the church administrators';

  @override
  String get prayerWhoTeam =>
      'the pastor, the administrators and the church’s prayer team';

  @override
  String get prayerChurch => 'Church';

  @override
  String get prayerNoChurch => 'Follow a church to send it a prayer request.';

  @override
  String get prayerFindChurch => 'Find a church';

  @override
  String get prayerSubject => 'Topic';

  @override
  String get prayerOther => 'Other';

  @override
  String get prayerText => 'Your request';

  @override
  String get prayerTextPlaceholder =>
      'Simply write what you would like to share…';

  @override
  String prayerCounter(int count, int max) {
    return '$count / $max';
  }

  @override
  String prayerCounterSemantics(int count, int max) {
    return '$count of $max characters';
  }

  @override
  String get prayerVisibility => 'Who can read it?';

  @override
  String get prayerPastorOnly => 'The pastor and administrators';

  @override
  String get prayerPastorOnlyHint => 'The most confidential.';

  @override
  String get prayerTeam => 'The prayer team too';

  @override
  String get prayerTeamHint =>
      'The pastor, administrators and the prayer team.';

  @override
  String get prayerAnonymous => 'Stay anonymous';

  @override
  String get prayerAnonymousHint =>
      'The church will see “A believer”, without your name, number or photo.';

  @override
  String get prayerContactMe => 'Contact me';

  @override
  String get prayerContactMeHint =>
      'The church only sees your number if you turn this on.';

  @override
  String get prayerContactMeOff => 'Not available when anonymous.';

  @override
  String get prayerChannel => 'How?';

  @override
  String get prayerCall => 'By phone call';

  @override
  String get prayerWhatsapp => 'On WhatsApp';

  @override
  String get prayerShareOnWall => 'Also share on the prayer wall';

  @override
  String get prayerShareOnWallHint =>
      'A short public version, shown on the wall right away.';

  @override
  String get prayerWallText => 'Public version';

  @override
  String prayerWallTextHint(int max) {
    return 'Only this text will be published. Edit it freely (up to $max characters).';
  }

  @override
  String get prayerWallAnonymous => 'Show “Anonymous” instead of my first name';

  @override
  String get prayerSubmit => 'Send my request';

  @override
  String get prayerSignInTitle => 'Sign in to send a request';

  @override
  String get prayerSignInText =>
      'An account keeps your request safe. The prayer wall can be read without one.';

  @override
  String get prayerSignIn => 'Sign in';

  @override
  String get prayerErrChurchRequired =>
      'Choose the church that will receive your request.';

  @override
  String get prayerErrTextRequired =>
      'Write your prayer request (at least 3 characters).';

  @override
  String get prayerErrWallRequired => 'Add the public version of your request.';

  @override
  String get prayerErrDailyLimit =>
      'You’ve already sent 3 requests today. You’ll be able to send a new one tomorrow.';

  @override
  String get prayerSentTitle => 'Your request has been sent';

  @override
  String prayerSentText(String church) {
    return '$church has received it. You can follow what happens next in “My prayer requests”.';
  }

  @override
  String get prayerSentWallPending =>
      'Your public version will appear on the wall after a check by the church.';

  @override
  String get prayerSentMine => 'My prayer requests';

  @override
  String get prayerSentDone => 'Done';

  @override
  String get prayerDistressTitle => 'You are not alone';

  @override
  String get prayerDistressText =>
      'What you are going through matters, and you deserve support. If you are thinking of hurting yourself, please talk to someone you trust right now.';

  @override
  String get prayerDistressLines => 'You can also call:';

  @override
  String get prayerDistressNone =>
      'If you are in danger, call your country’s emergency services or someone you trust right now.';

  @override
  String prayerDistressCall(String label, String phone) {
    return 'Call $label: $phone';
  }

  @override
  String get prayerMineTitle => 'My prayer requests';

  @override
  String get prayerMineLead =>
      'Follow what the church does with your requests. You can delete them at any time.';

  @override
  String get prayerMineGuestTitle => 'Sign in to find your requests';

  @override
  String get prayerMineNew => 'New request';

  @override
  String get prayerMineEmpty => 'No requests yet';

  @override
  String get prayerMineEmptyText =>
      'When you share a prayer, you’ll find it here.';

  @override
  String get prayerStatusReceived => 'Received';

  @override
  String get prayerStatusPrayed => 'The church prayed';

  @override
  String get prayerStatusAnswered => 'Answered';

  @override
  String get prayerStatusClosed => 'Closed';

  @override
  String prayerPrayedTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Prayed for $count times',
      one: 'Prayed for 1 time',
      zero: 'Not prayed for yet',
    );
    return '$_temp0';
  }

  @override
  String prayerLastPrayed(String date) {
    return 'Last prayer: $date';
  }

  @override
  String get prayerMarkAnswered => 'Mark as answered';

  @override
  String get prayerCloseRequest => 'Close';

  @override
  String get prayerDelete => 'Delete';

  @override
  String get prayerConfirmDeleteTitle => 'Delete this request?';

  @override
  String get prayerConfirmDelete =>
      'Delete this request permanently? It will be erased for good.';

  @override
  String get prayerConfirmYes => 'Yes, delete';

  @override
  String get prayerDeleted => 'Request deleted.';

  @override
  String get prayerAnsweredThanks => 'What a joy! Request marked as answered.';

  @override
  String get prayerClosedDone => 'Request closed.';

  @override
  String get prayerAnonymousName => 'Anonymous';

  @override
  String prayerContactLine(String channel) {
    return 'Contact me: $channel';
  }

  @override
  String get prayerChannelCall => 'phone call';

  @override
  String get prayerChannelWhatsapp => 'WhatsApp';

  @override
  String get prayerVisibilityPastor => 'Pastor and administrators';

  @override
  String get prayerVisibilityTeam => 'Prayer team';

  @override
  String prayerWallLine(String status) {
    return 'Prayer wall: $status';
  }

  @override
  String get prayerPostPending => 'awaiting approval';

  @override
  String get prayerPostApproved => 'published';

  @override
  String get prayerPostRejected => 'declined';

  @override
  String get prayerPostHidden => 'hidden';

  @override
  String prayerReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get prayerRetention =>
      'Completed requests are automatically deleted 6 months after their last activity.';

  @override
  String get prayerMineLoadError => 'Your requests couldn’t load.';

  @override
  String get prayerRemoveFromWall => 'Remove from the wall';

  @override
  String get prayerDetailTitle => 'My request';

  @override
  String get prayerYourRequest => 'Your request';

  @override
  String get prayerWallTitle => 'Prayer wall';

  @override
  String get prayerWallLead => 'Believers share their prayers. Pray with them.';

  @override
  String get prayerWallEmpty => 'The wall is quiet for now';

  @override
  String get prayerWallEmptyText => 'Shared prayers will appear here.';

  @override
  String get prayerPray => 'I’m praying 🙏';

  @override
  String get prayerPraySemantics => 'I’m praying for this request';

  @override
  String get prayerPrayedSemantics => 'You are praying for this request';

  @override
  String prayerPrayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people are praying',
      one: '1 person is praying',
      zero: 'Be the first to pray',
    );
    return '$_temp0';
  }

  @override
  String get prayerLoginPray => 'pray with them';

  @override
  String get prayerLoginReport => 'report a post';

  @override
  String get prayerLoginRequest => 'send a prayer request';

  @override
  String get prayerReport => 'Report';

  @override
  String get prayerReportConfirmTitle => 'Report this post?';

  @override
  String get prayerReportConfirmBody =>
      'Our team will review it. Thank you for looking after the community.';

  @override
  String get prayerReported => 'Thank you, your report has been received.';

  @override
  String prayerMoreActions(String who) {
    return 'Actions for $who’s post';
  }

  @override
  String get prayerOwn => 'Your post';

  @override
  String get prayerOwnPray => 'Other believers can pray for you.';

  @override
  String get prayerRemove => 'Remove';

  @override
  String get prayerRemoveConfirmTitle => 'Remove this post?';

  @override
  String get prayerRemoveConfirmBody =>
      'It will disappear from the wall. Your private request is not deleted.';

  @override
  String get prayerRemoved => 'Post removed.';

  @override
  String get prayerWallLoadError =>
      'The wall couldn’t load. Please try again in a moment.';

  @override
  String get prayerThanks => 'Thank you for praying.';

  @override
  String get prayerFilterAll => 'Whole wall';

  @override
  String get prayerFilterMyChurch => 'My church';

  @override
  String get prayerFilterMine => 'My posts';

  @override
  String get prayerFilterSemantics => 'Filter the prayer wall';

  @override
  String prayerForChurch(String church) {
    return 'For $church';
  }

  @override
  String get prayerMineEmptyPosts => 'No posts yet';

  @override
  String get prayerMineEmptyPostsText =>
      'Prayers you share on the wall will appear here.';

  @override
  String get prayerHomeEntryAction => 'Request prayer';

  @override
  String get prayerHomeKicker => 'Prayer';

  @override
  String get prayerHomeTitle => 'You are not alone.';

  @override
  String get prayerHomeLead =>
      'Share your intention: your church and intercessors will pray for you.';

  @override
  String prayerHomeIntercessors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercessors pray for believers',
      one: '1 intercessor prays for believers',
    );
    return '$_temp0';
  }

  @override
  String get prayerHomeTabPrayer => 'Prayer';

  @override
  String get prayerHomeAnswered => 'Answered prayers';

  @override
  String get prayerHomeAnsweredBadge => 'Answered prayer';

  @override
  String prayerHomeCarriedBy(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'carried by $count intercessors',
      one: 'carried by 1 intercessor',
    );
    return '$_temp0';
  }

  @override
  String prayerHomeTestimonySemantics(String name, String text) {
    return 'Answered prayer. Testimony from $name: $text';
  }

  @override
  String get prayerHomeWallLink => 'Pray for others on the prayer wall';

  @override
  String get prayerHomeAnsweredEmpty =>
      'The first testimonies from believers will appear here.';

  @override
  String get prayerHomeTestifyTitle => 'Has your prayer been answered?';

  @override
  String get prayerHomeTestifyText =>
      'Tell what God did: your testimony will encourage other believers.';

  @override
  String get prayerHomeTestifyAction => 'Testify';

  @override
  String prayerHomeQuote(String text) {
    return '“$text”';
  }

  @override
  String get answeredTestimoniesLead =>
      'Testimonies from believers whose prayers were answered.';

  @override
  String get testimonyCityLabel => 'Your city (optional)';

  @override
  String get testimonyCityHint => 'e.g. Abidjan';

  @override
  String get testimonyCityHelp =>
      'Shown under your testimony if it is published.';

  @override
  String get prayerFollowKicker => 'Your prayer request';

  @override
  String get prayerFollowReceived => 'Your request has been received';

  @override
  String get prayerFollowReceivedInter =>
      'Intercessors will carry it in prayer.';

  @override
  String get prayerFollowReceivedChurch => 'Your church will pray for you.';

  @override
  String get prayerFollowChurch => 'Your church prayed for you';

  @override
  String prayerFollowInter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercessors prayed for you',
      one: '1 intercessor prayed for you',
    );
    return '$_temp0';
  }

  @override
  String prayerFollowChurchAndInter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Your church and $count intercessors prayed for you',
      one: 'Your church and 1 intercessor prayed for you',
    );
    return '$_temp0';
  }

  @override
  String prayerFollowCommitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercessors committed to pray for you',
      one: '1 intercessor committed to pray for you',
    );
    return '$_temp0';
  }

  @override
  String prayerFollowSent(String ago, String to) {
    return 'sent $ago $to';
  }

  @override
  String prayerFollowLast(String ago) {
    return 'Last prayer $ago';
  }

  @override
  String get prayerFollowSee => 'See the log';

  @override
  String get prayerFollowNew => 'New request';

  @override
  String prayerFollowNeed(String need) {
    return '“$need”';
  }

  @override
  String get prayerFollowToChurch => 'to your church';

  @override
  String get prayerFollowToInter => 'to intercessors';

  @override
  String get prayerFollowToBoth => 'to your church and intercessors';

  @override
  String get prayerTestifyHomeAction =>
      'Has your prayer been answered? Testify';

  @override
  String prayerFollowMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count other ongoing requests',
      one: '+ 1 other ongoing request',
    );
    return '$_temp0';
  }

  @override
  String get prayerTestifyAction => 'Testify';

  @override
  String get prayerTestifyPickTitle =>
      'Which prayer would you like to testify about?';

  @override
  String get prayerTestifyPickLead =>
      'Choose the request God answered. Only you can see this list.';

  @override
  String get prayerTestifyEmptyTitle => 'No requests yet';

  @override
  String get prayerTestifyEmptyText =>
      'A testimony tells of an answered prayer. Share your intention first: your church and intercessors will pray for you.';

  @override
  String get prayerTestifySeeAll => 'See all my requests';

  @override
  String get prayerTestifyLoadFailed => 'Your requests couldn’t be loaded.';

  @override
  String get prayerTestifyMarksAnswered =>
      'Your request will also be marked as answered.';

  @override
  String get prayerTestifySubmit => 'Send my testimony';

  @override
  String get prayerTestifyThanks => 'Thank you for your testimony!';

  @override
  String get prayerTestifyLoginReason => 'testify about an answered prayer';

  @override
  String get prayerTestifyProfile => 'Testify about an answered prayer';

  @override
  String get prayerTestifyAnsweredTag => 'Answered';

  @override
  String get prayerTestifyOpenTag => 'Ongoing';

  @override
  String get prayerProfileMine => 'My prayer requests';

  @override
  String get prayerProfileWall => 'Prayer wall';

  @override
  String get prayerExploreHeader => 'Prayer';

  @override
  String get prayerWallRowSubtitle => 'Pray with other believers';

  @override
  String get prayerAskRowSubtitle => 'Entrust a request to your church';

  @override
  String get prayerChannelName => 'Prayer';

  @override
  String get prayerChannelDescription => 'When your church has prayed for you';

  @override
  String prayerNotificationTitle(String church) {
    return '$church prayed for you 🙏';
  }

  @override
  String get prayerNotificationBody => 'Tap to see your request.';

  @override
  String get prayerInAppNoticeView => 'View';

  @override
  String get prayerClose => 'Close';

  @override
  String get prayerNotificationTitleNoName => 'Your church prayed for you 🙏';

  @override
  String get profileBlurAuto => 'Display: automatic';

  @override
  String get profileBlurLight => 'Light mode on (no blur)';

  @override
  String get profileBlurFull => 'Blur always on';

  @override
  String get testifyAction => 'Share a testimony';

  @override
  String get testifyActionLabel =>
      'Share a testimony: this message spoke to you';

  @override
  String get testifyPromptTitle => 'Did this message speak to you? 🙏';

  @override
  String get testifyPromptBody =>
      'Tell us in a few words what it changed for you: it encourages other believers.';

  @override
  String get testifyPromptLater => 'Later';

  @override
  String get testifyPromptRegion => 'Invitation to share a testimony';

  @override
  String get testifyFormatGroup => 'How would you like to share?';

  @override
  String get testifyFormatText => 'Write';

  @override
  String get testifyFormatVoice => 'Voice note';

  @override
  String get testifyFormatVideo => 'Video';

  @override
  String get testifyChecking => 'Checking your listening…';

  @override
  String testifyLockedTitle(int percent) {
    return '$percent% left to listen to before you can share';
  }

  @override
  String testifyLockedBody(int listened) {
    return 'To keep every testimony genuine, you need to have listened to at least 80% of the message. You have listened to $listened%. “This helped me” is still available right now.';
  }

  @override
  String get testifyLockedStaff =>
      'Because you are part of this church’s team, you can’t publish a testimony on its messages. “This helped me” is still available.';

  @override
  String get testifyAttendedLink => 'I was at the service';

  @override
  String get testifyAttendedNote =>
      'You were at the service: your testimony is unlocked. The church will see this when reviewing it, before anything is published.';

  @override
  String get testifyAttendedUndo => 'Undo';

  @override
  String testifyAttendedMeter(int listened) {
    return 'Part of the message listened to: $listened%';
  }

  @override
  String testifySeriesMention(String title) {
    return 'Your testimony will be linked to the series, mentioning the episode “$title”.';
  }

  @override
  String get testifySeriesLocked =>
      'Listen to one episode of the series up to 80% to share a testimony.';

  @override
  String get testifyLimitVoice => 'Voice note of 2 minutes at most.';

  @override
  String get testifyLimitVideo =>
      'Vertical video of 90 seconds at most: hold your phone upright.';

  @override
  String get testifyRecord => 'Record';

  @override
  String get testifyRecStarting => 'Opening the microphone or camera…';

  @override
  String get testifyRecStop => 'Finish';

  @override
  String testifyRecTooShort(int min) {
    return 'That’s a bit short: record at least $min seconds.';
  }

  @override
  String get testifyRecDenied =>
      'We can’t access the microphone or camera. Allow it in your phone settings, then try again.';

  @override
  String get testifyRecUnsupported =>
      'This phone can’t record here. Write your testimony instead.';

  @override
  String get testifyRecFailed =>
      'The recording didn’t work. Please try again in a moment.';

  @override
  String get testifyRecTimeUp =>
      'Maximum length reached: the recording stopped.';

  @override
  String get testifyRecording => 'Recording in progress';

  @override
  String get testifyLivePreview => 'Camera preview';

  @override
  String get testifySwitchCamera => 'Switch camera';

  @override
  String get testifyReviewVoice =>
      'Listen to your voice note again before sending it.';

  @override
  String get testifyReviewVideo => 'Watch your video again before sending it.';

  @override
  String get testifyRetake => 'Start over';

  @override
  String get testifyPlay => 'Play';

  @override
  String get testifyPause => 'Pause';

  @override
  String get testifyConsentVoice =>
      'My voice may be heard by believers if the church publishes my testimony.';

  @override
  String get testifyConsentVideo =>
      'My face may be seen by believers if the church publishes my testimony.';

  @override
  String get testifyNoAnonymous =>
      'No anonymity for voice notes or videos: you would be recognizable. Written testimonies can still be anonymous.';

  @override
  String get testifyProblemNoMedia =>
      'Please record your voice note or video first.';

  @override
  String get testifyProblemConsent =>
      'Tick the box to agree that your voice or face may be shown.';

  @override
  String get testifyTooLarge =>
      'This recording is too large to send. Start over with a shorter recording.';

  @override
  String testifyUploading(int percent) {
    return 'Sending your recording… $percent%';
  }

  @override
  String get testifyUploadFailed =>
      'Sending didn’t work, maybe because of the network. Your recording is kept: try again without recording it again.';

  @override
  String get testifyRetry => 'Try sending again';

  @override
  String get testifyKeptVoice =>
      'Your voice note is saved. Record another one to replace it.';

  @override
  String get testifyKeptVideo =>
      'Your video is saved. Record another one to replace it.';

  @override
  String get testifyThanksMedia =>
      'Thank you! The church will review your recording before publishing it.';

  @override
  String get testifyOfferLogin =>
      'Sign in to share what this message did for you.';

  @override
  String testifyDuration(String elapsed, String total) {
    return '$elapsed of $total';
  }

  @override
  String testimonyVoiceSemantics(String name, String duration) {
    return 'Voice note from $name, $duration';
  }

  @override
  String testimonyVideoSemantics(String name, String duration) {
    return 'Video testimony from $name, $duration. Open full screen';
  }

  @override
  String get testimonyVoiceLabel => 'Voice note';

  @override
  String get testimonyVideoLabel => 'Video';

  @override
  String get testimonyVideoOpen => 'Watch the video';

  @override
  String get testimonyVideoClose => 'Close the video';

  @override
  String get testimonyVideoFailed => 'The video can’t be played right now.';

  @override
  String get testimonyVoiceFailed =>
      'The voice note can’t be played right now.';

  @override
  String testimonyFromSeries(String title) {
    return 'Series “$title”';
  }

  @override
  String get seedMethodsAtCheckout =>
      'You will pick Orange Money, MTN MoMo, Moov, Wave or your card on the secure payment page.';

  @override
  String get seedPaymentUnavailable =>
      'Payment isn’t available right now. Please try again in a moment.';

  @override
  String get seedStepPageOpened => 'Payment page opened';

  @override
  String get seedStepPayOnPage => 'Pay on the FineoPay page';

  @override
  String get seedStepReceipt => 'Receipt in My donations';

  @override
  String get seedPayTitle => 'Complete your payment';

  @override
  String get seedPayRequestBefore => 'Pay ';

  @override
  String seedPayRequestAfter(String church) {
    return ' to $church on the secure FineoPay page, then come back here.';
  }

  @override
  String get seedWaitingConfirmation => 'Waiting for payment confirmation…';

  @override
  String get seedStillWaitingTitle => 'Still waiting';

  @override
  String get seedStillWaitingText =>
      'FineoPay hasn’t confirmed yet. If you paid, your receipt will appear in My donations.';

  @override
  String get seedCheckAgain => 'Check now';

  @override
  String get seedReopenPayment => 'Reopen the payment page';

  @override
  String get seedReceiptNumber => 'Receipt no.';

  @override
  String get seedFailedReason => 'The payment didn’t go through. ';

  @override
  String get seedExpiredReason => 'The request expired. ';

  @override
  String seedShareReceiptText(
    String number,
    String amount,
    String church,
    String date,
  ) {
    return 'Eclesify receipt $number: $amount to $church ($date).';
  }

  @override
  String get pushChannelName => 'Announcements';

  @override
  String get pushChannelDescription =>
      'News, announcements and invitations from your churches';

  @override
  String get pushPromptTitle => 'Stay close to your church';

  @override
  String get pushPromptBody =>
      'Turn on notifications to know when your churches go live, publish a new message or share an announcement. You can turn them off at any time in your profile.';

  @override
  String get pushPromptAllow => 'Turn on notifications';

  @override
  String get pushDeniedHint =>
      'Notifications are turned off for Eclesify. Turn them on in your phone settings.';

  @override
  String get loginTermsAcceptPrefix => 'I accept the ';

  @override
  String get loginTermsLink => 'terms of use';

  @override
  String get loginTermsAnd => ' and the ';

  @override
  String get loginPrivacyLink => 'privacy policy';

  @override
  String get profileNotificationsPhone => 'Phone notifications';

  @override
  String get profileNotificationsOn => 'Allowed';

  @override
  String get profileNotificationsOff => 'Off';

  @override
  String get profileNotificationsOffFooter =>
      'Notifications are turned off on this phone: tap the row to turn them on and get lives, new messages and announcements from your churches.';

  @override
  String get pushReminderBody =>
      'Turn on notifications so you never miss messages and lives from your churches.';

  @override
  String get pushReminderEnable => 'Turn on';

  @override
  String get seedPrice => 'Donation';

  @override
  String get seedServiceFee => 'Service fee';

  @override
  String get seedTotal => 'Total';

  @override
  String get seedTotalPaid => 'Total paid';

  @override
  String get seedFeeExplain =>
      'The service fee covers mobile payment and the running of Eclesify.';

  @override
  String get seedFeeByChurch => 'The church covers the fees.';

  @override
  String get seedProviderFeeNote =>
      'Your payment provider may add a fee on the payment page.';

  @override
  String get seedQuoteLoading => 'Working out the total…';

  @override
  String mySeedsFeeIncluded(String fee) {
    return 'incl. $fee in fees';
  }

  @override
  String get orgTabShop => 'Shop';

  @override
  String get profileMyPurchases => 'My purchases';

  @override
  String get profileMyPurchasesValue => 'Pickup codes';

  @override
  String get shopSearchHint => 'Search products';

  @override
  String get shopAll => 'All';

  @override
  String get shopCatBook => 'Books';

  @override
  String get shopCatMagazine => 'Magazines';

  @override
  String get shopCatMusic => 'Music';

  @override
  String get shopCatBible => 'Bibles';

  @override
  String get shopCatClothing => 'Clothing';

  @override
  String get shopCatOther => 'Other';

  @override
  String shopFromPrice(String price) {
    return 'From $price';
  }

  @override
  String get shopSoldOut => 'Sold out';

  @override
  String get shopNoResults => 'No product matches.';

  @override
  String get shopProductUnavailable => 'This product is no longer available.';

  @override
  String get shopChooseVariant => 'Option';

  @override
  String get shopPickupBranch => 'Pick up at church';

  @override
  String get shopPickupHelp =>
      'You collect your order at the church you choose, with a code, once you have paid.';

  @override
  String get shopQuantity => 'Quantity';

  @override
  String shopQuantityLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count available',
      one: '1 available',
    );
    return '$_temp0';
  }

  @override
  String get shopQuantityLess => 'Decrease quantity';

  @override
  String get shopQuantityMore => 'Increase quantity';

  @override
  String get shopUnitPrice => 'Price';

  @override
  String get shopServiceFee => 'Service fee';

  @override
  String get shopTotal => 'Total';

  @override
  String get shopProviderFeeNote =>
      'Payment provider fees may be added on the payment page.';

  @override
  String get shopQuoteLoading => 'Calculating the total…';

  @override
  String shopBuy(String total) {
    return 'Buy $total';
  }

  @override
  String get shopLoginReason => 'buy this product';

  @override
  String get shopLinkedHeader => 'Linked to this product';

  @override
  String get shopUnavailable =>
      'The shop is unavailable right now. Please try again in a moment.';

  @override
  String get shopPayTitle => 'Complete your payment';

  @override
  String get shopPayRequestBefore => 'A secure payment page has opened for ';

  @override
  String shopPayRequestAfter(String org) {
    return ' for your order from $org.';
  }

  @override
  String get shopStepPageOpened => 'Payment page opened';

  @override
  String get shopStepPayOnPage => 'Pay on the payment page';

  @override
  String get shopStepCode => 'Get your pickup code';

  @override
  String get shopWaitingConfirmation => 'Waiting for confirmation…';

  @override
  String get shopStillWaitingTitle => 'Still waiting';

  @override
  String get shopStillWaitingText =>
      'If you have paid, the confirmation may take a moment.';

  @override
  String get shopCheckAgain => 'Check the payment';

  @override
  String get shopReopenPayment => 'Reopen the payment page';

  @override
  String shopStockHeld(String time) {
    return 'Your order is held until $time.';
  }

  @override
  String get shopPaidTitle => 'Order paid';

  @override
  String get shopReadyTitle => 'Order ready for pickup';

  @override
  String get shopPickedUpTitle => 'Order collected';

  @override
  String get shopCancelledTitle => 'Order cancelled';

  @override
  String get shopCancelledBody =>
      'The payment did not go through. You have not been charged.';

  @override
  String get shopExpiredTitle => 'Order expired';

  @override
  String get shopExpiredBody =>
      'The payment time ran out. You can start your purchase again.';

  @override
  String shopOrderNumber(String number) {
    return 'Order no. $number';
  }

  @override
  String get shopPickupCode => 'Pickup code';

  @override
  String get shopPickupInstruction => 'Show this code at the church counter.';

  @override
  String get shopQrSemantics => 'Pickup QR code';

  @override
  String get shopPickupPlace => 'Pickup';

  @override
  String get shopOrderedItems => 'Items';

  @override
  String get shopOrderDate => 'Date';

  @override
  String get shopTotalPaid => 'Total paid';

  @override
  String get shopOfflineCopy =>
      'Last version saved on your phone. Your code works without a connection.';

  @override
  String get shopSeeShop => 'View the shop';

  @override
  String get shopStatusPending => 'Awaiting payment';

  @override
  String get shopStatusPaid => 'Paid';

  @override
  String get shopStatusReady => 'Ready for pickup';

  @override
  String get shopStatusPickedUp => 'Collected';

  @override
  String get shopStatusCancelled => 'Cancelled';

  @override
  String get shopStatusExpired => 'Expired';

  @override
  String get shopMyOrdersTitle => 'My purchases';

  @override
  String get shopMyOrdersEmpty =>
      'No purchases yet. Church products appear in the Shop tab of their page.';

  @override
  String get shopMyOrdersMore => 'Show more';

  @override
  String shopOrderMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count more items',
      one: '+ 1 more item',
    );
    return '$_temp0';
  }

  @override
  String shopBookOfMessage(String price) {
    return '📖 The book for this message — $price';
  }

  @override
  String get shopSeeShopLinked => '📖 View the shop';

  @override
  String get payMethodTitle => 'Payment method';

  @override
  String get payChooseMethod => 'Choose a payment method';

  @override
  String get payTypeMobileMoney => 'Mobile Money';

  @override
  String get payTypeCard => 'Bank card';

  @override
  String get payInstructionsTitle => 'Confirm your payment';

  @override
  String get payInstructionsIntro =>
      'Follow these steps to complete the payment.';

  @override
  String get payInstructionUssd => 'Dial this code on your phone';

  @override
  String get payInstructionLink => 'Open the page to confirm the payment';

  @override
  String get payInstructionCode => 'Your code';

  @override
  String get payInstructionOpen => 'Open';

  @override
  String get payCopied => 'Copied';

  @override
  String get payWaitingValidation => 'Waiting for your confirmation…';

  @override
  String get payInstructionsHint =>
      'If nothing shows up, check your phone: a confirmation request may be displayed there.';

  @override
  String payInstructionsRequest(String amount, String org) {
    return 'Pay $amount to $org by following the steps below.';
  }

  @override
  String get prayerDestTitle => 'Who should receive it?';

  @override
  String get prayerDestChurch => 'My church';

  @override
  String get prayerDestChurchHint => 'The pastor and the team receive it.';

  @override
  String get prayerDestInter => 'Intercessors';

  @override
  String get prayerDestInterHint =>
      'Believers verified by Eclesify pray for you.';

  @override
  String get prayerDestBoth => 'Both';

  @override
  String get prayerDestBothHint => 'Your church and the intercessors.';

  @override
  String get prayerConsent =>
      'I agree that intercessors verified by Eclesify may read the full text of my request. My phone number is never shared; if I stay anonymous, my name does not appear.';

  @override
  String get prayerErrConsent =>
      'Tick the box to agree that intercessors may read your request.';

  @override
  String get prayerNeedsChurchHint =>
      'Available when the request is sent to a church.';

  @override
  String get prayerFormTrustInter =>
      'Your request is only read by intercessors verified by Eclesify, with your consent. Your phone number is never shared.';

  @override
  String get prayerNoChurchInter =>
      'You do not follow any church: your request will be sent to the intercessors. Follow a church to send it there too.';

  @override
  String get prayerSentTextInter =>
      'Your request was sent to the intercessors. As soon as one commits to pray, you will see them in “My prayer requests”.';

  @override
  String prayerSentTextBoth(String church) {
    return '$church received it and it was sent to the intercessors. You will see who prays in “My prayer requests”.';
  }

  @override
  String get prayerMineToIntercessors => 'Intercessors';

  @override
  String prayerMineChurchAndIntercessors(String church) {
    return '$church + intercessors';
  }

  @override
  String get interAnd => 'and';

  @override
  String get interSpaceTitle => 'Intercessor space';

  @override
  String get interSpaceLink => 'Intercessor space';

  @override
  String get interSpaceLead =>
      'Pray for the requests other believers entrust to you.';

  @override
  String get interIntroTitle => 'Become an intercessor';

  @override
  String get interIntroText =>
      'Intercessors are believers verified by Eclesify who pray for requests other believers entrust to them. Introduce yourself: your application will be reviewed before it is activated.';

  @override
  String get interFieldName => 'Display name';

  @override
  String get interFieldNameHint => 'E.g. Sister Mary';

  @override
  String get interFieldBio => 'About you';

  @override
  String get interFieldBioHint => 'A few words about you and your prayer life';

  @override
  String get interFieldChurch => 'Your church (optional)';

  @override
  String get interNoChurch => 'None';

  @override
  String get interSubmitApply => 'Send my application';

  @override
  String get interSaveProfile => 'Save';

  @override
  String get interResubmit => 'Send my application again';

  @override
  String get interEditTitle => 'My intercessor profile';

  @override
  String get interEditProfile => 'Edit my profile';

  @override
  String get interEdit => 'Edit';

  @override
  String get interErrName =>
      'The display name must be between 2 and 80 characters.';

  @override
  String get interErrConflict => 'This action is no longer possible right now.';

  @override
  String get interSaved => 'Profile saved.';

  @override
  String get interApplied => 'Application sent. Thank you!';

  @override
  String get interPendingTitle => 'Application under review';

  @override
  String get interPendingText =>
      'Eclesify is reviewing your application. You will be notified as soon as it is approved.';

  @override
  String get interRejectedTitle => 'Application not accepted';

  @override
  String get interRejectedText =>
      'You can improve your introduction and send it again.';

  @override
  String get interSuspendedTitle => 'Space suspended';

  @override
  String get interSuspendedText =>
      'Your intercessor space is currently suspended.';

  @override
  String interReason(String note) {
    return 'Reason: $note';
  }

  @override
  String interStats(int active, int checkIns) {
    return '$active ongoing · $checkIns prayers checked in';
  }

  @override
  String get interTabSubjects => 'Subjects to carry';

  @override
  String get interTabCommitments => 'My commitments';

  @override
  String get interNeedAll => 'All';

  @override
  String get interSubjectsEmpty => 'No subjects for now';

  @override
  String get interSubjectsEmptyText =>
      'Come back soon: new requests arrive regularly.';

  @override
  String interSubjectBy(String name) {
    return 'Entrusted by $name';
  }

  @override
  String interCapacity(int count, int max) {
    return '$count / $max intercessors';
  }

  @override
  String get interFull => 'Full';

  @override
  String get interGo => 'I will pray';

  @override
  String get interYouPray => 'You are praying for this subject';

  @override
  String get interCommitTitle => 'I will pray';

  @override
  String get interCommitEditTitle => 'Edit my commitment';

  @override
  String get interModeOnce => 'Once';

  @override
  String get interModeDaily => 'Every day';

  @override
  String get interDaysLabel => 'Number of days';

  @override
  String interDaysValue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get interTimesLabel => 'Prayer times';

  @override
  String get interTimesHint => '1 to 3 times, in your local time.';

  @override
  String get interAddTime => 'Add a time';

  @override
  String interRemoveTime(String time) {
    return 'Remove $time';
  }

  @override
  String get interNoteLabel => 'A word for the believer (optional)';

  @override
  String get interNoteHint => 'E.g. I will pray for you in faith.';

  @override
  String get interCommitConfirm => 'Confirm my commitment';

  @override
  String get interCommitSave => 'Save';

  @override
  String get interCommitted => 'Thank you, you are praying for this subject.';

  @override
  String get interCommitUpdated => 'Commitment updated.';

  @override
  String get interErrTimes => 'Choose at least one prayer time.';

  @override
  String interScheduleOnce(String times) {
    return 'Once, at $times';
  }

  @override
  String interScheduleDaily(int days, String times) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Every day for $_temp0 at $times';
  }

  @override
  String get interCommitmentsEmpty => 'No commitments';

  @override
  String get interCommitmentsEmptyText =>
      'Pick a subject in the “Subjects to carry” tab.';

  @override
  String get interSectionActive => 'Ongoing';

  @override
  String get interSectionDone => 'Finished';

  @override
  String get interStatusActive => 'Ongoing';

  @override
  String get interStatusCompleted => 'Finished';

  @override
  String get interStatusWithdrawn => 'Withdrawn';

  @override
  String interCheckInsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count prayers checked in',
      one: '1 prayer checked in',
      zero: 'No prayer checked in',
    );
    return '$_temp0';
  }

  @override
  String get interCheckIn => 'I prayed today';

  @override
  String get interCheckedToday => 'Prayer checked in today';

  @override
  String get interCheckedThanks => 'Thank you, prayer checked in.';

  @override
  String get interWithdraw => 'Withdraw';

  @override
  String get interWithdrawTitle => 'Withdraw from this subject?';

  @override
  String get interWithdrawBody =>
      'The believer will no longer see your name among those praying for them.';

  @override
  String get interWithdrawYes => 'Withdraw';

  @override
  String get interWithdrawn => 'You withdrew from this subject.';

  @override
  String get interAnsweredBanner => 'Prayer answered, glory to God!';

  @override
  String get interYoursTitle => 'They are praying for you';

  @override
  String get interYoursEmpty =>
      'No intercessor yet. As soon as one commits, you will see them here.';

  @override
  String get interReport => 'Report';

  @override
  String interReportTitle(String name) {
    return 'Report $name';
  }

  @override
  String get interReportBody =>
      'Tell us what is wrong. Eclesify will review your message.';

  @override
  String get interReportHint => 'Your message (at least 3 characters)';

  @override
  String get interReportSend => 'Send';

  @override
  String get interReported => 'Thank you, your report was sent.';

  @override
  String get interReportedAlready => 'You already reported this intercessor.';

  @override
  String get interErrReason => 'Write a reason (at least 3 characters).';

  @override
  String get prayerFormLeadInter =>
      'Entrust what you carry. Intercessors verified by Eclesify will pray for you.';

  @override
  String get prayerFormLeadBoth =>
      'Entrust what you carry. Your church and intercessors verified by Eclesify will pray for you.';

  @override
  String prayerFormTrustBoth(String who) {
    return 'Your request is seen by $who and, with your consent, by intercessors verified by Eclesify. It is never published without your consent.';
  }

  @override
  String prayerBlockedUntil(String date) {
    return 'You will be able to send a new request on $date.';
  }

  @override
  String prayerDeletedBlocked(String date) {
    return 'Request deleted. You will be able to send a new request on $date.';
  }

  @override
  String get prayerDeleteAnyway => 'Delete anyway';

  @override
  String get prayerDeleteWarningTitle => 'Intercessors are praying for you';

  @override
  String interPrayingCount(int count, int max) {
    return '$count/$max intercessors are praying for you';
  }

  @override
  String interPrayingCountNoMax(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercessors are praying for you',
      one: '1 intercessor is praying for you',
    );
    return '$_temp0';
  }

  @override
  String interAttendance(int prayed, int planned) {
    return '$prayed prayers out of $planned planned';
  }

  @override
  String interAttendanceRate(int prayed, int planned, int rate) {
    return '$prayed prayers out of $planned planned ($rate%)';
  }

  @override
  String interAttendanceMissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missed',
      one: '1 missed',
    );
    return '$_temp0';
  }

  @override
  String get interAttendanceNone => 'No slot due yet.';

  @override
  String get interAttendanceShow => 'Show day-by-day details';

  @override
  String get interAttendanceHide => 'Hide details';

  @override
  String get interSlotPrayed => 'Prayed';

  @override
  String get interSlotMissed => 'Missed';

  @override
  String get interSlotUpcoming => 'Upcoming';

  @override
  String interAttendancePct(int rate) {
    return '$rate% attendance';
  }

  @override
  String get interPrayedSlot => 'I prayed';

  @override
  String get interRequestRemoved => 'Subject removed by the believer';

  @override
  String get interEndAnswered => 'Prayer answered';

  @override
  String get interEndClosed => 'Request closed';

  @override
  String get interEndDeleted => 'Request deleted by the believer';

  @override
  String get interEndExpired => 'Period ended';

  @override
  String get interEndWithdrawn => 'Commitment withdrawn';

  @override
  String get interEndSuspended => 'Intercession suspended';

  @override
  String interSlotOpensSoon(String time) {
    return 'Upcoming · opens 30 min before $time';
  }

  @override
  String get testimonyLeadAnswer =>
      'Glory to God! Tell what God did: your testimony will encourage other believers. You can also mark the prayer as answered without a testimony.';

  @override
  String get testimonySkipAnswer => 'Mark as answered without a testimony';

  @override
  String get testimonyLead => 'Tell what God did for you.';

  @override
  String get testimonyPlaceholder => 'My testimony (at least 10 characters)…';

  @override
  String testimonyErrText(int min) {
    return 'Your testimony must be at least $min characters long.';
  }

  @override
  String get testimonyThanks =>
      'A word of thanks for the intercessors (optional)';

  @override
  String get testimonyThanksHint => 'Thank you for praying for me…';

  @override
  String get testimonyAnonymous => 'Stay anonymous';

  @override
  String get testimonyConsent =>
      'I agree that my testimony be published in the Eclesify app (home and page of the intercessors who prayed). I can remove it at any time.';

  @override
  String get testimonyConsentVoice =>
      'My voice may be heard by the intercessors who prayed for me, and in the app if my testimony is published.';

  @override
  String get testimonyConsentVideo =>
      'My face may be seen by the intercessors who prayed for me, and in the app if my testimony is published.';

  @override
  String get testimonyMediaPending =>
      'Your recording is being prepared. It will be available in a moment.';

  @override
  String get testimonyFormatLabelVoice => 'Voice note';

  @override
  String get testimonyFormatLabelVideo => 'Video';

  @override
  String get testimonyConfirmAnswer => 'Confirm the answered prayer';

  @override
  String get testimonySave => 'Save';

  @override
  String get testimonyWrite => 'Write my testimony';

  @override
  String get testimonyEditTitle => 'Edit my testimony';

  @override
  String get testimonyTitle => 'My testimony';

  @override
  String testimonyThanksLine(String note) {
    return 'Thanks: $note';
  }

  @override
  String get testimonyDelete => 'Delete';

  @override
  String get testimonyDeleteTitle => 'Delete your testimony?';

  @override
  String get testimonyDeleteBody =>
      'It will no longer be visible, including on the intercessors’ page.';

  @override
  String get testimonyDeleted => 'Testimony deleted.';

  @override
  String get testimonySaved => 'Testimony saved.';

  @override
  String get testimonyPending => 'Awaiting review';

  @override
  String get testimonyPublished => 'Published';

  @override
  String get testimonyRejected => 'Declined';

  @override
  String get testimonyHidden => 'Hidden';

  @override
  String get testimonyPrivate => 'Private: only you can see it';

  @override
  String get interDiscover => 'Discover intercessors';

  @override
  String get interDirectoryTitle => 'Intercessors';

  @override
  String get interDirectoryLead =>
      'Believers verified by Eclesify who pray for others.';

  @override
  String get interDirectorySearch => 'Search for an intercessor';

  @override
  String get interSortAnswered => 'Most answered';

  @override
  String get interSortRecent => 'Recent';

  @override
  String get interDirectoryEmpty => 'No intercessor found';

  @override
  String interPublicStats(int carried, int answered) {
    return '$carried subjects carried · $answered answered';
  }

  @override
  String interPublicSince(String date) {
    return 'Intercessor since $date';
  }

  @override
  String get interPublicCarried => 'Subjects carried';

  @override
  String get interPublicAnswered => 'Answered';

  @override
  String get interPublicAttendance => 'Attendance';

  @override
  String get interPublicTestimonies => 'Testimonies';

  @override
  String get interPublicNoTestimonies => 'No published testimony yet.';

  @override
  String get interPublicMore => 'Show more testimonies';

  @override
  String get interPublicPage => 'View my public page';

  @override
  String interPublicChurch(String name) {
    return 'Church: $name';
  }

  @override
  String get interCommitTestimony => 'Testimony';

  @override
  String get interCommitThanks => 'Word of thanks';

  @override
  String get offerTitle => 'Make an offering';

  @override
  String offerTo(String name) {
    return 'For $name';
  }

  @override
  String offerNote(String name) {
    return 'An offering is a free thank-you, never a condition of prayer. It goes directly to $name.';
  }

  @override
  String offerAlreadyGiven(String amount) {
    return 'Already given: $amount';
  }

  @override
  String get offerMessage => 'A message (optional)';

  @override
  String get offerMessageHint => 'Thank you for praying for me…';

  @override
  String get offerAnonymous => 'Stay anonymous';

  @override
  String get offerAnonymousHint => 'The intercessor will see “A believer”.';

  @override
  String offerGive(String amount) {
    return 'Give $amount';
  }

  @override
  String get offerSecureFooter =>
      'Payment is made on the secure FineoPay page. Service fees are on you; the intercessor receives the full amount you choose.';

  @override
  String get offerReceives => 'The intercessor receives';

  @override
  String get offerFeeExplain => 'Service fees help Eclesify run.';

  @override
  String get offerThanksTitle => 'Thank you for your offering';

  @override
  String offerThanksText(String amount, String name) {
    return 'Your $amount was sent to $name.';
  }

  @override
  String get offerFailedTitle => 'Payment did not go through';

  @override
  String get offerFailedText =>
      'Nothing was charged. You can try again whenever you like.';

  @override
  String offerPayRequest(String amount, String name) {
    return 'Pay $amount for your offering to $name by following the payment page.';
  }

  @override
  String get offeringsTitle => 'My offerings';

  @override
  String get offeringsEmpty => 'No offerings';

  @override
  String get offeringsEmptyText =>
      'Your offerings to intercessors will appear here.';

  @override
  String get offerStatusDone => 'Received';

  @override
  String get offerStatusFailed => 'Not completed';

  @override
  String get offerStatusRefunded => 'Refunded';

  @override
  String get offerStatusPending => 'Pending';

  @override
  String get interOfferAction => 'Make an offering';

  @override
  String get interOfferNeedTestimony =>
      'Write your testimony to be able to make an offering.';

  @override
  String get interWalletLink => 'My wallet';

  @override
  String get walletTitle => 'My wallet';

  @override
  String get walletBalance => 'Balance';

  @override
  String get walletAvailable => 'Available';

  @override
  String get walletPending => 'Being withdrawn';

  @override
  String get walletTotalReceived => 'Total received';

  @override
  String get walletOfferings => 'Offerings received';

  @override
  String get walletNoOfferings => 'No offering received yet.';

  @override
  String walletFrom(String name) {
    return 'From $name';
  }

  @override
  String get walletWithdrawals => 'Withdrawals';

  @override
  String get withdrawRequest => 'Request a withdrawal';

  @override
  String get withdrawManualNote =>
      'Each withdrawal is manually reviewed by Eclesify before payout.';

  @override
  String get withdrawCancel => 'Cancel this withdrawal';

  @override
  String get withdrawCancelTitle => 'Cancel this withdrawal request?';

  @override
  String get withdrawCancelYes => 'Cancel withdrawal';

  @override
  String get withdrawCancelled => 'Withdrawal cancelled.';

  @override
  String get withdrawStatusRequested => 'Awaiting review';

  @override
  String get withdrawStatusApproved => 'Approved';

  @override
  String get withdrawStatusPaid => 'Paid';

  @override
  String get withdrawStatusRejected => 'Declined';

  @override
  String get withdrawStatusCancelled => 'Cancelled';

  @override
  String get withdrawStatusFailed => 'Failed';

  @override
  String get withdrawBlockNotVerified =>
      'Your intercessor space must be approved before you can withdraw.';

  @override
  String get withdrawBlockKycRequired =>
      'Verify your identity to request a withdrawal.';

  @override
  String get withdrawBlockKycPending => 'Eclesify is verifying your identity.';

  @override
  String get withdrawBlockKycRejected =>
      'Your identity was not approved: correct it to request a withdrawal.';

  @override
  String get withdrawBlockActive =>
      'A withdrawal is already in progress: wait for it to be processed.';

  @override
  String get withdrawBlockOther =>
      'Withdrawal is not available right now (balance or minimum too low).';

  @override
  String get kycVerified => 'Identity verified';

  @override
  String get kycPending => 'Identity under review';

  @override
  String get kycRejected => 'Identity not approved';

  @override
  String get kycNone => 'Identity to verify';

  @override
  String get kycVerifyCta => 'Verify my identity';

  @override
  String get kycTitle => 'Verify my identity';

  @override
  String get kycLead =>
      'Required before your first withdrawal. Eclesify checks this information by hand.';

  @override
  String get kycFullName => 'Full name';

  @override
  String get kycFullNameHint => 'As on your ID';

  @override
  String get kycIdType => 'ID type (optional)';

  @override
  String get kycIdTypeHint => 'National ID, passport…';

  @override
  String get kycIdNumber => 'ID number';

  @override
  String get kycIdNumberHint => 'Your ID number';

  @override
  String get kycSelfie => 'Selfie';

  @override
  String get kycSelfieHint =>
      'Take a photo of yourself now, face clearly visible. The gallery is not accepted.';

  @override
  String get kycTakeSelfie => 'Take my selfie';

  @override
  String get kycRetake => 'Retake my selfie';

  @override
  String get kycPrivacy =>
      'Your ID number is encrypted and your selfie is never public: only Eclesify’s Super Admin can view them.';

  @override
  String get kycSubmit => 'Send for verification';

  @override
  String get kycSent => 'Information sent. Eclesify is reviewing it.';

  @override
  String get kycErrName => 'Enter your full name (at least 3 characters).';

  @override
  String get kycErrNumber => 'Enter your ID number (at least 4 characters).';

  @override
  String get kycErrSelfie => 'Take your selfie with the camera.';

  @override
  String get kycErrSelfieSize =>
      'This photo is too large (5 MB max). Retake it.';

  @override
  String withdrawErrMin(String min) {
    return 'The minimum withdrawal is $min.';
  }

  @override
  String withdrawErrAvailable(String available) {
    return 'You can withdraw $available at most.';
  }

  @override
  String get withdrawErrPhone => 'Enter a Mobile Money number like +225…';

  @override
  String get withdrawSent => 'Withdrawal request sent.';

  @override
  String withdrawAvailableLine(String amount) {
    return 'Available: $amount';
  }

  @override
  String get withdrawAmount => 'Amount to withdraw';

  @override
  String withdrawAmountHint(String min) {
    return 'Minimum $min';
  }

  @override
  String get withdrawPhone => 'Mobile Money number';

  @override
  String get withdrawOperator => 'Operator';

  @override
  String get withdrawQuoteAmount => 'Requested amount';

  @override
  String get withdrawQuoteFee => 'Withdrawal fee';

  @override
  String get withdrawQuoteNet => 'You will receive';

  @override
  String get withdrawContinue => 'Continue';

  @override
  String withdrawConfirmText(String net, String operator, String phone) {
    return 'You are about to request $net to be paid to $operator $phone. Eclesify will review the request by hand.';
  }

  @override
  String get withdrawConfirm => 'Confirm the request';

  @override
  String get profileMyOfferings => 'My offerings';

  @override
  String interTimezoneNote(String tz) {
    return 'time in $tz';
  }

  @override
  String interNextPrayer(String when) {
    return 'Next prayer: $when';
  }

  @override
  String interWhenToday(String time) {
    return 'today at $time';
  }

  @override
  String interWhenTomorrow(String time) {
    return 'tomorrow at $time';
  }

  @override
  String interWhenDate(String date, String time) {
    return 'on $date at $time';
  }

  @override
  String get prayerNotifyEach => 'Notify me at each prayer';

  @override
  String get prayerNotifyEachHint =>
      'You get a notification when an intercessor checks in a prayer.';

  @override
  String get prayerLogTitle => 'Prayer history';

  @override
  String get prayerLogLead =>
      'Intercessors’ commitments and prayers for your request.';

  @override
  String get prayerLogEmpty => 'No history yet';

  @override
  String get prayerLogEmptyText =>
      'As soon as an intercessor commits or prays, you will see it here.';

  @override
  String get prayerLogAt => 'at';

  @override
  String prayerLogPrayed(String name, String when) {
    return '$name prayed · $when';
  }

  @override
  String prayerLogPrayedSlot(String name, String when, String slot) {
    return '$name prayed · $when (slot of $slot)';
  }

  @override
  String prayerLogCommitted(String name, String when) {
    return '$name committed to pray · $when';
  }

  @override
  String prayerLogEnded(String name, String when) {
    return '$name stopped carrying this subject · $when';
  }

  @override
  String get prayerShareOnWallInterHint =>
      'Only this summary is published. Without links or phone numbers, it appears right away; otherwise, after a check by Eclesify. The full text stays reserved for intercessors.';

  @override
  String get prayerEntrustedToIntercessors => 'Entrusted to intercessors';

  @override
  String get prayerFilterIntercessors => 'Intercessors';

  @override
  String wallIntercessorsPraying(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intercessors are praying',
      one: '1 intercessor is praying',
    );
    return '$_temp0';
  }

  @override
  String get prayerPostPendingEclesify => 'awaiting review by Eclesify';

  @override
  String get prayerShareOnWallInterShort =>
      'Short public version, without links or phone numbers.';

  @override
  String get prayerAnonymousHintInter =>
      'Intercessors will see “A believer”, without your name, number or photo.';

  @override
  String get prayerAnonymousHintBoth =>
      'The church and intercessors will see “A believer”, without your name, number or photo.';

  @override
  String get prayerSentWallPendingInter =>
      'Your public version will appear on the wall after a check by the Eclesify team.';

  @override
  String get prayerSentWallPublished =>
      'Your public version is already on the prayer wall.';

  @override
  String get subtitlesTitle => 'Subtitles';

  @override
  String get subtitlesOff => 'Off';

  @override
  String get subtitlesAutoNote => 'Automatically generated subtitles.';

  @override
  String get subtitlesAutoTranslation => 'automatic translation';

  @override
  String subtitlesBadge(String codes) {
    return 'Subtitles $codes';
  }

  @override
  String subtitlesBadgeSemantics(String codes) {
    return 'Subtitles available: $codes';
  }

  @override
  String get transcriptShort => 'Text';

  @override
  String get transcriptTitle => 'Transcript';

  @override
  String get transcriptUnavailable =>
      'The transcript is not available right now.';

  @override
  String get audioLanguageTitle => 'Audio language';

  @override
  String get audioLanguageNote =>
      'Your choice is remembered for all messages. Dubbed versions are provided by the church; automatic dubbing is read by a synthetic voice.';

  @override
  String audioLanguageOriginal(String language) {
    return '$language (original)';
  }

  @override
  String audioLanguageDubbed(String language) {
    return '$language (dubbed)';
  }

  @override
  String audioLanguageOffline(String language) {
    return 'This message is downloaded in $language. Connect to the internet to listen in another language.';
  }

  @override
  String dubbedBadge(String codes) {
    return 'Dubbed $codes';
  }

  @override
  String dubbedBadgeSemantics(String codes) {
    return 'Dubbed version available: $codes';
  }

  @override
  String audioLanguageAutomatic(String language) {
    return '$language (automatic dubbing)';
  }

  @override
  String dubbedBadgeAutomatic(String codes) {
    return 'Automatic dubbing $codes';
  }

  @override
  String dubbedBadgeAutomaticSemantics(String codes) {
    return 'Automatic dubbing available, synthetic voice: $codes';
  }

  @override
  String get shellTabSpace => 'My space';

  @override
  String get servantProfileBecome => 'Become a servant of God';

  @override
  String get servantProfileSpace => 'My servant space';

  @override
  String get servantProfileStatus => 'My servant application';

  @override
  String get servantApplyTitle => 'Servant of God';

  @override
  String get servantApplyLead =>
      'A page of your own and people who follow you, for those who serve God without a church.';

  @override
  String get servantChurchTitle => 'Your ministry goes through your church';

  @override
  String servantChurchBody(String church) {
    return 'You lead or preach at $church: your ministry goes through that church, on the web. You manage your messages and your people there.';
  }

  @override
  String get servantChurchCta => 'Open pro.eclesify.com';

  @override
  String get servantChurchYesTitle => 'Register your ministry on the web';

  @override
  String get servantChurchYesBody =>
      'If you lead a church or preach in one, your ministry is registered on pro.eclesify.com. You manage your church, your messages and your people there.';

  @override
  String get servantQuestionTitle => 'Do you lead a church, or preach in one?';

  @override
  String get servantQuestionHint =>
      'Servants of God are people without a church. If you have one, your ministry is managed on the web.';

  @override
  String get servantQuestionYes => 'Yes, I have a church';

  @override
  String get servantQuestionNo => 'No, I don’t have a church';

  @override
  String servantStepOf(int n, int total) {
    return 'Step $n of $total';
  }

  @override
  String get servantTypeTitle => 'What is your ministry?';

  @override
  String get servantTypeLead => 'Pick what describes you best.';

  @override
  String get servantTypesEmpty =>
      'No ministry is offered yet. Please come back soon.';

  @override
  String get servantFormTitle => 'Your page';

  @override
  String get servantFormLead => 'This is what people will see on your page.';

  @override
  String get servantFieldType => 'Ministry';

  @override
  String get servantFieldName => 'Public name';

  @override
  String get servantFieldNameHint => 'e.g. Prophet John K.';

  @override
  String get servantFieldBio => 'About you';

  @override
  String get servantFieldBioHint =>
      'Tell people about your ministry in a few words.';

  @override
  String get servantFieldCity => 'City (optional)';

  @override
  String get servantFieldCityHint => 'e.g. Abidjan';

  @override
  String get servantFieldLinks => 'Your networks (optional)';

  @override
  String get servantLinkWebsite => 'Website';

  @override
  String get servantErrType => 'Choose your ministry.';

  @override
  String get servantErrName =>
      'Enter your public name (at least 2 characters).';

  @override
  String get servantErrBio => 'Tell people about your ministry in a few words.';

  @override
  String servantErrLink(String network) {
    return 'The $network link must start with https://';
  }

  @override
  String get servantDeclTitle => 'An honest statement';

  @override
  String get servantDeclLead =>
      'Before sending your application, please confirm this.';

  @override
  String get servantDeclCheck =>
      'I declare on my honor that I do not lead a church and that I do not preach in one.';

  @override
  String get servantDeclNote =>
      'If this statement is false, your page may be suspended.';

  @override
  String get servantErrDecl => 'Tick the statement to continue.';

  @override
  String get servantSubmit => 'Send my application';

  @override
  String get servantApplied => 'Application sent.';

  @override
  String get servantBack => 'Back';

  @override
  String get servantKycTitle => 'Your identity';

  @override
  String get servantKycLead =>
      'Eclesify checks every servant’s identity before publishing their page. It is done by hand, with care.';

  @override
  String get servantKycAlreadyVerified =>
      'Your identity is already verified: nothing more to send.';

  @override
  String get servantKycFromIntercessor =>
      'We are reusing the identity already verified on your intercessor profile: nothing more to send.';

  @override
  String get servantKycLater => 'Later';

  @override
  String get servantStatusTitle => 'My application';

  @override
  String get servantPendingTitle => 'Your application is being reviewed';

  @override
  String get servantPendingText =>
      'Eclesify is reviewing your application. You will get a notification as soon as it is processed.';

  @override
  String get servantRejectedTitle => 'Your application was not approved';

  @override
  String get servantRejectedText =>
      'Fix it according to the reason below, then send it again.';

  @override
  String servantReason(String note) {
    return 'Reason: $note';
  }

  @override
  String get servantFix => 'Fix my application';

  @override
  String get servantIdVerified => 'Identity verified';

  @override
  String get servantIdFromIntercessor =>
      'Identity reused from your intercessor profile';

  @override
  String get servantIdPending => 'Identity being reviewed';

  @override
  String get servantIdRejected => 'Identity not approved';

  @override
  String get servantIdMissing => 'Identity to send';

  @override
  String get servantIdSend => 'Send my identity';

  @override
  String get servantIdResend => 'Send my identity again';

  @override
  String get servantOpenSpace => 'Open my space';

  @override
  String get servantApprovedText =>
      'Your page is approved and visible to everyone.';

  @override
  String get servantEditTitle => 'Edit my profile';

  @override
  String get servantEditWarning =>
      'Changing your public name or your ministry sends your page back for review: it stays hidden while it is checked. Everything else (about you, photo, city, networks) can be changed without review.';

  @override
  String get servantEditConfirmTitle => 'Send your page back for review?';

  @override
  String get servantEditConfirmBody =>
      'Your page will be hidden until Eclesify approves this change.';

  @override
  String get servantEditConfirmOk => 'Change anyway';

  @override
  String get servantSaved => 'Profile saved.';

  @override
  String get servantSavedPending =>
      'Change sent. Your page is hidden while it is reviewed.';

  @override
  String get servantResubmit => 'Send my application again';

  @override
  String get servantResubmitted => 'Application sent again.';

  @override
  String get servantSpaceTitle => 'My space';

  @override
  String get servantVerified => 'Verified';

  @override
  String servantFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count followers',
      one: '1 follower',
      zero: 'No followers',
    );
    return '$_temp0';
  }

  @override
  String get servantViewPage => 'View my public page';

  @override
  String get servantEditProfile => 'Edit my profile';

  @override
  String get servantSuspendedTitle => 'Your page is suspended';

  @override
  String get servantSuspendedHidden => 'People can no longer see it.';

  @override
  String get servantSuspendedChurch =>
      'You are now a leader or preacher in a church: your ministry goes through that church. If that is no longer the case, you can ask for reactivation.';

  @override
  String get servantReactivate => 'Ask for reactivation';

  @override
  String get servantReactivateBody =>
      'Eclesify will check your profile again. Your page stays hidden until it is approved.';

  @override
  String get servantReactivated => 'Reactivation request sent.';

  @override
  String get servantSectionTitle => 'Servants of God';

  @override
  String get servantFilterAll => 'All';

  @override
  String get servantDirectoryLead =>
      'Pastors, prophets and servants without a church, to follow.';

  @override
  String get servantDirectorySearch => 'Search for a servant';

  @override
  String get servantDirectoryEmpty => 'No servants yet.';

  @override
  String get servantDirectoryNoResult => 'No servant matches.';

  @override
  String get servantMine => 'This is your page';

  @override
  String servantFollowReason(String name) {
    return 'follow $name';
  }

  @override
  String get servantReport => 'Report';

  @override
  String get servantReportedAlready => 'You have already reported this page.';

  @override
  String get servantNetworks => 'Find them on';

  @override
  String get servantPageUnavailable => 'This page is not available.';

  @override
  String get cityChoose => 'Choose your city';

  @override
  String get cityChooseTitle => 'Choose your city';

  @override
  String get citySearch => 'Search for a city';

  @override
  String get cityNone => 'None';

  @override
  String get cityNoResult => 'No city found. Use “Other city…”.';

  @override
  String get cityOther => 'Other city…';

  @override
  String get cityOtherHint => 'Your city’s name';

  @override
  String get cityOtherUse => 'Use this city';

  @override
  String get idTypeChoose => 'Choose the ID type';

  @override
  String get idTypeTitle => 'ID type';

  @override
  String get servantSectionTitleSingle => 'Servant of God';

  @override
  String get servantReportTeachingReason => 'report this message';

  @override
  String get servantReportTeachingAlready =>
      'You have already reported this message.';

  @override
  String teachingViewServant(String name) {
    return 'View $name’s page';
  }

  @override
  String get servantReportTeaching => 'Report this message';

  @override
  String get playbackViewServant => 'View the servant’s page';

  @override
  String get libraryServants => 'Servants of God';

  @override
  String get servantSeriesHeader => 'Series';

  @override
  String get servantPodcastsHeader => 'Podcasts';

  @override
  String get servantMessagesHeader => 'Messages';

  @override
  String get servantNoMessages => 'No messages yet.';

  @override
  String servantEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
      zero: 'No messages',
    );
    return '$_temp0';
  }

  @override
  String get servantStatFollowers => 'Followers';

  @override
  String get servantStatListens => 'Listens';

  @override
  String get servantStatMessages => 'Messages';

  @override
  String get servantStatSeries => 'Series';

  @override
  String get servantStatPodcasts => 'Podcasts';

  @override
  String get servantReadOnlyDefault =>
      'Your space is read-only: you can’t publish right now.';

  @override
  String get servantPublishMessage => 'Publish a message';

  @override
  String get servantTabMessages => 'Messages';

  @override
  String get servantTabSeries => 'Series';

  @override
  String get servantTabPodcasts => 'Podcasts';

  @override
  String get servantNoMessagesTitle => 'No messages yet';

  @override
  String get servantNoMessagesBody =>
      'Publish your first teaching: an audio or a video.';

  @override
  String get servantNoSeries => 'No series';

  @override
  String get servantNoPodcasts => 'No podcasts';

  @override
  String get servantSeriesHint =>
      'File your messages in a series or a podcast when you publish, or create them here.';

  @override
  String get servantNewSeries => 'New series';

  @override
  String get servantNewPodcast => 'New podcast';

  @override
  String get servantCreate => 'Create';

  @override
  String get servantSeriesCreated => 'Created.';

  @override
  String get servantSeriesRenamed => 'Title updated.';

  @override
  String get servantSeriesDeleted => 'Deleted.';

  @override
  String get servantSeriesTitleHint => 'Title';

  @override
  String get servantErrSeriesTitle =>
      'Give it a title of at least 2 characters.';

  @override
  String get servantActionEdit => 'Edit';

  @override
  String get servantActionPublish => 'Publish';

  @override
  String get servantActionRepublish => 'Publish again';

  @override
  String get servantActionArchive => 'Take offline';

  @override
  String get servantActionDelete => 'Delete';

  @override
  String get servantActionRename => 'Rename';

  @override
  String get servantPublishedDone => 'Message published.';

  @override
  String get servantArchivedDone => 'Message taken offline.';

  @override
  String get servantDeletedDone => 'Draft deleted.';

  @override
  String get servantDeleteDraftTitle => 'Delete this draft?';

  @override
  String servantDeleteDraftBody(String title) {
    return '“$title” will be deleted for good.';
  }

  @override
  String get servantDeleteSeriesTitle => 'Delete?';

  @override
  String servantDeleteSeriesBody(String title) {
    return '“$title” is empty: it will be deleted for good.';
  }

  @override
  String get servantSeriesNotEmpty => 'Only an empty one can be deleted.';

  @override
  String get servantStateOnline => 'Online';

  @override
  String get servantStateProcessing => 'Processing';

  @override
  String get servantStateFailed => 'Failed';

  @override
  String get servantStateDraft => 'Draft';

  @override
  String get servantStateArchived => 'Archived';

  @override
  String get servantStateHidden => 'Hidden by Eclesify';

  @override
  String get servantStateSuspended => 'Hidden (profile not validated)';

  @override
  String get servantKindAudio => 'Audio';

  @override
  String get servantKindVideo => 'Video';

  @override
  String get servantEditMessageTitle => 'Edit message';

  @override
  String get servantMessageSaved => 'Message saved.';

  @override
  String get servantPublishedProcessing =>
      'Message published. It will appear as soon as the conversion is done.';

  @override
  String get servantDraftSaved => 'Draft saved.';

  @override
  String get servantErrTitle =>
      'Give your message a title of at least 2 characters.';

  @override
  String get servantErrNeedFile =>
      'First add an audio or video file and wait for the upload to finish.';

  @override
  String get servantErrCoverBusy => 'The cover is still uploading.';

  @override
  String get servantErrPickSeries => 'Pick a series or a podcast.';

  @override
  String get servantStepFile => 'Your message';

  @override
  String get servantFieldMessageTitle => 'Title';

  @override
  String get servantFieldMessageTitleHint => 'Title of your message';

  @override
  String get servantFieldMessageDescription => 'Description (optional)';

  @override
  String get servantFieldMessageDescriptionHint =>
      'What is this message about?';

  @override
  String get servantFieldLanguage => 'Message language';

  @override
  String get servantLangFr => 'Français';

  @override
  String get servantLangEn => 'English';

  @override
  String servantFieldThemes(int max) {
    return 'Themes (up to $max)';
  }

  @override
  String get servantNoThemes => 'No themes available.';

  @override
  String get servantFieldCover => 'Cover (optional)';

  @override
  String get servantCoverNone => 'None: an image will be picked for you.';

  @override
  String get servantCoverKept => 'Current cover';

  @override
  String get servantAddCover => 'Add';

  @override
  String get servantRemove => 'Remove';

  @override
  String get servantFieldSeries => 'Series or podcast';

  @override
  String get servantSeriesNone => 'None';

  @override
  String get servantSeriesExisting => 'Existing';

  @override
  String get servantSeriesNew => 'New';

  @override
  String get servantSeriesEmptyPick =>
      'You don’t have a series or podcast yet: choose “New”.';

  @override
  String get servantNewKindSeries => 'Series';

  @override
  String get servantNewKindPodcast => 'Podcast';

  @override
  String get servantCommentsOn => 'Allow comments';

  @override
  String get servantProcessingNote =>
      'Your file is still being converted. If you publish now, the message will appear as soon as the conversion is done.';

  @override
  String get servantPublishNow => 'Publish';

  @override
  String get servantSaveDraft => 'Save as draft';

  @override
  String get servantPublishExplain =>
      'A message published while processing will appear as soon as the conversion is done. A draft is only visible to you.';

  @override
  String get servantPickAudio => 'Choose an audio file';

  @override
  String get servantPickVideo => 'Choose a video';

  @override
  String get servantRecordAudio => 'Record audio';

  @override
  String servantMaxMinutes(int minutes) {
    return '$minutes min maximum';
  }

  @override
  String get servantFileChecking => 'Checking the file…';

  @override
  String servantFileUploading(int percent) {
    return 'Uploading… $percent%';
  }

  @override
  String get servantFileProcessing =>
      'Converting: you can already fill in the message.';

  @override
  String get servantFileReady => 'File ready.';

  @override
  String get servantChangeFile => 'Change';

  @override
  String get servantErrMediaFailed =>
      'The file could not be processed. Choose another one.';

  @override
  String servantErrTooHeavy(String size) {
    return 'This file is too large (maximum $size).';
  }

  @override
  String get servantErrUnreadable =>
      'This file can’t be read. Choose another one.';

  @override
  String servantErrVideoTooLong(int minutes) {
    return 'Your video is longer than $minutes minutes.';
  }

  @override
  String servantErrAudioTooLong(int minutes) {
    return 'Your audio is longer than $minutes minutes.';
  }

  @override
  String get servantViewPageShort => 'My public page';

  @override
  String get servantEditProfileShort => 'Edit profile';

  @override
  String get servantDraftShort => 'Draft';

  @override
  String get servantDraftOnlyYou =>
      'A draft is only visible to you. You can publish it later from My space.';

  @override
  String get sbatchNewSeriesTitle => 'New series';

  @override
  String get sbatchNewPodcastTitle => 'New podcast';

  @override
  String get sbatchAddTitle => 'Add episodes';

  @override
  String sbatchStepOf(int n, String label) {
    return 'Step $n of 3 · $label';
  }

  @override
  String get sbatchStepSeries => 'The series';

  @override
  String get sbatchStepPodcast => 'The podcast';

  @override
  String get sbatchStepEpisodes => 'The episodes';

  @override
  String get sbatchStepReview => 'Review and publish';

  @override
  String get sbatchSeriesIntro =>
      'This information applies to every episode: you only enter it once.';

  @override
  String get sbatchKind => 'Type';

  @override
  String get sbatchFieldTitle => 'Name';

  @override
  String get sbatchTitleHintSeries => 'E.g. Faith that works';

  @override
  String get sbatchTitleHintPodcast => 'E.g. A word for today';

  @override
  String get sbatchFieldDescription => 'Description';

  @override
  String get sbatchDescriptionHint => 'In a few words, what is it about?';

  @override
  String get sbatchCoverNone => 'No image: a cover is created automatically.';

  @override
  String get sbatchNextEpisodes => 'Next: the episodes';

  @override
  String get sbatchNextReview => 'Next: review';

  @override
  String get sbatchBack => 'Back';

  @override
  String get sbatchEpisodesIntro =>
      'Add all your files at once. While they upload, give each episode its title and a short description.';

  @override
  String get sbatchAddAudios => 'Add audio files';

  @override
  String get sbatchAddVideos => 'Add videos';

  @override
  String get sbatchAddMore => 'Add more episodes';

  @override
  String sbatchOnline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes already online: new ones come after them.',
      one: '1 episode already online: new ones come after it.',
    );
    return '$_temp0';
  }

  @override
  String sbatchEpisodeN(int n) {
    return 'Episode $n';
  }

  @override
  String get sbatchEpisodeTitleHint => 'Episode title';

  @override
  String get sbatchEpisodeDescHint => 'Description (recommended)';

  @override
  String get sbatchToComplete => 'To complete';

  @override
  String get sbatchWaiting => 'Waiting to upload…';

  @override
  String get sbatchSaved => 'Uploaded and saved as a draft.';

  @override
  String get sbatchSavedProcessing => 'Uploaded and saved; converting.';

  @override
  String get sbatchRemove => 'Remove';

  @override
  String get sbatchRemoveTitle => 'Remove this episode?';

  @override
  String sbatchRemoveBody(String title) {
    return '“$title” will be removed from the series.';
  }

  @override
  String get sbatchRetry => 'Retry';

  @override
  String get sbatchDragHint => 'Hold ≡ and drag to change the order.';

  @override
  String get sbatchErrNoEpisode => 'Add at least one audio or video file.';

  @override
  String sbatchErrUploading(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count files are still uploading: please wait, the button will turn on by itself.',
      one:
          '1 file is still uploading: please wait, the button will turn on by itself.',
    );
    return '$_temp0';
  }

  @override
  String sbatchErrNoTitle(int n) {
    return 'Episode $n: add a title.';
  }

  @override
  String sbatchErrFailed(int n) {
    return 'Episode $n: the file could not be uploaded or read. Retry or remove it.';
  }

  @override
  String get sbatchReviewIntro =>
      'One last look: the episodes will be published in this order. Tap an episode to edit it.';

  @override
  String sbatchSummary(int count, String duration) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new episodes · $duration',
      one: '1 new episode · $duration',
    );
    return '$_temp0';
  }

  @override
  String get sbatchNoTitle => 'Untitled';

  @override
  String get sbatchNoDescription => 'no description';

  @override
  String sbatchPublishAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Publish $count episodes',
      one: 'Publish the episode',
    );
    return '$_temp0';
  }

  @override
  String get sbatchKeepDraft => 'Keep as draft';

  @override
  String sbatchPublished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes published.',
      one: 'Episode published.',
    );
    return '$_temp0';
  }

  @override
  String get sbatchPublishedProcessing =>
      'Published: episodes still converting will appear as soon as they are ready.';

  @override
  String get sbatchDraftKept =>
      'Draft saved. Pick it up anytime from My space.';

  @override
  String get sbatchLeaveTitle => 'Files are still uploading';

  @override
  String get sbatchLeaveBody =>
      'If you leave now, these uploads stop. Episodes already uploaded stay saved as drafts.';

  @override
  String get sbatchLeaveConfirm => 'Leave anyway';

  @override
  String get sbatchLeaveStay => 'Stay';

  @override
  String get sbatchChooseTitle => 'What do you want to publish?';

  @override
  String get sbatchChooseMessage => 'A single message';

  @override
  String get sbatchChooseSeries => 'A series (several episodes)';

  @override
  String get sbatchChoosePodcast => 'A podcast (several episodes)';

  @override
  String get sbatchPublishCta => 'Publish';

  @override
  String sbatchInProgress(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$title”: $count draft episodes',
      one: '“$title”: 1 draft episode',
    );
    return '$_temp0';
  }

  @override
  String get sbatchResume => 'Resume';

  @override
  String sbatchDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count drafts',
      one: '1 draft',
    );
    return '$_temp0';
  }

  @override
  String get shelfEpisodesTitle => 'Episodes';

  @override
  String shelfEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
      zero: 'No episodes',
    );
    return '$_temp0';
  }

  @override
  String shelfOnline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count online',
      one: '1 online',
    );
    return '$_temp0';
  }

  @override
  String get shelfEdit => 'Edit';

  @override
  String get shelfReorder => 'Order';

  @override
  String get shelfDelete => 'Delete';

  @override
  String get shelfReorderHint => 'Hold ≡ and drag the episodes, then save.';

  @override
  String get shelfSaveOrder => 'Save order';

  @override
  String get shelfOrderSaved => 'Order saved.';

  @override
  String shelfDraftsBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes are waiting as drafts.',
      one: '1 episode is waiting as a draft.',
    );
    return '$_temp0';
  }

  @override
  String shelfPublishDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Publish all',
      one: 'Publish',
    );
    return '$_temp0';
  }

  @override
  String get shelfEmptyTitle => 'No episodes yet';

  @override
  String get shelfEmptyBody =>
      'Add your files: each one gets its own title and description.';

  @override
  String get shelfNotEmptyNote =>
      'To delete this series, first remove its episodes.';

  @override
  String get shelfEditSeriesTitle => 'Edit series';

  @override
  String get shelfEditPodcastTitle => 'Edit podcast';

  @override
  String get shelfSaved => 'Changes saved.';

  @override
  String get shelfNotFound => 'This series no longer exists.';

  @override
  String get publishSectionTitle => 'Publish';

  @override
  String get publishTileMessage => 'Message';

  @override
  String get publishTileMessageSub => 'A single file';

  @override
  String get publishTileSeries => 'Series';

  @override
  String get publishTilePodcast => 'Podcast';

  @override
  String get publishTileManySub => 'Several episodes';

  @override
  String get allTestimoniesEmpty => 'No testimonies published yet.';

  @override
  String get welcomeFollowTitle => 'Who would you like to follow?';

  @override
  String get welcomeTabChurches => 'Churches';

  @override
  String get welcomeTabServants => 'Servants';

  @override
  String get welcomeSearchServant => 'Search for a servant';

  @override
  String get welcomeNoServants => 'No servants yet.';

  @override
  String get welcomeNoServantResult => 'No servants found.';

  @override
  String get welcomeAllServants => 'All servants';

  @override
  String get welcomeContinue => 'Continue';

  @override
  String welcomeFollowCountAndContinue(int count) {
    return 'Follow $count and continue';
  }

  @override
  String get welcomeNeedsTitle => 'What are you going through right now?';

  @override
  String get welcomeNeedsSubtitle =>
      'If you like, choose: your Home screen will suggest messages to walk with you.';

  @override
  String get welcomeNeedsPrivate =>
      'This choice stays on your phone. You can change it from the Home screen.';

  @override
  String get welcomeStart => 'Get started';

  @override
  String welcomeStepSemantics(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get homeFollowCardTitle => 'Follow your churches and servants';

  @override
  String get homeFollowCardMessage =>
      'Their new messages will show up here first.';

  @override
  String get homeFollowCardAction => 'Choose who to follow';

  @override
  String get homeNeedsCardTitle => 'What are you going through right now?';

  @override
  String get homeNeedsCardMessage =>
      'One tap is enough: your Home screen adapts. This choice stays on your phone.';

  @override
  String get homeNeedsCardAll => 'See all';

  @override
  String get homeNeedsReviewTitle => 'Is this still what you’re going through?';

  @override
  String get homeNeedsReviewKeep => 'Yes, still';

  @override
  String get homeNeedsReviewChange => 'Change';

  @override
  String get homeCardClose => 'Close';

  @override
  String get homeNeedsEdit => 'Edit';

  @override
  String get homeForYou => 'For you';

  @override
  String get homeForYouSubtitle =>
      'Based on what you’re going through and what you listen to';

  @override
  String homeForYouBecauseNeed(String need) {
    return 'You’re going through: $need';
  }

  @override
  String homeForYouBecauseListened(String name) {
    return 'You listened to $name';
  }

  @override
  String get homeDiscoverForYou => 'Churches and servants for you';

  @override
  String get homeDiscoverForYouSubtitle => 'That you don’t follow yet';

  @override
  String get homeDiscoverServant => 'Servant';

  @override
  String get companionChannelName => 'Suggestions';

  @override
  String get companionChannelDescription =>
      'A message to resume or for what you are going through, once in a while';

  @override
  String get companionResumeTitle => 'Pick up where you left off';

  @override
  String companionResumeBody(String duration, String title) {
    return '$duration left in “$title”';
  }

  @override
  String companionResumeBodyShort(String title) {
    return 'You haven\'t finished “$title”';
  }

  @override
  String get companionNeedsTitle => 'A message for what you are going through';

  @override
  String get companionNeedsBody =>
      'Messages chosen for you, to listen to whenever you like.';

  @override
  String get profileSuggestions => 'Suggestions';

  @override
  String get profileSuggestionsSubtitle =>
      'A notification now and then, never at night';

  @override
  String get companionSettingsPhone => 'On this phone';

  @override
  String get companionSettingsPhoneFooter =>
      'At most one suggestion a day, between 7 am and 8 pm. What you are going through stays on this phone.';

  @override
  String get companionSettingsAccount => 'With your account';

  @override
  String get companionSettingsAccountFooter =>
      'Sent based on the churches and servants you follow and what you listen to.';

  @override
  String get companionSettingsLoginFooter =>
      'Sign in to get these suggestions too.';

  @override
  String get companionSettingsOffFooter =>
      'Turn on “Eclesify notifications” in your Profile to get suggestions.';

  @override
  String get companionResume => 'Resume listening';

  @override
  String get companionResumeSubtitle =>
      'A message you started and didn\'t finish';

  @override
  String get companionNeeds => 'For what you are going through';

  @override
  String get companionNeedsSubtitle => 'Messages about what you chose';

  @override
  String get companionPopular => 'Popular with you';

  @override
  String get companionPopularSubtitle =>
      'The most listened message at your churches';

  @override
  String get companionTestimony => 'Testimonies';

  @override
  String get companionTestimonySubtitle =>
      'When a message you listened to touches lives';

  @override
  String companionNeedsTeachingBody(String title, String author) {
    return '“$title” · $author';
  }

  @override
  String get offlineTitle => 'You’re offline';

  @override
  String get offlineMessage =>
      'Pages you’ve already visited are still available, and your downloaded messages play without a connection.';

  @override
  String get offlineOpenDownloads => 'Go to my downloads';

  @override
  String offlineDownloadsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloaded messages',
      one: '1 downloaded message',
      zero: 'No downloaded messages yet',
    );
    return '$_temp0';
  }

  @override
  String get offlineAutoRetry =>
      'This page reloads on its own when you’re back online.';

  @override
  String get offlineBanner => 'Offline · saved pages';

  @override
  String get onlineBanner => 'Back online';

  @override
  String get youtubeUnavailable =>
      'This YouTube video can\'t be played in Eclesify.';

  @override
  String get youtubeOpen => 'Open in YouTube';

  @override
  String get homeFilterFilms => 'Films';

  @override
  String get homeFilterDocumentaries => 'Documentaries';

  @override
  String get homeFilterDramas => 'Dramas';

  @override
  String get homeFilms => 'Films & series';

  @override
  String get homeFilmsSubtitle =>
      'Films, documentaries and dramas from ministries';

  @override
  String get homeGenreEmptyTitle => 'Nothing yet';

  @override
  String get homeGenreEmptyMessage =>
      'Ministries have not published anything here yet. Check back soon.';

  @override
  String filmGenre(String genre) {
    String _temp0 = intl.Intl.selectLogic(genre, {
      'FILM': 'Film',
      'DOCUMENTARY': 'Documentary',
      'DRAMA': 'Drama',
      'other': 'Video',
    });
    return '$_temp0';
  }

  @override
  String filmAgeBadge(String rating) {
    String _temp0 = intl.Intl.selectLogic(rating, {
      'AGE_12': '12+',
      'AGE_16': '16+',
      'other': 'All ages',
    });
    return '$_temp0';
  }

  @override
  String filmAgeLong(String rating) {
    String _temp0 = intl.Intl.selectLogic(rating, {
      'AGE_12': 'Not recommended under 12',
      'AGE_16': 'Not recommended under 16',
      'other': 'All ages',
    });
    return '$_temp0';
  }

  @override
  String filmEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }
}
