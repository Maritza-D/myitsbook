import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/date_labels.dart';
import 'package:myitsbook/core/utils/error_mapper.dart';
import 'package:myitsbook/core/utils/formatters.dart';
import 'package:myitsbook/core/widgets/app_bottom_sheet.dart';
import 'package:myitsbook/core/widgets/book_card.dart';
import 'package:myitsbook/core/widgets/review_sheet.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.repository,
    required this.profile,
    required this.conversation,
    this.initialDraft,
    this.onBookStatusUpdated,
  });

  final AppRepository repository;
  final UserProfile profile;
  final ConversationSummary conversation;
  final String? initialDraft;
  final VoidCallback? onBookStatusUpdated;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  late BookStatus _bookStatus;
  bool _sending = false;
  XFile? _pendingImage;
  Uint8List? _pendingImageBytes;

  bool get _isSeller => widget.conversation.sellerId == widget.profile.id;

  @override
  void initState() {
    super.initState();
    _bookStatus = widget.conversation.bookStatus;
    if (widget.initialDraft != null && widget.initialDraft!.isNotEmpty) {
      _msgCtrl.text = widget.initialDraft!;
    }
    widget.repository.markConversationRead(widget.conversation.id);
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAttachmentOptions() async {
    final source = await showAppBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) {
        final semantic = AppSemanticColors.of(ctx);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Lampirkan Foto',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: semantic.navy,
                ),
                title: const Text('Pilih dari Galeri'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: semantic.navy),
                title: const Text('Ambil Foto Kamera'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
            ],
          ),
        );
      },
    );

    if (source == null) return;
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingImage = picked;
        _pendingImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  void _clearPendingImage() {
    setState(() {
      _pendingImage = null;
      _pendingImageBytes = null;
    });
  }

  void _openImagePreview(String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    final imageFile = _pendingImage;
    final imageBytes = _pendingImageBytes;

    if ((text.isEmpty && imageBytes == null) || _sending) return;

    HapticFeedback.lightImpact();
    setState(() => _sending = true);
    _msgCtrl.clear();
    _clearPendingImage();

    try {
      String? uploadedUrl;
      if (imageFile != null && imageBytes != null) {
        uploadedUrl = await widget.repository.uploadChatImage(
          conversationId: widget.conversation.id,
          bytes: imageBytes,
          fileName: imageFile.name,
        );
      }

      await widget.repository.sendMessage(
        widget.conversation.id,
        text,
        imageUrl: uploadedUrl,
      );

      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _msgCtrl.text = text;
      setState(() {
        _pendingImage = imageFile;
        _pendingImageBytes = imageBytes;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickBookStatus() async {
    final chosen = await showBookStatusSheet(
      context: context,
      subtitle: widget.conversation.bookTitle,
      currentStatus: _bookStatus,
      isDonation: widget.conversation.bookJenis == ListingType.donasi,
    );
    if (chosen == null || chosen == _bookStatus) return;
    try {
      await widget.repository.updateBookStatus(
        widget.conversation.bookId,
        chosen,
      );
      if (!mounted) return;
      setState(() => _bookStatus = chosen);
      widget.onBookStatusUpdated?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status buku diubah ke ${chosen.label}.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  Future<void> _showReviewDialog() async {
    if (_isSeller) return;

    if (_bookStatus != BookStatus.terjual &&
        _bookStatus != BookStatus.selesai) {
      return;
    }

    try {
      final reviews = await widget.repository.fetchSellerReviews(
        widget.conversation.sellerId,
      );

      if (!mounted) return;

      final alreadyReviewed = reviews.any(
        (review) =>
            review.reviewerId == widget.profile.id &&
            review.bookId == widget.conversation.bookId,
      );

      if (alreadyReviewed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kamu sudah memberikan ulasan untuk buku ini.'),
          ),
        );
        return;
      }

      final saved = await showSellerReviewSheet(
        context: context,
        repository: widget.repository,
        conversationId: widget.conversation.id,
        sellerName: widget.conversation.otherUserName,
        bookTitle: widget.conversation.bookTitle,
      );
      if (saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Terima kasih! Rating dan ulasan berhasil dikirim.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h.$m';
  }

  List<String> get _quickReplies => _isSeller
      ? const [
          'Halo, buku ini masih tersedia.',
          'Serah terima dapat dilakukan di Perpustakaan ITS.',
          'Baik, penawaran disepakati.',
        ]
      : const [
          'Halo, apakah buku ini masih tersedia?',
          'Apakah serah terima dapat dilakukan di kampus ITS?',
          'Baik, saya berminat dengan buku ini.',
        ];

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final conv = widget.conversation;
    final isDonasi = conv.bookJenis == ListingType.donasi;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.surface,
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: semantic.silverFrost,
                borderRadius: BorderRadius.circular(13),
              ),
              alignment: Alignment.center,
              child: Text(
                conv.otherUserName.isNotEmpty
                    ? conv.otherUserName[0].toUpperCase()
                    : 'M',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: semantic.navy),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    conv.otherUserName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: semantic.donation,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          _isSeller ? 'Pembeli · ITS' : 'Penjual · ITS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: semantic.textMuted),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_isSeller)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: 'Ubah Status Buku',
                onPressed: _pickBookStatus,
                style: IconButton.styleFrom(
                  backgroundColor: semantic.silverFrost,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(Icons.sync_alt_rounded, color: semantic.navy),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: semantic.border),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: const Color(0xFF0B2245)
                              .withValues(alpha: 0.05),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    height: 58,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: BookCoverImage(
                        fotoUrl: conv.bookFotoUrl,
                        title: conv.bookTitle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Buku Terkait',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: semantic.textMuted),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          conv.bookTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              isDonasi
                                  ? 'Gratis'
                                  : formatRupiah(conv.bookHarga),
                              style: AppTheme.priceStyle(
                                context,
                                fontSize: 13.5,
                                isDonation: isDonasi,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '· ${_bookStatus.label}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: semantic.textMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_isSeller)
                    TextButton(
                      onPressed: _pickBookStatus,
                      child: const Text('Status'),
                    ),
                ],
              ),
            ),
          ),

          if (!_isSeller &&
              (_bookStatus == BookStatus.terjual ||
                  _bookStatus == BookStatus.selesai))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _showReviewDialog,
                  icon: const Icon(Icons.star_rounded),
                  label: const Text('Beri Rating Penjual'),
                ),
              ),
            ),

          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: widget.repository.watchMessages(conv.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data ?? [];
                if (messages.any(
                  (m) => m.senderId != widget.profile.id && !m.isRead,
                )) {
                  widget.repository.markConversationRead(conv.id);
                }

                if (messages.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Kirim pesan atau foto kondisi buku untuk menyepakati serah terima di kampus ITS.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: semantic.textMuted),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  itemCount: messages.length + 1,
                  itemBuilder: (_, idx) {
                    if (idx == 0) {
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.subtleSurface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            formatDayLabel(messages.first.createdAt),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: semantic.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ),
                      );
                    }
                    final msg = messages[idx - 1];
                    final isMine = msg.senderId == widget.profile.id;
                    final showDayChip =
                        idx >= 2 &&
                        !isSameDay(messages[idx - 2].createdAt, msg.createdAt);
                    final bubble = Align(
                      alignment: isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.76,
                        ),
                        decoration: BoxDecoration(
                          gradient: isMine
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: isDark
                                      ? [semantic.navyMid, semantic.navyDeep]
                                      : [semantic.navyMid, semantic.navy],
                                )
                              : null,
                          color: isMine ? null : scheme.surface,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(isMine ? 18 : 4),
                            bottomRight: Radius.circular(isMine ? 4 : 18),
                          ),
                          border: isMine
                              ? null
                              : Border.all(color: semantic.border),
                          boxShadow: isDark
                              ? null
                              : [
                                  BoxShadow(
                                    color: const Color(0xFF0B2245)
                                        .withValues(alpha: 0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (msg.hasImage) ...[
                              GestureDetector(
                                onTap: () => _openImagePreview(msg.imageUrl!),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxHeight: 220,
                                      minWidth: 160,
                                    ),
                                    child: Image.network(
                                      msg.imageUrl!,
                                      fit: BoxFit.cover,
                                      loadingBuilder: (_, child, progress) {
                                        if (progress == null) return child;
                                        return Container(
                                          height: 150,
                                          width: 200,
                                          color: semantic.subtleSurface,
                                          alignment: Alignment.center,
                                          child:
                                              const CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                        );
                                      },
                                      errorBuilder: (_, _, _) => Container(
                                        height: 100,
                                        width: 180,
                                        color: semantic.subtleSurface,
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          color: semantic.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (msg.isi.isNotEmpty) const SizedBox(height: 8),
                            ],
                            if (msg.isi.isNotEmpty)
                              Text(
                                msg.isi,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: isMine
                                          ? Colors.white
                                          : scheme.onSurface,
                                    ),
                              ),
                            const SizedBox(height: 5),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatClock(msg.createdAt),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 10.5,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: isMine
                                              ? const Color(0xFFBFD7F2)
                                              : semantic.textMuted,
                                        ),
                                  ),
                                  if (isMine) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      msg.isRead
                                          ? Icons.done_all_rounded
                                          : Icons.check_rounded,
                                      size: 13,
                                      color: const Color(0xFFBFD7F2),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                    if (!showDayChip) return bubble;
                    return Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 4, bottom: 14),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.subtleSurface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            formatDayLabel(msg.createdAt),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: semantic.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ),
                        bubble,
                      ],
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: semantic.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_pendingImageBytes != null) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              _pendingImageBytes!,
                              width: 76,
                              height: 76,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: _clearPendingImage,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    height:
                        38 *
                        MediaQuery.textScalerOf(context)
                            .scale(1.0)
                            .clamp(1.0, 1.4),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickReplies.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final reply = _quickReplies[idx];
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          label: Text(
                            reply,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            _msgCtrl.text = reply;
                            _msgCtrl.selection = TextSelection.fromPosition(
                              TextPosition(offset: reply.length),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Lampirkan gambar',
                        onPressed: _sending ? null : _showAttachmentOptions,
                        style: IconButton.styleFrom(
                          backgroundColor: semantic.subtleSurface,
                          minimumSize: const Size(46, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: Icon(
                          Icons.image_outlined,
                          color: semantic.navy,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _msgCtrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: _pendingImageBytes != null
                                ? 'Tambah keterangan foto...'
                                : 'Tulis pesan Anda...',
                            fillColor: semantic.subtleSurface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: scheme.primary,
                                width: 1.4,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: _sending ? null : _send,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: _sending
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: scheme.onPrimary,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}