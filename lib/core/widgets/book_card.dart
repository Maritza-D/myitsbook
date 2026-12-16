import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/formatters.dart';
import 'package:myitsbook/data/models.dart';

/// Responsive book grid delegate that adapts column count for tablets and
/// scales card height gracefully when system font_scale increases.
SliverGridDelegateWithFixedCrossAxisCount bookGridDelegate(
  BuildContext context, {
  double horizontalPadding = 36,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final cols = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
  const spacing = 12.0;
  final tileWidth =
      ((width - horizontalPadding - (spacing * (cols - 1))) / cols).clamp(
        132.0,
        320.0,
      );
  final coverHeight = tileWidth / 1.04;
  final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.6);
  // Pisahkan padding tetap (38px) dan area teks yang ikut skala font.
  final infoHeight = 38.0 + (92.0 * textScale);
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: cols,
    crossAxisSpacing: spacing,
    mainAxisSpacing: spacing,
    mainAxisExtent: coverHeight + infoHeight,
  );
}

class BookCoverImage extends StatelessWidget {
  const BookCoverImage({
    super.key,
    required this.fotoUrl,
    required this.title,
    this.category,
    this.fit = BoxFit.cover,
    this.desaturated = false,
    this.compact = false,
  });

  final String fotoUrl;
  final String title;
  final String? category;
  final BoxFit fit;
  final bool desaturated;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = AppSemanticColors.of(context);

    Widget fallback() => _EditorialBookJacket(
      title: title,
      category: category,
      colors: colors,
      compact: compact,
    );

    Widget child;
    if (fotoUrl.startsWith('http://') || fotoUrl.startsWith('https://')) {
      child = CachedNetworkImage(
        imageUrl: fotoUrl,
        width: double.infinity,
        height: double.infinity,
        fit: fit,
        placeholder: (_, _) => fallback(),
        errorWidget: (_, _, _) => fallback(),
      );
    } else if (fotoUrl.startsWith('file://') ||
        fotoUrl.contains(':\\') ||
        fotoUrl.startsWith('/')) {
      final path = fotoUrl.replaceFirst('file://', '');
      child = Image.file(
        File(path),
        width: double.infinity,
        height: double.infinity,
        fit: fit,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else {
      child = fallback();
    }

    if (!desaturated) return child;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        0.2126,
        0.7152,
        0.0722,
        0,
        0,
        0.2126,
        0.7152,
        0.0722,
        0,
        0,
        0.2126,
        0.7152,
        0.0722,
        0,
        0,
        0,
        0,
        0,
        0.72,
        0,
      ]),
      child: child,
    );
  }
}

class _EditorialBookJacket extends StatelessWidget {
  const _EditorialBookJacket({
    required this.title,
    required this.colors,
    this.category,
    this.compact = false,
  });

  final String title;
  final AppSemanticColors colors;
  final String? category;
  final bool compact;

  ({List<Color> grad, Color accent, IconData icon}) _palette(bool isDark) {
    switch (category) {
      case 'Kamus':
        return (
          grad: isDark
              ? const [Color(0xFF1A2D46), Color(0xFF101D30)]
              : const [Color(0xFFE7EFFA), Color(0xFFD3E2F4)],
          accent: const Color(0xFF3E72AE),
          icon: Icons.translate_rounded,
        );
      case 'Novel':
        return (
          grad: isDark
              ? const [Color(0xFF1E2647), Color(0xFF111831)]
              : const [Color(0xFFECEEF9), Color(0xFFD9E0F4)],
          accent: const Color(0xFF536CB0),
          icon: Icons.auto_stories_outlined,
        );
      case 'Komik':
        return (
          grad: isDark
              ? const [Color(0xFF172D4B), Color(0xFF0E1D34)]
              : const [Color(0xFFE5F0FB), Color(0xFFCEE1F6)],
          accent: const Color(0xFF336EB5),
          icon: Icons.collections_bookmark_outlined,
        );
      default:
        return (
          grad: isDark
              ? const [Color(0xFF15294A), Color(0xFF0B182E)]
              : const [Color(0xFFE8F0FA), Color(0xFFD4E3F5)],
          accent: const Color(0xFF0B2245),
          icon: Icons.menu_book_rounded,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = _palette(isDark);
    final lineTint = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFF0B2245).withValues(alpha: 0.08);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact =
            compact || constraints.maxHeight < 115 || constraints.maxWidth < 95;
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: p.grad,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: isCompact ? 6 : 12,
                top: 0,
                bottom: 0,
                child: Row(
                  children: [
                    Container(width: 1.2, color: lineTint),
                    Container(
                      width: 1,
                      color: Colors.white.withValues(
                        alpha: isDark ? 0.05 : 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Center(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    isCompact ? 10 : 20,
                    isCompact ? 8 : 16,
                    isCompact ? 8 : 14,
                    isCompact ? 8 : 14,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: isCompact ? 30 : 42,
                        height: isCompact ? 30 : 42,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(
                            isCompact ? 9 : 12,
                          ),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : Colors.white,
                          ),
                        ),
                        child: Icon(
                          p.icon,
                          size: isCompact ? 16 : 20,
                          color: isDark ? colors.silverGlow : p.accent,
                        ),
                      ),
                      if (!isCompact && title.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: 24,
                          height: 1.5,
                          color: (isDark ? colors.silverGlow : p.accent)
                              .withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFont,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.86)
                                : const Color(0xFF1A3358),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class BookCard extends StatelessWidget {
  const BookCard({
    super.key,
    required this.book,
    required this.isWishlisted,
    required this.onTap,
    this.onToggleWishlist,
    this.heroPrefix = 'grid',
  });

  final BookItem book;
  final bool isWishlisted;
  final VoidCallback onTap;
  final VoidCallback? onToggleWishlist;
  final String heroPrefix;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final unavailable = !book.isAvailable;

    return Container(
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 1.04,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: '$heroPrefix-cover-${book.id}',
                      child: BookCoverImage(
                        fotoUrl: book.fotoUrl,
                        title: book.judul,
                        category: book.kategori,
                        desaturated: unavailable,
                      ),
                    ),
                    Positioned(
                      top: 9,
                      left: 9,
                      right: onToggleWishlist != null ? 46 : 9,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: _ListingStatusBadge(book: book),
                      ),
                    ),
                    if (onToggleWishlist != null)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: _HeartPillButton(
                          saved: isWishlisted,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            onToggleWishlist!();
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.judul,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.28,
                          color: unavailable
                              ? semantic.textMuted
                              : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        book.isDonation ? 'Gratis' : formatRupiah(book.harga),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.priceStyle(
                          context,
                          fontSize: 15,
                          isDonation: book.isDonation,
                          muted: unavailable,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: semantic.subtleSurface,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                book.kondisi,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 13,
                            color: semantic.silverBlue,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              book.namaPenjual,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(fontWeight: FontWeight.w400),
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _HeartPillButton extends StatelessWidget {
  const _HeartPillButton({required this.saved, required this.onTap});

  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    return IconButton(
      onPressed: onTap,
      tooltip: saved ? 'Hapus dari wishlist' : 'Simpan ke wishlist',
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
      ),
      icon: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.92),
          shape: BoxShape.circle,
          border: Border.all(color: semantic.border.withValues(alpha: 0.7)),
          boxShadow: AppTheme.cardShadow(
            context,
            alpha: 0.09,
            blur: 8,
            offsetY: 2,
          ),
        ),
        child: AnimatedScale(
          scale: saved ? 1.12 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          child: Icon(
            saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: saved ? scheme.error : semantic.navy,
            size: 17,
          ),
        ),
      ),
    );
  }
}

class _ListingStatusBadge extends StatelessWidget {
  const _ListingStatusBadge({required this.book});

  final BookItem book;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    late final Color bg;
    late final Color fg;
    late final String label;

    if (!book.isAvailable) {
      bg = const Color(0xFF334155);
      fg = Colors.white;
      label = book.status.label;
    } else if (book.isDonation) {
      bg = semantic.donation;
      fg = semantic.onDonation;
      label = 'Gratis';
    } else {
      bg = const Color(0xFF0B2245).withValues(alpha: 0.92);
      fg = Colors.white;
      label = 'Dijual';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
