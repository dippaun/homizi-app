/// Friendly copy for the database's 'daily_limit' error (HOM-68 part 5).
///
/// The database enforces 100 likes and 20 new chats per account per day and
/// answers with the message 'daily_limit'. The detail says which one.
const dailyLikesMessage = "You've used today's likes — back tomorrow";
const dailyChatsMessage = "You've started today's new chats — back tomorrow";

/// The sentence to show when [raw] is a daily limit error, else null.
String? dailyLimitMessage(String raw) {
  final lower = raw.toLowerCase();
  if (!lower.contains('daily_limit')) {
    return null;
  }
  if (lower.contains('first_message') || lower.contains('new chats')) {
    return dailyChatsMessage;
  }
  return dailyLikesMessage;
}
