import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/error_mapper.dart';
import 'package:myitsbook/core/utils/formatters.dart';
import 'package:myitsbook/core/widgets/app_bottom_sheet.dart';
import 'package:myitsbook/core/widgets/book_card.dart';
import 'package:myitsbook/core/widgets/scroll_fade_in.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';
import 'package:myitsbook/features/chat/chat_room_screen.dart';
import 'package:myitsbook/features/transaction/buy_book_sheet.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.repository,
    required this.profile,
    required this.book,
    required this.onOrderCompleted,
  });

  final AppRepository repository;
  final UserProfile profile;
  final BookItem book;
  final VoidCallback onOrderCompleted;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const _paymentOptions = [
    (
      id: 'QRIS',
      badge: 'QR',
      title: 'QRIS',
      subtitle: 'GoPay, OVO, Dana, ShopeePay',
    ),
    (
      id: 'Transfer Bank',
      badge: 'BANK',
      title: 'Transfer Bank',
      subtitle: 'BCA, BNI, Mandiri',
    ),
    (
      id: 'COD',
      badge: 'COD',
      title: 'Bayar saat bertemu',
      subtitle: 'Bayar langsung ke penjual di kampus',
    ),
  ];

  late String _location;
  String _note = '';
  String _paymentMethod = 'QRIS';
  bool _submitting = false;
  ConversationSummary? _createdConversation;

  @override
  void initState() {
    super.initState();
    _location = kCampusLocations.contains(widget.book.lokasi)
        ? widget.book.lokasi
        : kCampusLocations.first;
    if (widget.book.isDonation) {
      _paymentMethod = 'COD';
    }
  }

  Future<void> _editRecipientDetails() async {
    var selectedLoc = _location;
    final noteCtrl = TextEditingController(text: _note);
    final updated = await showAppBottomSheet<({String loc, String note})>(
      context: context,
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(22, 4, 22, 22 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Ubah Lokasi & Catatan',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Lokasi serah terima di kampus',
                    style: Theme.of(ctx).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final loc in kCampusLocations)
                        AppChoicePill(
                          label: loc,
                          selected: selectedLoc == loc,
                          onTap: () => setSheetState(() => selectedLoc = loc),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: noteCtrl,
                    maxLength: 120,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Catatan untuk penjual (opsional)',
                      hintText: 'Contoh: bisa bertemu sore setelah kuliah',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx)
                        .pop((loc: selectedLoc, note: noteCtrl.text.trim())),
                    child: const Text('Simpan Perubahan'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    noteCtrl.dispose();
    if (updated != null && mounted) {
      setState(() {
        _location = updated.loc;
        _note = updated.note;
      });
    }
  }

  Future<void> _submitOrder() async {
    setState(() => _submitting = true);
    HapticFeedback.mediumImpact();
    try {
      final book = widget.book;
      final baseMsg = buildPurchaseRequestMessage(
        book,
        BuyRequest(location: _location, note: _note),
      );
      final fullMsg = book.isDonation
          ? baseMsg
          : '$baseMsg\nMetode pembayaran: $_paymentMethod.';
      final conv = await widget.repository.submitPurchaseRequest(
        book: book,
        location: _location,
        paymentMethod: _paymentMethod,
        note: _note,
        message: fullMsg,
      );
      widget.onOrderCompleted();
      if (!mounted) return;
      setState(() {
        _createdConversation = conv;
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final book = widget.book;
    final isDone = _createdConversation != null;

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
            child: _SquareBackButton(
              onTap: () => Navigator.of(context).pop(isDone),
            ),
          ),
        ),
        title: Text(
          book.isDonation ? 'Konfirmasi Donasi' : 'Checkout',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: _CheckoutStepper(currentStep: isDone ? 3 : 2),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    child: isDone
                        ? _buildSuccessStep(context, semantic, scheme)
                        : _buildCheckoutForm(context, semantic, scheme),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCheckoutForm(
    BuildContext context,
    AppSemanticColors semantic,
    ColorScheme scheme,
  ) {
    final book = widget.book;
    final isDonation = book.isDonation;

    return ListView(
      key: const ValueKey('checkout-form'),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        ScrollFadeIn(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: semantic.border),
              boxShadow: AppTheme.cardShadow(context),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 70,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: BookCoverImage(
                      fotoUrl: book.fotoUrl,
                      title: book.judul,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.judul,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${book.kondisi} · ${book.namaPenjual}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: semantic.textMuted),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isDonation ? 'Gratis' : formatRupiah(book.harga),
                        style: AppTheme.priceStyle(
                          context,
                          fontSize: 15,
                          isDonation: isDonation,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        ScrollFadeIn(
          delay: const Duration(milliseconds: 50),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Detail penerima',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: semantic.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.profile.nama,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.profile.telepon,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: semantic.textMuted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Departemen ${widget.profile.jurusan}, $_location',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: semantic.textMuted),
                          ),
                          if (_note.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Catatan: $_note',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: scheme.onSurface),
                            ),
                          ],
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _submitting ? null : _editRecipientDetails,
                      style: TextButton.styleFrom(
                        foregroundColor: semantic.silverBlue,
                        minimumSize: const Size(48, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text('Ubah'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ScrollFadeIn(
          delay: const Duration(milliseconds: 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isDonation ? 'Skema pengambilan' : 'Metode pembayaran',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              if (isDonation)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: semantic.donationContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: semantic.donation.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: semantic.donationContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.volunteer_activism_outlined,
                          color: semantic.donation,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Donasi Gratis',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(color: semantic.donation),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tanpa biaya. Serah terima langsung di area kampus ITS.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: semantic.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final opt in _paymentOptions) ...[
                  _PaymentMethodTile(
                    badge: opt.badge,
                    title: opt.title,
                    subtitle: opt.subtitle,
                    selected: _paymentMethod == opt.id,
                    onTap: _submitting
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            setState(() => _paymentMethod = opt.id);
                          },
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Divider(color: semantic.border, height: 1),
        const SizedBox(height: 18),
        Row(
          children: [
            Text('Total', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            Text(
              isDonation ? 'Gratis' : formatRupiah(book.harga),
              style: AppTheme.priceStyle(
                context,
                fontSize: 22,
                isDonation: isDonation,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _submitting ? null : _submitOrder,
          style: isDonation
              ? FilledButton.styleFrom(
                  backgroundColor: semantic.donation,
                  foregroundColor: semantic.onDonation,
                )
              : null,
          child: _submitting
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    color: scheme.onPrimary,
                  ),
                )
              : Text(isDonation ? 'Konfirmasi Donasi' : 'Bayar Sekarang'),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 15,
              color: semantic.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Transaksi aman dan terlindungi MyITSBook',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: semantic.textMuted),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSuccessStep(
    BuildContext context,
    AppSemanticColors semantic,
    ColorScheme scheme,
  ) {
    final book = widget.book;
    final conv = _createdConversation!;
    return ListView(
      key: const ValueKey('checkout-success'),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        Center(
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: semantic.donationContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              size: 34,
              color: semantic.donation,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          book.isDonation
              ? 'Pengajuan Donasi Terkirim'
              : 'Pesanan Berhasil Dibuat',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Penjual telah menerima notifikasi pesanan Anda. Koordinasikan serah terima melalui chat, lalu beri rating setelah transaksi selesai.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: semantic.textMuted),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: semantic.border),
          ),
          child: Column(
            children: [
              _SummaryRow(label: 'Buku', value: book.judul),
              const SizedBox(height: 10),
              _SummaryRow(
                label: 'Total',
                value: book.isDonation ? 'Gratis' : formatRupiah(book.harga),
              ),
              if (!book.isDonation) ...[
                const SizedBox(height: 10),
                _SummaryRow(label: 'Metode', value: _paymentMethod),
              ],
              const SizedBox(height: 10),
              _SummaryRow(label: 'Serah terima', value: _location),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ChatRoomScreen(
                  repository: widget.repository,
                  profile: widget.profile,
                  conversation: conv,
                  onBookStatusUpdated: widget.onOrderCompleted,
                ),
              ),
            );
          },
          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
          label: const Text('Chat Penjual'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Kembali ke Detail Buku'),
        ),
      ],
    );
  }
}

class _CheckoutStepper extends StatelessWidget {
  const _CheckoutStepper({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    Widget buildDot(int step) {
      final completed = step < currentStep || currentStep == 3;
      final active = step == currentStep;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: (completed || active) ? scheme.primary : semantic.silverFrost,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: completed
            ? Icon(Icons.check_rounded, size: 16, color: scheme.onPrimary)
            : Text(
                '$step',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: active ? scheme.onPrimary : semantic.textMuted,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
      );
    }

    return Row(
      children: [
        buildDot(1),
        Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: currentStep >= 2 ? scheme.primary : semantic.border,
          ),
        ),
        buildDot(2),
        Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: currentStep >= 3 ? scheme.primary : semantic.border,
          ),
        ),
        buildDot(3),
      ],
    );
  }
}

class _PaymentMethodTile extends StatelessWidget {
  const _PaymentMethodTile({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String badge;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? semantic.silverBlue : semantic.border,
          width: selected ? 1.6 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: semantic.silverFrost,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  badge,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: semantic.navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: semantic.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? semantic.silverBlue : semantic.border,
                    width: selected ? 6 : 1.5,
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: semantic.textMuted),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}

class _SquareBackButton extends StatelessWidget {
  const _SquareBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: semantic.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
    );
  }
}
