// Keep the SDK-provided Material library to avoid an external UI dependency.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

void main() {
  runApp(const QuranApp());
}

class QuranApp extends StatelessWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'نور القرآن',
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Center(child: Text('نور القرآن'))),
      ),
    );
  }
}
