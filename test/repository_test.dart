import 'package:flutter_test/flutter_test.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';

void main() {
  late DemoRepository repository;

  setUp(() {
    repository = DemoRepository(initialUser: DemoRepository.defaultStudent);
  });

  tearDown(() {
    repository.dispose();
  });

  group('Pengajuan pembelian di DemoRepository', () {
    test(
      'pembelian buku berhasil dan status berubah menjadi dalam proses',
      () async {
        final book = await repository.fetchBookById('book-1');
        expect(book, isNotNull);

        await repository.submitPurchaseRequest(
          book: book!,
          location: 'Kantin Pusat ITS',
          message: 'Saya ingin membeli buku ini.',
        );

        final updatedBook = await repository.fetchBookById('book-1');
        final history = await repository.fetchHistory();

        expect(updatedBook!.status, BookStatus.dalamProses);
        expect(history.first.status, 'dalam_proses');
        expect(history.first.type, HistoryType.transaction);
      },
    );

    test('pembelian buku sendiri ditolak', () async {
      final book = await repository.fetchBookById('book-6');
      expect(book, isNotNull);

      await expectLater(
        repository.submitPurchaseRequest(
          book: book!,
          location: 'Gedung SI ITS',
          message: 'Saya ingin membeli buku sendiri.',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('pembelian buku yang sudah terjual ditolak', () async {
      final book = await repository.fetchBookById('book-5');
      expect(book, isNotNull);

      await expectLater(
        repository.submitPurchaseRequest(
          book: book!,
          location: 'Kantin Pusat ITS',
          message: 'Saya ingin membeli buku ini.',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('pengajuan donasi menghasilkan riwayat bertipe donation', () async {
      final book = await repository.fetchBookById('book-2');
      expect(book, isNotNull);

      await repository.submitPurchaseRequest(
        book: book!,
        location: 'Perpustakaan Pusat ITS',
        message: 'Saya ingin mengambil donasi ini.',
      );

      final history = await repository.fetchHistory();

      expect(history.first.type, HistoryType.donation);
      expect(history.first.status, 'dalam_proses');
      expect(history.first.price, 0);
      expect(history.first.paymentMethod, 'Donasi');
    });
  });

  group('Perubahan status pesanan di DemoRepository', () {
    Future<HistoryItem> createOrder({String bookId = 'book-1'}) async {
      final book = await repository.fetchBookById(bookId);
      expect(book, isNotNull);

      await repository.submitPurchaseRequest(
        book: book!,
        location: 'Kantin Pusat ITS',
        message: 'Saya mengajukan pesanan.',
      );

      final history = await repository.fetchHistory();
      return history.first;
    }

    test('pesanan yang sudah dibatalkan tidak bisa diselesaikan', () async {
      final order = await createOrder();

      await repository.updateSellerOrderStatus(
        orderId: order.id,
        type: order.type,
        status: 'dibatalkan',
      );

      await expectLater(
        repository.updateSellerOrderStatus(
          orderId: order.id,
          type: order.type,
          status: 'selesai',
        ),
        throwsA(isA<Exception>()),
      );

      final book = await repository.fetchBookById(order.bookId);
      final history = await repository.fetchHistory();

      expect(book!.status, BookStatus.tersedia);
      expect(history.first.status, 'dibatalkan');
    });

    test('penyelesaian transaksi mengurangi stok satu kali', () async {
      final order = await createOrder();

      await repository.updateSellerOrderStatus(
        orderId: order.id,
        type: order.type,
        status: 'selesai',
      );

      final book = await repository.fetchBookById(order.bookId);
      final history = await repository.fetchHistory();

      expect(book!.status, BookStatus.terjual);
      expect(book.stok, 0);
      expect(history.first.status, 'selesai');
    });

    test('penyelesaian pesanan yang sama dua kali ditolak', () async {
      final order = await createOrder();

      await repository.updateSellerOrderStatus(
        orderId: order.id,
        type: order.type,
        status: 'selesai',
      );

      await expectLater(
        repository.updateSellerOrderStatus(
          orderId: order.id,
          type: order.type,
          status: 'selesai',
        ),
        throwsA(isA<Exception>()),
      );

      final book = await repository.fetchBookById(order.bookId);

      expect(book!.stok, 0);
      expect(book.status, BookStatus.terjual);
    });

    test('pembatalan transaksi mengembalikan buku menjadi tersedia', () async {
      final order = await createOrder();

      await repository.updateSellerOrderStatus(
        orderId: order.id,
        type: order.type,
        status: 'dibatalkan',
      );

      final book = await repository.fetchBookById(order.bookId);
      final history = await repository.fetchHistory();

      expect(book!.status, BookStatus.tersedia);
      expect(history.first.status, 'dibatalkan');
    });

    test('penyelesaian donasi mengubah status buku menjadi selesai', () async {
      final order = await createOrder(bookId: 'book-2');

      await repository.updateSellerOrderStatus(
        orderId: order.id,
        type: order.type,
        status: 'selesai',
      );

      final book = await repository.fetchBookById(order.bookId);

      expect(order.type, HistoryType.donation);
      expect(book!.status, BookStatus.selesai);
      expect(book.stok, 0);
    });

    test('status pesanan yang tidak valid ditolak', () async {
      final order = await createOrder();

      await expectLater(
        repository.updateSellerOrderStatus(
          orderId: order.id,
          type: order.type,
          status: 'menunggu',
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
