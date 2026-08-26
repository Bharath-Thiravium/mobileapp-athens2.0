import 'dart:convert';
import 'dart:html' as html;

Future<void> downloadEmployeeCredentials({
  required String employeeCode,
  required String email,
  required String username,
  required String password,
}) async {
  final contents = '''ATHENS 2.0 - Employee Login Credentials

Employee code: $employeeCode
Email: $email
Username: $username
Password: $password

Keep this file secure. Change the password after your first login.
''';
  final blob = html.Blob([utf8.encode(contents)], 'text/plain;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.AnchorElement(href: url)
    ..download = 'athens-login-$employeeCode.txt'
    ..style.display = 'none'
    ..click();
  html.Url.revokeObjectUrl(url);
}
