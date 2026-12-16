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
import 'package:myitsbook/features/books/book_detail_screen.dart';
import 'package:myitsbook/features/books/book_form_screen.dart';
import 'package:myitsbook/features/chat/chat_room_screen.dart';

class AktivitasScreen extends StatefulWidget {
  const AktivitasScreen({
    super.key,
    required this.repository,
    required this.profile,
    required this.wishlistIds,
    required this.onToggleWishlist,
    required this.onDataMutated,
    this.initialTabIndex = 0,
  });

  final AppRepository repository;
  final UserProfile profile;
  final Set<String> wishlistIds;
  final ValueChanged<String> onToggleWishlist;
  final VoidCallback onDataMutated;
  final int initialTabIndex;

  @override
  State<AktivitasScreen> createState() => _AktivitasScreenState();
}

class _AktivitasScreenState extends State<AktivitasScreen> {
  static const _tabs = ['Dijual', 'Donasi', 'Dibeli', 'Pengajuan'];

  late int _tabIndex;
  bool _onlyCompleted = false;
  bool _loading = true;
  String? _error;
  String? _busyOrderId;

  List<BookItem> _myBooks = [];
  List<HistoryItem> _history = [];
  Set<String> _reviewedBookIds = {};

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTabIndex.clamp(0, _tabs.length - 1);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.repository.fetchMyBooks(),
        widget.repository.fetchHistory(),
        widget.repository.fetchMyReviewedBookIds(),
      ]);
      if (!mounted) return;
      setState(() {
        _myBooks = results[0] as List<BookItem>;
        _history = results[1] as List<HistoryItem>;
        _reviewedBookIds = results[2] as Set<String>;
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

  List<BookItem> _listingBooks(ListingType type) {
    final list = _myBooks.where((b) => b.jenisListing == type).toList();
    if (!_onlyCompleted) return list;
    return list
        .where(
          (b) =>
              b.status == BookStatus.terjual || b.status == BookStatus.selesai,
        )
        .toList();
  }

  List<HistoryItem> get _boughtItems {
    final list = _history.where((h) => !h.isIncoming).toList();
    if (!_onlyCompleted) return list;
    return list.where((h) => h.status == 'selesai').toList();
  }

  List<HistoryItem> get _incomingItems {
    final list = _history.where((h) => h.isIncoming).toList();
    if (!_onlyCompleted) return list;
    return list
        .where((h) => h.status == 'selesai' || h.status == 'dibatalkan')
        .toList();
  }

  ({
    int first,
    String firstLabel,
    int second,
    String secondLabel,
    int third,
    String thirdLabel,
  })
  get _summaryStats {
    if (_tabIndex == 0 || _tabIndex == 1) {
      final type = _tabIndex == 0 ? ListingType.jual : ListingType.donasi;
      final all = _myBooks.where((b) => b.jenisListing == type).toList();
      final tersedia = all.where((b) => b.status == BookStatus.tersedia).length;
      final proses = all
          .where((b) => b.status == BookStatus.dalamProses)
          .length;
      final selesai = all
          .where(
            (b) =>
                b.status == BookStatus.terjual ||
                b.status == BookStatus.selesai,
          )
          .length;
      return (
        first: tersedia,
        firstLabel: 'Tersedia',
        second: proses,
        secondLabel: 'Dalam proses',
        third: selesai,
        thirdLabel: 'Selesai',
      );
    }

    final list = _tabIndex == 2
        ? _history.where((h) => !h.isIncoming).toList()
        : _history.where((h) => h.isIncoming).toList();
    final proses = list.where((h) => h.status == 'dalam_proses').length;
    final selesai = list.where((h) => h.status == 'selesai').length;
    final batal = list.where((h) => h.status == 'dibatalkan').length;
    return (
      first: proses,
      firstLabel: 'Dalam proses',
      second: selesai,
      secondLabel: 'Selesai',
      third: batal,
      thirdLabel: 'Dibatalkan',
    );
  }

  Future<void> _openBookDetail(String bookId, {BookItem? initialBook}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BookDetailScreen(
          repository: widget.repository,
          profile: widget.profile,
          bookId: bookId,
          initialBook: initialBook,
          isWishlisted: widget.wishlistIds.contains(bookId),
          onToggleWishlist: () => widget.onToggleWishlist(bookId),
          onBookChanged: () {
            widget.onDataMutated();
            _load();
          },
        ),
      ),
    );
  }

  Future<void> _editBook(BookItem book) async {
    final changed = await Navigator.of(context).push<bool>(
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
      widget.onDataMutated();
      _load();
    }
  }

  Future<void> _changeBookStatus(BookItem book) async {
    final chosen = await showBookStatusSheet(
      context: context,
      currentStatus: book.status,
      isDonation: book.isDonation,
      subtitle: book.judul,
    );
    if (chosen == null || chosen == book.status) return;
    try {
      await widget.repository.updateBookStatus(book.id, chosen);
      widget.onDataMutated();
      await _load();
      if (!mounted) return;
      if (chosen == BookStatus.terjual || chosen == BookStatus.selesai) {
        await showBookCompletedBottomSheet(
          context: context,
          book: book,
          newStatus: chosen,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status diperbarui menjadi ${chosen.label}.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  Future<void> _deleteBook(BookItem book) async {
    final ok = await showConfirmBottomSheet(
      context: context,
      title: 'Hapus Buku?',
      message:
          'Buku "${book.judul}" akan dihapus permanen dari katalog MyITSBook.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    try {
      await widget.repository.deleteBook(book.id);
      widget.onDataMutated();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Buku berhasil dihapus.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  Future<void> _openOrderChat(HistoryItem item) async {
    try {
      ConversationSummary? conv;
      if (item.conversationId != null && item.conversationId!.isNotEmpty) {
        conv = await widget.repository.fetchConversationById(
          item.conversationId!,
        );
      }
      if (conv == null) {
        final book = await widget.repository.fetchBookById(item.bookId);
        if (book != null && book.sellerId != widget.profile.id) {
          conv = await widget.repository.getOrCreateConversation(book);
        }
      }
      if (!mounted) return;
      if (conv == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ruang percakapan tidak ditemukan.')),
        );
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            repository: widget.repository,
            profile: widget.profile,
            conversation: conv!,
            onBookStatusUpdated: () {
              widget.onDataMutated();
              _load();
            },
          ),
        ),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  Future<void> _rateOrder(HistoryItem item) async {
    String? convId = item.conversationId;
    if (convId == null || convId.isEmpty) {
      final book = await widget.repository.fetchBookById(item.bookId);
      if (book != null && book.sellerId != widget.profile.id) {
        final conv = await widget.repository.getOrCreateConversation(book);
        convId = conv.id;
      }
    }
    if (!mounted) return;
    if (convId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Percakapan tidak ditemukan untuk memberi ulasan.'),
        ),
      );
      return;
    }
    final saved = await showSellerReviewSheet(
      context: context,
      repository: widget.repository,
      conversationId: convId,
      sellerName: item.otherUserName,
      bookTitle: item.bookTitle,
    );
    if (saved && mounted) {
      widget.onDataMutated();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terima kasih! Ulasan Anda tersimpan.')),
      );
    }
  }

  Future<void> _updateIncomingOrder(HistoryItem item, String status) async {
    final isComplete = status == 'selesai';
    final ok = await showConfirmBottomSheet(
      context: context,
      title: isComplete ? 'Selesaikan Pesanan?' : 'Batalkan Pesanan?',
      message: isComplete
          ? 'Buku "${item.bookTitle}" akan ditandai selesai/terjual dan pembeli dapat memberi rating.'
          : 'Pengajuan untuk "${item.bookTitle}" akan dibatalkan dan buku kembali tersedia di katalog.',
      confirmLabel: isComplete ? 'Selesaikan' : 'Batalkan',
      destructive: !isComplete,
    );
    if (!ok) return;

    setState(() => _busyOrderId = item.id);
    try {
      await widget.repository.updateSellerOrderStatus(
        orderId: item.id,
        type: item.type,
        status: status,
      );
      widget.onDataMutated();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isComplete
                ? 'Pesanan selesai! Pembeli telah diberi notifikasi untuk memberi rating.'
                : 'Pengajuan dibatalkan. Buku kembali tersedia.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stats = _summaryStats;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Material(
              color: scheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: semantic.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).pop(),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 24,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          'Aktivitas Saya',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        actions: [
          if (_tabIndex == 0 || _tabIndex == 1)
            IconButton(
              tooltip: 'Tambah buku',
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => BookFormScreen(
                      repository: widget.repository,
                      profile: widget.profile,
                      initialType: _tabIndex == 0
                          ? ListingType.jual
                          : ListingType.donasi,
                    ),
                  ),
                );
                if (created == true) {
                  widget.onDataMutated();
                  _load();
                }
              },
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          // 4 Underline Tabs matching reference UI
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: semantic.border)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _tabIndex = i;
                          _onlyCompleted = false;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _tabIndex == i
                                  ? semantic.silverBlue
                                  : Colors.transparent,
                              width: 2.4,
                            ),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _tabs[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                fontSize: 13,
                                fontWeight: _tabIndex == i
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _tabIndex == i
                                    ? scheme.primary
                                    : semantic.textMuted,
                              ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Summary pill bar (3 status counters with dots)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              decoration: BoxDecoration(
                color: semantic.subtleSurface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  _SummaryCounter(
                    count: stats.first,
                    label: stats.firstLabel,
                    dotColor: _tabIndex <= 1
                        ? semantic.donation
                        : semantic.warning,
                  ),
                  _SummaryCounter(
                    count: stats.second,
                    label: stats.secondLabel,
                    dotColor: _tabIndex <= 1
                        ? semantic.warning
                        : semantic.donation,
                  ),
                  _SummaryCounter(
                    count: stats.third,
                    label: stats.thirdLabel,
                    dotColor: semantic.silverBlue,
                  ),
                ],
              ),
            ),
          ),

          // Section header + Riwayat toggle
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 6),
            child: Row(
              children: [
                Text(
                  _tabIndex <= 1
                      ? 'Daftar Buku'
                      : (_tabIndex == 2 ? 'Buku Dibeli' : 'Pengajuan Masuk'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _onlyCompleted = !_onlyCompleted);
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: semantic.silverBlue,
                  ),
                  child: Text(_onlyCompleted ? 'Semua' : 'Riwayat'),
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorRetryView(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _buildTabList(context, semantic, scheme),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabList(
    BuildContext context,
    AppSemanticColors semantic,
    ColorScheme scheme,
  ) {
    if (_tabIndex == 0 || _tabIndex == 1) {
      final type = _tabIndex == 0 ? ListingType.jual : ListingType.donasi;
      final books = _listingBooks(type);
      if (books.isEmpty) {
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            EmptyStateView(
              icon: Icons.library_books_outlined,
              title: _onlyCompleted
                  ? 'Belum ada riwayat selesai'
                  : (type == ListingType.jual
                        ? 'Belum ada buku dijual'
                        : 'Belum ada buku donasi'),
              subtitle: _onlyCompleted
                  ? 'Buku yang berstatus Terjual atau Selesai akan tampil di sini.'
                  : 'Tambahkan buku kuliah Anda agar bermanfaat bagi mahasiswa ITS lainnya.',
              actionLabel: _onlyCompleted
                  ? null
                  : (type == ListingType.jual
                        ? 'Jual Buku Sekarang'
                        : 'Donasikan Buku'),
              onAction: _onlyCompleted
                  ? null
                  : () async {
                      final created = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => BookFormScreen(
                            repository: widget.repository,
                            profile: widget.profile,
                            initialType: type,
                          ),
                        ),
                      );
                      if (created == true) {
                        widget.onDataMutated();
                        _load();
                      }
                    },
            ),
          ],
        );
      }

      return ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        itemCount: books.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, idx) {
          final book = books[idx];
          return ScrollFadeIn(
            key: ValueKey('act-book-${book.id}'),
            delay: Duration(milliseconds: (idx * 55).clamp(0, 180)),
            child: _MyListingCard(
              book: book,
              onDetail: () => _openBookDetail(book.id, initialBook: book),
              onStatusTap: () => _changeBookStatus(book),
              onEdit: () => _editBook(book),
              onDelete: () => _deleteBook(book),
            ),
          );
        },
      );
    }

    final items = _tabIndex == 2 ? _boughtItems : _incomingItems;
    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          EmptyStateView(
            icon: _tabIndex == 2
                ? Icons.shopping_bag_outlined
                : Icons.inbox_outlined,
            title: _tabIndex == 2
                ? 'Belum ada buku dibeli'
                : 'Belum ada pengajuan masuk',
            subtitle: _tabIndex == 2
                ? 'Buku yang Anda beli atau ambil donasinya lewat Checkout akan tercatat di sini.'
                : 'Pesanan pembelian atau pengambilan donasi dari mahasiswa lain akan muncul di sini.',
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, idx) {
        final item = items[idx];
        final reviewed = _reviewedBookIds.contains(item.bookId);
        final busy = _busyOrderId == item.id;
        return ScrollFadeIn(
          key: ValueKey('act-order-${item.id}'),
          delay: Duration(milliseconds: (idx * 55).clamp(0, 180)),
          child: _OrderActivityCard(
            item: item,
            alreadyReviewed: reviewed,
            busy: busy,
            onDetail: () => _openBookDetail(item.bookId),
            onChat: () => _openOrderChat(item),
            onRate: () => _rateOrder(item),
            onComplete: () => _updateIncomingOrder(item, 'selesai'),
            onCancel: () => _updateIncomingOrder(item, 'dibatalkan'),
          ),
        );
      },
    );
  }
}

class _SummaryCounter extends StatelessWidget {
  const _SummaryCounter({
    required this.count,
    required this.label,
    required this.dotColor,
  });

  final int count;
  final String label;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.only(top: 3, right: 4),
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              Text(
                '$count',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: semantic.textMuted),
          ),
        ],
      ),
    );
  }
}

class _MyListingCard extends StatelessWidget {
  const _MyListingCard({
    required this.book,
    required this.onDetail,
    required this.onStatusTap,
    required this.onEdit,
    required this.onDelete,
  });

  final BookItem book;
  final VoidCallback onDetail;
  final VoidCallback onStatusTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    final (Color bg, Color fg) = switch (book.status) {
      BookStatus.tersedia => (semantic.donationContainer, semantic.donation),
      BookStatus.dalamProses => (semantic.warningContainer, semantic.warning),
      BookStatus.terjual ||
      BookStatus.selesai => (semantic.subtleSurface, semantic.textMuted),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: semantic.border),
        boxShadow: AppTheme.cardShadow(context),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            height: 96,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: BookCoverImage(fotoUrl: book.fotoUrl, title: book.judul),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onStatusTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      book.status.label.toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: fg,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  book.judul,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  book.isDonation ? 'Donasi' : formatRupiah(book.harga),
                  style: AppTheme.priceStyle(
                    context,
                    fontSize: 14,
                    isDonation: book.isDonation,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MiniActionButton(
                      icon: Icons.visibility_outlined,
                      label: 'Detail',
                      onTap: onDetail,
                    ),
                    _MiniIconSquare(
                      icon: Icons.edit_outlined,
                      tooltip: 'Edit buku',
                      onTap: onEdit,
                    ),
                    _MiniIconSquare(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Hapus buku',
                      color: scheme.error,
                      onTap: onDelete,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderActivityCard extends StatelessWidget {
  const _OrderActivityCard({
    required this.item,
    required this.alreadyReviewed,
    required this.busy,
    required this.onDetail,
    required this.onChat,
    required this.onRate,
    required this.onComplete,
    required this.onCancel,
  });

  final HistoryItem item;
  final bool alreadyReviewed;
  final bool busy;
  final VoidCallback onDetail;
  final VoidCallback onChat;
  final VoidCallback onRate;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDonation = item.type == HistoryType.donation;

    final (String statusLabel, Color bg, Color fg) = switch (item.status) {
      'selesai' => ('SELESAI', semantic.donationContainer, semantic.donation),
      'dibatalkan' => (
        'DIBATALKAN',
        scheme.errorContainer.withValues(alpha: 0.4),
        scheme.error,
      ),
      _ => ('DALAM PROSES', semantic.warningContainer, semantic.warning),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: semantic.border),
        boxShadow: AppTheme.cardShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 72,
                height: 90,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: BookCoverImage(
                    fotoUrl: item.coverUrl,
                    title: item.bookTitle,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                          ),
                        ),
                        if (!isDonation && item.paymentMethod.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: semantic.silverFrost,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              item.paymentMethod,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: semantic.navy,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.bookTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isDonation ? 'Donasi' : formatRupiah(item.price),
                      style: AppTheme.priceStyle(
                        context,
                        fontSize: 14,
                        isDonation: isDonation,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.isIncoming ? "Pembeli" : "Penjual"}: ${item.otherUserName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: semantic.textMuted),
                    ),
                    if (item.handoverLocation.isNotEmpty)
                      Text(
                        item.handoverLocation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: semantic.textMuted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (item.isIncoming && item.status == 'dalam_proses')
            Row(
              children: [
                _MiniIconSquare(
                  icon: Icons.chat_bubble_outline_rounded,
                  tooltip: 'Chat pembeli',
                  onTap: onChat,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                      side: BorderSide(
                        color: scheme.error.withValues(alpha: 0.4),
                      ),
                      minimumSize: const Size(0, 40),
                    ),
                    child: const Text('Batalkan'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: busy ? null : onComplete,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    child: busy
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.onPrimary,
                            ),
                          )
                        : const Text('Selesaikan'),
                  ),
                ),
              ],
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _MiniActionButton(
                  icon: Icons.visibility_outlined,
                  label: 'Detail',
                  onTap: onDetail,
                ),
                _MiniActionButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Chat',
                  onTap: onChat,
                ),
                if (!item.isIncoming && item.status == 'selesai')
                  alreadyReviewed
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.donationContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 15,
                                color: semantic.donation,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Sudah Diulas',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: semantic.donation),
                              ),
                            ],
                          ),
                        )
                      : FilledButton.icon(
                          onPressed: onRate,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.star_rounded, size: 16),
                          label: const Text('Beri Rating'),
                        ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MiniActionButton extends StatelessWidget {
  const _MiniActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: semantic.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: semantic.navy),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniIconSquare extends StatelessWidget {
  const _MiniIconSquare({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: semantic.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 17, color: color ?? semantic.navy),
          ),
        ),
      ),
    );
  }
}
