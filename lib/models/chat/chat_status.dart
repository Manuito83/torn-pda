import 'package:torn_chat_core/chat_status.dart' show chatStatusDuration;
import 'package:torn_pda/models/chaining/bars_model.dart';

export 'package:torn_chat_core/chat_status.dart' show ChatPlayerStatus, chatStatusDuration;

class ChatStatusPiece {
  const ChatStatusPiece(this.key, this.label, this.text);

  final String key;
  final String label;
  final String text;
}

/// For "my status" in the message box
class ChatStatus {
  ChatStatus._();

  static const Duration barsMaxAge = Duration(minutes: 5);

  /// 3m 40s, 8m, 2h 5m, 45s
  static String duration(int seconds) => chatStatusDuration(seconds);

  static List<ChatStatusPiece> pieces({
    required BarsStatusCooldownsModel bars,
    required int now,
    int chainCurrent = 0,
    int chainSeconds = 0,
  }) {
    final age = now - (bars.serverTime ?? now);
    final fresh = age <= barsMaxAge.inSeconds;
    final status = bars.status;
    final travel = bars.travel;
    final until = status?.until ?? 0;
    final cooldowns = bars.cooldowns;

    String? bar(PersonalBars? b, String tag) =>
        fresh && b?.current != null && b?.maximum != null ? '$tag ${b!.current}/${b.maximum}' : null;
    int left(int? value) => (value ?? 0) - age;

    final destination = travel?.destination ?? '';
    final landsIn = (travel?.timestamp ?? 0) - now;
    final String? trip = switch (status?.state) {
      'Traveling' when landsIn > 0 && destination.isNotEmpty => 'landing in $destination in ${duration(landsIn)}',
      'Abroad' when destination.isNotEmpty => 'In $destination',
      _ => null,
    };

    final entries = <(String, String, String?)>[
      ('energy', 'Energy', bar(bars.energy, 'E')),
      ('nerve', 'Nerve', bar(bars.nerve, 'N')),
      ('happy', 'Happy', fresh && bars.happy?.current != null ? 'Happy ${bars.happy!.current}' : null),
      ('life', 'Life', bar(bars.life, 'Life')),
      ('travel', 'Travel', trip),
      ('hospital', 'Hospital', status?.state == 'Hospital' && until > now ? 'Hosp ${duration(until - now)}' : null),
      ('jail', 'Jail', status?.state == 'Jail' && until > now ? 'Jail ${duration(until - now)}' : null),
      ('drug', 'Drug cooldown', left(cooldowns?.drug) > 0 ? 'Drug cd ${duration(left(cooldowns?.drug))}' : null),
      (
        'booster',
        'Booster cooldown',
        left(cooldowns?.booster) > 0 ? 'Booster cd ${duration(left(cooldowns?.booster))}' : null,
      ),
      (
        'medical',
        'Medical cooldown',
        left(cooldowns?.medical) > 0 ? 'Medical cd ${duration(left(cooldowns?.medical))}' : null,
      ),
      (
        'chain',
        'Chain',
        chainCurrent > 0 && chainSeconds > 0 ? 'Chain $chainCurrent (${duration(chainSeconds)} left)' : null,
      ),
    ];
    return [
      for (final (key, label, text) in entries)
        if (text != null) ChatStatusPiece(key, label, text),
    ];
  }

  static String compose(List<ChatStatusPiece> pieces, Set<String> on) =>
      pieces.where((p) => on.contains(p.key)).map((p) => p.text).join(' - ');
}
