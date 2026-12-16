import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/core/widgets/scroll_fade_in.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';
import 'package:myitsbook/features/auth/forgot_password_screen.dart';
import 'package:myitsbook/features/books/book_detail_screen.dart';
import 'package:myitsbook/features/books/book_form_screen.dart';
import 'package:myitsbook/features/history/aktivitas_screen.dart';
import 'package:myitsbook/features/profile/profile_screen.dart';
import 'package:myitsbook/main.dart';

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
    'AuthScreen fokus Seller/Buyer tanpa fitur Admin dan tanpa pratinjau',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository();
      await tester.pumpWidget(MyITSBookApp(repository: repo));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun ITS'), findsOneWidget);
      expect(find.text('Daftar Sekarang'), findsOneWidget);
      expect(find.text('Admin'), findsNothing);
      expect(find.text('Portal Admin MyITSBook'), findsNothing);
      expect(find.text('Mode Pratinjau Mahasiswa'), findsNothing);
      expect(find.text('Masuk Mode Pratinjau UI'), findsNothing);
    },
  );

  testWidgets(
    'RegisterScreen membuka Bottom Sheet verifikasi email 2 langkah',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository(requireEmailVerification: true);
      await tester.pumpWidget(MyITSBookApp(repository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Daftar Sekarang'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Nadia Putri');
      await tester.enterText(fields.at(1), '5026241100');
      await tester.enterText(fields.at(3), '081234567890');
      await tester.enterText(fields.at(4), 'nadia.putri@gmail.com');
      await tester.enterText(fields.at(5), 'rahasia123');

      final submitBtn = find.text('Daftar Akun').last;
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Verifikasi Email Anda'), findsOneWidget);
      expect(find.text('nadia.putri@gmail.com'), findsWidgets);

      await tester.enterText(find.byType(TextField).last, '123456');
      await tester.tap(find.text('Verifikasi Kode & Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang, Nadia'), findsOneWidget);
    },
  );

  testWidgets(
    'Beranda menampilkan buku, filter bottom sheet, dan tab Semua/Dijual/Donasi',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository(initialUser: DemoRepository.defaultStudent);
      await tester.pumpWidget(MyITSBookApp(repository: repo));
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang, Michael'), findsOneWidget);

      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rekayasa Perangkat Lunak Edisi 9'), findsWidgets);

      await tester.tap(find.text('Donasi').first);
      await tester.pumpAndSettle();
      expect(find.text('Kalkulus Purcell Jilid 1'), findsWidgets);
      expect(find.text('Rekayasa Perangkat Lunak Edisi 9'), findsNothing);

      // Buka Filter & Urutkan Bottom Sheet dari ikon filter
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Filter & Urutkan'), findsOneWidget);
      expect(find.text('Terapkan Filter'), findsOneWidget);
    },
  );

  testWidgets(
    'BR-05 & BR-07 Detail buku menonaktifkan beli untuk buku terjual atau milik sendiri',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository(initialUser: DemoRepository.defaultStudent);
      final soldBook = (await repo.fetchBookById('book-5'))!;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BookDetailScreen(
            key: const ValueKey('sold-book'),
            repository: repo,
            profile: DemoRepository.defaultStudent,
            bookId: soldBook.id,
            initialBook: soldBook,
            isWishlisted: false,
            onToggleWishlist: () {},
            onBookChanged: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tidak Tersedia (Terjual)'), findsOneWidget);

      final ownBook = (await repo.fetchBookById('book-6'))!;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: BookDetailScreen(
            key: const ValueKey('own-book'),
            repository: repo,
            profile: DemoRepository.defaultStudent,
            bookId: ownBook.id,
            initialBook: ownBook,
            isWishlisted: false,
            onToggleWishlist: () {},
            onBookChanged: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ubah Status'), findsOneWidget);
      expect(find.text('Hubungi Penjual'), findsNothing);
    },
  );

  testWidgets(
    'ProfileScreen tanpa Hubungi Admin dan logout memakai Bottom Sheet',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository(initialUser: DemoRepository.defaultStudent);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(412, 915),
              textScaler: TextScaler.linear(1.2),
            ),
            child: ProfileScreen(
              repository: repo,
              profile: DemoRepository.defaultStudent,
              wishlistIds: const {'book-2'},
              onToggleWishlist: (_) {},
              onProfileUpdated: (_) {},
              onLogout: () {},
              themeMode: ThemeMode.light,
              onThemeModeChanged: (_) {},
              onDataMutated: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hubungi Admin'), findsNothing);
      expect(find.text('Daftar Buku Saya'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -650));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar Akun'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Keluar dari Akun?'), findsOneWidget);
    },
  );

  testWidgets('BookFormScreen memvalidasi batas 15 kata deskripsi', (
    WidgetTester tester,
  ) async {
    _usePhoneViewport(tester);
    final repo = DemoRepository(initialUser: DemoRepository.defaultStudent);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BookFormScreen(
          repository: repo,
          profile: DemoRepository.defaultStudent,
          initialType: ListingType.jual,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Struktur Data');
    await tester.enterText(fields.at(1), '45000');
    await tester.enterText(
      fields.at(2),
      'a b c d e f g h i j k l m n o p q', // 17 kata
    );

    final publishBtn = find.text('Publikasikan Buku');
    await tester.ensureVisible(publishBtn);
    await tester.tap(publishBtn);
    await tester.pumpAndSettle();

    expect(find.textContaining('maksimal 15 kata'), findsOneWidget);
  });

  testWidgets(
    'ForgotPasswordScreen mengirim tautan pemulihan dan menampilkan konfirmasi cek email',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository();
      await tester.pumpWidget(MyITSBookApp(repository: repo));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).first,
        'kaelkyun@gmail.com',
      );
      await tester.tap(find.text('Lupa Kata Sandi?'));
      await tester.pumpAndSettle();

      expect(find.text('Pemulihan Kata Sandi'), findsOneWidget);
      expect(find.text('kaelkyun@gmail.com'), findsOneWidget);

      await tester.tap(find.text('Kirim Tautan Pemulihan'));
      await tester.pumpAndSettle();

      expect(find.text('Periksa Email Anda'), findsOneWidget);
      expect(find.textContaining('Kirim Ulang Tautan ('), findsOneWidget);
      expect(find.text('Ganti Email'), findsOneWidget);

      await tester.tap(find.text('Kembali ke Masuk'));
      await tester.pumpAndSettle();
      expect(find.text('Masuk ke Akun ITS'), findsOneWidget);
    },
  );

  testWidgets(
    'ForgotPasswordScreen mode deep-link memvalidasi dan menyimpan kata sandi baru',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository();
      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ForgotPasswordScreen(
            repository: repo,
            startAtNewPassword: true,
            onPasswordUpdated: () => finished = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);
      expect(find.text('Batal & Kembali ke Masuk'), findsOneWidget);

      final passFields = find.byType(TextFormField);
      await tester.enterText(passFields.at(0), 'sandibaru123');
      await tester.enterText(passFields.at(1), 'bedasandi123');
      await tester.tap(find.text('Simpan Kata Sandi Baru'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi kata sandi tidak cocok'), findsOneWidget);

      await tester.enterText(passFields.at(1), 'sandibaru123');
      await tester.tap(find.text('Simpan Kata Sandi Baru'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Kata Sandi Diperbarui'), findsOneWidget);

      await tester.tap(find.text('Masuk Sekarang'));
      await tester.pumpAndSettle();
      expect(finished, isTrue);
    },
  );

  testWidgets(
    'ForgotPasswordScreen bebas overflow pada Dark Mode + font_scale 1.3 di semua state',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository();
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(412, 915),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: ForgotPasswordScreen(
              repository: repo,
              initialEmail:
                  'mahasiswa.sisteminformasi.panjang@student.its.ac.id',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Kirim Tautan Pemulihan'));
      await tester.pumpAndSettle();
      expect(find.text('Periksa Email Anda'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(412, 915),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: ForgotPasswordScreen(
              key: const ValueKey('reset-new-pass-dark'),
              repository: repo,
              startAtNewPassword: true,
              onPasswordUpdated: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);
      expect(find.text('Minimal 6 karakter'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Alur transaksi lengkap: Detail Buku -> Checkout -> Selesai -> Aktivitas Saya -> Beri Rating Bottom Sheet',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final repo = DemoRepository(initialUser: DemoRepository.defaultStudent);
      final book = (await repo.fetchBookById('book-1'))!;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BookDetailScreen(
            repository: repo,
            profile: DemoRepository.defaultStudent,
            bookId: book.id,
            initialBook: book,
            isWishlisted: false,
            onToggleWishlist: () {},
            onBookChanged: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tentang buku'), findsOneWidget);
      expect(find.text('Pemilik buku'), findsOneWidget);
      expect(find.text('Chat Penjual'), findsOneWidget);
      expect(find.text('Beli Buku'), findsOneWidget);

      // Buka Checkout
      await tester.tap(find.text('Beli Buku'));
      await tester.pumpAndSettle();

      expect(find.text('Checkout'), findsOneWidget);
      expect(find.text('Detail penerima'), findsOneWidget);
      expect(find.text('QRIS'), findsOneWidget);
      expect(find.text('Transfer Bank'), findsOneWidget);
      expect(find.text('Bayar saat bertemu'), findsOneWidget);

      await tester.tap(find.text('Transfer Bank'));
      await tester.pumpAndSettle();
      final payBtn = find.text('Bayar Sekarang');
      await tester.ensureVisible(payBtn);
      await tester.tap(payBtn);
      await tester.pumpAndSettle();

      expect(find.text('Pesanan Berhasil Dibuat'), findsOneWidget);
      expect(find.text('Transfer Bank'), findsOneWidget);

      // Simulasikan penjual menyelesaikan pesanan agar pembeli bisa memberi rating
      final orders = await repo.fetchHistory();
      expect(orders.length, 1);
      await repo.updateSellerOrderStatus(
        orderId: orders.first.id,
        type: orders.first.type,
        status: 'selesai',
      );

      // Buka Aktivitas Saya pada tab Dibeli dan kirim rating via Bottom Sheet
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('aktivitas-rating-app'),
          theme: AppTheme.dark,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(412, 915),
              textScaler: TextScaler.linear(1.2),
            ),
            child: AktivitasScreen(
              repository: repo,
              profile: DemoRepository.defaultStudent,
              wishlistIds: const {},
              onToggleWishlist: (_) {},
              onDataMutated: () {},
              initialTabIndex: 2,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Aktivitas Saya'), findsOneWidget);
      expect(find.text('Dijual'), findsOneWidget);
      expect(find.text('Donasi'), findsOneWidget);
      expect(find.text('Dibeli'), findsOneWidget);
      expect(find.text('Pengajuan'), findsOneWidget);
      expect(find.text('Beri Rating'), findsOneWidget);

      await tester.tap(find.text('Beri Rating'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Beri Rating Penjual'), findsOneWidget);

      await tester.tap(find.text('Kirim Ulasan'));
      await tester.pumpAndSettle();

      expect(find.text('Sudah Diulas'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ScrollFadeIn menahan item di luar layar sampai digulir masuk viewport',
    (WidgetTester tester) async {
      _usePhoneViewport(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ListView(
              controller: controller,
              children: const [
                ScrollFadeIn(
                  key: ValueKey('fade-top'),
                  child: SizedBox(height: 120, child: Text('Item Atas')),
                ),
                SizedBox(height: 900),
                ScrollFadeIn(
                  key: ValueKey('fade-bottom'),
                  child: SizedBox(height: 120, child: Text('Item Bawah')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      FadeTransition fadeOf(String keyName) => tester.widget<FadeTransition>(
        find.descendant(
          of: find.byKey(ValueKey(keyName), skipOffstage: false),
          matching: find.byType(FadeTransition, skipOffstage: false),
        ),
      );

      expect(fadeOf('fade-top').opacity.value, 1.0);
      expect(fadeOf('fade-bottom').opacity.value, 0.0);

      controller.jumpTo(700);
      await tester.pumpAndSettle();
      expect(fadeOf('fade-bottom').opacity.value, 1.0);

      // Gulir kembali ke atas -> item bawah reset diam-diam agar bisa fade-in lagi
      controller.jumpTo(0);
      await tester.pumpAndSettle();
      expect(fadeOf('fade-bottom').opacity.value, 0.0);
    },
  );

  testWidgets(
    'Tata letak responsif: BookCard, Bottom Nav, dan Bottom Sheet bebas overflow pada 360dp + font_scale 1.4 dan tablet',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = DemoRepository(initialUser: DemoRepository.defaultStudent);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 740),
            textScaler: TextScaler.linear(1.4),
          ),
          child: MyITSBookApp(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Buka Bottom Sheet Tambah dari bottom dock
      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Tambahkan Buku ke Katalog'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Jual Buku'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Verifikasi mode tablet menampilkan NavigationRail tanpa overflow
      tester.view.physicalSize = const Size(840, 900);
      await tester.pumpWidget(
        MyITSBookApp(key: const ValueKey('tablet-shell'), repository: repo),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
