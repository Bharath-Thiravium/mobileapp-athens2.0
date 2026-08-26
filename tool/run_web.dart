import 'dart:io';

Future<void> main() async {
  final flutter = await Process.start(
    'flutter',
    const ['run', '-d', 'chrome', '--web-port', '5173'],
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );

  final exitCode = await flutter.exitCode;
  exit(exitCode);
}
