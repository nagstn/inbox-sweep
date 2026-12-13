import 'package:flutter/material.dart';

import 'screens/connect_screen.dart';
import 'services/api_client.dart';

void main() {
  runApp(const InboxSweepApp());
}

class InboxSweepApp extends StatelessWidget {
  const InboxSweepApp({super.key});

  @override
  Widget build(BuildContext context) {
    final api = ApiClient();
    return MaterialApp(
      title: 'InboxSweep',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3B82F6),
          brightness: Brightness.dark,
        ),
      ),
      home: ConnectScreen(api: api),
    );
  }
}
