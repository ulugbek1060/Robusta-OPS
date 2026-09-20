import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() => runApp(const ProviderScope(child: MyApp()));

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Robusta',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.brown)),
      home: const Scaffold(body: Center(child: Text('Robusta'))),
    );
  }
}
