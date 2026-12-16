import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/utils/error_mapper.dart';
import 'package:myitsbook/core/widgets/app_bottom_sheet.dart';
import 'package:myitsbook/core/widgets/book_card.dart';
import 'package:myitsbook/core/widgets/scroll_fade_in.dart';
import 'package:myitsbook/core/widgets/state_views.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';

class StokBukuScreen extends StatefulWidget {
  const StokBukuScreen({
    super.key,
    required this.repository,
    required this.onDataMutated,
  });

  final AppRepository repository;
  final VoidCallback onDataMutated;

  @override
  State<StokBukuScreen> createState() => _StokBukuScreenState();
}

class _StokBukuScreenState extends State<StokBukuScreen> {
  late Future<List<BookItem>> _booksFuture;

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  void _loadBooks() {
    _booksFuture = widget.repository.fetchMyBooks();
  }

  Future<void> _refreshBooks() async {
    setState(_loadBooks);
    await _booksFuture;
  }

  Future<void> _editStock(BookItem book) async {
    final controller = TextEditingController(text: book.stok.toString());
    final newStock = await showAppBottomSheet<int>(
      context: context,
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        final semantic = AppSemanticColors.of(ctx);
        String? errorText;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(22, 4, 22, 22 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Ubah Stok Buku',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    book.judul,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(ctx).textTheme.bodySmall
                        ?.copyWith(color: semantic.textMuted),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Jumlah Stok',
                      hintText: 'Masukkan angka 0 atau lebih',
                      errorText: errorText,
                      prefixIcon: const Icon(Icons.inventory_2_outlined),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () {
                            final value = int.tryParse(controller.text.trim());
                            if (value == null || value < 0) {
                              setSheetState(
                                () => errorText =
                                    'Masukkan jumlah stok minimal 0.',
                              );
                              return;
                            }
                            Navigator.of(ctx).pop(value);
                          },
                          child: const Text('Simpan Stok'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    controller.dispose();
    if (newStock == null) return;

    try {
      await widget.repository.updateBookStock(book.id, newStock);
      if (!mounted) return;
      setState(_loadBooks);
      widget.onDataMutated();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok buku berhasil diperbarui.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapAppError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Stok Buku')),
      body: FutureBuilder<List<BookItem>>(
        future: _booksFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorRetryView(
              message: mapAppError(snapshot.error!),
              onRetry: () => setState(_loadBooks),
            );
          }

          final books = snapshot.data ?? [];
          if (books.isEmpty) {
            return const EmptyStateView(
              icon: Icons.inventory_2_outlined,
              title: 'Belum ada buku terdaftar',
              subtitle: 'Buku yang Anda publikasikan akan muncul di sini untuk diatur stoknya.',
            );
          }

          return RefreshIndicator(
            onRefresh: _refreshBooks,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              itemCount: books.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, idx) {
                final book = books[idx];
                final hasStock = book.stok > 0;
                return ScrollFadeIn(
                  delay: Duration(milliseconds: (idx * 35).clamp(0, 180)),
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
                          width: 54,
                          height: 68,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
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
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: hasStock
                                      ? semantic.donationContainer
                                      : scheme.errorContainer.withValues(
                                          alpha: 0.4,
                                        ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Stok: ${book.stok} buku',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: hasStock
                                            ? semantic.donation
                                            : scheme.error,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _editStock(book),
                          tooltip: 'Ubah stok',
                          style: IconButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: Icon(Icons.edit_outlined, color: semantic.navy),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
