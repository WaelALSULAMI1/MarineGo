import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MarineGoApp());
}

class MarineGoApp extends StatelessWidget {
  const MarineGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MarineGo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6E99)),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MarineGo')),
      body: const Center(
        child: Text('Welcome to MarineGo'),
      ),
    );
  }
}
