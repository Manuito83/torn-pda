import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_two_fa_cookie.dart';
import 'package:torn_pda/torn-pda-native/auth/native_user_provider.dart';

class ChatPushRegisterRow extends StatefulWidget {
  const ChatPushRegisterRow({super.key});

  @override
  State<ChatPushRegisterRow> createState() => _ChatPushRegisterRowState();
}

class _ChatPushRegisterRowState extends State<ChatPushRegisterRow> {
  bool _retrying = false;
  bool _timedOut = false;

  Future<void> _retry() async {
    setState(() {
      _retrying = true;
      _timedOut = false;
    });
    try {
      await context.read<NativeUserProvider>().refreshPushToken().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      _timedOut = true;
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = context.watch<NativeUserProvider>().pushRegister;
    if (current?.reply != DeviceTokenReply.checking) _timedOut = false;
    final shown = _timedOut && !_retrying ? (reply: DeviceTokenReply.networkError, code: null) : current;
    final checking = _retrying || shown?.reply == DeviceTokenReply.checking;
    final Color? color = checking || shown == null
        ? null
        : pushRegistered(shown)
        ? Colors.green[700]
        : Colors.orange[800];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Chat DM notifications", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        Row(
          children: [
            if (checking)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            Expanded(
              child: Text(
                checking
                    ? "Checking..."
                    : shown == null
                    ? "Not checked yet"
                    : pushRegisterText(shown),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
              ),
            ),
            if (shown?.reply != DeviceTokenReply.noLogin)
              TextButton(onPressed: checking ? null : _retry, child: const Text("Retry")),
          ],
        ),
      ],
    );
  }
}
