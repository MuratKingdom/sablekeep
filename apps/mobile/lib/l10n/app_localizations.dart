import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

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
    Locale('tr')
  ];

  /// Home screen subtitle under the app name. Do not claim 'no trace'.
  ///
  /// In en, this message translates to:
  /// **'Private, end-to-end encrypted rooms'**
  String get appTagline;

  /// No description provided for @homeSectionSession.
  ///
  /// In en, this message translates to:
  /// **'Secure session'**
  String get homeSectionSession;

  /// No description provided for @homeCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a private room'**
  String get homeCreateTitle;

  /// No description provided for @homeCreateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open an end-to-end encrypted room. You choose how many people can join and get an invite code to share.'**
  String get homeCreateSubtitle;

  /// No description provided for @homeJoinTitle.
  ///
  /// In en, this message translates to:
  /// **'Join with an invite code'**
  String get homeJoinTitle;

  /// No description provided for @homeJoinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the invite code the room owner shared with you.'**
  String get homeJoinSubtitle;

  /// Honesty line (PRODUCT_BRIEF §4). Must not promise 'no trace' or that recording is impossible.
  ///
  /// In en, this message translates to:
  /// **'The server cannot see content: messages are encrypted on your device, and the data the app controls is wiped when the room closes.'**
  String get homeHonestyNote;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonBackHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get commonBackHome;

  /// No description provided for @commonSafetyNumber.
  ///
  /// In en, this message translates to:
  /// **'Safety number'**
  String get commonSafetyNumber;

  /// No description provided for @commonPendingApprovals.
  ///
  /// In en, this message translates to:
  /// **'Awaiting approval'**
  String get commonPendingApprovals;

  /// No description provided for @commonRoomCreated.
  ///
  /// In en, this message translates to:
  /// **'Room created'**
  String get commonRoomCreated;

  /// Short, non-identifying label for a room member (first 4 chars of an internal id).
  ///
  /// In en, this message translates to:
  /// **'Member {id}'**
  String commonMemberLabel(String id);

  /// No description provided for @badgeLocalPilot.
  ///
  /// In en, this message translates to:
  /// **'LOCAL PILOT · not production'**
  String get badgeLocalPilot;

  /// No description provided for @badgeLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE · {host}'**
  String badgeLive(String host);

  /// No description provided for @badgeDemo.
  ///
  /// In en, this message translates to:
  /// **'DEMO MODE · no backend connected'**
  String get badgeDemo;

  /// No description provided for @closeRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Close the room?'**
  String get closeRoomTitle;

  /// No description provided for @closeRoomBody.
  ///
  /// In en, this message translates to:
  /// **'The room closes for everyone and its data is deleted from the server. This can\'t be undone.'**
  String get closeRoomBody;

  /// No description provided for @closeRoomButton.
  ///
  /// In en, this message translates to:
  /// **'Close room'**
  String get closeRoomButton;

  /// No description provided for @sessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get sessionTitle;

  /// Honesty line on the error screen. Do not claim 'no trace'.
  ///
  /// In en, this message translates to:
  /// **'Sessions in private rooms don\'t persist; content isn\'t stored.'**
  String get sessionErrorNote;

  /// Tokens have no expiry; never say 'expired'.
  ///
  /// In en, this message translates to:
  /// **'This invite code is invalid, already used, or revoked. Ask the room owner for a new invite.'**
  String get errorInvalidToken;

  /// No description provided for @errorAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t verify the session. Please try again.'**
  String get errorAuthFailed;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in a moment.'**
  String get errorRateLimited;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the server. Check your connection.'**
  String get errorServer;

  /// No description provided for @errorConnectionLost.
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Private rooms don\'t hold messages for later; start a new session.'**
  String get errorConnectionLost;

  /// No description provided for @errorPeerOffline.
  ///
  /// In en, this message translates to:
  /// **'The other person is offline. Messages aren\'t stored; try again.'**
  String get errorPeerOffline;

  /// No description provided for @errorKeyExchangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t set up the secure connection. Start a new session.'**
  String get errorKeyExchangeFailed;

  /// No description provided for @errorRoomClosed.
  ///
  /// In en, this message translates to:
  /// **'The room was closed.'**
  String get errorRoomClosed;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @errorWidgetMessage.
  ///
  /// In en, this message translates to:
  /// **'This screen couldn\'t be displayed. Go back and try again.'**
  String get errorWidgetMessage;

  /// No description provided for @errorWaitingListFull.
  ///
  /// In en, this message translates to:
  /// **'This room\'s waiting list is full. Try again later or ask the room owner.'**
  String get errorWaitingListFull;

  /// No description provided for @errorRoomFull.
  ///
  /// In en, this message translates to:
  /// **'This room is full.'**
  String get errorRoomFull;

  /// No description provided for @errorRoomNotFound.
  ///
  /// In en, this message translates to:
  /// **'This room no longer exists.'**
  String get errorRoomNotFound;

  /// No description provided for @errorMediaQuota.
  ///
  /// In en, this message translates to:
  /// **'This room has reached its media limit. Wait for older items to expire.'**
  String get errorMediaQuota;

  /// No description provided for @notifyCallChannelName.
  ///
  /// In en, this message translates to:
  /// **'Incoming call'**
  String get notifyCallChannelName;

  /// No description provided for @notifyCallChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Alerts for incoming calls while the app is in the background'**
  String get notifyCallChannelDescription;

  /// No description provided for @notifyMessageChannelName.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get notifyMessageChannelName;

  /// No description provided for @notifyMessageChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Alerts for new messages while the app is in the background'**
  String get notifyMessageChannelDescription;

  /// Lock-screen notification body. Must stay neutral: no content, sender or room.
  ///
  /// In en, this message translates to:
  /// **'You have a new message'**
  String get notifyNewMessage;

  /// No description provided for @notifyKeepAlive.
  ///
  /// In en, this message translates to:
  /// **'Secure session open'**
  String get notifyKeepAlive;

  /// No description provided for @notifyKeepAliveChannel.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get notifyKeepAliveChannel;

  /// No description provided for @lobbyTitleOwner.
  ///
  /// In en, this message translates to:
  /// **'Your room is ready'**
  String get lobbyTitleOwner;

  /// No description provided for @lobbyTitleGuest.
  ///
  /// In en, this message translates to:
  /// **'Waiting room'**
  String get lobbyTitleGuest;

  /// No description provided for @lobbyInviteHeading.
  ///
  /// In en, this message translates to:
  /// **'Invite your guest'**
  String get lobbyInviteHeading;

  /// No description provided for @lobbyInviteSingleUse.
  ///
  /// In en, this message translates to:
  /// **'Share this invite code with your guest. It works once, so only one person can join.'**
  String get lobbyInviteSingleUse;

  /// No description provided for @lobbyInviteGroup.
  ///
  /// In en, this message translates to:
  /// **'Share this invite code with your guests. The room holds {maxMembers} people; the invite closes once it\'s full.'**
  String lobbyInviteGroup(int maxMembers);

  /// No description provided for @lobbyHintOwner.
  ///
  /// In en, this message translates to:
  /// **'The secure session starts once your guest enters the code and you approve them.'**
  String get lobbyHintOwner;

  /// No description provided for @lobbyHintGuest.
  ///
  /// In en, this message translates to:
  /// **'The secure session starts automatically once the room owner approves you.'**
  String get lobbyHintGuest;

  /// No description provided for @lobbyStatusWaitingGuest.
  ///
  /// In en, this message translates to:
  /// **'Waiting for guest…'**
  String get lobbyStatusWaitingGuest;

  /// No description provided for @lobbyStatusJoining.
  ///
  /// In en, this message translates to:
  /// **'Joining the room…'**
  String get lobbyStatusJoining;

  /// No description provided for @lobbyStatusWaitingOwner.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the room owner\'s approval…'**
  String get lobbyStatusWaitingOwner;

  /// No description provided for @lobbyStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Establishing a secure connection…'**
  String get lobbyStatusConnecting;

  /// No description provided for @lobbyStatusExchangingKeys.
  ///
  /// In en, this message translates to:
  /// **'Securing the connection…'**
  String get lobbyStatusExchangingKeys;

  /// No description provided for @lobbyStatusPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get lobbyStatusPreparing;

  /// No description provided for @lobbyStepTokenReady.
  ///
  /// In en, this message translates to:
  /// **'Invite code ready'**
  String get lobbyStepTokenReady;

  /// No description provided for @lobbyStepWaitingGuest.
  ///
  /// In en, this message translates to:
  /// **'Waiting for guest'**
  String get lobbyStepWaitingGuest;

  /// No description provided for @lobbyStepWaitingGuestDetail.
  ///
  /// In en, this message translates to:
  /// **'You approve whoever enters the code'**
  String get lobbyStepWaitingGuestDetail;

  /// No description provided for @lobbyStepSecureSession.
  ///
  /// In en, this message translates to:
  /// **'Secure session'**
  String get lobbyStepSecureSession;

  /// No description provided for @lobbyStepKeyExchange.
  ///
  /// In en, this message translates to:
  /// **'End-to-end encryption starts'**
  String get lobbyStepKeyExchange;

  /// No description provided for @lobbyStepTokenVerified.
  ///
  /// In en, this message translates to:
  /// **'Invite code accepted'**
  String get lobbyStepTokenVerified;

  /// No description provided for @lobbyStepApiApproved.
  ///
  /// In en, this message translates to:
  /// **'Your code is valid'**
  String get lobbyStepApiApproved;

  /// No description provided for @lobbyStepAwaitingApproval.
  ///
  /// In en, this message translates to:
  /// **'Awaiting approval'**
  String get lobbyStepAwaitingApproval;

  /// No description provided for @lobbyStepOwnerReviewing.
  ///
  /// In en, this message translates to:
  /// **'The room owner is reviewing'**
  String get lobbyStepOwnerReviewing;

  /// No description provided for @lobbyTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get lobbyTokenLabel;

  /// No description provided for @lobbyCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get lobbyCopy;

  /// No description provided for @lobbyTokenCopied.
  ///
  /// In en, this message translates to:
  /// **'Invite code copied'**
  String get lobbyTokenCopied;

  /// No description provided for @lobbyTokenNote.
  ///
  /// In en, this message translates to:
  /// **'Only people you approve can join.'**
  String get lobbyTokenNote;

  /// No description provided for @lobbyShare.
  ///
  /// In en, this message translates to:
  /// **'Share invite'**
  String get lobbyShare;

  /// Text sent via the OS share sheet. No claims beyond 'private room'.
  ///
  /// In en, this message translates to:
  /// **'Join my private room on Sablekeep:\n{link}\n\nIf the link doesn\'t open, enter this invite code in the app: {code}'**
  String lobbyShareMessage(String link, String code);

  /// No description provided for @lobbyShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Sablekeep invite'**
  String get lobbyShareSubject;

  /// No description provided for @waitingApprovalPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting approval…'**
  String get waitingApprovalPending;

  /// No description provided for @waitingApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get waitingApproved;

  /// No description provided for @waitingRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get waitingRejected;

  /// No description provided for @createRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Private room'**
  String get createRoomTitle;

  /// Honesty: 'minimize', never 'no trace'.
  ///
  /// In en, this message translates to:
  /// **'An end-to-end encrypted room for sensitive conversations, designed to leave as little behind as possible. The server can\'t read what you send.'**
  String get createRoomIntro;

  /// No description provided for @createRoomFeatureE2eeTitle.
  ///
  /// In en, this message translates to:
  /// **'End-to-end encryption'**
  String get createRoomFeatureE2eeTitle;

  /// No description provided for @createRoomFeatureE2eeDetail.
  ///
  /// In en, this message translates to:
  /// **'Keys stay on your devices; the server only passes along messages it can\'t read.'**
  String get createRoomFeatureE2eeDetail;

  /// Replaces the former 'leaves no trace' claim (forbidden by the honesty line).
  ///
  /// In en, this message translates to:
  /// **'Ephemeral messages'**
  String get createRoomFeatureEphemeralTitle;

  /// No description provided for @createRoomFeatureEphemeralDetail.
  ///
  /// In en, this message translates to:
  /// **'Messages aren\'t held for later; they\'re cleared when the last person leaves.'**
  String get createRoomFeatureEphemeralDetail;

  /// No description provided for @createRoomFeatureApprovalTitle.
  ///
  /// In en, this message translates to:
  /// **'Approved invites'**
  String get createRoomFeatureApprovalTitle;

  /// No description provided for @createRoomFeatureApprovalDetail.
  ///
  /// In en, this message translates to:
  /// **'Everyone who joins needs your approval; the invite closes once the room is full.'**
  String get createRoomFeatureApprovalDetail;

  /// No description provided for @createRoomSectionMembers.
  ///
  /// In en, this message translates to:
  /// **'Number of people'**
  String get createRoomSectionMembers;

  /// No description provided for @createRoomMembersQuestion.
  ///
  /// In en, this message translates to:
  /// **'How many people will join?'**
  String get createRoomMembersQuestion;

  /// Create room: member count help. Server cap ROOM_MAX_MEMBERS=100; owner leaving closes the room for everyone.
  ///
  /// In en, this message translates to:
  /// **'Total including you, up to 100. The invite closes once the room is full. When you (the owner) leave or the last person leaves, the room closes and its data is cleared.'**
  String get createRoomMembersHelp;

  /// No description provided for @createRoomMembersHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 2'**
  String get createRoomMembersHint;

  /// No description provided for @createRoomMembersError.
  ///
  /// In en, this message translates to:
  /// **'Enter at least {min} people (including you).'**
  String createRoomMembersError(int min);

  /// No description provided for @createRoomSectionMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get createRoomSectionMessages;

  /// No description provided for @createRoomTimedMessages.
  ///
  /// In en, this message translates to:
  /// **'Disappearing messages'**
  String get createRoomTimedMessages;

  /// No description provided for @createRoomTimedMessagesDetail.
  ///
  /// In en, this message translates to:
  /// **'Messages are removed from both devices after this time.'**
  String get createRoomTimedMessagesDetail;

  /// No description provided for @createRoomTtlOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get createRoomTtlOff;

  /// No description provided for @createRoomTtlSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String createRoomTtlSeconds(int seconds);

  /// No description provided for @createRoomTtlMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String createRoomTtlMinutes(int minutes);

  /// Honesty line: protection is device-dependent; never claim screenshots are impossible.
  ///
  /// In en, this message translates to:
  /// **'Screenshot protection blocks or blacks out captures on supported devices. It can\'t stop someone filming the screen with another device.'**
  String get createRoomCaptureNote;

  /// No description provided for @createRoomButton.
  ///
  /// In en, this message translates to:
  /// **'Create room'**
  String get createRoomButton;

  /// No description provided for @createRoomTokenShownOnce.
  ///
  /// In en, this message translates to:
  /// **'The invite code is shown only once.'**
  String get createRoomTokenShownOnce;

  /// No description provided for @createRoomTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Invite code (shown once)'**
  String get createRoomTokenLabel;

  /// No description provided for @createRoomTokenNote.
  ///
  /// In en, this message translates to:
  /// **'Your invite code is only used to let people into this room.'**
  String get createRoomTokenNote;

  /// No description provided for @chatRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Private room'**
  String get chatRoomTitle;

  /// No description provided for @chatE2eeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'end-to-end encrypted'**
  String get chatE2eeSubtitle;

  /// No description provided for @chatVoiceCall.
  ///
  /// In en, this message translates to:
  /// **'Voice call'**
  String get chatVoiceCall;

  /// No description provided for @chatVideoCall.
  ///
  /// In en, this message translates to:
  /// **'Video call'**
  String get chatVideoCall;

  /// No description provided for @chatBannerBlocked.
  ///
  /// In en, this message translates to:
  /// **'Compare the safety number again before sending.'**
  String get chatBannerBlocked;

  /// Honesty: screenshot protection only works on supported devices.
  ///
  /// In en, this message translates to:
  /// **'End-to-end encryption on • screenshot protection on supported devices'**
  String get chatBannerActive;

  /// No description provided for @chatSendBlocked.
  ///
  /// In en, this message translates to:
  /// **'Sending is paused until you verify the security key again.'**
  String get chatSendBlocked;

  /// No description provided for @chatTrustUnverified.
  ///
  /// In en, this message translates to:
  /// **'Unverified secure session'**
  String get chatTrustUnverified;

  /// No description provided for @chatTrustVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified secure session'**
  String get chatTrustVerified;

  /// No description provided for @chatTrustChanged.
  ///
  /// In en, this message translates to:
  /// **'Security key changed'**
  String get chatTrustChanged;

  /// No description provided for @chatTrustVerifiedShort.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get chatTrustVerifiedShort;

  /// No description provided for @chatViewSafetyNumber.
  ///
  /// In en, this message translates to:
  /// **'View safety number'**
  String get chatViewSafetyNumber;

  /// No description provided for @chatMediaEncrypted.
  ///
  /// In en, this message translates to:
  /// **'encrypted'**
  String get chatMediaEncrypted;

  /// No description provided for @chatMediaViewOnceMeta.
  ///
  /// In en, this message translates to:
  /// **'{mimeType} • view once'**
  String chatMediaViewOnceMeta(String mimeType);

  /// No description provided for @chatMediaOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get chatMediaOpen;

  /// No description provided for @chatMediaSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get chatMediaSending;

  /// No description provided for @chatMediaSent.
  ///
  /// In en, this message translates to:
  /// **'Sent • view once'**
  String get chatMediaSent;

  /// No description provided for @chatMediaOpened.
  ///
  /// In en, this message translates to:
  /// **'Viewed'**
  String get chatMediaOpened;

  /// No description provided for @chatMediaFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send'**
  String get chatMediaFailed;

  /// Accessibility label for an outgoing message that is waiting for the server's delivery confirmation.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get chatMsgSending;

  /// Outgoing message reached the other person's device while it was online. NOT 'read' — never imply the message was read.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get chatMsgDelivered;

  /// Group room: number of online devices the message was handed to. Not 'read'.
  ///
  /// In en, this message translates to:
  /// **'Delivered to {count}'**
  String chatMsgDeliveredTo(int count);

  /// Accessibility label for the error icon on an outgoing message that was not delivered.
  ///
  /// In en, this message translates to:
  /// **'Not delivered'**
  String get chatMsgNotDelivered;

  /// Shown under an outgoing message that failed (timeout / connection). Tapping the bubble resends it.
  ///
  /// In en, this message translates to:
  /// **'Not delivered · Tap to retry'**
  String get chatMsgNotDeliveredRetry;

  /// Shown under an outgoing message when the server reports no other member was online. Honest: messages are not queued or stored.
  ///
  /// In en, this message translates to:
  /// **'Not delivered — nobody else is online. Messages aren\'t stored, so try again when they\'re back.'**
  String get chatMsgFailedOffline;

  /// No description provided for @chatMsgTapToRetry.
  ///
  /// In en, this message translates to:
  /// **'Tap to retry'**
  String get chatMsgTapToRetry;

  /// Screen reader tap hint on a failed message bubble.
  ///
  /// In en, this message translates to:
  /// **'retry sending'**
  String get chatMsgRetryHint;

  /// Snackbar when the user taps send but there is no live secure session; the composer keeps the text.
  ///
  /// In en, this message translates to:
  /// **'Not connected right now, so this wasn\'t sent. Your text is still in the box.'**
  String get chatSendNotConnected;

  /// No description provided for @chatEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Secure room ready'**
  String get chatEmptyTitle;

  /// No description provided for @chatEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Messages in this room are end-to-end encrypted and aren\'t stored on the server. Write the first message to get started.'**
  String get chatEmptyBody;

  /// No description provided for @composerAttach.
  ///
  /// In en, this message translates to:
  /// **'Send view-once media'**
  String get composerAttach;

  /// No description provided for @composerHint.
  ///
  /// In en, this message translates to:
  /// **'Write a secure message…'**
  String get composerHint;

  /// Honesty line: blocking depends on the device; never claim screenshots are impossible.
  ///
  /// In en, this message translates to:
  /// **'Messages are only shown on these devices; on supported devices, screenshots are blocked or blacked out.'**
  String get composerHonesty;

  /// No description provided for @mediaViewOnce.
  ///
  /// In en, this message translates to:
  /// **'View-once media'**
  String get mediaViewOnce;

  /// No description provided for @mediaProtectedStamp.
  ///
  /// In en, this message translates to:
  /// **'Protected'**
  String get mediaProtectedStamp;

  /// No description provided for @mediaProtectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Content protected'**
  String get mediaProtectedTitle;

  /// No description provided for @mediaProtectedBody.
  ///
  /// In en, this message translates to:
  /// **'The single view has been used, or a capture attempt was detected.'**
  String get mediaProtectedBody;

  /// No description provided for @mediaPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'view-once media'**
  String get mediaPlaceholder;

  /// No description provided for @mediaRemainingOne.
  ///
  /// In en, this message translates to:
  /// **'1 LEFT'**
  String get mediaRemainingOne;

  /// No description provided for @mediaDecodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t decode the image'**
  String get mediaDecodeFailed;

  /// No description provided for @callPeerFallback.
  ///
  /// In en, this message translates to:
  /// **'Participant'**
  String get callPeerFallback;

  /// No description provided for @callTheOtherPerson.
  ///
  /// In en, this message translates to:
  /// **'The other person'**
  String get callTheOtherPerson;

  /// Shown when call authentication fails (possible MITM). Must point to safety-number comparison, not 'try again'.
  ///
  /// In en, this message translates to:
  /// **'The call failed security verification and was ended. Compare your safety number with the other person.'**
  String get callUnverifiedEnded;

  /// No description provided for @callDeclined.
  ///
  /// In en, this message translates to:
  /// **'Call declined'**
  String get callDeclined;

  /// No description provided for @callTurnRequired.
  ///
  /// In en, this message translates to:
  /// **'Calls need a TURN server (not configured)'**
  String get callTurnRequired;

  /// No description provided for @callConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect the call'**
  String get callConnectFailed;

  /// No description provided for @callBusy.
  ///
  /// In en, this message translates to:
  /// **'Call is full — the {limit}-person limit has been reached'**
  String callBusy(int limit);

  /// No description provided for @callEnded.
  ///
  /// In en, this message translates to:
  /// **'Call ended'**
  String get callEnded;

  /// No description provided for @callRoomOverLimitVoice.
  ///
  /// In en, this message translates to:
  /// **'There are {count} people in the room; at most {limit} can join a voice call. Anyone after that gets a \"busy\" reply.'**
  String callRoomOverLimitVoice(int count, int limit);

  /// No description provided for @callRoomOverLimitVideo.
  ///
  /// In en, this message translates to:
  /// **'There are {count} people in the room; at most {limit} can join a video call. Anyone after that gets a \"busy\" reply.'**
  String callRoomOverLimitVideo(int count, int limit);

  /// No description provided for @callCapacityVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice call {count}/{limit}'**
  String callCapacityVoice(int count, int limit);

  /// No description provided for @callCapacityVideo.
  ///
  /// In en, this message translates to:
  /// **'Video call {count}/{limit}'**
  String callCapacityVideo(int count, int limit);

  /// Appended to the call capacity line; keep the leading spaces.
  ///
  /// In en, this message translates to:
  /// **'  ·  Room: {count} people'**
  String callCapacityRoomSuffix(int count);

  /// No description provided for @callTileConnecting.
  ///
  /// In en, this message translates to:
  /// **'connecting…'**
  String get callTileConnecting;

  /// No description provided for @callStateIncoming.
  ///
  /// In en, this message translates to:
  /// **'Incoming call…'**
  String get callStateIncoming;

  /// No description provided for @callStateRinging.
  ///
  /// In en, this message translates to:
  /// **'Ringing…'**
  String get callStateRinging;

  /// No description provided for @callStateConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get callStateConnecting;

  /// No description provided for @callStateConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get callStateConnected;

  /// No description provided for @callUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute microphone'**
  String get callUnmute;

  /// No description provided for @callMute.
  ///
  /// In en, this message translates to:
  /// **'Mute microphone'**
  String get callMute;

  /// No description provided for @callSpeakerOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off speaker (use earpiece)'**
  String get callSpeakerOff;

  /// No description provided for @callSpeakerOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on speaker'**
  String get callSpeakerOn;

  /// No description provided for @callHangup.
  ///
  /// In en, this message translates to:
  /// **'End call'**
  String get callHangup;

  /// No description provided for @callCameraOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off camera (audio continues)'**
  String get callCameraOff;

  /// No description provided for @callCameraOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on camera'**
  String get callCameraOn;

  /// No description provided for @callFlipCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch front/back camera'**
  String get callFlipCamera;

  /// No description provided for @callIncomingVoice.
  ///
  /// In en, this message translates to:
  /// **'Incoming voice call'**
  String get callIncomingVoice;

  /// No description provided for @callIncomingVideo.
  ///
  /// In en, this message translates to:
  /// **'Incoming video call'**
  String get callIncomingVideo;

  /// No description provided for @callAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get callAccept;

  /// No description provided for @callDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get callDecline;

  /// CONTRACT-HONESTY: a live call CAN be recorded by the other side. Never imply it can't.
  ///
  /// In en, this message translates to:
  /// **'The other person can record this call'**
  String get callRecordableNotice;

  /// Device test: FLAG_SECURE blacks out video but audio can still be recorded. Keep this caveat explicit.
  ///
  /// In en, this message translates to:
  /// **'Screen protection blocks the picture, NOT the audio'**
  String get callAudioCaveat;

  /// No description provided for @wipeScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Session ended'**
  String get wipeScreenTitle;

  /// No description provided for @wipeStamp.
  ///
  /// In en, this message translates to:
  /// **'FILE CLOSED'**
  String get wipeStamp;

  /// No description provided for @wipeTitleClosed.
  ///
  /// In en, this message translates to:
  /// **'Room closed'**
  String get wipeTitleClosed;

  /// Honesty: only data the app controls is cleared.
  ///
  /// In en, this message translates to:
  /// **'The conversation ended; the data the app controls has been cleared.'**
  String get wipeDetailEnded;

  /// No description provided for @wipeDetailServerClosed.
  ///
  /// In en, this message translates to:
  /// **'The server closed the room; its data has been cleared.'**
  String get wipeDetailServerClosed;

  /// No description provided for @wipeTitleWiped.
  ///
  /// In en, this message translates to:
  /// **'Room deleted'**
  String get wipeTitleWiped;

  /// No description provided for @wipeDetailWiped.
  ///
  /// In en, this message translates to:
  /// **'The room and its temporary data were deleted.'**
  String get wipeDetailWiped;

  /// No description provided for @wipeTitleDefault.
  ///
  /// In en, this message translates to:
  /// **'Room ended'**
  String get wipeTitleDefault;

  /// No description provided for @wipeDetailDefault.
  ///
  /// In en, this message translates to:
  /// **'Data cleared.'**
  String get wipeDetailDefault;

  /// No description provided for @wipeSectionSummary.
  ///
  /// In en, this message translates to:
  /// **'Cleanup summary'**
  String get wipeSectionSummary;

  /// No description provided for @wipeRowMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get wipeRowMessages;

  /// No description provided for @wipeRowMessagesDetail.
  ///
  /// In en, this message translates to:
  /// **'Removed from this device'**
  String get wipeRowMessagesDetail;

  /// No description provided for @wipeRowKeys.
  ///
  /// In en, this message translates to:
  /// **'Keys'**
  String get wipeRowKeys;

  /// No description provided for @wipeRowKeysDetail.
  ///
  /// In en, this message translates to:
  /// **'Discarded'**
  String get wipeRowKeysDetail;

  /// No description provided for @wipeRowMedia.
  ///
  /// In en, this message translates to:
  /// **'View-once photos'**
  String get wipeRowMedia;

  /// No description provided for @wipeRowMediaDetail.
  ///
  /// In en, this message translates to:
  /// **'Deleted from the server'**
  String get wipeRowMediaDetail;

  /// No description provided for @wipeBannerLabel.
  ///
  /// In en, this message translates to:
  /// **'Nothing is held for later'**
  String get wipeBannerLabel;

  /// No description provided for @wipeBannerSub.
  ///
  /// In en, this message translates to:
  /// **'Messages aren\'t kept after the connection closes. To talk again, create a new room.'**
  String get wipeBannerSub;

  /// Honesty line (PRODUCT_BRIEF §4): state the limits explicitly.
  ///
  /// In en, this message translates to:
  /// **'The data the app controls has been cleared. Not covered: device backups, screenshots taken by the other person with another device, and physical forensics.'**
  String get wipeHonestyNote;

  /// No description provided for @safetyTitle.
  ///
  /// In en, this message translates to:
  /// **'Security verification'**
  String get safetyTitle;

  /// No description provided for @safetyBannerLabel.
  ///
  /// In en, this message translates to:
  /// **'Verify identities'**
  String get safetyBannerLabel;

  /// No description provided for @safetyBannerSub.
  ///
  /// In en, this message translates to:
  /// **'The session is encrypted. Verifying confirms that no one is sitting between you and the other person.'**
  String get safetyBannerSub;

  /// No description provided for @safetyInstructions.
  ///
  /// In en, this message translates to:
  /// **'Compare this code with the other person over a separate channel (in person, by phone, or another app).'**
  String get safetyInstructions;

  /// No description provided for @safetySameOnBoth.
  ///
  /// In en, this message translates to:
  /// **'Both devices should show the same number.'**
  String get safetySameOnBoth;

  /// Honesty line: unverified sessions are not MITM-proof.
  ///
  /// In en, this message translates to:
  /// **'If you skip verification, the session is still encrypted, but you can\'t be sure no one is intercepting it (a man-in-the-middle attack).'**
  String get safetyHonestyNote;

  /// No description provided for @safetyMarkVerified.
  ///
  /// In en, this message translates to:
  /// **'They match, mark as verified'**
  String get safetyMarkVerified;

  /// No description provided for @joinTitle.
  ///
  /// In en, this message translates to:
  /// **'Join room'**
  String get joinTitle;

  /// No description provided for @joinHeading.
  ///
  /// In en, this message translates to:
  /// **'Join a secure room'**
  String get joinHeading;

  /// No description provided for @joinIntro.
  ///
  /// In en, this message translates to:
  /// **'Enter the invite code the room owner shared with you.'**
  String get joinIntro;

  /// No description provided for @joinSectionToken.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get joinSectionToken;

  /// No description provided for @joinPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get joinPaste;

  /// No description provided for @joinErrorEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the invite code.'**
  String get joinErrorEmpty;

  /// No description provided for @joinErrorPrefix.
  ///
  /// In en, this message translates to:
  /// **'Invite codes start with “tg_”. Check the code and try again.'**
  String get joinErrorPrefix;

  /// No description provided for @joinGatewayTitle.
  ///
  /// In en, this message translates to:
  /// **'How your code is used'**
  String get joinGatewayTitle;

  /// No description provided for @joinGatewayBody.
  ///
  /// In en, this message translates to:
  /// **'Your invite code is only used to let you into this room.'**
  String get joinGatewayBody;

  /// No description provided for @joinHonestyNote.
  ///
  /// In en, this message translates to:
  /// **'The code isn\'t stored, logged, or shared.'**
  String get joinHonestyNote;

  /// No description provided for @joinButton.
  ///
  /// In en, this message translates to:
  /// **'Enter secure room'**
  String get joinButton;

  /// No description provided for @approvalWantsToJoin.
  ///
  /// In en, this message translates to:
  /// **'Wants to join'**
  String get approvalWantsToJoin;

  /// No description provided for @approvalFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Key fingerprint'**
  String get approvalFingerprint;

  /// Security: the out-of-band fingerprint check is the owner's only defence against a leaked invite.
  ///
  /// In en, this message translates to:
  /// **'Before approving, compare this value with the person over a SEPARATE channel (phone, in person). If it doesn\'t match, don\'t approve — the invite may have fallen into someone else\'s hands.'**
  String get approvalCompare;

  /// No description provided for @approvalApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approvalApprove;

  /// No description provided for @approvalReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get approvalReject;

  /// No description provided for @approvalBannerOne.
  ///
  /// In en, this message translates to:
  /// **'One person wants to join the room'**
  String get approvalBannerOne;

  /// Only used for count >= 2.
  ///
  /// In en, this message translates to:
  /// **'{count} people want to join the room'**
  String approvalBannerMany(int count);

  /// No description provided for @approvalReview.
  ///
  /// In en, this message translates to:
  /// **'Review and decide'**
  String get approvalReview;

  /// No description provided for @identityChangedTitle.
  ///
  /// In en, this message translates to:
  /// **'Security key changed'**
  String get identityChangedTitle;

  /// No description provided for @identityChangedDetail.
  ///
  /// In en, this message translates to:
  /// **'This person\'s security key has changed. Compare and verify the safety number again before continuing.'**
  String get identityChangedDetail;

  /// No description provided for @identityChangedNote.
  ///
  /// In en, this message translates to:
  /// **'Sending is paused until you verify. This protects you if someone is trying to intercept the conversation.'**
  String get identityChangedNote;

  /// No description provided for @identityChangedReverify.
  ///
  /// In en, this message translates to:
  /// **'Verify again'**
  String get identityChangedReverify;

  /// No description provided for @countdownExpired.
  ///
  /// In en, this message translates to:
  /// **'expired'**
  String get countdownExpired;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onboardingBack;

  /// No description provided for @onboardingIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'Private rooms for sensitive conversations'**
  String get onboardingIntroTitle;

  /// Onboarding intro. Accurate lifecycle: the server closes the room when the OWNER leaves (owner leave == close) and when the last person leaves.
  ///
  /// In en, this message translates to:
  /// **'Open a room, invite people with a code, and talk. The room closes and its data is deleted when the owner leaves or the last person leaves.'**
  String get onboardingIntroBody;

  /// No description provided for @onboardingIntroNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account, phone number or email'**
  String get onboardingIntroNoAccount;

  /// No description provided for @onboardingIntroInvite.
  ///
  /// In en, this message translates to:
  /// **'Only people with your invite can ask to join'**
  String get onboardingIntroInvite;

  /// No description provided for @onboardingIntroApproval.
  ///
  /// In en, this message translates to:
  /// **'You approve everyone who joins'**
  String get onboardingIntroApproval;

  /// No description provided for @onboardingLimitsTitle.
  ///
  /// In en, this message translates to:
  /// **'What it protects, and what it can\'t'**
  String get onboardingLimitsTitle;

  /// No description provided for @onboardingLimitsE2ee.
  ///
  /// In en, this message translates to:
  /// **'Messages, photos and calls are end-to-end encrypted. Our server passes them along but can\'t read them.'**
  String get onboardingLimitsE2ee;

  /// No description provided for @onboardingLimitsWipe.
  ///
  /// In en, this message translates to:
  /// **'When a room closes, the data the app controls is deleted, on your device and on our server.'**
  String get onboardingLimitsWipe;

  /// Must keep the 'on supported devices' qualifier.
  ///
  /// In en, this message translates to:
  /// **'Screenshots and screen recording are blocked on supported devices.'**
  String get onboardingLimitsScreenshot;

  /// Honesty line (PRODUCT_BRIEF §4): never claim recording/photographing can be prevented.
  ///
  /// In en, this message translates to:
  /// **'No app can stop someone from photographing their screen with another device. Only share what you\'d be comfortable with the other person keeping.'**
  String get onboardingLimitsCannot;

  /// No description provided for @onboardingTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you start'**
  String get onboardingTermsTitle;

  /// No description provided for @onboardingTermsBody.
  ///
  /// In en, this message translates to:
  /// **'Sablekeep is for adults. Don\'t use it for anything illegal, to harm anyone, or to share child sexual abuse material — we act on reports.'**
  String get onboardingTermsBody;

  /// No description provided for @onboardingTermsLink.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get onboardingTermsLink;

  /// No description provided for @onboardingPrivacyLink.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get onboardingPrivacyLink;

  /// Consent checkbox. Must mention 18+ and both documents.
  ///
  /// In en, this message translates to:
  /// **'I\'m 18 or older and I agree to the Terms of use and the Privacy policy.'**
  String get onboardingAgree;

  /// No description provided for @onboardingAccept.
  ///
  /// In en, this message translates to:
  /// **'Agree and continue'**
  String get onboardingAccept;

  /// No description provided for @onboardingLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the page. Visit sablekeep.com from your browser.'**
  String get onboardingLinkFailed;

  /// No description provided for @moderationMenuReportBlock.
  ///
  /// In en, this message translates to:
  /// **'Report or block'**
  String get moderationMenuReportBlock;

  /// No description provided for @moderationMenuTooltip.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moderationMenuTooltip;

  /// Shown from the chat menu when there is no single person to act on. Explains the long-press gesture.
  ///
  /// In en, this message translates to:
  /// **'Press and hold a message to report or block its sender.'**
  String get moderationLongPressHint;

  /// Screen-reader long-press hint on an incoming message, read as 'double tap and hold to …'.
  ///
  /// In en, this message translates to:
  /// **'report or block the sender'**
  String get moderationSemanticsHint;

  /// No description provided for @moderationReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get moderationReport;

  /// No description provided for @moderationReportSub.
  ///
  /// In en, this message translates to:
  /// **'Email the messages you choose to Sablekeep'**
  String get moderationReportSub;

  /// No description provided for @moderationBlock.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get moderationBlock;

  /// No description provided for @moderationBlockSub.
  ///
  /// In en, this message translates to:
  /// **'Hide their messages on this device'**
  String get moderationBlockSub;

  /// No description provided for @moderationAlreadyBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked on this device'**
  String get moderationAlreadyBlocked;

  /// No description provided for @moderationRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from room'**
  String get moderationRemove;

  /// No description provided for @moderationRemoveSub.
  ///
  /// In en, this message translates to:
  /// **'Disconnect them from this room'**
  String get moderationRemoveSub;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report {member}'**
  String reportTitle(String member);

  /// No description provided for @reportReasonHeading.
  ///
  /// In en, this message translates to:
  /// **'Why are you reporting?'**
  String get reportReasonHeading;

  /// No description provided for @reportReasonSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam or scam'**
  String get reportReasonSpam;

  /// No description provided for @reportReasonHarassment.
  ///
  /// In en, this message translates to:
  /// **'Harassment or threats'**
  String get reportReasonHarassment;

  /// No description provided for @reportReasonIllegal.
  ///
  /// In en, this message translates to:
  /// **'Illegal content'**
  String get reportReasonIllegal;

  /// No description provided for @reportReasonChildSafety.
  ///
  /// In en, this message translates to:
  /// **'Child safety'**
  String get reportReasonChildSafety;

  /// No description provided for @reportReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reportReasonOther;

  /// No description provided for @reportChildSafetyNote.
  ///
  /// In en, this message translates to:
  /// **'If a child is in immediate danger, contact local emergency services first.'**
  String get reportChildSafetyNote;

  /// No description provided for @reportMessagesHeading.
  ///
  /// In en, this message translates to:
  /// **'Messages to include'**
  String get reportMessagesHeading;

  /// No description provided for @reportMessagesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages from this person on this device. You can still describe what happened below.'**
  String get reportMessagesEmpty;

  /// No description provided for @reportMessagesCap.
  ///
  /// In en, this message translates to:
  /// **'Only the {count} most recent selected messages are included.'**
  String reportMessagesCap(int count);

  /// No description provided for @reportMediaFlag.
  ///
  /// In en, this message translates to:
  /// **'A note that you flagged their view-once photo is included. The photo itself isn\'t sent.'**
  String get reportMediaFlag;

  /// No description provided for @reportNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Add details (optional)'**
  String get reportNoteLabel;

  /// Honesty line: the report is sent by the user from their own email app and contains only what they select. Never claim we can read or delete content on other devices.
  ///
  /// In en, this message translates to:
  /// **'Your email app opens with a draft you can review before sending. It contains only the messages you select. Sablekeep can\'t read this room.'**
  String get reportHonesty;

  /// No description provided for @reportSend.
  ///
  /// In en, this message translates to:
  /// **'Send report by email'**
  String get reportSend;

  /// No description provided for @reportPickReason.
  ///
  /// In en, this message translates to:
  /// **'Choose a reason first.'**
  String get reportPickReason;

  /// No description provided for @reportCopiedFallback.
  ///
  /// In en, this message translates to:
  /// **'No email app found. The report was copied. Paste it into an email to {email}.'**
  String reportCopiedFallback(String email);

  /// No description provided for @blockConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Block {member}?'**
  String blockConfirmTitle(String member);

  /// No description provided for @reportAlsoBlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Also block {member}?'**
  String reportAlsoBlockTitle(String member);

  /// Honesty: blocking is local. The blocked person can still read what you send in the current room.
  ///
  /// In en, this message translates to:
  /// **'Their messages will be hidden on this device, and they\'ll be kept out of rooms you create. In this room they can still see what you send until they leave.'**
  String get blockConfirmBody;

  /// Owner variant of blockConfirmBody (the owner can also remove the person).
  ///
  /// In en, this message translates to:
  /// **'Their messages will be hidden on this device, and they\'ll be kept out of rooms you create. In this room they can still see what you send until they leave or you remove them.'**
  String get blockConfirmBodyOwner;

  /// No description provided for @blockDone.
  ///
  /// In en, this message translates to:
  /// **'{member} is blocked on this device.'**
  String blockDone(String member);

  /// No description provided for @blockFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t block this person. Try again.'**
  String get blockFailed;

  /// No description provided for @removeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {member} from this room?'**
  String removeConfirmTitle(String member);

  /// Honesty: removing cannot delete what the person already received.
  ///
  /// In en, this message translates to:
  /// **'They\'ll be disconnected and would need your approval to come back. Messages they already received stay on their device.'**
  String get removeConfirmBody;

  /// No description provided for @removeConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeConfirmButton;

  /// No description provided for @removeDone.
  ///
  /// In en, this message translates to:
  /// **'{member} was removed from the room.'**
  String removeDone(String member);

  /// No description provided for @errorRemoveMemberFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove this person. Try again.'**
  String get errorRemoveMemberFailed;

  /// Slim notice in the chat when someone in the current room is blocked. Must say they can still see what you send.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person you blocked is in this room. They can still see what you send.} other{{count} people you blocked are in this room. They can still see what you send.}}'**
  String chatBlockedNotice(int count);

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get commonRetry;

  /// Shown when the device could not reach the server at all (offline, DNS or TLS failure).
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get errorNetwork;

  /// Dismisses the leave confirmation and keeps the user in the room.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get leaveStay;

  /// No description provided for @leaveOwnerTitle.
  ///
  /// In en, this message translates to:
  /// **'Close the room and leave?'**
  String get leaveOwnerTitle;

  /// Owner leave confirmation. Must stay accurate: on the server an owner's leave closes the room for everyone (same as Close room), so there is no 'leave but keep it open' option.
  ///
  /// In en, this message translates to:
  /// **'You created this room, so leaving closes it for everyone and its data is deleted from the server. This can\'t be undone.'**
  String get leaveOwnerBody;

  /// No description provided for @leaveOwnerConfirm.
  ///
  /// In en, this message translates to:
  /// **'Close and leave'**
  String get leaveOwnerConfirm;

  /// No description provided for @leaveGuestTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave the room?'**
  String get leaveGuestTitle;

  /// Guest leave confirmation. Do not promise that messages are erased from other devices.
  ///
  /// In en, this message translates to:
  /// **'The conversation disappears from this screen. The room stays open for the others. To come back, you\'d need an invite and the owner\'s approval again.'**
  String get leaveGuestBody;

  /// No description provided for @leaveGuestConfirm.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leaveGuestConfirm;

  /// No description provided for @leaveWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop waiting?'**
  String get leaveWaitingTitle;

  /// Shown to a guest still waiting for approval. The server keeps a waiting request until it expires (WAITING_TTL, 10 min by default), so do not claim it is withdrawn.
  ///
  /// In en, this message translates to:
  /// **'You\'ll leave the waiting room. The owner may still see your request for a few minutes.'**
  String get leaveWaitingBody;

  /// No description provided for @leaveWaitingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Stop waiting'**
  String get leaveWaitingConfirm;

  /// No description provided for @leaveRoomButton.
  ///
  /// In en, this message translates to:
  /// **'Leave room'**
  String get leaveRoomButton;

  /// Shown after a guest left while offline. Accurate: the server learns about it only when it notices the dropped connection.
  ///
  /// In en, this message translates to:
  /// **'You left on this device, but we couldn\'t reach the server. Others may still see you in the room for a little while, until the server notices you\'re gone.'**
  String get leaveOfflineGuest;

  /// Shown after the owner left while offline. Accurate: the server only closes an open room automatically once nobody is connected (room lifecycle sweeper). Do not promise an exact time.
  ///
  /// In en, this message translates to:
  /// **'You left on this device, but we couldn\'t reach the server, so the room wasn\'t closed. It stays open for anyone still in it and closes on its own once it\'s empty.'**
  String get leaveOfflineOwner;

  /// No description provided for @identityErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Your security key couldn\'t be loaded'**
  String get identityErrorTitle;

  /// Shown when the stored identity could not be read or decoded. Must not claim data loss; the app never overwrites the key automatically.
  ///
  /// In en, this message translates to:
  /// **'Sablekeep couldn\'t read your security key from this device\'s secure storage. This can happen after a system update or a backup restore. Your key has not been changed or replaced. Try again first.'**
  String get identityErrorBody;

  /// No description provided for @identityResetButton.
  ///
  /// In en, this message translates to:
  /// **'Start with a new identity'**
  String get identityResetButton;

  /// No description provided for @identityResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Start with a new identity?'**
  String get identityResetTitle;

  /// Consequences of replacing the identity key. Keep accurate: safety numbers are per room and trust records are keyed by per-room member ids, so do not promise or threaten a cross-room 'key changed' warning. The local block list stores other people's keys and is unaffected.
  ///
  /// In en, this message translates to:
  /// **'This creates a new security key on this device and replaces the old one, which can\'t be brought back.\n\n• Safety numbers you compare from now on will come from the new key. Someone who remembers your old one will see a different number.\n• People you blocked stay blocked. That list is stored separately.\n\nOnly do this if \"Try again\" keeps failing.'**
  String get identityResetBody;

  /// No description provided for @identityResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Create new identity'**
  String get identityResetConfirm;

  /// No description provided for @identityResetFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save a new security key either. Restart the app and try again.'**
  String get identityResetFailed;

  /// No description provided for @createRoomFailed.
  ///
  /// In en, this message translates to:
  /// **'The room wasn\'t created.'**
  String get createRoomFailed;

  /// 2.6 Rationale sheet title shown before the system microphone prompt (voice call).
  ///
  /// In en, this message translates to:
  /// **'Microphone for calls'**
  String get permCallTitleVoice;

  /// 2.6 Rationale sheet title before camera+microphone prompts (video call).
  ///
  /// In en, this message translates to:
  /// **'Camera and microphone for video calls'**
  String get permCallTitleVideo;

  /// 2.6 Why the microphone is needed. Honest: only during calls, no recording by the app.
  ///
  /// In en, this message translates to:
  /// **'Sablekeep uses the microphone only while you\'re in a call. Your voice goes end-to-end encrypted to the people in the call. Sablekeep doesn\'t record it.'**
  String get permCallBodyVoice;

  /// 2.6 Why camera + microphone are needed for video calls.
  ///
  /// In en, this message translates to:
  /// **'Sablekeep uses the camera and microphone only while you\'re in a call. Audio and video go end-to-end encrypted to the people in the call. Sablekeep doesn\'t record them.'**
  String get permCallBodyVideo;

  /// 2.6 Rationale sheet button that opens the system permission prompt.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get permContinue;

  /// Dismiss a permission request for now.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get permNotNow;

  /// 2.6 Sheet title when a permission was permanently denied.
  ///
  /// In en, this message translates to:
  /// **'Turn on access in Settings'**
  String get permSettingsTitle;

  /// 2.6 Permanently denied microphone: how to fix it.
  ///
  /// In en, this message translates to:
  /// **'Microphone access is off for Sablekeep. To make or answer calls, open Settings, go to Permissions and allow the microphone.'**
  String get permSettingsBodyVoice;

  /// 2.6 Permanently denied camera/microphone: how to fix it.
  ///
  /// In en, this message translates to:
  /// **'Camera or microphone access is off for Sablekeep. To make or answer video calls, open Settings, go to Permissions and allow both.'**
  String get permSettingsBodyVideo;

  /// 2.6 Opens the system app settings page for Sablekeep.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get permOpenSettings;

  /// 2.6 Snackbar: outgoing voice call not started because permission is missing.
  ///
  /// In en, this message translates to:
  /// **'The call didn\'t start. Calls need microphone access.'**
  String get callPermissionMissingVoice;

  /// 2.6 Snackbar: outgoing video call not started because permission is missing.
  ///
  /// In en, this message translates to:
  /// **'The call didn\'t start. Video calls need camera and microphone access.'**
  String get callPermissionMissingVideo;

  /// 2.6 Snackbar: incoming call was declined because the needed permission was not granted.
  ///
  /// In en, this message translates to:
  /// **'You declined the call because microphone or camera access is off.'**
  String get callAnswerNoPermission;

  /// 2.6 One-time lobby card title asking for notification permission.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifyPromptTitle;

  /// 2.6 Lobby card body (rationale for notification permission).
  ///
  /// In en, this message translates to:
  /// **'Get notified about new messages and calls while Sablekeep is in the background.'**
  String get notifyPromptBody;

  /// 2.6 Honest detail: local notifications are content-free.
  ///
  /// In en, this message translates to:
  /// **'Notifications never show who wrote or what was said.'**
  String get notifyPromptPrivacy;

  /// 2.6 Lobby card button that opens the Android notification permission prompt.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get notifyPromptAllow;

  /// 3.10 Settings / About / Legal screen title.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Tooltip / accessibility label of the home screen settings button.
  ///
  /// In en, this message translates to:
  /// **'Settings and about'**
  String get settingsOpen;

  /// Settings section label.
  ///
  /// In en, this message translates to:
  /// **'Privacy and legal'**
  String get settingsSectionLegal;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get settingsPrivacy;

  /// No description provided for @settingsTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get settingsTerms;

  /// No description provided for @settingsChildSafety.
  ///
  /// In en, this message translates to:
  /// **'Child safety standards'**
  String get settingsChildSafety;

  /// Settings section label for the optional error counter.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get settingsSectionDiagnostics;

  /// 2.8 Switch label. Default OFF.
  ///
  /// In en, this message translates to:
  /// **'Send error counts'**
  String get settingsDiagnosticsToggle;

  /// 2.8 Plain explanation of the optional error counter. Must match the server contract (appVersion, platform, counts of error type names) and storage (in-memory aggregate, IP only in rate-limit memory).
  ///
  /// In en, this message translates to:
  /// **'Off by default. If you turn this on, Sablekeep sends the types of errors that happened (for example \"FormatException\") and the app version. It never sends messages, contacts or IDs, and your IP address isn\'t stored.'**
  String get settingsDiagnosticsBody;

  /// Settings section label.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get settingsSectionHelp;

  /// No description provided for @settingsReportProblem.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get settingsReportProblem;

  /// No description provided for @settingsReportProblemDetail.
  ///
  /// In en, this message translates to:
  /// **'Opens an email draft. You read it before sending.'**
  String get settingsReportProblemDetail;

  /// No description provided for @settingsRate.
  ///
  /// In en, this message translates to:
  /// **'Rate on Google Play'**
  String get settingsRate;

  /// Settings section label.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsVersion;

  /// No description provided for @settingsLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get settingsLicenses;

  /// No description provided for @settingsFooter.
  ///
  /// In en, this message translates to:
  /// **'Sablekeep has no accounts. These settings are stored only on this device.'**
  String get settingsFooter;

  /// No description provided for @settingsEmailCopied.
  ///
  /// In en, this message translates to:
  /// **'No email app found. The address was copied: {email}'**
  String settingsEmailCopied(String email);

  /// No description provided for @settingsStoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open Google Play.'**
  String get settingsStoreFailed;

  /// Subject of the problem report email draft.
  ///
  /// In en, this message translates to:
  /// **'Sablekeep problem report'**
  String get problemReportSubject;

  /// Body template of the problem report email draft. Contains only the app version; no IDs.
  ///
  /// In en, this message translates to:
  /// **'What happened?\n\n\nWhat did you expect instead?\n\n\n---\nApp version: {version}\nPlease don\'t include message content or invite codes.'**
  String problemReportBody(String version);

  /// Create room: entered member count above the server cap.
  ///
  /// In en, this message translates to:
  /// **'A room can have at most {max} people (including you).'**
  String createRoomMembersMaxError(int max);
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
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
