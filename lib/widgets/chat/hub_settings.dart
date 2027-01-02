import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/chat/hub/hub_link.dart';
import 'package:torn_pda/providers/chat/hub/hub_source.dart';
import 'package:torn_pda/utils/user_helper.dart';

class HubSettings extends StatefulWidget {
  const HubSettings(this.source, {super.key});
  final HubChatSource source;

  @override
  State<HubSettings> createState() => _HubSettingsState();
}

class _HubSettingsState extends State<HubSettings> {
  late final _link = HubLink(UserHelper.playerId, UserHelper.factionId);
  String? _host;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _link.host().then((host) {
      if (mounted) setState(() => _host = host);
    });
  }

  Future<String?> _choose() async {
    var host = 'hub.tri.ovh';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Connect TornHub'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Sign in to your faction’s TornHub in the PDA browser first. Connecting uses that session to read and send text chat and sync read positions. The last 30 messages refresh while PDA is open.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: host,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'Workspace host', hintText: 'faction.tornhub.app'),
                onChanged: (text) => host = text.trim().toLowerCase(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, host), child: const Text('Connect')),
        ],
      ),
    );
  }

  Future<void> _toggle(bool enabled) async {
    final host = enabled ? await _choose() : '';
    if (!mounted || host == null || !_link.current) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (enabled) {
        await _link.connect(host);
      } else {
        await _link.disconnect();
      }
      await widget.source.reload();
      if (mounted) setState(() => _host = host);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = enabled
              ? 'Check the hostname, sign in with this player in PDA and verify faction chat access.'
              : 'Could not save your preference. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
    valueListenable: widget.source.status,
    builder: (context, status, _) => SwitchListTile(
      title: const Text('TornHub chat'),
      subtitle: Text(
        _error ??
            (_busy
                ? 'Saving…'
                : _host?.isNotEmpty == true
                ? '$_host · ${status.isEmpty ? "Waiting for chat" : status}'
                : 'Show your faction’s TornHub channels in the chat inbox'),
      ),
      value: _host?.isNotEmpty == true,
      onChanged: _busy || _host == null || _link.faction <= 0 || _link.player <= 0 ? null : _toggle,
    ),
  );
}
