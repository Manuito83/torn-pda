import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/player_search/player_search_results.dart';
import 'package:torn_pda/providers/player_search_controller.dart';
import 'package:torn_pda/widgets/player_search/player_search_tile.dart';

class PlayerIdOrNameField extends StatefulWidget {
  const PlayerIdOrNameField({
    super.key,
    required this.controller,
    this.labelText = 'Insert player ID or name',
    this.dense = false,
    this.enabled = true,
    this.idValidator,
  });

  final TextEditingController controller;
  final String labelText;
  final bool dense;
  final bool enabled;
  final String? Function(String id)? idValidator;

  @override
  State<PlayerIdOrNameField> createState() => _PlayerIdOrNameFieldState();
}

class _PlayerIdOrNameFieldState extends State<PlayerIdOrNameField> {
  final _search = Get.find<PlayerSearchController>();

  List<PlayerSearchResult> _results = [];
  bool _loading = false;
  String? _error;
  PlayerSearchResult? _picked;
  late String _lastText = widget.controller.text;

  static final _digits = RegExp(r'^\d+$');

  bool get _isName {
    final text = widget.controller.text.trim();
    return text.isNotEmpty && !_digits.hasMatch(text);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.controller.text;
    if (!mounted || text == _lastText) return;
    _lastText = text;
    setState(() {
      if (_picked != null && text.trim() == '${_picked!.id}') return;
      _picked = null;
      _results = [];
      _error = null;
    });
  }

  Future<void> _runSearch() async {
    if (!_isName || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _results = [];
    });
    final outcome = await _search.search({'name': widget.controller.text.trim()});
    if (!mounted) return;
    setState(() {
      _loading = false;
      _results = outcome.results?.players ?? [];
      _error = outcome.error ?? (_results.isEmpty ? 'No players found' : null);
    });
  }

  void _pick(PlayerSearchResult player) {
    _picked = player;
    widget.controller.text = '${player.id}';
    setState(() => _results = []);
  }

  String? _validate(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Cannot be empty!';
    if (!_digits.hasMatch(text)) return 'Search and pick a player';
    if (widget.controller.text != text) widget.controller.text = text;
    return widget.idValidator?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          enabled: widget.enabled,
          style: const TextStyle(fontSize: 14),
          controller: widget.controller,
          maxLength: 30,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.search,
          onFieldSubmitted: (_) => _runSearch(),
          decoration: InputDecoration(
            isDense: widget.dense,
            counterText: '',
            border: const OutlineInputBorder(),
            labelText: widget.labelText,
            helperText: _picked == null ? null : '${_picked!.name} [${_picked!.id}]',
            suffixIcon: !_isName
                ? null
                : _loading
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(icon: const Icon(Icons.search), tooltip: 'Search by name', onPressed: _runSearch),
          ),
          validator: _validate,
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(_error!, style: TextStyle(fontSize: 12, color: Colors.orange[800])),
          ),
        if (_results.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: SingleChildScrollView(
              child: Column(
                children: [for (final player in _results) PlayerSearchTile(player: player, onTap: () => _pick(player))],
              ),
            ),
          ),
      ],
    );
  }
}
