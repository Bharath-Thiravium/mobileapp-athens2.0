import 'package:flutter/material.dart';
// ignore: avoid_web_libraries_in_flutter
import 'dart:js' as js;

void startQrScanner(
  BuildContext context,
  void Function(String) onResult,
  void Function(String) onError,
  void Function() onCancel,
) {
  js.context['_athensQrResult'] = js.allowInterop((String data) {
    js.context['_athensQrResult'] = null;
    js.context['_athensQrError'] = null;
    js.context['_athensQrCancel'] = null;
    onResult(data);
  });
  js.context['_athensQrError'] = js.allowInterop((String err) {
    js.context['_athensQrResult'] = null;
    js.context['_athensQrError'] = null;
    js.context['_athensQrCancel'] = null;
    onError(err);
  });
  js.context['_athensQrCancel'] = js.allowInterop(() {
    js.context['_athensQrResult'] = null;
    js.context['_athensQrError'] = null;
    js.context['_athensQrCancel'] = null;
    onCancel();
  });
  js.context.callMethod('_athensStartQr', ['athens-qr-video', '']);
}

void stopQrScanner() {
  js.context.callMethod('_athensStopQr', []);
}
