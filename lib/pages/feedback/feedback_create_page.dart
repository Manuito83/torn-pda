import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/feedback/feedback_account.dart';
import 'package:torn_pda/models/feedback/feedback_input.dart';
import 'package:torn_pda/pages/feedback/feedback_attachment_widgets.dart';
import 'package:torn_pda/pages/feedback/feedback_route.dart';
import 'package:torn_pda/providers/feedback_account_controller.dart';
import 'package:torn_pda/providers/feedback_upload_queue.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/utils/feedback_functions.dart';
import 'package:torn_pda/widgets/pda_scaffold.dart';

class FeedbackCreatePage extends StatefulWidget {
  const FeedbackCreatePage({super.key, this.report = false});

  // Private bug of a player
  final bool report;

  @override
  State<FeedbackCreatePage> createState() => _FeedbackCreatePageState();
}

class _FeedbackCreatePageState extends State<FeedbackCreatePage> with FeedbackSubRoute {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _queue = FeedbackUploadQueue();
  bool _sending = false;
  String? _error;

  String? _createdId;

  @override
  String get subRouteName => 'feedback_create';

  // The item exists once created
  @override
  void goBack() => Navigator.of(context).pop(_createdId);

  @override
  void initState() {
    super.initState();
    _queue.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _queue.removeListener(_refresh);
    _queue.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _valid =>
      isValidFeedbackTitle(_title.text) && isValidFeedbackDetails(_body.text, hasFiles: _queue.picks.isNotEmpty);

  String? _missing(String text, int min, String what, {bool whenEmpty = false}) {
    final missing = feedbackCharsMissing(text, min);
    if ((text.isEmpty && !whenEmpty) || missing == 0) return null;
    return '$missing more ${missing == 1 ? 'character' : 'characters'}$what';
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final id = _createdId ??= await createFeedback(_title.text.trim(), _body.text.trim(), report: widget.report);
      final failed = await _queue.uploadAll(id);
      if (failed == 0) {
        if (mounted) Navigator.of(context).pop(id);
        return;
      }
      _error = failed == 1 ? '1 file failed' : '$failed files failed';
    } catch (e) {
      _error = e is FeedbackCallError ? e.text : feedbackReasonText(null);
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final account = Get.find<FeedbackAccountController>().account;
    final blocked = account.known && !account.canWrite;
    final created = _createdId != null;
    return PdaScaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: settings.appBarTop ? 2 : 0,
        toolbarHeight: 50,
        title: Text(
          widget.report ? 'Report a bug' : 'New feedback',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: goBack),
        actions: [
          TextButton(
            onPressed: (_valid || created) && !_sending && !blocked ? _send : null,
            style: TextButton.styleFrom(foregroundColor: Colors.white, disabledForegroundColor: Colors.white38),
            child: _sending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(created ? 'Retry' : 'Send'),
          ),
        ],
      ),
      body: Container(
        color: themeProvider.canvas,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            TextField(
              controller: _title,
              enabled: !_sending && !created,
              maxLength: feedbackTitleMax,
              decoration: InputDecoration(
                labelText: 'Title',
                helperText: _missing(_title.text, feedbackTitleMin, ''),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _body,
              enabled: !_sending && !created,
              maxLength: feedbackBodyMax,
              minLines: 6,
              maxLines: 14,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                labelText: 'Details',
                alignLabelWithHint: true,
                helperText: _queue.picks.isEmpty
                    ? _missing(_body.text, feedbackBodyMin, ', or attach a file', whenEmpty: true)
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            FeedbackPickList(queue: _queue, enabled: !_sending),
            if (blocked || _error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error ?? feedbackReasonText(account.reason),
                  style: const TextStyle(color: Colors.orange, fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
