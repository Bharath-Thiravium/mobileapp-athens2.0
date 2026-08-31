import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

// ignore: non_constant_identifier_names
void startQrScanner(
  BuildContext context,
  void Function(String) onResult,
  void Function(String) onError,
  void Function() onCancel,
) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => _AndroidQrScreen(
      onScanned: onResult,
      onCancel: onCancel,
    ),
  ));
}

class _AndroidQrScreen extends StatefulWidget {
  const _AndroidQrScreen({required this.onScanned, required this.onCancel});
  final void Function(String) onScanned;
  final void Function() onCancel;
  @override
  State<_AndroidQrScreen> createState() => _AndroidQrScreenState();
}

class _AndroidQrScreenState extends State<_AndroidQrScreen> {
  bool _scanned = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scan QR Code'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pop();
            widget.onCancel();
          },
        ),
      ),
      body: Stack(children: [
        MobileScanner(onDetect: (capture) {
          if (_scanned) return;
          final value = capture.barcodes.firstOrNull?.rawValue;
          if (value != null && value.isNotEmpty) {
            _scanned = true;
            Navigator.of(context).pop();
            widget.onScanned(value);
          }
        }),
        Center(
          child: Container(
            width: 240, height: 240,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF2563EB), width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const Positioned(
          bottom: 48, left: 0, right: 0,
          child: Text('Align the QR code within the frame',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 13)),
        ),
      ]),
    );
  }
}
