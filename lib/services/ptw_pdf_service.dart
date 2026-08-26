import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../features/ptw/ptw_models.dart';

/// Creates the printable PTW record downloaded from the PTW list.
class PtwPdfService {
  const PtwPdfService._();

  static Future<List<int>> generate(PtwPermit permit) async {
    final document = pw.Document();
    final signatureLogo = pw.MemoryImage(
        (await rootBundle.load('assets/digital_signature_logo.png'))
            .buffer
            .asUint8List());
    final form = permit.formData;
    String field(String key) => _value(form[key]);
    document.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(27, 22, 27, 24),
        header: (_) => _header(permit),
        footer: (_) => pw.Align(
            alignment: pw.Alignment.center,
            child: pw.Text('Controlled OHSMS document - verify latest revision before use',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
        build: (_) => [
              _section('A. Permit Information', [
                ['Permit No', permit.number, 'Date', field('permit_date'), 'TBT No', field('tbt_no')],
                ['Location Site', permit.location, 'Area', field('area'), 'Workflow Status', permit.workflow],
                ['Original Permit Valid From', permit.plannedStart, 'Original Permit Valid To', permit.plannedEnd, 'Work Activity', field('work_activity')],
                ['Permit Type', permit.type, 'Working Agency', field('working_agency'), 'Shutdown Taken', field('shutdown_taken')],
              ]),
              _section('B. Risk Assessment', [
                ['Likelihood', field('likelihood'), 'Severity', field('severity'), 'Risk Score', field('risk_score')],
                ['Risk Level', field('risk_level'), 'Assessment Completed', field('assessment_completed'), 'Assessment Reference', field('assessment_reference')],
              ]),
              _section('C. Hazard Identification', [
                ['Hazards', field('hazards'), 'Other Hazards', field('other_hazards'), 'Template Risk Factors', field('template_risk_factors')],
              ]),
              _section('D. Control Measures', [
                ['Control Measures', field('control_measures'), 'Special Instructions', field('special_instructions'), 'Isolation Details', field('isolation_details')],
                ['Emergency Procedure', field('emergency_procedure'), 'Job Required Permits', field('job_required_permits'), 'Work Area Permission', field('work_area_permission')],
              ]),
              _section('E. PPE Requirements', [
                ['PPE Requirements', field('ppe_requirements'), 'Safety Measures', field('safety_measures'), 'Hazard Acknowledgement', field('hazard_acknowledgement')],
              ]),
              _section('F. Personnel', [
                ['Issuer', field('issuer'), 'Receiver', field('receiver'), 'Supervisor', field('supervisor')],
                ['Contractor', field('contractor'), 'Site Engineer Supervisor', field('site_engineer_supervisor'), 'Department', field('department')],
              ]),
              _section('G. Approval Workflow', [
                ['Requestor', permit.requestor, 'Requestor Type', field('requestor_type'), 'Verifier', permit.verifier],
                ['Verifier Status', permit.verifierStatus, 'Approver', permit.approver, 'Approver Type', permit.approverType],
                ['Approval Status', permit.approvalStatus, 'Current Workflow Stage', permit.workflow, 'Status', permit.status],
              ]),
              _heading('Digital Signatures'),
              pw.Row(children: [
                _signature('Requestor', permit.requestor, signatureLogo),
                pw.SizedBox(width: 8),
                _signature(
                    'Verifier',
                    permit.verifierSignature?.signerName.isNotEmpty == true
                        ? permit.verifierSignature!.signerName
                        : permit.verifier,
                    signatureLogo,
                    signedAt: permit.verifierSignature?.signedAt.isNotEmpty == true
                        ? permit.verifierSignature!.signedAt
                        : permit.verifierSignedAt),
                pw.SizedBox(width: 8),
                _signature(
                    'Approver',
                    permit.approverSignature?.signerName.isNotEmpty == true
                        ? permit.approverSignature!.signerName
                        : permit.approver,
                    signatureLogo,
                    signedAt: permit.approverSignature?.signedAt.isNotEmpty == true
                        ? permit.approverSignature!.signedAt
                        : permit.approverSignedAt),
              ]),
            ]));
    return document.save();
  }

  static pw.Widget _header(PtwPermit permit) => pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.blue600, width: .7)),
      child: pw.Column(children: [
        pw.Row(children: [
          pw.Expanded(child: pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('ATHENS', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
            pw.Text('SAFETY SOLUTION', style: const pw.TextStyle(fontSize: 5, color: PdfColors.blue700)),
          ]))),
          pw.Expanded(flex: 3, child: pw.Center(child: pw.Column(children: [
            pw.Text('PERMIT TO WORK (PTW)', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
            pw.Text('ISO 45001 Aligned OHSMS Controlled Document', style: const pw.TextStyle(fontSize: 7)),
          ]))),
          pw.Expanded(child: pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('Status', style: const pw.TextStyle(fontSize: 7)),
            pw.Text(permit.status.toUpperCase(), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.green700)),
          ]))),
        ]),
        pw.Divider(color: PdfColors.blue600, height: 1),
        pw.Row(children: [
          _headerCell('Document No.', 'OHSMS-PTW-6'),
          _headerCell('Permit No.', permit.number),
          _headerCell('Revision', 'Rev. 00'),
          _headerCell('Project', fieldValue(permit.formData, 'project_name')),
          _headerCell('Generated On', DateTime.now().toString().substring(0, 16)),
          _headerCell('Copy Type', 'Controlled Copy'),
        ])
      ]));

  static pw.Widget _headerCell(String label, String value) => pw.Expanded(
      child: pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 6, fontWeight: pw.FontWeight.bold)),
        pw.Text(value, style: const pw.TextStyle(fontSize: 6)),
      ])));

  static pw.Widget _heading(String value) => pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      color: PdfColors.grey200,
      child: pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)));

  static pw.Widget _section(String title, List<List<String>> rows) => pw.Column(children: [
        _heading(title),
        _table(rows),
        pw.SizedBox(height: 7),
      ]);

  static pw.Widget _table(List<List<String>> rows) {
    final tableRows = <pw.TableRow>[];
    for (final row in rows) {
      final cells = <pw.Widget>[];
      for (var index = 0; index < 6; index++) {
        cells.add(pw.Container(
            color: index.isEven ? PdfColors.blue50 : null,
            padding: const pw.EdgeInsets.all(4),
            child: pw.Text(row[index],
                style: pw.TextStyle(
                    fontSize: 6.5,
                    fontWeight: index.isEven
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal))));
      }
      tableRows.add(pw.TableRow(children: cells));
    }
    return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey300, width: .5),
        columnWidths: const {
          0: pw.FlexColumnWidth(1),
          1: pw.FlexColumnWidth(1.7),
          2: pw.FlexColumnWidth(1),
          3: pw.FlexColumnWidth(1.7),
          4: pw.FlexColumnWidth(1),
          5: pw.FlexColumnWidth(1.7),
        },
        children: tableRows);
  }

  /// Mirrors the in-app `DigitalSignatureCard`: signer name, overlapping
  /// Athens mark, signer confirmation and the actual workflow timestamp.
  static pw.Widget _signature(String role, String name, pw.ImageProvider logo,
          {String signedAt = ''}) =>
      pw.Expanded(
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(role, style: const pw.TextStyle(fontSize: 8)),
        pw.SizedBox(height: 3),
        pw.Container(
            width: 185,
            height: 64,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: pw.BoxDecoration(
                color: PdfColors.white,
                border: pw.Border.all(color: PdfColors.grey300, width: .5)),
            child: name.isEmpty
                ? pw.Center(
                    child: pw.Text('Signature pending',
                        style: const pw.TextStyle(fontSize: 8)))
                : pw.Row(children: [
                    pw.SizedBox(
                        width: 43,
                        child: pw.Text(name.toUpperCase(),
                            maxLines: 1,
                            style: pw.TextStyle(
                                fontSize: 15, fontWeight: pw.FontWeight.bold))),
                    pw.SizedBox(
                        width: 18,
                        height: 42,
                        child: pw.ClipRect(
                            child: pw.Transform.scale(
                                scale: 2.6,
                                child: pw.Image(logo,
                                    fit: pw.BoxFit.contain)))),
                    pw.SizedBox(width: 3),
                    pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text('Digitally Signed by',
                              style: const pw.TextStyle(fontSize: 7)),
                          pw.Text(name.toUpperCase(),
                              style: pw.TextStyle(
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold)),
                          pw.Text('Date: ${_signatureDate(signedAt)}',
                              style: const pw.TextStyle(
                                  fontSize: 6, color: PdfColors.grey600)),
                        ])
                  ]))
      ]));

  static String _signatureDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return 'Pending';
    String two(int number) => number.toString().padLeft(2, '0');
    final local = date.toLocal();
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    return '${local.year}.${two(local.month)}.${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)} '
        '$sign${two(offset.inHours.abs())}${two(offset.inMinutes.abs() % 60)}';
  }

  static String _value(dynamic value) {
    if (value == null || '$value'.trim().isEmpty || '$value' == 'null') {
      return '-';
    }
    final text = value is Iterable
        ? value.join(', ')
        : value is Map
            ? value.entries
                .map((entry) => '${entry.key}: ${entry.value}')
                .join(', ')
            : '$value';
    // The default PDF Helvetica fonts do not include an em dash glyph.
    // Normalize server placeholders before rendering the document.
    return text
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('\u00a0', ' ');
  }

  static String _label(String value) => value
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');

  static String fieldValue(Map<String, dynamic> fields, String key) => _value(fields[key]);
}
