// ignore: avoid_web_libraries_in_flutter
import 'dart:js' as js;

import 'package:flutter/material.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key, required this.onScanned});
  final void Function(String) onScanned;

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();

    js.context['_athensQrResult'] = js.allowInterop((String data) {
      js.context['_athensQrResult'] = null;
      js.context['_athensQrError'] = null;
      js.context['_athensQrCancel'] = null;
      if (mounted) {
        Navigator.of(context).pop();
        widget.onScanned(data);
      }
    });

    js.context['_athensQrError'] = js.allowInterop((String err) {
      if (mounted) setState(() => _error = err);
    });

    js.context['_athensQrCancel'] = js.allowInterop(() {
      js.context['_athensQrResult'] = null;
      js.context['_athensQrError'] = null;
      js.context['_athensQrCancel'] = null;
      if (mounted) Navigator.of(context).pop();
    });

    // Launch the full-page JS overlay — runs directly on document.body,
    // no iframe sandbox, same camera access as the web app
    js.context.callMethod('_athensStartQr', ['athens-qr-video', '']);
  }

  @override
  void dispose() {
    js.context.callMethod('_athensStopQr', []);
    js.context['_athensQrResult'] = null;
    js.context['_athensQrError'] = null;
    js.context['_athensQrCancel'] = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The actual camera UI is the JS overlay on document.body.
    // This Flutter route just holds the lifecycle; show error if camera fails.
    if (_error != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text('Scan QR Code'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.videocam_off, color: Colors.white54, size: 48),
              const SizedBox(height: 16),
              Text(_error!,
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center),
              const SizedBox(height: 24),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Go Back'),
              ),
            ]),
          ),
        ),
      );
    }
    // Transparent — JS overlay is on top
    return const SizedBox.shrink();
  }
}
