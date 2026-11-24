import 'package:torn_chat_core/chat_models.dart';
import 'package:torn_chat_core/chat_status.dart';

// Invented players, ids far above real ones
const int demoMyId = 9000001;
const String demoMyName = 'DemoPlayer';
const int _trader = 9000002;
const int _medic = 9000003;
const int _traveler = 9000004;
const int _leader = 9000005;

const Map<String, String> demoRoomNames = {'global': 'Global', 'trade': 'Trade', 'faction': 'Faction'};

const Map<int, ChatPresence> demoPresence = {
  demoMyId: ChatPresence.online,
  _trader: ChatPresence.online,
  _medic: ChatPresence.idle,
  _traveler: ChatPresence.offline,
  _leader: ChatPresence.online,
};

const Map<String, int> demoUnread = {'faction': 1, 'dm:$_traveler': 1};

// Arrive one by one after connecting
const List<(String, int, String)> demoIncoming = [
  ('dm:$_trader', _trader, 'Sent. Let me know if anything is missing'),
  ('faction', _leader, 'Chain is at 25, keep it going'),
  ('global', _traveler, 'Back in Torn, thanks everyone'),
];

List<ChatUser> demoPlayers(DateTime now) => [
  const ChatUser(id: demoMyId, name: demoMyName),
  const ChatUser(id: _trader, name: 'DemoTrader'),
  ChatUser(
    id: _medic,
    name: 'DemoMedic',
    playerStatus: ChatPlayerStatus('Hospital', description: 'In hospital', until: now.add(const Duration(minutes: 42))),
  ),
  ChatUser(
    id: _traveler,
    name: 'DemoTraveler',
    playerStatus: ChatPlayerStatus(
      'Traveling',
      description: 'Traveling to Japan',
      until: now.add(const Duration(minutes: 18)),
    ),
  ),
  const ChatUser(id: _leader, name: 'DemoLeader', leader: true),
];

Map<String, List<ChatMessage>> demoMessages(List<ChatUser> players, DateTime now) {
  final byId = {for (final p in players) p.id: p};
  var count = 0;
  final rooms = <String, List<ChatMessage>>{};
  void say(String roomId, int senderId, int minutesAgo, String content) {
    (rooms[roomId] ??= []).add(
      ChatMessage(
        id: 'demo-seed-${count++}',
        roomId: roomId,
        sender: byId[senderId]!,
        content: content,
        createdAt: now.subtract(Duration(minutes: minutesAgo)),
      ),
    );
  }

  say('global', _leader, 50, 'Anyone around for an organized crime later?');
  say('global', _traveler, 35, 'Landing in Japan soon, need anything?');
  say('global', _trader, 12, 'Xanax below market, check my bazaar');
  say('trade', _trader, 40, 'Buying plushies and flowers, send offers');
  say('trade', _medic, 20, 'Selling first aid kits, 10 for 400k');
  say('faction', _leader, 30, 'War starts in 2 hours, stack your energy');
  say('faction', _medic, 25, 'In hospital, revive please');
  say('faction', _leader, 5, '@$demoMyName can you take the next hit?');
  say('dm:$_trader', _trader, 120, 'Hey, still need those plushies?');
  say('dm:$_trader', demoMyId, 110, 'Yes, how many do you have?');
  say('dm:$_trader', _trader, 100, '13 sets, sending them now');
  say('dm:$_traveler', _traveler, 60, 'Flying to Japan, want me to bring flowers?');
  say('dm:$_medic', demoMyId, 180, 'Thanks for the revive!');
  return rooms;
}
