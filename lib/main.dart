import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'features/shell/home_shell.dart';
import 'state/app_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ReadBuddyApp());
}

class ReadBuddyApp extends StatefulWidget {
  const ReadBuddyApp({super.key});

  @override
  State<ReadBuddyApp> createState() => _ReadBuddyAppState();
}

class _ReadBuddyAppState extends State<ReadBuddyApp> {
  late Future<AppController> _boot = AppController.create();
  AppController? _controller;
  final _light = buildTheme(false);
  final _dark = buildTheme(true);

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AppController>(
        future: _boot,
        builder: (_, snapshot) {
          final app = snapshot.data;
          if (app == null) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(false),
              home: Scaffold(
                body: Center(
                  child: snapshot.hasError
                      ? TextButton(
                          onPressed: () => setState(() {
                            _boot = AppController.create();
                          }),
                          child: Text('🔄 ပြန်စမ်းမည်', style: mm(16)),
                        )
                      : const Text('📖', style: TextStyle(fontSize: 72)),
                ),
              ),
            );
          }
          _controller = app;
          return AppScope(
            controller: app,
            child: ListenableBuilder(
              listenable: app,
              builder: (_, __) => MaterialApp(
                title: 'ReadBuddy',
                debugShowCheckedModeBanner: false,
                theme: app.darkMode ? _dark : _light,
                builder: (context, child) => MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: child!,
                ),
                home: const HomeShell(),
              ),
            ),
          );
        },
      );
}
