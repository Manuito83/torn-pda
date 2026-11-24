import 'package:flutter/foundation.dart';
import 'package:torn_pda/utils/feedback_firestore.dart';

// One read per author per screen
class FeedbackPhotos extends ChangeNotifier {
  FeedbackPhotos({Future<String?> Function(int playerId)? fetch}) : _fetch = fetch ?? fetchFeedbackPhoto;

  final Future<String?> Function(int playerId) _fetch;
  final Map<int, String> _photos = {};
  final Set<int> _asked = {};
  bool _disposed = false;

  String? photoOf(int? playerId) => playerId == null ? null : _photos[playerId];

  Future<void> ensure(int? playerId) async {
    if (playerId == null || !_asked.add(playerId)) return;
    String? photo;
    try {
      photo = await _fetch(playerId);
    } catch (_) {
      return;
    }
    if (_disposed || photo == null) return;
    _photos[playerId] = photo;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
