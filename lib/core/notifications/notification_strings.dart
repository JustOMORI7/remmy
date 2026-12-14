/// Localized strings for background notification polling and the
/// notification service. These run outside the widget tree (WorkManager
/// isolate / no BuildContext), so they are resolved from the persisted
/// locale code instead of AppLocalizations.
class NotificationStrings {
  const NotificationStrings({
    required this.channelName,
    required this.channelDescription,
    required this.testBody,
    required this.newRepliesTitle,
    required this.newMentionsTitle,
    required this.newMessagesTitle,
    required this.repliesOne,
    required this.mentionsOne,
    required this.messagesOne,
    required this.repliesMany,
    required this.mentionsMany,
    required this.messagesMany,
  });

  final String channelName;
  final String channelDescription;
  final String testBody;
  final String newRepliesTitle;
  final String newMentionsTitle;
  final String newMessagesTitle;
  final String repliesOne;
  final String mentionsOne;
  final String messagesOne;
  final String repliesMany;
  final String mentionsMany;
  final String messagesMany;

  String repliesBody(int count) =>
      count == 1 ? repliesOne : repliesMany.replaceFirst('{count}', '$count');
  String mentionsBody(int count) =>
      count == 1 ? mentionsOne : mentionsMany.replaceFirst('{count}', '$count');
  String messagesBody(int count) =>
      count == 1 ? messagesOne : messagesMany.replaceFirst('{count}', '$count');

  static NotificationStrings forLocale(String? code) {
    final lang = (code ?? '').split('_').first.toLowerCase();
    return switch (lang) {
      'fr' => _fr,
      'de' => _de,
      'ja' => _ja,
      'tr' => _tr,
      _ => _en,
    };
  }

  static const _en = NotificationStrings(
    channelName: 'remmy notifications',
    channelDescription: 'Replies, mentions and private messages',
    testBody: 'Test notification — everything is working.',
    newRepliesTitle: 'New replies',
    newMentionsTitle: 'New mentions',
    newMessagesTitle: 'New private messages',
    repliesOne: 'Someone replied to your comment',
    mentionsOne: 'You were mentioned in a comment',
    messagesOne: 'You have a new private message',
    repliesMany: 'You have {count} new replies',
    mentionsMany: 'You have {count} new mentions',
    messagesMany: 'You have {count} new private messages',
  );

  static const _fr = NotificationStrings(
    channelName: 'notifications remmy',
    channelDescription: 'Réponses, mentions et messages privés',
    testBody: 'Notification de test — tout fonctionne.',
    newRepliesTitle: 'Nouvelles réponses',
    newMentionsTitle: 'Nouvelles mentions',
    newMessagesTitle: 'Nouveaux messages privés',
    repliesOne: "Quelqu'un a répondu à votre commentaire",
    mentionsOne: 'Vous avez été mentionné dans un commentaire',
    messagesOne: 'Vous avez un nouveau message privé',
    repliesMany: 'Vous avez {count} nouvelles réponses',
    mentionsMany: 'Vous avez {count} nouvelles mentions',
    messagesMany: 'Vous avez {count} nouveaux messages privés',
  );

  static const _de = NotificationStrings(
    channelName: 'remmy-Benachrichtigungen',
    channelDescription: 'Antworten, Erwähnungen und private Nachrichten',
    testBody: 'Testbenachrichtigung — alles funktioniert.',
    newRepliesTitle: 'Neue Antworten',
    newMentionsTitle: 'Neue Erwähnungen',
    newMessagesTitle: 'Neue private Nachrichten',
    repliesOne: 'Jemand hat auf deinen Kommentar geantwortet',
    mentionsOne: 'Du wurdest in einem Kommentar erwähnt',
    messagesOne: 'Du hast eine neue private Nachricht',
    repliesMany: 'Du hast {count} neue Antworten',
    mentionsMany: 'Du hast {count} neue Erwähnungen',
    messagesMany: 'Du hast {count} neue private Nachrichten',
  );

  static const _ja = NotificationStrings(
    channelName: 'remmy の通知',
    channelDescription: '返信、メンション、プライベートメッセージ',
    testBody: 'テスト通知 — 正常に動作しています。',
    newRepliesTitle: '新しい返信',
    newMentionsTitle: '新しいメンション',
    newMessagesTitle: '新しいプライベートメッセージ',
    repliesOne: '誰かがコメントに返信しました',
    mentionsOne: 'コメントでメンションされました',
    messagesOne: '新しいプライベートメッセージがあります',
    repliesMany: '新しい返信が {count} 件あります',
    mentionsMany: '新しいメンションが {count} 件あります',
    messagesMany: '新しいプライベートメッセージが {count} 件あります',
  );

  static const _tr = NotificationStrings(
    channelName: 'remmy bildirimleri',
    channelDescription: 'Yanıtlar, bahsetmeler ve özel mesajlar',
    testBody: 'Test bildirimi — her şey çalışıyor.',
    newRepliesTitle: 'Yeni yanıtlar',
    newMentionsTitle: 'Yeni bahsetmeler',
    newMessagesTitle: 'Yeni özel mesajlar',
    repliesOne: 'Birisi yorumuna yanıt verdi',
    mentionsOne: 'Bir yorumda senden bahsedildi',
    messagesOne: 'Yeni bir özel mesajın var',
    repliesMany: '{count} yeni yanıtın var',
    mentionsMany: '{count} yeni bahsetmen var',
    messagesMany: '{count} yeni özel mesajın var',
  );
}
