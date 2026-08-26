import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

Future<void> downloadEmployeeCredentials({
  required String employeeCode,
  required String email,
  required String username,
  required String password,
}) async {
  final document = pw.Document();
  document.addPage(pw.Page(
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text('ATHENS 2.0 - Employee Login Credentials', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 18),
      pw.Text('Employee code: $employeeCode'),
      pw.Text('Email: $email'),
      pw.Text('Username: $username'),
      pw.Text('Password: $password'),
      pw.SizedBox(height: 18),
      pw.Text('Keep this document secure. Change the password after your first login.', style: const pw.TextStyle(color: PdfColors.red)),
    ]),
  ));
  await Printing.sharePdf(bytes: await document.save(), filename: 'athens-login-$employeeCode.pdf');
}
