// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTagline => 'Private, end-to-end encrypted rooms';

  @override
  String get homeSectionSession => 'Secure session';

  @override
  String get homeCreateTitle => 'Create a private room';

  @override
  String get homeCreateSubtitle =>
      'Open an end-to-end encrypted room. You choose how many people can join and get an invite code to share.';

  @override
  String get homeJoinTitle => 'Join with an invite code';

  @override
  String get homeJoinSubtitle =>
      'Enter the invite code the room owner shared with you.';

  @override
  String get homeHonestyNote =>
      'The server cannot see content: messages are encrypted on your device, and the data the app controls is wiped when the room closes.';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonBackHome => 'Back to home';

  @override
  String get commonSafetyNumber => 'Safety number';

  @override
  String get commonPendingApprovals => 'Awaiting approval';

  @override
  String get commonRoomCreated => 'Room created';

  @override
  String commonMemberLabel(String id) {
    return 'Member $id';
  }

  @override
  String get badgeLocalPilot => 'LOCAL PILOT · not production';

  @override
  String badgeLive(String host) {
    return 'LIVE · $host';
  }

  @override
  String get badgeDemo => 'DEMO MODE · no backend connected';

  @override
  String get closeRoomTitle => 'Close the room?';

  @override
  String get closeRoomBody =>
      'The room closes for everyone and its data is deleted from the server. This can\'t be undone.';

  @override
  String get closeRoomButton => 'Close room';

  @override
  String get sessionTitle => 'Session';

  @override
  String get sessionErrorNote =>
      'Sessions in private rooms don\'t persist; content isn\'t stored.';

  @override
  String get errorInvalidToken =>
      'This invite code is invalid, already used, or revoked. Ask the room owner for a new invite.';

  @override
  String get errorAuthFailed =>
      'Couldn\'t verify the session. Please try again.';

  @override
  String get errorRateLimited => 'Too many attempts. Try again in a moment.';

  @override
  String get errorServer =>
      'Couldn\'t reach the server. Check your connection.';

  @override
  String get errorConnectionLost =>
      'Connection lost. Private rooms don\'t hold messages for later; start a new session.';

  @override
  String get errorPeerOffline =>
      'The other person is offline. Messages aren\'t stored; try again.';

  @override
  String get errorKeyExchangeFailed =>
      'Couldn\'t set up the secure connection. Start a new session.';

  @override
  String get errorRoomClosed => 'The room was closed.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorWidgetMessage =>
      'This screen couldn\'t be displayed. Go back and try again.';

  @override
  String get errorWaitingListFull =>
      'This room\'s waiting list is full. Try again later or ask the room owner.';

  @override
  String get errorRoomFull => 'This room is full.';

  @override
  String get errorRoomNotFound => 'This room no longer exists.';

  @override
  String get errorMediaQuota =>
      'This room has reached its media limit. Wait for older items to expire.';

  @override
  String get notifyCallChannelName => 'Incoming call';

  @override
  String get notifyCallChannelDescription =>
      'Alerts for incoming calls while the app is in the background';

  @override
  String get notifyMessageChannelName => 'New message';

  @override
  String get notifyMessageChannelDescription =>
      'Alerts for new messages while the app is in the background';

  @override
  String get notifyNewMessage => 'You have a new message';

  @override
  String get notifyKeepAlive => 'Secure session open';

  @override
  String get notifyKeepAliveChannel => 'Session';

  @override
  String get lobbyTitleOwner => 'Your room is ready';

  @override
  String get lobbyTitleGuest => 'Waiting room';

  @override
  String get lobbyInviteHeading => 'Invite your guest';

  @override
  String get lobbyInviteSingleUse =>
      'Share this invite code with your guest. It works once, so only one person can join.';

  @override
  String lobbyInviteGroup(int maxMembers) {
    return 'Share this invite code with your guests. The room holds $maxMembers people; the invite closes once it\'s full.';
  }

  @override
  String get lobbyHintOwner =>
      'The secure session starts once your guest enters the code and you approve them.';

  @override
  String get lobbyHintGuest =>
      'The secure session starts automatically once the room owner approves you.';

  @override
  String get lobbyStatusWaitingGuest => 'Waiting for guest…';

  @override
  String get lobbyStatusJoining => 'Joining the room…';

  @override
  String get lobbyStatusWaitingOwner =>
      'Waiting for the room owner\'s approval…';

  @override
  String get lobbyStatusConnecting => 'Establishing a secure connection…';

  @override
  String get lobbyStatusExchangingKeys => 'Securing the connection…';

  @override
  String get lobbyStatusPreparing => 'Preparing…';

  @override
  String get lobbyStepTokenReady => 'Invite code ready';

  @override
  String get lobbyStepWaitingGuest => 'Waiting for guest';

  @override
  String get lobbyStepWaitingGuestDetail =>
      'You approve whoever enters the code';

  @override
  String get lobbyStepSecureSession => 'Secure session';

  @override
  String get lobbyStepKeyExchange => 'End-to-end encryption starts';

  @override
  String get lobbyStepTokenVerified => 'Invite code accepted';

  @override
  String get lobbyStepApiApproved => 'Your code is valid';

  @override
  String get lobbyStepAwaitingApproval => 'Awaiting approval';

  @override
  String get lobbyStepOwnerReviewing => 'The room owner is reviewing';

  @override
  String get lobbyTokenLabel => 'Invite code';

  @override
  String get lobbyCopy => 'Copy';

  @override
  String get lobbyTokenCopied => 'Invite code copied';

  @override
  String get lobbyTokenNote => 'Only people you approve can join.';

  @override
  String get lobbyShare => 'Share invite';

  @override
  String lobbyShareMessage(String link, String code) {
    return 'Join my private room on Sablekeep:\n$link\n\nIf the link doesn\'t open, enter this invite code in the app: $code';
  }

  @override
  String get lobbyShareSubject => 'Sablekeep invite';

  @override
  String get waitingApprovalPending => 'Awaiting approval…';

  @override
  String get waitingApproved => 'Approved';

  @override
  String get waitingRejected => 'Rejected';

  @override
  String get createRoomTitle => 'Private room';

  @override
  String get createRoomIntro =>
      'An end-to-end encrypted room for sensitive conversations, designed to leave as little behind as possible. The server can\'t read what you send.';

  @override
  String get createRoomFeatureE2eeTitle => 'End-to-end encryption';

  @override
  String get createRoomFeatureE2eeDetail =>
      'Keys stay on your devices; the server only passes along messages it can\'t read.';

  @override
  String get createRoomFeatureEphemeralTitle => 'Ephemeral messages';

  @override
  String get createRoomFeatureEphemeralDetail =>
      'Messages aren\'t held for later; they\'re cleared when the last person leaves.';

  @override
  String get createRoomFeatureApprovalTitle => 'Approved invites';

  @override
  String get createRoomFeatureApprovalDetail =>
      'Everyone who joins needs your approval; the invite closes once the room is full.';

  @override
  String get createRoomSectionMembers => 'Number of people';

  @override
  String get createRoomMembersQuestion => 'How many people will join?';

  @override
  String get createRoomMembersHelp =>
      'Total including you, up to 100. The invite closes once the room is full. When you (the owner) leave or the last person leaves, the room closes and its data is cleared.';

  @override
  String get createRoomMembersHint => 'e.g. 2';

  @override
  String createRoomMembersError(int min) {
    return 'Enter at least $min people (including you).';
  }

  @override
  String get createRoomSectionMessages => 'Messages';

  @override
  String get createRoomTimedMessages => 'Disappearing messages';

  @override
  String get createRoomTimedMessagesDetail =>
      'Messages are removed from both devices after this time.';

  @override
  String get createRoomTtlOff => 'Off';

  @override
  String createRoomTtlSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String createRoomTtlMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get createRoomCaptureNote =>
      'Screenshot protection blocks or blacks out captures on supported devices. It can\'t stop someone filming the screen with another device.';

  @override
  String get createRoomButton => 'Create room';

  @override
  String get createRoomTokenShownOnce => 'The invite code is shown only once.';

  @override
  String get createRoomTokenLabel => 'Invite code (shown once)';

  @override
  String get createRoomTokenNote =>
      'Your invite code is only used to let people into this room.';

  @override
  String get chatRoomTitle => 'Private room';

  @override
  String get chatE2eeSubtitle => 'end-to-end encrypted';

  @override
  String get chatVoiceCall => 'Voice call';

  @override
  String get chatVideoCall => 'Video call';

  @override
  String get chatBannerBlocked =>
      'Compare the safety number again before sending.';

  @override
  String get chatBannerActive =>
      'End-to-end encryption on • screenshot protection on supported devices';

  @override
  String get chatSendBlocked =>
      'Sending is paused until you verify the security key again.';

  @override
  String get chatTrustUnverified => 'Unverified secure session';

  @override
  String get chatTrustVerified => 'Verified secure session';

  @override
  String get chatTrustChanged => 'Security key changed';

  @override
  String get chatTrustVerifiedShort => 'Verified';

  @override
  String get chatViewSafetyNumber => 'View safety number';

  @override
  String get chatMediaEncrypted => 'encrypted';

  @override
  String chatMediaViewOnceMeta(String mimeType) {
    return '$mimeType • view once';
  }

  @override
  String get chatMediaOpen => 'Open';

  @override
  String get chatMediaSending => 'Sending…';

  @override
  String get chatMediaSent => 'Sent • view once';

  @override
  String get chatMediaOpened => 'Viewed';

  @override
  String get chatMediaFailed => 'Couldn\'t send';

  @override
  String get chatMsgSending => 'Sending…';

  @override
  String get chatMsgDelivered => 'Delivered';

  @override
  String chatMsgDeliveredTo(int count) {
    return 'Delivered to $count';
  }

  @override
  String get chatMsgNotDelivered => 'Not delivered';

  @override
  String get chatMsgNotDeliveredRetry => 'Not delivered · Tap to retry';

  @override
  String get chatMsgFailedOffline =>
      'Not delivered — nobody else is online. Messages aren\'t stored, so try again when they\'re back.';

  @override
  String get chatMsgTapToRetry => 'Tap to retry';

  @override
  String get chatMsgRetryHint => 'retry sending';

  @override
  String get chatSendNotConnected =>
      'Not connected right now, so this wasn\'t sent. Your text is still in the box.';

  @override
  String get chatEmptyTitle => 'Secure room ready';

  @override
  String get chatEmptyBody =>
      'Messages in this room are end-to-end encrypted and aren\'t stored on the server. Write the first message to get started.';

  @override
  String get composerAttach => 'Send view-once media';

  @override
  String get composerHint => 'Write a secure message…';

  @override
  String get composerHonesty =>
      'Messages are only shown on these devices; on supported devices, screenshots are blocked or blacked out.';

  @override
  String get mediaViewOnce => 'View-once media';

  @override
  String get mediaProtectedStamp => 'Protected';

  @override
  String get mediaProtectedTitle => 'Content protected';

  @override
  String get mediaProtectedBody =>
      'The single view has been used, or a capture attempt was detected.';

  @override
  String get mediaPlaceholder => 'view-once media';

  @override
  String get mediaRemainingOne => '1 LEFT';

  @override
  String get mediaDecodeFailed => 'Couldn\'t decode the image';

  @override
  String get callPeerFallback => 'Participant';

  @override
  String get callTheOtherPerson => 'The other person';

  @override
  String get callUnverifiedEnded =>
      'The call failed security verification and was ended. Compare your safety number with the other person.';

  @override
  String get callDeclined => 'Call declined';

  @override
  String get callTurnRequired => 'Calls need a TURN server (not configured)';

  @override
  String get callConnectFailed => 'Couldn\'t connect the call';

  @override
  String callBusy(int limit) {
    return 'Call is full — the $limit-person limit has been reached';
  }

  @override
  String get callEnded => 'Call ended';

  @override
  String callRoomOverLimitVoice(int count, int limit) {
    return 'There are $count people in the room; at most $limit can join a voice call. Anyone after that gets a \"busy\" reply.';
  }

  @override
  String callRoomOverLimitVideo(int count, int limit) {
    return 'There are $count people in the room; at most $limit can join a video call. Anyone after that gets a \"busy\" reply.';
  }

  @override
  String callCapacityVoice(int count, int limit) {
    return 'Voice call $count/$limit';
  }

  @override
  String callCapacityVideo(int count, int limit) {
    return 'Video call $count/$limit';
  }

  @override
  String callCapacityRoomSuffix(int count) {
    return '  ·  Room: $count people';
  }

  @override
  String get callTileConnecting => 'connecting…';

  @override
  String get callStateIncoming => 'Incoming call…';

  @override
  String get callStateRinging => 'Ringing…';

  @override
  String get callStateConnecting => 'Connecting…';

  @override
  String get callStateConnected => 'Connected';

  @override
  String get callUnmute => 'Unmute microphone';

  @override
  String get callMute => 'Mute microphone';

  @override
  String get callSpeakerOff => 'Turn off speaker (use earpiece)';

  @override
  String get callSpeakerOn => 'Turn on speaker';

  @override
  String get callHangup => 'End call';

  @override
  String get callCameraOff => 'Turn off camera (audio continues)';

  @override
  String get callCameraOn => 'Turn on camera';

  @override
  String get callFlipCamera => 'Switch front/back camera';

  @override
  String get callIncomingVoice => 'Incoming voice call';

  @override
  String get callIncomingVideo => 'Incoming video call';

  @override
  String get callAccept => 'Accept';

  @override
  String get callDecline => 'Decline';

  @override
  String get callRecordableNotice => 'The other person can record this call';

  @override
  String get callAudioCaveat =>
      'Screen protection blocks the picture, NOT the audio';

  @override
  String get wipeScreenTitle => 'Session ended';

  @override
  String get wipeStamp => 'FILE CLOSED';

  @override
  String get wipeTitleClosed => 'Room closed';

  @override
  String get wipeDetailEnded =>
      'The conversation ended; the data the app controls has been cleared.';

  @override
  String get wipeDetailServerClosed =>
      'The server closed the room; its data has been cleared.';

  @override
  String get wipeTitleWiped => 'Room deleted';

  @override
  String get wipeDetailWiped => 'The room and its temporary data were deleted.';

  @override
  String get wipeTitleDefault => 'Room ended';

  @override
  String get wipeDetailDefault => 'Data cleared.';

  @override
  String get wipeSectionSummary => 'Cleanup summary';

  @override
  String get wipeRowMessages => 'Messages';

  @override
  String get wipeRowMessagesDetail => 'Removed from this device';

  @override
  String get wipeRowKeys => 'Keys';

  @override
  String get wipeRowKeysDetail => 'Discarded';

  @override
  String get wipeRowMedia => 'View-once photos';

  @override
  String get wipeRowMediaDetail => 'Deleted from the server';

  @override
  String get wipeBannerLabel => 'Nothing is held for later';

  @override
  String get wipeBannerSub =>
      'Messages aren\'t kept after the connection closes. To talk again, create a new room.';

  @override
  String get wipeHonestyNote =>
      'The data the app controls has been cleared. Not covered: device backups, screenshots taken by the other person with another device, and physical forensics.';

  @override
  String get safetyTitle => 'Security verification';

  @override
  String get safetyBannerLabel => 'Verify identities';

  @override
  String get safetyBannerSub =>
      'The session is encrypted. Verifying confirms that no one is sitting between you and the other person.';

  @override
  String get safetyInstructions =>
      'Compare this code with the other person over a separate channel (in person, by phone, or another app).';

  @override
  String get safetySameOnBoth => 'Both devices should show the same number.';

  @override
  String get safetyHonestyNote =>
      'If you skip verification, the session is still encrypted, but you can\'t be sure no one is intercepting it (a man-in-the-middle attack).';

  @override
  String get safetyMarkVerified => 'They match, mark as verified';

  @override
  String get joinTitle => 'Join room';

  @override
  String get joinHeading => 'Join a secure room';

  @override
  String get joinIntro =>
      'Enter the invite code the room owner shared with you.';

  @override
  String get joinSectionToken => 'Invite code';

  @override
  String get joinPaste => 'Paste';

  @override
  String get joinErrorEmpty => 'Enter the invite code.';

  @override
  String get joinErrorPrefix =>
      'Invite codes start with “tg_”. Check the code and try again.';

  @override
  String get joinGatewayTitle => 'How your code is used';

  @override
  String get joinGatewayBody =>
      'Your invite code is only used to let you into this room.';

  @override
  String get joinHonestyNote => 'The code isn\'t stored, logged, or shared.';

  @override
  String get joinButton => 'Enter secure room';

  @override
  String get approvalWantsToJoin => 'Wants to join';

  @override
  String get approvalFingerprint => 'Key fingerprint';

  @override
  String get approvalCompare =>
      'Before approving, compare this value with the person over a SEPARATE channel (phone, in person). If it doesn\'t match, don\'t approve — the invite may have fallen into someone else\'s hands.';

  @override
  String get approvalApprove => 'Approve';

  @override
  String get approvalReject => 'Reject';

  @override
  String get approvalBannerOne => 'One person wants to join the room';

  @override
  String approvalBannerMany(int count) {
    return '$count people want to join the room';
  }

  @override
  String get approvalReview => 'Review and decide';

  @override
  String get identityChangedTitle => 'Security key changed';

  @override
  String get identityChangedDetail =>
      'This person\'s security key has changed. Compare and verify the safety number again before continuing.';

  @override
  String get identityChangedNote =>
      'Sending is paused until you verify. This protects you if someone is trying to intercept the conversation.';

  @override
  String get identityChangedReverify => 'Verify again';

  @override
  String get countdownExpired => 'expired';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingIntroTitle =>
      'Private rooms for sensitive conversations';

  @override
  String get onboardingIntroBody =>
      'Open a room, invite people with a code, and talk. The room closes and its data is deleted when the owner leaves or the last person leaves.';

  @override
  String get onboardingIntroNoAccount => 'No account, phone number or email';

  @override
  String get onboardingIntroInvite =>
      'Only people with your invite can ask to join';

  @override
  String get onboardingIntroApproval => 'You approve everyone who joins';

  @override
  String get onboardingLimitsTitle => 'What it protects, and what it can\'t';

  @override
  String get onboardingLimitsE2ee =>
      'Messages, photos and calls are end-to-end encrypted. Our server passes them along but can\'t read them.';

  @override
  String get onboardingLimitsWipe =>
      'When a room closes, the data the app controls is deleted, on your device and on our server.';

  @override
  String get onboardingLimitsScreenshot =>
      'Screenshots and screen recording are blocked on supported devices.';

  @override
  String get onboardingLimitsCannot =>
      'No app can stop someone from photographing their screen with another device. Only share what you\'d be comfortable with the other person keeping.';

  @override
  String get onboardingTermsTitle => 'Before you start';

  @override
  String get onboardingTermsBody =>
      'Sablekeep is for adults. Don\'t use it for anything illegal, to harm anyone, or to share child sexual abuse material — we act on reports.';

  @override
  String get onboardingTermsLink => 'Terms of use';

  @override
  String get onboardingPrivacyLink => 'Privacy policy';

  @override
  String get onboardingAgree =>
      'I\'m 18 or older and I agree to the Terms of use and the Privacy policy.';

  @override
  String get onboardingAccept => 'Agree and continue';

  @override
  String get onboardingLinkFailed =>
      'Couldn\'t open the page. Visit sablekeep.com from your browser.';

  @override
  String get moderationMenuReportBlock => 'Report or block';

  @override
  String get moderationMenuTooltip => 'More options';

  @override
  String get moderationLongPressHint =>
      'Press and hold a message to report or block its sender.';

  @override
  String get moderationSemanticsHint => 'report or block the sender';

  @override
  String get moderationReport => 'Report';

  @override
  String get moderationReportSub =>
      'Email the messages you choose to Sablekeep';

  @override
  String get moderationBlock => 'Block';

  @override
  String get moderationBlockSub => 'Hide their messages on this device';

  @override
  String get moderationAlreadyBlocked => 'Blocked on this device';

  @override
  String get moderationRemove => 'Remove from room';

  @override
  String get moderationRemoveSub => 'Disconnect them from this room';

  @override
  String reportTitle(String member) {
    return 'Report $member';
  }

  @override
  String get reportReasonHeading => 'Why are you reporting?';

  @override
  String get reportReasonSpam => 'Spam or scam';

  @override
  String get reportReasonHarassment => 'Harassment or threats';

  @override
  String get reportReasonIllegal => 'Illegal content';

  @override
  String get reportReasonChildSafety => 'Child safety';

  @override
  String get reportReasonOther => 'Something else';

  @override
  String get reportChildSafetyNote =>
      'If a child is in immediate danger, contact local emergency services first.';

  @override
  String get reportMessagesHeading => 'Messages to include';

  @override
  String get reportMessagesEmpty =>
      'No messages from this person on this device. You can still describe what happened below.';

  @override
  String reportMessagesCap(int count) {
    return 'Only the $count most recent selected messages are included.';
  }

  @override
  String get reportMediaFlag =>
      'A note that you flagged their view-once photo is included. The photo itself isn\'t sent.';

  @override
  String get reportNoteLabel => 'Add details (optional)';

  @override
  String get reportHonesty =>
      'Your email app opens with a draft you can review before sending. It contains only the messages you select. Sablekeep can\'t read this room.';

  @override
  String get reportSend => 'Send report by email';

  @override
  String get reportPickReason => 'Choose a reason first.';

  @override
  String reportCopiedFallback(String email) {
    return 'No email app found. The report was copied. Paste it into an email to $email.';
  }

  @override
  String blockConfirmTitle(String member) {
    return 'Block $member?';
  }

  @override
  String reportAlsoBlockTitle(String member) {
    return 'Also block $member?';
  }

  @override
  String get blockConfirmBody =>
      'Their messages will be hidden on this device, and they\'ll be kept out of rooms you create. In this room they can still see what you send until they leave.';

  @override
  String get blockConfirmBodyOwner =>
      'Their messages will be hidden on this device, and they\'ll be kept out of rooms you create. In this room they can still see what you send until they leave or you remove them.';

  @override
  String blockDone(String member) {
    return '$member is blocked on this device.';
  }

  @override
  String get blockFailed => 'Couldn\'t block this person. Try again.';

  @override
  String removeConfirmTitle(String member) {
    return 'Remove $member from this room?';
  }

  @override
  String get removeConfirmBody =>
      'They\'ll be disconnected and would need your approval to come back. Messages they already received stay on their device.';

  @override
  String get removeConfirmButton => 'Remove';

  @override
  String removeDone(String member) {
    return '$member was removed from the room.';
  }

  @override
  String get errorRemoveMemberFailed =>
      'Couldn\'t remove this person. Try again.';

  @override
  String chatBlockedNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count people you blocked are in this room. They can still see what you send.',
      one:
          '1 person you blocked is in this room. They can still see what you send.',
    );
    return '$_temp0';
  }

  @override
  String get commonRetry => 'Try again';

  @override
  String get errorNetwork =>
      'No connection. Check your internet and try again.';

  @override
  String get leaveStay => 'Stay';

  @override
  String get leaveOwnerTitle => 'Close the room and leave?';

  @override
  String get leaveOwnerBody =>
      'You created this room, so leaving closes it for everyone and its data is deleted from the server. This can\'t be undone.';

  @override
  String get leaveOwnerConfirm => 'Close and leave';

  @override
  String get leaveGuestTitle => 'Leave the room?';

  @override
  String get leaveGuestBody =>
      'The conversation disappears from this screen. The room stays open for the others. To come back, you\'d need an invite and the owner\'s approval again.';

  @override
  String get leaveGuestConfirm => 'Leave';

  @override
  String get leaveWaitingTitle => 'Stop waiting?';

  @override
  String get leaveWaitingBody =>
      'You\'ll leave the waiting room. The owner may still see your request for a few minutes.';

  @override
  String get leaveWaitingConfirm => 'Stop waiting';

  @override
  String get leaveRoomButton => 'Leave room';

  @override
  String get leaveOfflineGuest =>
      'You left on this device, but we couldn\'t reach the server. Others may still see you in the room for a little while, until the server notices you\'re gone.';

  @override
  String get leaveOfflineOwner =>
      'You left on this device, but we couldn\'t reach the server, so the room wasn\'t closed. It stays open for anyone still in it and closes on its own once it\'s empty.';

  @override
  String get identityErrorTitle => 'Your security key couldn\'t be loaded';

  @override
  String get identityErrorBody =>
      'Sablekeep couldn\'t read your security key from this device\'s secure storage. This can happen after a system update or a backup restore. Your key has not been changed or replaced. Try again first.';

  @override
  String get identityResetButton => 'Start with a new identity';

  @override
  String get identityResetTitle => 'Start with a new identity?';

  @override
  String get identityResetBody =>
      'This creates a new security key on this device and replaces the old one, which can\'t be brought back.\n\n• Safety numbers you compare from now on will come from the new key. Someone who remembers your old one will see a different number.\n• People you blocked stay blocked. That list is stored separately.\n\nOnly do this if \"Try again\" keeps failing.';

  @override
  String get identityResetConfirm => 'Create new identity';

  @override
  String get identityResetFailed =>
      'Couldn\'t save a new security key either. Restart the app and try again.';

  @override
  String get createRoomFailed => 'The room wasn\'t created.';

  @override
  String get permCallTitleVoice => 'Microphone for calls';

  @override
  String get permCallTitleVideo => 'Camera and microphone for video calls';

  @override
  String get permCallBodyVoice =>
      'Sablekeep uses the microphone only while you\'re in a call. Your voice goes end-to-end encrypted to the people in the call. Sablekeep doesn\'t record it.';

  @override
  String get permCallBodyVideo =>
      'Sablekeep uses the camera and microphone only while you\'re in a call. Audio and video go end-to-end encrypted to the people in the call. Sablekeep doesn\'t record them.';

  @override
  String get permContinue => 'Continue';

  @override
  String get permNotNow => 'Not now';

  @override
  String get permSettingsTitle => 'Turn on access in Settings';

  @override
  String get permSettingsBodyVoice =>
      'Microphone access is off for Sablekeep. To make or answer calls, open Settings, go to Permissions and allow the microphone.';

  @override
  String get permSettingsBodyVideo =>
      'Camera or microphone access is off for Sablekeep. To make or answer video calls, open Settings, go to Permissions and allow both.';

  @override
  String get permOpenSettings => 'Open settings';

  @override
  String get callPermissionMissingVoice =>
      'The call didn\'t start. Calls need microphone access.';

  @override
  String get callPermissionMissingVideo =>
      'The call didn\'t start. Video calls need camera and microphone access.';

  @override
  String get callAnswerNoPermission =>
      'You declined the call because microphone or camera access is off.';

  @override
  String get notifyPromptTitle => 'Notifications';

  @override
  String get notifyPromptBody =>
      'Get notified about new messages and calls while Sablekeep is in the background.';

  @override
  String get notifyPromptPrivacy =>
      'Notifications never show who wrote or what was said.';

  @override
  String get notifyPromptAllow => 'Allow';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsOpen => 'Settings and about';

  @override
  String get settingsSectionLegal => 'Privacy and legal';

  @override
  String get settingsPrivacy => 'Privacy policy';

  @override
  String get settingsTerms => 'Terms of use';

  @override
  String get settingsChildSafety => 'Child safety standards';

  @override
  String get settingsSectionDiagnostics => 'Diagnostics';

  @override
  String get settingsDiagnosticsToggle => 'Send error counts';

  @override
  String get settingsDiagnosticsBody =>
      'Off by default. If you turn this on, Sablekeep sends the types of errors that happened (for example \"FormatException\") and the app version. It never sends messages, contacts or IDs, and your IP address isn\'t stored.';

  @override
  String get settingsSectionHelp => 'Help';

  @override
  String get settingsReportProblem => 'Report a problem';

  @override
  String get settingsReportProblemDetail =>
      'Opens an email draft. You read it before sending.';

  @override
  String get settingsRate => 'Rate on Google Play';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsVersion => 'Version';

  @override
  String get settingsLicenses => 'Open-source licenses';

  @override
  String get settingsFooter =>
      'Sablekeep has no accounts. These settings are stored only on this device.';

  @override
  String settingsEmailCopied(String email) {
    return 'No email app found. The address was copied: $email';
  }

  @override
  String get settingsStoreFailed => 'Couldn\'t open Google Play.';

  @override
  String get problemReportSubject => 'Sablekeep problem report';

  @override
  String problemReportBody(String version) {
    return 'What happened?\n\n\nWhat did you expect instead?\n\n\n---\nApp version: $version\nPlease don\'t include message content or invite codes.';
  }

  @override
  String createRoomMembersMaxError(int max) {
    return 'A room can have at most $max people (including you).';
  }
}
