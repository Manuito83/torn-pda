import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:torn_pda/models/feedback/feedback_attachment.dart';
import 'package:torn_pda/models/feedback/feedback_models.dart';
import 'package:torn_pda/pages/feedback/feedback_attachment_widgets.dart';
import 'package:torn_pda/pages/feedback/feedback_avatar.dart';
import 'package:torn_pda/pages/feedback/feedback_comment_box.dart';
import 'package:torn_pda/pages/feedback/feedback_mod_sheets.dart';
import 'package:torn_pda/pages/feedback/feedback_route.dart';
import 'package:torn_pda/pages/feedback/feedback_widgets.dart';
import 'package:torn_pda/providers/feedback_account_controller.dart';
import 'package:torn_pda/providers/feedback_controller.dart';
import 'package:torn_pda/providers/feedback_links_controller.dart';
import 'package:torn_pda/providers/feedback_pager.dart';
import 'package:torn_pda/providers/feedback_photos.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/feedback_attachment_functions.dart';
import 'package:torn_pda/utils/feedback_firestore.dart';
import 'package:torn_pda/utils/feedback_functions.dart';
import 'package:torn_pda/widgets/pda_scaffold.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';

enum _ModAction { status, tags, visibility, delete }

class FeedbackDetailPage extends StatefulWidget {
  const FeedbackDetailPage({super.key, required this.item, required this.tags});

  final FeedbackItem item;
  final List<FeedbackTag> tags;

  @override
  State<FeedbackDetailPage> createState() => _FeedbackDetailPageState();
}

class _FeedbackDetailPageState extends State<FeedbackDetailPage> with FeedbackSubRoute {
  late FeedbackItem _item = widget.item;
  late final FeedbackPager<FeedbackComment> _comments = FeedbackPager((cursor) {
    if (_item.isReport) return fetchReportComments(_item.id, cursor);
    return _item.isPrivate ? fetchPrivateComments(_item.id, cursor) : fetchFeedbackComments(_item.id, cursor);
  }, onModLocked: _account.markLocked);
  late final _links = FeedbackLinksController(widget.item.id);
  final _photos = FeedbackPhotos();
  final _scroll = ScrollController();
  final _controller = Get.find<FeedbackController>();
  final _account = Get.find<FeedbackAccountController>();
  late SettingsProvider _settingsProvider;
  late ThemeProvider _themeProvider;
  late WebViewProvider _webViewProvider;

  @override
  String get subRouteName => 'feedback_detail';

  @override
  void initState() {
    super.initState();
    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 300) _comments.loadMore();
    });
    _comments.addListener(_askLinks);
    if (_item.commentsCount > 0) _comments.reload();
    _account.load([_item.id]);
    _askLinks();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _comments.dispose();
    _links.dispose();
    _photos.dispose();
    super.dispose();
  }

  Map<String, List<FeedbackAttachment>> get _commentFiles => {
    for (final comment in _comments.items)
      if (comment.attachments.isNotEmpty) comment.id: comment.attachments,
  };

  void _askLinks() => _links.ensure(item: _item.attachments, comments: _commentFiles);

  Future<void> _openAttachment(FeedbackAttachment attachment, {String? commentId}) async {
    final url = await _links.freshUrl(
      attachment,
      commentId: commentId,
      item: _item.attachments,
      comments: _commentFiles,
    );
    if (url == null || !isFeedbackStorageUrl(url)) return showFeedbackError(const FeedbackCallError('upload_failed'));
    if (attachment.isVideo) {
      final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!opened) showFeedbackError(const FeedbackCallError('upload_failed'));
    } else if (mounted) {
      showFeedbackImage(context, url);
    }
  }

  Future<void> _deleteAttachment(FeedbackAttachment attachment, {String? commentId}) async {
    if (!await confirmFeedbackAction(context, 'Delete file', 'Delete')) return;
    try {
      await deleteFeedbackAttachment(_item.id, attachment.id, commentId: commentId);
    } catch (e) {
      showFeedbackError(e);
      return;
    }
    List<FeedbackAttachment> remaining(List<FeedbackAttachment> all) => [
      for (final a in all)
        if (a.id != attachment.id) a,
    ];
    if (commentId == null) {
      if (mounted) _apply(_item.copyWith(attachments: remaining(_item.attachments)));
      return;
    }
    _comments.patch(
      (comment) => comment.id == commentId,
      (comment) => comment.copyWith(attachments: remaining(comment.attachments)),
    );
  }

  bool _canDeleteFiles(int? authorPlayerId) {
    return _account.unlocked || (authorPlayerId != null && authorPlayerId == _account.account.playerId);
  }

  Widget _buildFiles(List<FeedbackAttachment> attachments, int? authorPlayerId, {String? commentId}) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    final linked = commentId == null ? _links.itemLinks(attachments) : _links.commentLinks(commentId, attachments);
    return FeedbackAttachmentStrip(
      attachments: linked,
      onOpen: (attachment) => _openAttachment(attachment, commentId: commentId),
      onDelete: _canDeleteFiles(authorPlayerId)
          ? (attachment) => _deleteAttachment(attachment, commentId: commentId)
          : null,
    );
  }

  void _openLink(String url) {
    _webViewProvider.openBrowserPreference(context: context, url: url, browserTapType: BrowserTapType.short);
  }

  void _apply(FeedbackItem item) {
    if (mounted) setState(() => _item = item);
    _controller.patchItem(item.id, (_) => item);
  }

  void _shiftVotes(int delta) {
    if (mounted) setState(() => _item = _item.copyWith(votesCount: max(0, _item.votesCount + delta)));
  }

  Future<void> _vote() async {
    try {
      final count = await _controller.vote(_item.id, onDelta: _shiftVotes);
      if (count != null && mounted) setState(() => _item = _item.copyWith(votesCount: count));
    } catch (e) {
      showFeedbackError(e);
    }
  }

  Future<void> _toggleBell() async {
    try {
      await _account.toggleSubscription(_item.id);
    } catch (e) {
      showFeedbackError(e);
    }
  }

  Future<String> _createComment(String text) async {
    final id = await commentFeedback(_item.id, text);
    _apply(_item.copyWith(commentsCount: _item.commentsCount + 1));
    return id;
  }

  Future<void> _showNewComments() async {
    await _comments.reload();
    while (mounted && _comments.hasMore && !_comments.failed) {
      await _comments.loadMore();
    }
  }

  Future<void> _deleteComment(FeedbackComment comment) async {
    if (!await confirmFeedbackAction(context, 'Delete comment', 'Delete')) return;
    try {
      if (comment.authorPlayerId == _account.account.playerId) {
        await deleteOwnFeedbackComment(_item.id, comment.id);
      } else {
        await moderateFeedback('deleteComment', {'feedbackId': _item.id, 'commentId': comment.id});
      }
    } catch (e) {
      showFeedbackError(e);
      return;
    }
    _comments.remove((c) => c.id == comment.id);
    if (mounted) _apply(_item.copyWith(commentsCount: _item.commentsCount > 0 ? _item.commentsCount - 1 : 0));
  }

  Future<void> _moderate(_ModAction action) async {
    switch (action) {
      case _ModAction.status:
        final updated = await showFeedbackStatusSheet(context, _item);
        if (updated != null) _apply(updated);
      case _ModAction.tags:
        final updated = await showFeedbackTagsSheet(context, _item, _controller.tags);
        if (updated != null) _apply(updated);
      case _ModAction.visibility:
        await _changeVisibility();
      case _ModAction.delete:
        await _deleteItem();
    }
  }

  Future<void> _changeVisibility() async {
    final toPublic = _item.isHidden;
    if (!await confirmFeedbackAction(context, toPublic ? 'Make public' : 'Make private', 'Confirm')) return;
    try {
      await moderateFeedback('setVisibility', {
        'feedbackId': _item.id,
        'visibility': toPublic ? 'public' : _item.hiddenVisibility,
      });
    } catch (e) {
      showFeedbackError(e);
      return;
    }
    if (toPublic) {
      _controller.reload();
    } else {
      _controller.removeItem(_item.id);
    }
    if (mounted) goBack();
  }

  Future<void> _deleteItem() async {
    if (!await confirmFeedbackAction(context, 'Delete feedback', 'Delete')) return;
    try {
      await moderateFeedback('deleteFeedback', {'feedbackId': _item.id});
    } catch (e) {
      showFeedbackError(e);
      return;
    }
    _controller.removeItem(_item.id);
    if (mounted) goBack();
  }

  List<Widget> _buildActions() {
    return [
      GetBuilder<FeedbackAccountController>(
        builder: (account) {
          final locked = account.isLocked(_item.id);
          final on = locked || account.isSubscribed(_item.id);
          return IconButton(
            icon: Icon(on ? Icons.notifications_active : Icons.notifications_none),
            tooltip: 'Alerts',
            onPressed: locked ? null : _toggleBell,
          );
        },
      ),
      GetBuilder<FeedbackAccountController>(
        builder: (account) => !account.unlocked
            ? const SizedBox.shrink()
            : PopupMenuButton<_ModAction>(
                onSelected: _moderate,
                itemBuilder: (_) => [
                  const PopupMenuItem(value: _ModAction.status, child: Text('Status')),
                  const PopupMenuItem(value: _ModAction.tags, child: Text('Tags')),
                  if (_item.isBug)
                    PopupMenuItem(
                      value: _ModAction.visibility,
                      child: Text(_item.isHidden ? 'Make public' : 'Make private'),
                    ),
                  const PopupMenuItem(value: _ModAction.delete, child: Text('Delete')),
                ],
              ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    _themeProvider = Provider.of<ThemeProvider>(context);
    _webViewProvider = Provider.of<WebViewProvider>(context);

    return PdaScaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: _settingsProvider.appBarTop ? 2 : 0,
        toolbarHeight: 50,
        title: const Text('Feedback', style: TextStyle(color: Colors.white, fontSize: 16)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: goBack),
        actions: _buildActions(),
      ),
      body: Container(
        color: _themeProvider.canvas,
        child: Column(
          children: [
            Expanded(
              child: GetBuilder<FeedbackAccountController>(
                builder: (_) => ListenableBuilder(
                  listenable: Listenable.merge([_comments, _links]),
                  builder: (_, _) => _buildList(),
                ),
              ),
            ),
            GetBuilder<FeedbackAccountController>(
              builder: (account) => FeedbackCommentBox(
                feedbackId: _item.id,
                onCreate: _createComment,
                onDone: _showNewComments,
                blockedReason: account.account.known && !account.account.canWrite ? account.account.reason : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    final comments = _comments.items;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
      itemCount: comments.length + 2,
      itemBuilder: (_, index) {
        if (index == 0) return _buildHeader();
        if (index <= comments.length) return _buildComment(comments[index - 1]);
        return _buildFooter();
      },
    );
  }

  Widget _buildHeader() {
    final item = _item;
    final response = item.response;
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!item.isReport) FeedbackVotes(count: item.votesCount, voted: _account.isVoted(item.id), onTap: _vote),
            Expanded(
              child: Text(item.heading, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FeedbackBadges(item: item, tags: widget.tags),
        const SizedBox(height: 8),
        Row(
          children: [
            FeedbackAvatar(
              name: item.authorName,
              photo: item.authorPhoto,
              playerId: item.authorPlayerId,
              photos: _photos,
              size: 28,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '${item.authorName} - ${feedbackDate(item.createdAt, now)}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (item.body.isNotEmpty)
          FeedbackMarkdown(data: item.body, themeProvider: _themeProvider, onOpenLink: _openLink),
        _buildFiles(item.attachments, item.authorPlayerId),
        if (response != null) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: feedbackStatusColor(item.status).withValues(alpha: 0.12),
              border: Border(left: BorderSide(color: feedbackStatusColor(item.status), width: 4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${response.isOwner ? 'Dev' : 'Moderator'} response from ${response.authorName} - '
                  '${feedbackDate(response.at, now)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                FeedbackMarkdown(data: response.text, themeProvider: _themeProvider, onOpenLink: _openLink),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text('Comments (${item.commentsCount})', style: const TextStyle(fontWeight: FontWeight.bold)),
        const Divider(),
      ],
    );
  }

  Widget _buildComment(FeedbackComment comment) {
    final own = comment.authorPlayerId != null && comment.authorPlayerId == _account.account.playerId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FeedbackAvatar(
                name: comment.authorName,
                photo: comment.authorPhoto,
                playerId: comment.authorPlayerId,
                photos: _photos,
                size: 28,
              ),
              const SizedBox(width: 8),
              Text(comment.authorName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              if (comment.role != null) ...[
                const SizedBox(width: 6),
                FeedbackBadge(text: comment.role!, color: Colors.green),
              ],
              const SizedBox(width: 8),
              Text(
                feedbackDate(comment.createdAt, DateTime.now()),
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const Spacer(),
              if (own || _account.unlocked)
                InkWell(
                  onTap: () => _deleteComment(comment),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          FeedbackMarkdown(data: comment.body, themeProvider: _themeProvider, onOpenLink: _openLink),
          _buildFiles(comment.attachments, comment.authorPlayerId, commentId: comment.id),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    if (_comments.failed || _comments.moreFailed) {
      return FeedbackErrorView(
        text: _comments.errorText,
        onRetry: _comments.failed ? _comments.reload : _comments.loadMore,
        compact: true,
      );
    }
    if (_comments.loading || _comments.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_comments.items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text('No comments yet', style: TextStyle(color: Colors.grey)),
      );
    }
    return const SizedBox.shrink();
  }
}
