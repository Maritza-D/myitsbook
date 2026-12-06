import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/error_mapper.dart';
import 'package:myitsbook/core/utils/formatters.dart';
import 'package:myitsbook/core/widgets/app_bottom_sheet.dart';
import 'package:myitsbook/core/widgets/book_card.dart';
import 'package:myitsbook/core/widgets/review_sheet.dart';
import 'package:myitsbook/core/widgets/scroll_fade_in.dart';
import 'package:myitsbook/core/widgets/state_views.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';
import 'package:myitsbook/features/books/book_form_screen.dart';
import 'package:myitsbook/features/chat/chat_room_screen.dart';
import 'package:myitsbook/features/transaction/checkout_screen.dart';

class BookDetailScreen extends StatefulWidget {
  const BookDetailScreen({
    super.key,
    required this.repository,
    required this.profile,
    required this.bookId,
    this.initialBook,
    this.heroTag,
    required this.isWishlisted,
    required this.onToggleWishlist,
    required this.onBookChanged,
  });

  final AppRepository repository;
  final UserProfile profile;
  final String bookId;
  final BookItem? initialBook;
  final String? heroTag;
  final bool isWishlisted;
  final VoidCallback onToggleWishlist;
  final VoidCallback onBookChanged;

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  final _collapsed = ValueNotifier<bool>(false);
  BookItem? _book;
  SellerInfo? _seller;
  int _sellerReviewCount = 0;
  late bool _saved;
  bool _loading = true;
  bool _openingChat = false;
  bool _revealPhone = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _book = widget.initialBook;
    _saved = widget.isWishlisted;
    _load();
  }

  @override
  void dispose() {
    _collapsed.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _book == null;
      _error = null;
    });
    try {
      final fetched = await widget.repository.fetchBookById(widget.bookId);
      if (fetched == null) {
        if (!mounted) return;
        setState(() {
          _error = 'Buku tidak ditemukan atau sudah dihapus.';
          _loading = false;
        });
        return;
      }
      final results = await Future.wait([
        widget.repository.fetchSellerInfo(fetched.sellerId),
        widget.repository.fetchSellerReviews(fetched.sellerId),
      ]);
      if (!mounted) return;
      setState(() {
        _book = fetched;
        _seller = results[0] as SellerInfo?;
        _sellerReviewCount = (results[1] as List<SellerReview>).length;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = mapAppError(e);
        _loading = false;
      });
    }
  }

  Future<void> _openChat({String? initialDraft}) async {
    final book = _book;
    if (book == null || !book.isAvailable) return;
    HapticFeedback.selectionClick();
    setState(() => _openingChat = true);
    try {
      final conv = await widget.repository.getOrCreateConversation(book);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            repository: widget.repository,
            profile: widget.profile,
            conversation: conv,
            initialDraft: initialDraft,
            onBookStatusUpdated: () {
              widget.onBookChanged();
              _load();
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  Future<void> _openCheckout() async {
    final book = _book;
    if (book == null || !book.isAvailable) return;
    HapticFeedback.selectionClick();
    final ordered = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          repository: widget.repository,
          profile: widget.profile,
          book: book,
          onOrderCompleted: () {
            widget.onBookChanged();
            _load();
          },
        ),
      ),
    );
    if (ordered == true && mounted) {
      await _load();
    }
  }

  Future<void> _changeStatus(BookStatus status) async {
    final book = _book;
    if (book == null) return;
    try {
      await widget.repository.updateBookStatus(book.id, status);
      widget.onBookChanged();
      await _load();
      if (!mounted) return;
      if (status == BookStatus.terjual || status == BookStatus.selesai) {
        await showBookCompletedBottomSheet(
          context: context,
          book: book,
          newStatus: status,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status diperbarui menjadi ${status.label}.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  Future<void> _openStatusSheet(BookItem book) async {
    final chosen = await showBookStatusSheet(
      context: context,
      currentStatus: book.status,
      isDonation: book.isDonation,
      subtitle: book.judul,
    );
    if (chosen != null && chosen != book.status) {
      await _changeStatus(chosen);
    }
  }

  Future<void> _deleteBook(BookItem book) async {
    final ok = await showConfirmBottomSheet(
      context: context,
      title: 'Hapus Buku?',
      message:
          'Buku "${book.judul}" akan dihapus permanen dari katalog MyITSBook.',
      confirmLabel: 'Hapus Buku',
      destructive: true,
    );
    if (!ok) return;
    try {
      await widget.repository.deleteBook(book.id);
      widget.onBookChanged();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Buku berhasil dihapus.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  String _maskPhone(String phone) {
    final clean = phone.trim();
    if (clean.length <= 7) return clean;
    return '${clean.substring(0, 4)} •••• ${clean.substring(clean.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final book = _book;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null || book == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Buku')),
        body: ErrorRetryView(
          message: _error ?? 'Buku tidak ditemukan.',
          onRetry: _load,
        ),
      );
    }

    final isOwner = book.sellerId == widget.profile.id;
    final sellerName = _seller?.nama ?? book.namaPenjual;
    final sellerRating = _seller?.ratingRata2 ?? 0.0;
    final sellerDept = _seller?.jurusan ?? 'Mahasiswa ITS';

    Widget coverWidget = BookCoverImage(
      fotoUrl: book.fotoUrl,
      title: book.judul,
    );
    if (widget.heroTag != null) {
      coverWidget = Hero(tag: widget.heroTag!, child: coverWidget);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: RefreshIndicator(
        edgeOffset: topPad + 60,
        onRefresh: _load,
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth == 0) {
              final next = notification.metrics.pixels > 224;
              if (next != _collapsed.value) _collapsed.value = next;
            }
            return false;
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              ValueListenableBuilder<bool>(
                valueListenable: _collapsed,
                builder: (context, collapsed, _) {
                  return SliverAppBar(
                    pinned: true,
                    stretch: true,
                    automaticallyImplyLeading: false,
                    expandedHeight: 310,
                    toolbarHeight: 60,
                    leadingWidth: 68,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    surfaceTintColor: Colors.transparent,
                    backgroundColor: scheme.surface,
                    systemOverlayStyle: collapsed
                        ? (isDark
                              ? SystemUiOverlayStyle.light
                              : SystemUiOverlayStyle.dark)
                        : SystemUiOverlayStyle.light,
                    leading: Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Center(
                        child: _FrostedSquareButton(
                          tooltip: 'Kembali',
                          icon: Icons.chevron_left_rounded,
                          collapsed: collapsed,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                    title: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: collapsed
                          ? Text(
                              book.judul,
                              key: const ValueKey('detail-collapsed-title'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('detail-expanded-title'),
                            ),
                    ),
                    actions: [
                      if (isOwner) ...[
                        Center(
                          child: _FrostedSquareButton(
                            tooltip: 'Hapus buku',
                            icon: Icons.delete_outline_rounded,
                            iconColor: scheme.error,
                            collapsed: collapsed,
                            onTap: () => _deleteBook(book),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Center(
                        child: _FrostedSquareButton(
                          tooltip: _saved
                              ? 'Hapus dari Wishlist'
                              : 'Simpan ke Wishlist',
                          icon: _saved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          iconColor: _saved ? const Color(0xFFDC2626) : null,
                          scalePop: _saved,
                          collapsed: collapsed,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() => _saved = !_saved);
                            widget.onToggleWishlist();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: AnimatedOpacity(
                        opacity: collapsed ? 1 : 0,
                        duration: const Duration(milliseconds: 160),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: semantic.border,
                        ),
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      collapseMode: CollapseMode.parallax,
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          coverWidget,
                          // Scrim atas agar status bar & tombol melayang selalu kontras
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: topPad + 88,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.54),
                                      Colors.black.withValues(alpha: 0.22),
                                      Colors.transparent,
                                    ],
                                    stops: const [0.0, 0.52, 1.0],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 16,
                            bottom: 30,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.58),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.photo_camera_outlined,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    '1 / 1',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: -1,
                            child: Container(
                              height: 23,
                              decoration: BoxDecoration(
                                color: scheme.surface,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tag pills
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _TagChip(
                            label: book.kategori,
                            bg: semantic.silverFrost,
                            fg: semantic.silverBlue,
                          ),
                          _TagChip(
                            label: book.kondisi,
                            bg: semantic.silverFrost,
                            fg: semantic.silverBlue,
                          ),
                          _TagChip(
                            label: book.isDonation ? 'DONASI' : 'DIJUAL',
                            bg: book.isDonation
                                ? semantic.donationContainer
                                : semantic.silverFrost,
                            fg: book.isDonation
                                ? semantic.donation
                                : semantic.navy,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Book Title
                      Text(
                        book.judul,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),

                      // Price + Status indicator
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              book.isDonation
                                  ? 'Gratis'
                                  : formatRupiah(book.harga),
                              style: AppTheme.priceStyle(
                                context,
                                fontSize: 22,
                                isDonation: book.isDonation,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7.5,
                                height: 7.5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: book.isAvailable
                                      ? semantic.donation
                                      : semantic.warning,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                book.status.label,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: book.isAvailable
                                          ? semantic.donation
                                          : semantic.warning,
                                    ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      Divider(height: 30, color: semantic.border),

                      // Tentang buku
                      ScrollFadeIn(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tentang buku',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              book.deskripsi,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: semantic.textMuted,
                                    height: 1.56,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 2x2 Spec Grid matching reference UI
                      ScrollFadeIn(
                        delay: const Duration(milliseconds: 60),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _SpecBox(
                                    icon: Icons.menu_book_outlined,
                                    label: 'Jenis buku',
                                    value: book.kategori,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _SpecBox(
                                    icon: Icons.check_rounded,
                                    label: 'Kondisi',
                                    value: book.kondisi,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _SpecBox(
                                    icon: Icons.location_on_outlined,
                                    label: 'Lokasi',
                                    value: book.lokasi,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _SpecBox(
                                    icon: Icons.schedule_rounded,
                                    label: 'Diperbarui',
                                    value: formatRelativeTime(book.createdAt),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Pemilik buku (clickable to view reviews Bottom Sheet!)
                      ScrollFadeIn(
                        delay: const Duration(milliseconds: 110),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book.isDonation ? 'Donatur buku' : 'Pemilik buku',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            Material(
                              color: scheme.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(color: semantic.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => showSellerReviewsListSheet(
                                  context: context,
                                  repository: widget.repository,
                                  sellerId: book.sellerId,
                                  sellerName: sellerName,
                                  averageRating: sellerRating,
                                  department: sellerDept,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 46,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: semantic.silverFrost,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          sellerName.isNotEmpty
                                              ? sellerName[0].toUpperCase()
                                              : 'M',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge
                                              ?.copyWith(color: semantic.navy),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    sellerName,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleSmall,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.verified_rounded,
                                                  size: 15,
                                                  color: semantic.silverBlue,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.star_rounded,
                                                  size: 14.5,
                                                  color: Color(0xFFEAB308),
                                                ),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    _sellerReviewCount > 0
                                                        ? '${sellerRating.toStringAsFixed(1)} · $_sellerReviewCount ulasan'
                                                        : '${sellerRating.toStringAsFixed(1)} · $sellerDept',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: semantic
                                                              .textMuted,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: semantic.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: semantic.subtleSurface,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.phone_outlined,
                                    size: 19,
                                    color: semantic.silverBlue,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      !book.isAvailable
                                          ? 'Disembunyikan (buku tidak tersedia)'
                                          : (_revealPhone
                                                ? book.kontakWa
                                                : _maskPhone(book.kontakWa)),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                  ),
                                  if (book.isAvailable)
                                    TextButton(
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        setState(
                                          () => _revealPhone = !_revealPhone,
                                        );
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: semantic.silverBlue,
                                        minimumSize: const Size(48, 36),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      child: Text(
                                        _revealPhone
                                            ? 'Sembunyikan'
                                            : 'Lihat nomor',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: semantic.border)),
          ),
          child: isOwner
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final changed = await Navigator.of(context)
                              .push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => BookFormScreen(
                                    repository: widget.repository,
                                    profile: widget.profile,
                                    initialType: book.jenisListing,
                                    editingBook: book,
                                  ),
                                ),
                              );
                          if (changed == true) {
                            widget.onBookChanged();
                            _load();
                          }
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: () => _openStatusSheet(book),
                        icon: const Icon(Icons.sync_alt_rounded, size: 18),
                        label: const Text('Ubah Status'),
                      ),
                    ),
                  ],
                )
              : !book.isAvailable
              ? FilledButton(
                  onPressed: null,
                  child: Text('Tidak Tersedia (${book.status.label})'),
                )
              : Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openingChat ? null : _openChat,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 18,
                        ),
                        label: const Text(
                          'Chat Penjual',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _openingChat ? null : _openCheckout,
                        style: book.isDonation
                            ? FilledButton.styleFrom(
                                backgroundColor: semantic.donation,
                                foregroundColor: semantic.onDonation,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              )
                            : FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                        child: Text(
                          book.isDonation ? 'Ambil Donasi' : 'Beli Buku',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _FrostedSquareButton extends StatelessWidget {
  const _FrostedSquareButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconColor,
    this.scalePop = false,
    this.collapsed = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;
  final bool scalePop;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final button = IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: collapsed
            ? scheme.surface
            : scheme.surface.withValues(alpha: 0.88),
        minimumSize: const Size(44, 44),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(
            color: collapsed
                ? semantic.border
                : Colors.white.withValues(alpha: isDark ? 0.16 : 0.65),
          ),
        ),
      ),
      icon: AnimatedScale(
        scale: scalePop ? 1.12 : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: Icon(icon, color: iconColor ?? semantic.navy),
      ),
    );

    if (collapsed) return button;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: button,
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

class _SpecBox extends StatelessWidget {
  const _SpecBox({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: semantic.subtleSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: semantic.silverBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: semantic.textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontSize: 13, color: scheme.onSurface),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
