import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/error_mapper.dart';
import 'package:myitsbook/core/utils/formatters.dart';
import 'package:myitsbook/core/widgets/app_bottom_sheet.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';

/// Bottom Sheet untuk memberi rating & ulasan penjual setelah transaksi/donasi selesai.
/// Mengembalikan `true` jika ulasan berhasil disimpan.
Future<bool> showSellerReviewSheet({
  required BuildContext context,
  required AppRepository repository,
  required String conversationId,
  required String sellerName,
  required String bookTitle,
}) async {
  final result = await showAppBottomSheet<bool>(
    context: context,
    builder: (_) => _SellerReviewSheetBody(
      repository: repository,
      conversationId: conversationId,
      sellerName: sellerName,
      bookTitle: bookTitle,
    ),
  );
  return result == true;
}

/// Bottom Sheet daftar ulasan penjual (dibuka dari kartu Pemilik Buku pada Detail Buku).
Future<void> showSellerReviewsListSheet({
  required BuildContext context,
  required AppRepository repository,
  required String sellerId,
  required String sellerName,
  required double averageRating,
  required String department,
}) {
  return showAppBottomSheet<void>(
    context: context,
    builder: (_) => _SellerReviewsListBody(
      repository: repository,
      sellerId: sellerId,
      sellerName: sellerName,
      averageRating: averageRating,
      department: department,
    ),
  );
}

class _SellerReviewSheetBody extends StatefulWidget {
  const _SellerReviewSheetBody({
    required this.repository,
    required this.conversationId,
    required this.sellerName,
    required this.bookTitle,
  });

  final AppRepository repository;
  final String conversationId;
  final String sellerName;
  final String bookTitle;

  @override
  State<_SellerReviewSheetBody> createState() => _SellerReviewSheetBodyState();
}

class _SellerReviewSheetBodyState extends State<_SellerReviewSheetBody> {
  final _ulasanCtrl = TextEditingController();
  int _rating = 5;
  bool _submitting = false;
  String? _error;

  static const _labels = [
    '',
    'Sangat Kurang',
    'Kurang Baik',
    'Cukup Baik',
    'Baik',
    'Sangat Baik',
  ];

  @override
  void dispose() {
    _ulasanCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.repository.submitSellerReview(
        conversationId: widget.conversationId,
        rating: _rating,
        ulasan: _ulasanCtrl.text,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = mapAppError(e);
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Beri Rating Penjual',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Bagikan pengalaman Anda bertransaksi dengan ${widget.sellerName} untuk buku "${widget.bookTitle}".',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: semantic.textMuted),
          ),
          const SizedBox(height: 20),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (idx) {
                final star = idx + 1;
                final active = star <= _rating;
                return IconButton(
                  tooltip: '$star bintang',
                  onPressed: _submitting
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() => _rating = star);
                        },
                  iconSize: 38,
                  icon: Icon(
                    active ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: active ? const Color(0xFFEAB308) : semantic.border,
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$_rating / 5 · ${_labels[_rating]}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: scheme.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _ulasanCtrl,
            enabled: !_submitting,
            maxLines: 3,
            maxLength: 300,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Ulasan (opsional)',
              hintText: 'Contoh: Buku sesuai deskripsi dan penjual ramah.',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.error),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _submitting
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: const Text('Nanti'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : const Text('Kirim Ulasan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SellerReviewsListBody extends StatelessWidget {
  const _SellerReviewsListBody({
    required this.repository,
    required this.sellerId,
    required this.sellerName,
    required this.averageRating,
    required this.department,
  });

  final AppRepository repository;
  final String sellerId;
  final String sellerName;
  final double averageRating;
  final String department;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: semantic.silverFrost,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    sellerName.isNotEmpty ? sellerName[0].toUpperCase() : 'M',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(color: semantic.navy),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sellerName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        department,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: semantic.textMuted),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: semantic.silverFrost,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: Color(0xFFEAB308),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        averageRating.toStringAsFixed(1),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: semantic.navy,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: semantic.border),
            const SizedBox(height: 14),
            Flexible(
              child: FutureBuilder<List<SellerReview>>(
                future: repository.fetchSellerReviews(sellerId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final reviews = snapshot.data ?? const [];
                  if (reviews.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.rate_review_outlined,
                            size: 36,
                            color: semantic.textMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belum ada ulasan untuk penjual ini.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: semantic.textMuted),
                          ),
                        ],
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: reviews.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final r = reviews[idx];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: semantic.subtleSurface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                for (var i = 1; i <= 5; i++)
                                  Icon(
                                    i <= r.rating
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    size: 15,
                                    color: i <= r.rating
                                        ? const Color(0xFFEAB308)
                                        : semantic.border,
                                  ),
                                const Spacer(),
                                Text(
                                  formatRelativeTime(r.createdAt),
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(color: semantic.textMuted),
                                ),
                              ],
                            ),
                            if (r.ulasan != null &&
                                r.ulasan!.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                r.ulasan!,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurface),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
