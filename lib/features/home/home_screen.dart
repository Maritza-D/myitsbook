import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/error_mapper.dart';
import 'package:myitsbook/core/utils/formatters.dart';
import 'package:myitsbook/core/widgets/app_bottom_sheet.dart';
import 'package:myitsbook/core/widgets/app_logo.dart';
import 'package:myitsbook/core/widgets/book_card.dart';
import 'package:myitsbook/core/widgets/scroll_fade_in.dart';
import 'package:myitsbook/core/widgets/state_views.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';
import 'package:myitsbook/features/books/book_detail_screen.dart';
import 'package:myitsbook/features/notifications/notifications_screen.dart';
import 'package:myitsbook/features/profile/wishlist_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.profile,
    required this.refreshTick,
    required this.wishlistIds,
    required this.unreadNotifCount,
    required this.onToggleWishlist,
    required this.onSearchSubmit,
    required this.onCategoryTap,
    required this.onFilterApplied,
    required this.onDonateNowTap,
    required this.onDataMutated,
  });

  final AppRepository repository;
  final UserProfile profile;
  final int refreshTick;
  final Set<String> wishlistIds;
  final int unreadNotifCount;
  final ValueChanged<String> onToggleWishlist;
  final ValueChanged<String> onSearchSubmit;
  final ValueChanged<String> onCategoryTap;
  final ValueChanged<FilterSheetResult> onFilterApplied;
  final VoidCallback onDonateNowTap;
  final VoidCallback onDataMutated;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchCtrl = TextEditingController();
  final _scrolled = ValueNotifier<bool>(false);
  ListingType? _tabFilter;
  List<BookItem> _books = [];
  List<BookItem> _spotlight = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _load(silent: _books.isNotEmpty);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final fetched = await widget.repository.fetchBooks(
        BookFilter(jenisListing: _tabFilter, pageSize: 12),
      );
      if (!mounted) return;
      setState(() {
        _books = fetched;
        if (_tabFilter == null) {
          _spotlight = fetched.where((b) => b.isAvailable).take(4).toList();
        }
        _error = null;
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

  Future<void> _openFilterSheet() async {
    HapticFeedback.selectionClick();
    final result = await showBookFilterSheet(
      context: context,
      initialJenis: _tabFilter,
    );
    if (result != null) {
      widget.onFilterApplied(result);
    }
  }

  Future<void> _openDetail(BookItem book, {String heroPrefix = 'home'}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BookDetailScreen(
          repository: widget.repository,
          profile: widget.profile,
          bookId: book.id,
          initialBook: book,
          heroTag: '$heroPrefix-cover-${book.id}',
          isWishlisted: widget.wishlistIds.contains(book.id),
          onToggleWishlist: () => widget.onToggleWishlist(book.id),
          onBookChanged: widget.onDataMutated,
        ),
      ),
    );
    if (mounted) _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 1.4);

    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: RefreshIndicator(
        edgeOffset: topPad + 62,
        onRefresh: () => _load(silent: true),
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth == 0) {
              final next = notification.metrics.pixels > 8;
              if (next != _scrolled.value) _scrolled.value = next;
            }
            return false;
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              ValueListenableBuilder<bool>(
                valueListenable: _scrolled,
                builder: (context, scrolled, _) {
                  return SliverAppBar(
                    pinned: true,
                    automaticallyImplyLeading: false,
                    toolbarHeight: 62,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    surfaceTintColor: Colors.transparent,
                    backgroundColor: scrolled
                        ? scheme.surface
                        : Theme.of(context).scaffoldBackgroundColor,
                    systemOverlayStyle: isDark
                        ? SystemUiOverlayStyle.light
                        : SystemUiOverlayStyle.dark,
                    titleSpacing: 18,
                    title: const AppHorizontalLogo(height: 30),
                    actions: [
                      Center(
                        child: _HeaderActionButton(
                          tooltip: 'Wishlist',
                          icon: Icons.favorite_border_rounded,
                          badgeCount: widget.wishlistIds.length,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => WishlistScreen(
                                repository: widget.repository,
                                profile: widget.profile,
                                wishlistIds: widget.wishlistIds,
                                onToggleWishlist: widget.onToggleWishlist,
                                onDataMutated: widget.onDataMutated,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Center(
                        child: _HeaderActionButton(
                          tooltip: 'Notifikasi',
                          icon: Icons.notifications_none_rounded,
                          badgeCount: widget.unreadNotifCount,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => NotificationsScreen(
                                repository: widget.repository,
                                profile: widget.profile,
                                wishlistIds: widget.wishlistIds,
                                onToggleWishlist: widget.onToggleWishlist,
                                onDataMutated: widget.onDataMutated,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                    ],
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: AnimatedOpacity(
                        opacity: scrolled ? 1 : 0,
                        duration: const Duration(milliseconds: 160),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: semantic.border,
                        ),
                      ),
                    ),
                  );
                },
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                sliver: SliverList.list(
                  children: [
                    Text(
                      'Selamat datang, ${widget.profile.firstName}',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: semantic.textMuted),
                    ),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        style: Theme.of(context).textTheme.displaySmall,
                        children: [
                          const TextSpan(text: 'Temukan buku '),
                          TextSpan(
                            text: 'pilihan Anda.',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: semantic.silverBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: semantic.border),
                        boxShadow: AppTheme.cardShadow(context, alpha: 0.055),
                      ),
                      padding: const EdgeInsets.fromLTRB(4, 3, 5, 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (value) {
                                widget.onSearchSubmit(value);
                                _searchCtrl.clear();
                              },
                              decoration: const InputDecoration(
                                hintText:
                                    'Cari judul buku, kamus, atau novel...',
                                prefixIcon: Icon(Icons.search_rounded),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Filter & Urutkan',
                            onPressed: _openFilterSheet,
                            style: IconButton.styleFrom(
                              backgroundColor: isDark
                                  ? scheme.primary
                                  : semantic.navy,
                              foregroundColor: scheme.onPrimary,
                              minimumSize: const Size(48, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            icon: const Icon(Icons.tune_rounded, size: 20),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    ScrollFadeIn(
                      delay: const Duration(milliseconds: 40),
                      child: _DonationHeroBanner(
                        onTap: widget.onDonateNowTap,
                        semantic: semantic,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ScrollFadeIn(
                      delay: const Duration(milliseconds: 70),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Kategori Buku',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              TextButton(
                                onPressed: () => widget.onSearchSubmit(''),
                                style: TextButton.styleFrom(
                                  foregroundColor: semantic.silverBlue,
                                ),
                                child: const Text('Lihat Semua'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              for (
                                var i = 0;
                                i < kBookCategories.length;
                                i++
                              ) ...[
                                Expanded(
                                  child: _CategoryTile(
                                    category: kBookCategories[i],
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.onCategoryTap(kBookCategories[i]);
                                    },
                                  ),
                                ),
                                if (i < kBookCategories.length - 1)
                                  const SizedBox(width: 10),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_tabFilter == null && _spotlight.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      ScrollFadeIn(
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Listing Terbaru',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                Text(
                                  '${_spotlight.length} tersedia',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(color: semantic.silverBlue),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 124 * textScale,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                clipBehavior: Clip.none,
                                itemCount: _spotlight.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (_, idx) {
                                  final book = _spotlight[idx];
                                  return _SpotlightBookCard(
                                    book: book,
                                    onTap: () =>
                                        _openDetail(book, heroPrefix: 'spot'),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ScrollFadeIn(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Rekomendasi Buku',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Filter & Urutkan',
                                onPressed: _openFilterSheet,
                                style: IconButton.styleFrom(
                                  backgroundColor: scheme.surface,
                                  side: BorderSide(color: semantic.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: Icon(
                                  Icons.swap_vert_rounded,
                                  color: semantic.navy,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          AppSegmentedControl<ListingType?>(
                            selected: _tabFilter,
                            options: const [
                              AppSegmentOption(value: null, label: 'Semua'),
                              AppSegmentOption(
                                value: ListingType.jual,
                                label: 'Dijual',
                              ),
                              AppSegmentOption(
                                value: ListingType.donasi,
                                label: 'Donasi',
                              ),
                            ],
                            onChanged: (val) {
                              setState(() => _tabFilter = val);
                              _load();
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
              if (_loading)
                const SliverPadding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 28),
                  sliver: SliverToBoxAdapter(
                    child: BookGridSkeleton(itemCount: 4),
                  ),
                )
              else if (_error != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                  sliver: SliverToBoxAdapter(
                    child: ErrorRetryView(message: _error!, onRetry: _load),
                  ),
                )
              else if (_books.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                  sliver: SliverToBoxAdapter(
                    child: EmptyStateView(
                      icon: Icons.menu_book_outlined,
                      title: 'Belum ada buku tersedia',
                      subtitle: 'Silakan pilih kategori penawaran lain atau tambahkan buku Anda.',
                      actionLabel: 'Tampilkan Semua',
                      onAction: () {
                        setState(() => _tabFilter = null);
                        _load();
                      },
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                  sliver: SliverGrid.builder(
                    itemCount: _books.length,
                    gridDelegate: bookGridDelegate(context),
                    itemBuilder: (_, index) {
                      final book = _books[index];
                      return ScrollFadeIn(
                        key: ValueKey('home-${book.id}'),
                        delay: Duration(milliseconds: (index % 2) * 75),
                        child: BookCard(
                          book: book,
                          heroPrefix: 'home',
                          isWishlisted: widget.wishlistIds.contains(book.id),
                          onTap: () => _openDetail(book, heroPrefix: 'home'),
                          onToggleWishlist: () =>
                              widget.onToggleWishlist(book.id),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpotlightBookCard extends StatelessWidget {
  const _SpotlightBookCard({required this.book, required this.onTap});

  final BookItem book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: 256,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: semantic.border),
        boxShadow: AppTheme.cardShadow(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  height: double.infinity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Hero(
                      tag: 'spot-cover-${book.id}',
                      child: BookCoverImage(
                        fotoUrl: book.fotoUrl,
                        title: book.judul,
                        category: book.kategori,
                        compact: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: book.isDonation
                              ? semantic.donationContainer
                              : semantic.silverFrost,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          book.isDonation ? 'Donasi' : book.kondisi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: book.isDonation
                                    ? semantic.donation
                                    : semantic.silverBlue,
                              ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        book.judul,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              book.isDonation
                                  ? 'Gratis'
                                  : formatRupiah(book.harga),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.priceStyle(
                                context,
                                fontSize: 14,
                                isDonation: book.isDonation,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 12,
                            color: semantic.textMuted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surface,
        side: BorderSide(color: semantic.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: Badge(
        isLabelVisible: badgeCount > 0,
        backgroundColor: semantic.silverBlue,
        label: Text('$badgeCount'),
        child: Icon(icon, color: semantic.navy, size: 22),
      ),
    );
  }
}

class _DonationHeroBanner extends StatelessWidget {
  const _DonationHeroBanner({required this.onTap, required this.semantic});

  final VoidCallback onTap;
  final AppSemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: semantic.heroGradient,
          stops: const [0.0, 0.55, 1.0],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: semantic.silverGlow.withValues(alpha: 0.24),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF07162E).withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -28,
            child: IgnorePointer(
              child: Container(
                width: 164,
                height: 164,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF8AB8E8).withValues(alpha: 0.28),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -12,
            bottom: -18,
            child: IgnorePointer(
              child: Transform.rotate(
                angle: -0.17,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _HeroBookSpine(
                      width: 34,
                      height: 92,
                      color: const Color(0xFFE8F1FB),
                      bandColor: const Color(0xFF9AC3EE),
                    ),
                    const SizedBox(width: 6),
                    _HeroBookSpine(
                      width: 38,
                      height: 114,
                      color: const Color(0xFF8AB8E8),
                      bandColor: Colors.white.withValues(alpha: 0.45),
                    ),
                    const SizedBox(width: 6),
                    _HeroBookSpine(
                      width: 34,
                      height: 82,
                      color: const Color(0xFFF3B85A),
                      bandColor: Colors.white.withValues(alpha: 0.4),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              MediaQuery.sizeOf(context).width < 380 ? 96 : 124,
              20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Satu buku, sejuta cerita.',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  'Donasikan buku kuliah layak pakai Anda untuk sivitas akademika ITS.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: const Color(0xFFD6E6F9)),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0B2245),
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: const StadiumBorder(),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                  label: const Text(
                    'Mulai Donasi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBookSpine extends StatelessWidget {
  const _HeroBookSpine({
    required this.width,
    required this.height,
    required this.color,
    required this.bandColor,
  });

  final double width;
  final double height;
  final Color color;
  final Color bandColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(-2, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 14),
          Container(height: 4, color: bandColor),
          const SizedBox(height: 4),
          Container(height: 2, color: bandColor.withValues(alpha: 0.6)),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});

  final String category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = _styleFor(category, isDark);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: style.bg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: style.fg.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
              child: Icon(style.icon, color: style.fg, size: 24),
            ),
            const SizedBox(height: 7),
            Text(
              category == 'Buku Kuliah' ? 'Buku' : category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: semantic.navy),
            ),
          ],
        ),
      ),
    );
  }

  ({IconData icon, Color bg, Color fg}) _styleFor(String cat, bool isDark) {
    switch (cat) {
      case 'Buku Kuliah':
        return (
          icon: Icons.school_outlined,
          bg: isDark ? const Color(0xFF15294A) : const Color(0xFFEAF2FC),
          fg: isDark ? const Color(0xFF8AB8E8) : const Color(0xFF0B2245),
        );
      case 'Kamus':
        return (
          icon: Icons.translate_rounded,
          bg: isDark ? const Color(0xFF132D3F) : const Color(0xFFE7F3F8),
          fg: isDark ? const Color(0xFF7CC4E0) : const Color(0xFF1C5C7D),
        );
      case 'Novel':
        return (
          icon: Icons.auto_stories_outlined,
          bg: isDark ? const Color(0xFF1A2546) : const Color(0xFFEDF0FA),
          fg: isDark ? const Color(0xFFA2B6EC) : const Color(0xFF364B8A),
        );
      default:
        return (
          icon: Icons.collections_bookmark_outlined,
          bg: isDark ? const Color(0xFF132E27) : const Color(0xFFE7F5EF),
          fg: isDark ? const Color(0xFF6ED3A5) : const Color(0xFF1B6B4A),
        );
    }
  }
}
