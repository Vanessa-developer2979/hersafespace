// lib/main.dart
import 'package:flutter/material.dart';
import 'ui/submit_report_page.dart';

void main() {
  runApp(const HerSafeSpaceApp());
}

class HerSafeSpaceApp extends StatelessWidget {
  const HerSafeSpaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HerSafeSpace',
      theme: ThemeData(primarySwatch: Colors.teal),
      home: const SubmitReportPage(),
    );
  }
}
