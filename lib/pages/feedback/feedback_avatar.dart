import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/feedback_photos.dart';

class FeedbackAvatar extends StatefulWidget {
  const FeedbackAvatar({super.key, required this.name, this.photo, this.playerId, this.photos, this.size = 36});

  final String name;
  final String? photo;
  final int? playerId;
  final FeedbackPhotos? photos;
  final double size;

  @override
  State<FeedbackAvatar> createState() => _FeedbackAvatarState();
}

class _FeedbackAvatarState extends State<FeedbackAvatar> {
  @override
  void initState() {
    super.initState();
    if (widget.photo == null) widget.photos?.ensure(widget.playerId);
  }

  @override
  void didUpdateWidget(FeedbackAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.photo == null && widget.playerId != oldWidget.playerId) widget.photos?.ensure(widget.playerId);
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    if (widget.photo != null || photos == null) return _picture(widget.photo);
    return ListenableBuilder(listenable: photos, builder: (_, _) => _picture(photos.photoOf(widget.playerId)));
  }

  Widget _picture(String? url) {
    final initial = _Initial(name: widget.name, size: widget.size);
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: url == null
            ? initial
            : Image.network(
                url,
                fit: BoxFit.cover,
                frameBuilder: (context, child, frame, _) => frame == null ? initial : child,
                errorBuilder: (context, error, stack) => initial,
              ),
      ),
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial({required this.name, required this.size});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().characters.firstOrNull?.toUpperCase() ?? '?';
    return ColoredBox(
      color: Colors.grey.shade700,
      child: Center(
        child: Text(
          letter,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: size * 0.45),
        ),
      ),
    );
  }
}
