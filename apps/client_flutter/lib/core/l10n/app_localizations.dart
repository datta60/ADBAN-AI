import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bn.dart';
import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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
    Locale('bn'),
    Locale('hi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ADBAN AI'**
  String get appTitle;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Your Personal Intelligence'**
  String get appTagline;

  /// No description provided for @brandOrigin.
  ///
  /// In en, this message translates to:
  /// **'Crafted in Bangladesh · Arnob Datta'**
  String get brandOrigin;

  /// No description provided for @phaseBadge.
  ///
  /// In en, this message translates to:
  /// **'Phase 1 · Local UI Foundation'**
  String get phaseBadge;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get navChat;

  /// No description provided for @navHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get navHistory;

  /// No description provided for @navVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get navVoice;

  /// No description provided for @navMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get navMemory;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Launch Workspace'**
  String get actionGetStarted;

  /// No description provided for @actionSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get actionSkip;

  /// No description provided for @actionNewChat.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get actionNewChat;

  /// No description provided for @actionSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get actionSend;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionPin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get actionPin;

  /// No description provided for @actionUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get actionUnpin;

  /// No description provided for @onboardingTitle1.
  ///
  /// In en, this message translates to:
  /// **'Jarvis-Grade Personal Intelligence'**
  String get onboardingTitle1;

  /// No description provided for @onboardingDesc1.
  ///
  /// In en, this message translates to:
  /// **'Built for deep reasoning, proactive assistance, and natural conversation—always truthful about what was executed.'**
  String get onboardingDesc1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In en, this message translates to:
  /// **'Bangladesh-First Multilingual Core'**
  String get onboardingTitle2;

  /// No description provided for @onboardingDesc2.
  ///
  /// In en, this message translates to:
  /// **'Native support strictly for English, Bangladeshi Bangla (including Banglish awareness), and Hindi.'**
  String get onboardingDesc2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In en, this message translates to:
  /// **'Privacy, Memory & Desktop Safety'**
  String get onboardingTitle3;

  /// No description provided for @onboardingDesc3.
  ///
  /// In en, this message translates to:
  /// **'Inspect or erase any memory anytime. Desktop actions always require explicit approval with an instant Emergency Stop.'**
  String get onboardingDesc3;

  /// No description provided for @onboardingQuickSetup.
  ///
  /// In en, this message translates to:
  /// **'Choose your preferred language & theme'**
  String get onboardingQuickSetup;

  /// No description provided for @dashboardGreeting.
  ///
  /// In en, this message translates to:
  /// **'Good morning, Arnob'**
  String get dashboardGreeting;

  /// No description provided for @dashboardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your personal command deck is ready in local preview mode.'**
  String get dashboardSubtitle;

  /// No description provided for @dashboardPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Ask ADBAN AI anything in English, বাংলা, Banglish, or हिन्दी...'**
  String get dashboardPromptHint;

  /// No description provided for @dashboardCapabilitiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Core Intelligence Modules'**
  String get dashboardCapabilitiesTitle;

  /// No description provided for @dashboardRecentChats.
  ///
  /// In en, this message translates to:
  /// **'Recent Conversations'**
  String get dashboardRecentChats;

  /// No description provided for @dashboardPinnedMemories.
  ///
  /// In en, this message translates to:
  /// **'Pinned Memories'**
  String get dashboardPinnedMemories;

  /// No description provided for @dashboardSystemStatus.
  ///
  /// In en, this message translates to:
  /// **'System & Safety Telemetry'**
  String get dashboardSystemStatus;

  /// No description provided for @chatHeaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hybrid Jarvis + Friendly Mode · UI Preview'**
  String get chatHeaderSubtitle;

  /// No description provided for @chatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Message ADBAN AI (English, বাংলা, or हिन्दी)...'**
  String get chatInputHint;

  /// No description provided for @chatPreviewBanner.
  ///
  /// In en, this message translates to:
  /// **'Phase 1 UI Preview: Responses below are local simulations. Live OpenAI & tool APIs connect in Phase 3+.'**
  String get chatPreviewBanner;

  /// No description provided for @chatProposalTitle.
  ///
  /// In en, this message translates to:
  /// **'Proposed Action · Approval Required'**
  String get chatProposalTitle;

  /// No description provided for @chatProposalApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved (Simulated)'**
  String get chatProposalApproved;

  /// No description provided for @chatProposalPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting Your Approval'**
  String get chatProposalPending;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversation History'**
  String get historyTitle;

  /// No description provided for @historySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search conversations...'**
  String get historySearchHint;

  /// No description provided for @historyAllFilter.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get historyAllFilter;

  /// No description provided for @historyPinnedFilter.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get historyPinnedFilter;

  /// No description provided for @voiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Assistant'**
  String get voiceTitle;

  /// No description provided for @voiceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Visual Foundation · Turn-Based & Realtime Ready'**
  String get voiceSubtitle;

  /// No description provided for @voiceStateIdle.
  ///
  /// In en, this message translates to:
  /// **'Ready to listen'**
  String get voiceStateIdle;

  /// No description provided for @voiceStateListening.
  ///
  /// In en, this message translates to:
  /// **'Listening to your voice...'**
  String get voiceStateListening;

  /// No description provided for @voiceStateThinking.
  ///
  /// In en, this message translates to:
  /// **'Reasoning in context...'**
  String get voiceStateThinking;

  /// No description provided for @voiceStateSpeaking.
  ///
  /// In en, this message translates to:
  /// **'Speaking naturally...'**
  String get voiceStateSpeaking;

  /// No description provided for @voiceMicIndicator.
  ///
  /// In en, this message translates to:
  /// **'Mic Preview Only (No Live Audio Capture in Phase 1)'**
  String get voiceMicIndicator;

  /// No description provided for @voiceStateError.
  ///
  /// In en, this message translates to:
  /// **'Voice error — check permissions or type below'**
  String get voiceStateError;

  /// No description provided for @voiceMicActive.
  ///
  /// In en, this message translates to:
  /// **'Microphone Active · Local On-Device STT'**
  String get voiceMicActive;

  /// No description provided for @voiceMicStandby.
  ///
  /// In en, this message translates to:
  /// **'Microphone Off · Tap Start to Speak'**
  String get voiceMicStandby;

  /// No description provided for @voiceStartButton.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get voiceStartButton;

  /// No description provided for @voiceStopButton.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get voiceStopButton;

  /// No description provided for @voiceMuteButton.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get voiceMuteButton;

  /// No description provided for @voiceUnmuteButton.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get voiceUnmuteButton;

  /// No description provided for @voiceInterruptButton.
  ///
  /// In en, this message translates to:
  /// **'Interrupt'**
  String get voiceInterruptButton;

  /// No description provided for @voiceContinuousLabel.
  ///
  /// In en, this message translates to:
  /// **'Continuous Mode'**
  String get voiceContinuousLabel;

  /// No description provided for @voiceContinuousHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically listen again after ADBAN AI finishes speaking (off by default)'**
  String get voiceContinuousHint;

  /// No description provided for @voiceTranscriptTitle.
  ///
  /// In en, this message translates to:
  /// **'Recognized Speech'**
  String get voiceTranscriptTitle;

  /// No description provided for @voiceTranscriptPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Your spoken words will appear here...'**
  String get voiceTranscriptPlaceholder;

  /// No description provided for @voiceReplyTitle.
  ///
  /// In en, this message translates to:
  /// **'ADBAN AI Response'**
  String get voiceReplyTitle;

  /// No description provided for @voiceReplyPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Voice responses will appear here. Live Chat Engine connects in Stage 5.'**
  String get voiceReplyPlaceholder;

  /// No description provided for @voiceOpenTextFallback.
  ///
  /// In en, this message translates to:
  /// **'Type in Chat Instead'**
  String get voiceOpenTextFallback;

  /// No description provided for @memoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal Memory Dashboard'**
  String get memoryTitle;

  /// No description provided for @memorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Full transparency: view, edit, pin, or delete stored personal context.'**
  String get memorySubtitle;

  /// No description provided for @memorySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search memories...'**
  String get memorySearchHint;

  /// No description provided for @memorySensitivePromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Sensitive Memory Consent Preview'**
  String get memorySensitivePromptTitle;

  /// No description provided for @memorySensitivePromptBody.
  ///
  /// In en, this message translates to:
  /// **'ADBAN AI detected a health or financial detail. Store it in long-term memory?'**
  String get memorySensitivePromptBody;

  /// No description provided for @memoryConsentApprove.
  ///
  /// In en, this message translates to:
  /// **'Allow & Save'**
  String get memoryConsentApprove;

  /// No description provided for @memoryConsentDecline.
  ///
  /// In en, this message translates to:
  /// **'Keep Ephemeral'**
  String get memoryConsentDecline;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Theme'**
  String get settingsAppearance;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language (Strict: EN / BN / HI)'**
  String get settingsLanguage;

  /// No description provided for @settingsPersonality.
  ///
  /// In en, this message translates to:
  /// **'AI Personality'**
  String get settingsPersonality;

  /// No description provided for @settingsPersonalityDesc.
  ///
  /// In en, this message translates to:
  /// **'Jarvis-grade precision with warm, natural conversation'**
  String get settingsPersonalityDesc;

  /// No description provided for @settingsProactivity.
  ///
  /// In en, this message translates to:
  /// **'Proactive Assistance'**
  String get settingsProactivity;

  /// No description provided for @settingsBanglishMode.
  ///
  /// In en, this message translates to:
  /// **'Banglish Input Handling'**
  String get settingsBanglishMode;

  /// No description provided for @settingsBanglishDesc.
  ///
  /// In en, this message translates to:
  /// **'Respond in natural Bangladeshi Bangla script'**
  String get settingsBanglishDesc;

  /// No description provided for @settingsMemoryPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Memory Retention & Privacy'**
  String get settingsMemoryPrivacy;

  /// No description provided for @settingsSafety.
  ///
  /// In en, this message translates to:
  /// **'Desktop Automation Safety'**
  String get settingsSafety;

  /// No description provided for @settingsSafetyDesc.
  ///
  /// In en, this message translates to:
  /// **'Zero arbitrary shell execution · Mandatory approval · Emergency Stop'**
  String get settingsSafetyDesc;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language Selector'**
  String get languageTitle;

  /// No description provided for @languageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'ADBAN AI supports exactly three languages: English, Bangla, and Hindi.'**
  String get languageSubtitle;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageBangla.
  ///
  /// In en, this message translates to:
  /// **'Bangla (বাংলা)'**
  String get languageBangla;

  /// No description provided for @languageHindi.
  ///
  /// In en, this message translates to:
  /// **'Hindi (हिन्दी)'**
  String get languageHindi;

  /// No description provided for @themeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme Selector'**
  String get themeTitle;

  /// No description provided for @themeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your visual workspace aesthetic.'**
  String get themeSubtitle;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Obsidian Pulse (Dark)'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Daylight Studio (Light)'**
  String get themeLight;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Match System'**
  String get themeSystem;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile & Devices'**
  String get profileTitle;

  /// No description provided for @profileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Personal workspace identity, sync targets, and privacy ownership.'**
  String get profileSubtitle;

  /// No description provided for @profileExportData.
  ///
  /// In en, this message translates to:
  /// **'Export My Data (JSON)'**
  String get profileExportData;

  /// No description provided for @profileDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account & Memories'**
  String get profileDeleteAccount;

  /// No description provided for @authLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get authLoginTitle;

  /// No description provided for @authLoginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your personal ADBAN AI workspace.'**
  String get authLoginSubtitle;

  /// No description provided for @authRegisterTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Your Account'**
  String get authRegisterTitle;

  /// No description provided for @authRegisterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your private ADBAN AI intelligence profile.'**
  String get authRegisterSubtitle;

  /// No description provided for @authEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get authEmailLabel;

  /// No description provided for @authPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPasswordLabel;

  /// No description provided for @authDisplayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get authDisplayNameLabel;

  /// No description provided for @authConfirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get authConfirmPasswordLabel;

  /// No description provided for @authPreferredLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Preferred Language'**
  String get authPreferredLanguageLabel;

  /// No description provided for @authSignInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get authSignInButton;

  /// No description provided for @authCreateAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get authCreateAccountButton;

  /// No description provided for @authNoAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'New to ADBAN AI? Create an account'**
  String get authNoAccountPrompt;

  /// No description provided for @authHaveAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get authHaveAccountPrompt;

  /// No description provided for @authPreviewOffline.
  ///
  /// In en, this message translates to:
  /// **'Preview UI Offline (Phase 1 Mode)'**
  String get authPreviewOffline;

  /// No description provided for @authLogoutButton.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get authLogoutButton;

  /// No description provided for @authLogoutAllButton.
  ///
  /// In en, this message translates to:
  /// **'Sign Out All Devices'**
  String get authLogoutAllButton;

  /// No description provided for @authEditProfileButton.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get authEditProfileButton;

  /// No description provided for @authChangePasswordButton.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get authChangePasswordButton;

  /// No description provided for @authCurrentPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get authCurrentPasswordLabel;

  /// No description provided for @authNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get authNewPasswordLabel;

  /// No description provided for @authPasswordRuleHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters with letters and numbers'**
  String get authPasswordRuleHint;

  /// No description provided for @authInvalidEmailError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get authInvalidEmailError;

  /// No description provided for @authPasswordMismatchError.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get authPasswordMismatchError;

  /// No description provided for @authSessionBadge.
  ///
  /// In en, this message translates to:
  /// **'Authenticated Session'**
  String get authSessionBadge;

  /// No description provided for @chatEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Start a new conversation'**
  String get chatEmptyTitle;

  /// No description provided for @chatEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask ADBAN AI in English, বাংলা, Banglish, or हिन्दी.'**
  String get chatEmptySubtitle;

  /// No description provided for @chatSendingStatus.
  ///
  /// In en, this message translates to:
  /// **'ADBAN AI is thinking...'**
  String get chatSendingStatus;

  /// No description provided for @chatRetryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get chatRetryButton;

  /// No description provided for @chatRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Conversation'**
  String get chatRenameTitle;

  /// No description provided for @chatDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Conversation'**
  String get chatDeleteTitle;

  /// No description provided for @chatDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this conversation and its messages?'**
  String get chatDeleteConfirm;

  /// No description provided for @chatHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet.'**
  String get chatHistoryEmpty;

  /// No description provided for @memoryActiveCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get memoryActiveCountLabel;

  /// No description provided for @memoryPendingCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Pending Review'**
  String get memoryPendingCountLabel;

  /// No description provided for @memoryAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add Memory'**
  String get memoryAddButton;

  /// No description provided for @memorySettingsButton.
  ///
  /// In en, this message translates to:
  /// **'Privacy Settings'**
  String get memorySettingsButton;

  /// No description provided for @memoryClearAllButton.
  ///
  /// In en, this message translates to:
  /// **'Clear All'**
  String get memoryClearAllButton;

  /// No description provided for @memoryClearAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear All Memories'**
  String get memoryClearAllTitle;

  /// No description provided for @memoryClearAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete all your saved and pending memories? Your privacy settings will be kept.'**
  String get memoryClearAllConfirm;

  /// No description provided for @memoryDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete this memory? It will not be used in future AI responses.'**
  String get memoryDeleteConfirm;

  /// No description provided for @memoryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No personal memories yet'**
  String get memoryEmptyTitle;

  /// No description provided for @memoryEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Memories you save or approve will appear here to personalize ADBAN AI.'**
  String get memoryEmptySubtitle;

  /// No description provided for @memoryLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get memoryLoadMore;

  /// No description provided for @memoryPendingSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Pending Consent Review'**
  String get memoryPendingSectionTitle;

  /// No description provided for @memoryPendingSensitiveHidden.
  ///
  /// In en, this message translates to:
  /// **'Sensitive personal detail awaiting your explicit approval'**
  String get memoryPendingSensitiveHidden;

  /// No description provided for @memoryCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Personal Memory'**
  String get memoryCreateTitle;

  /// No description provided for @memoryContentHint.
  ///
  /// In en, this message translates to:
  /// **'Write something helpful to remember...'**
  String get memoryContentHint;

  /// No description provided for @memoryCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get memoryCategoryLabel;

  /// No description provided for @memorySettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory Privacy Settings'**
  String get memorySettingsTitle;

  /// No description provided for @memorySettingEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable Personal Memory'**
  String get memorySettingEnabled;

  /// No description provided for @memorySettingEnabledDesc.
  ///
  /// In en, this message translates to:
  /// **'Allow ADBAN AI to remember approved context across conversations.'**
  String get memorySettingEnabledDesc;

  /// No description provided for @memorySettingAutoExtract.
  ///
  /// In en, this message translates to:
  /// **'Automatic Memory Extraction'**
  String get memorySettingAutoExtract;

  /// No description provided for @memorySettingAutoExtractDesc.
  ///
  /// In en, this message translates to:
  /// **'Automatically extract non-sensitive preferences and facts from your chats.'**
  String get memorySettingAutoExtractDesc;

  /// No description provided for @memorySettingAskSensitive.
  ///
  /// In en, this message translates to:
  /// **'Ask Before Saving Sensitive Info'**
  String get memorySettingAskSensitive;

  /// No description provided for @memorySettingAskSensitiveDesc.
  ///
  /// In en, this message translates to:
  /// **'Route sensitive personal details to pending review instead of saving automatically.'**
  String get memorySettingAskSensitiveDesc;

  /// No description provided for @memorySettingRetention.
  ///
  /// In en, this message translates to:
  /// **'Retention Period'**
  String get memorySettingRetention;

  /// No description provided for @memoryRetentionForever.
  ///
  /// In en, this message translates to:
  /// **'Keep until deleted'**
  String get memoryRetentionForever;

  /// No description provided for @memoryRetention30.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get memoryRetention30;

  /// No description provided for @memoryRetention90.
  ///
  /// In en, this message translates to:
  /// **'90 days'**
  String get memoryRetention90;

  /// No description provided for @memoryRetention365.
  ///
  /// In en, this message translates to:
  /// **'365 days'**
  String get memoryRetention365;

  /// No description provided for @memoryCatProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get memoryCatProfile;

  /// No description provided for @memoryCatPreference.
  ///
  /// In en, this message translates to:
  /// **'Preference'**
  String get memoryCatPreference;

  /// No description provided for @memoryCatRoutine.
  ///
  /// In en, this message translates to:
  /// **'Routine'**
  String get memoryCatRoutine;

  /// No description provided for @memoryCatProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get memoryCatProject;

  /// No description provided for @memoryCatFact.
  ///
  /// In en, this message translates to:
  /// **'Fact'**
  String get memoryCatFact;

  /// No description provided for @intelDetailsToggle.
  ///
  /// In en, this message translates to:
  /// **'Intelligence details'**
  String get intelDetailsToggle;

  /// No description provided for @intelIntentLabel.
  ///
  /// In en, this message translates to:
  /// **'Intent'**
  String get intelIntentLabel;

  /// No description provided for @intelRegisterLabel.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get intelRegisterLabel;

  /// No description provided for @intelMemoryUsed.
  ///
  /// In en, this message translates to:
  /// **'Personal memory context used'**
  String get intelMemoryUsed;

  /// No description provided for @intelNoMemoryUsed.
  ///
  /// In en, this message translates to:
  /// **'No personal memory used'**
  String get intelNoMemoryUsed;

  /// No description provided for @intelHistoryUsed.
  ///
  /// In en, this message translates to:
  /// **'Conversation context applied'**
  String get intelHistoryUsed;

  /// No description provided for @intelLocalMockBadge.
  ///
  /// In en, this message translates to:
  /// **'Local Mock Engine (No external LLM)'**
  String get intelLocalMockBadge;

  /// No description provided for @intelRegisterEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get intelRegisterEn;

  /// No description provided for @intelRegisterBn.
  ///
  /// In en, this message translates to:
  /// **'Bangla'**
  String get intelRegisterBn;

  /// No description provided for @intelRegisterBanglish.
  ///
  /// In en, this message translates to:
  /// **'Banglish'**
  String get intelRegisterBanglish;

  /// No description provided for @intelRegisterHi.
  ///
  /// In en, this message translates to:
  /// **'Hindi'**
  String get intelRegisterHi;

  /// No description provided for @intelIntentQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get intelIntentQuestion;

  /// No description provided for @intelIntentPreference.
  ///
  /// In en, this message translates to:
  /// **'Preference'**
  String get intelIntentPreference;

  /// No description provided for @intelIntentPlanning.
  ///
  /// In en, this message translates to:
  /// **'Planning & Goal'**
  String get intelIntentPlanning;

  /// No description provided for @intelIntentTask.
  ///
  /// In en, this message translates to:
  /// **'Task / Reminder'**
  String get intelIntentTask;

  /// No description provided for @intelIntentMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get intelIntentMemory;

  /// No description provided for @intelIntentCasual.
  ///
  /// In en, this message translates to:
  /// **'Casual / Greeting'**
  String get intelIntentCasual;

  /// No description provided for @intelMemorySavedNotice.
  ///
  /// In en, this message translates to:
  /// **'New personal memory saved.'**
  String get intelMemorySavedNotice;

  /// No description provided for @intelMemoryPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'Sensitive memory awaiting your approval.'**
  String get intelMemoryPendingNotice;

  /// No description provided for @intelOpenMemoryButton.
  ///
  /// In en, this message translates to:
  /// **'Review Memory'**
  String get intelOpenMemoryButton;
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
      <String>['bn', 'en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bn':
      return AppLocalizationsBn();
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
