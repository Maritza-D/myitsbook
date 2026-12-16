import 'dart:async';

import 'package:flutter/material.dart';
import 'package:myitsbook/core/config/supabase_config.dart';
import 'package:myitsbook/core/theme/app_theme.dart';
import 'package:myitsbook/data/models.dart';
import 'package:myitsbook/data/repository.dart';
import 'package:myitsbook/features/auth/auth_screen.dart';
import 'package:myitsbook/features/auth/forgot_password_screen.dart';
import 'package:myitsbook/features/shell/app_shell.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AppRepository repository;
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
      // Implicit flow memastikan deep link pemulihan bekerja lintas cold-start tanpa code_verifier PKCE.
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    repository = SupabaseRepository(Supabase.instance.client);
  } else {
    repository = DemoRepository();
  }

  runApp(MyITSBookApp(repository: repository));
}

class MyITSBookApp extends StatefulWidget {
  const MyITSBookApp({super.key, required this.repository});

  final AppRepository repository;

  @override
  State<MyITSBookApp> createState() => _MyITSBookAppState();
}

class _MyITSBookAppState extends State<MyITSBookApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late AppRepository _repo;
  UserProfile? _profile;
  bool _restoring = true;
  bool _passwordRecovery = false;
  ThemeMode _themeMode = ThemeMode.system;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository;
    _restore();
    if (SupabaseConfig.isConfigured && !_repo.isDemoMode) {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((
        data,
      ) {
        if (data.event == AuthChangeEvent.passwordRecovery) {
          if (mounted) {
            _navigatorKey.currentState?.popUntil((route) => route.isFirst);
            setState(() {
              _passwordRecovery = true;
              _restoring = false;
            });
          }
          return;
        }
        if (data.event == AuthChangeEvent.signedOut) {
          if (mounted) {
            setState(() {
              _profile = null;
              _passwordRecovery = false;
              _restoring = false;
            });
          }
          return;
        }
        if (!_passwordRecovery &&
            (data.event == AuthChangeEvent.signedIn ||
                data.event == AuthChangeEvent.userUpdated)) {
          _restore();
        }
      });
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final restored = await _repo.restoreSession();
      if (mounted) {
        setState(() {
          _profile = restored;
          _restoring = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _profile = null;
          _restoring = false;
        });
      }
    }
  }

  Future<void> _handleLogout() async {
    await _repo.signOut();
    if (mounted) {
      setState(() {
        _profile = null;
        _passwordRecovery = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (_restoring) {
      home = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (_passwordRecovery) {
      home = ForgotPasswordScreen(
        repository: _repo,
        startAtNewPassword: true,
        onPasswordUpdated: () {
          if (mounted) {
            setState(() {
              _passwordRecovery = false;
              _profile = null;
            });
          }
        },
      );
    } else if (_profile == null) {
      home = AuthScreen(
        repository: _repo,
        onAuthenticated: (p) => setState(() => _profile = p),
      );
    } else {
      home = AppShell(
        repository: _repo,
        profile: _profile!,
        onProfileUpdated: (p) => setState(() => _profile = p),
        onLogout: _handleLogout,
        themeMode: _themeMode,
        onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
      );
    }

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'MyITSBook',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      home: home,
    );
  }
}
