import 'package:flutter/material.dart';

class ReceiptViewScreen extends StatelessWidget {
  final String url;
  const ReceiptViewScreen({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Receipt')),
      body: Center(child: Image.network(url)),
    );
  }
}
