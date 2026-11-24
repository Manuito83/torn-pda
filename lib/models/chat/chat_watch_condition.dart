import 'package:torn_pda/models/chat/chat_player_card.dart';

enum ChatWatchCondition {
  online('Notify me when online'),
  okay('Notify me when out of hospital'),
  freed('Notify me when out of jail'),
  landed('Notify me when landed');

  const ChatWatchCondition(this.label);

  final String label;

  static ChatWatchCondition forKind(ChatStatusKind? kind) => switch (kind) {
    ChatStatusKind.hospital => okay,
    ChatStatusKind.jail => freed,
    ChatStatusKind.travel => landed,
    _ => online,
  };
}
