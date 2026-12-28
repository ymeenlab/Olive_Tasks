import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'models/user_model.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'services/api_service.dart';
import 'services/local_db_service.dart';
import 'services/sync_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // In a browser, sqflite runs SQLite compiled to WebAssembly.
  if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;

  final db = LocalDbService();
  final api = ApiService();
  final savedUrl = await db.readSetting('api_url');
  if (savedUrl != null) api.baseUrl = savedUrl;

  final sync = SyncService(db, api);
  runApp(OliveTasksApp(sync: sync, initialUser: await db.currentUser()));
}

/// Lets a mouse drag behave like a finger, so pull-to-refresh works in a browser.
class _DragScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}

class OliveTasksApp extends StatefulWidget {
  const OliveTasksApp({super.key, required this.sync, this.initialUser});

  final SyncService sync;
  final AppUser? initialUser;

  @override
  State<OliveTasksApp> createState() => _OliveTasksAppState();
}

class _OliveTasksAppState extends State<OliveTasksApp> {
  late AppUser? _user = widget.initialUser;

  Future<void> _logout() async {
    await widget.sync.logout();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return MaterialApp(
      title: 'Olive Tasks',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      scrollBehavior: _DragScrollBehavior(),
      home: user == null
          ? AuthScreen(
              sync: widget.sync,
              onSignedIn: (signedIn) => setState(() => _user = signedIn),
            )
          : HomeScreen(
              key: ValueKey(user.id),
              sync: widget.sync,
              user: user,
              onLogout: _logout,
            ),
    );
  }
}
