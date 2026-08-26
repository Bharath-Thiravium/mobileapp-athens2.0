import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../models/domain_models.dart';

/// A compact audit stamp for the employee who is currently signed in.
class DigitalSignatureCard extends StatelessWidget {
  const DigitalSignatureCard({
    super.key,
    required this.user,
    required this.action,
    required this.signedAt,
    this.signatoryName,
    this.useLoginNameWhenEmpty = true,
  });

  final AppUser? user;
  final String action;
  final DateTime signedAt;
  final String? signatoryName;
  final bool useLoginNameWhenEmpty;

  String get _name {
    final enteredName = signatoryName?.trim();
    if (enteredName != null && enteredName.isNotEmpty) return enteredName;
    if (!useLoginNameWhenEmpty) return 'Enter name';
    return user?.name.trim().isNotEmpty == true
        ? user!.name
        : user?.email ?? 'Current user';
  }
  String get _dateTime {
    final local = signedAt.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    return '${local.year}.${two(local.month)}.${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)} '
        '$sign${two(offset.inHours.abs())}${two(offset.inMinutes.abs() % 60)}';
  }

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 86),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 3, offset: Offset(0, 1))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 54,
            child: Align(
              widthFactor: 1,
              alignment: Alignment.center,
              child: Text(
                _name.toUpperCase(),
                textAlign: TextAlign.center,
                softWrap: false,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
            ),
          ),
          SizedBox(
            // Reserve a narrow column but let the logo extend on both sides,
            // so it visually merges the signer name and signed text.
            width: 16,
            height: 54,
            child: OverflowBox(
                minWidth: 36,
                maxWidth: 36,
                minHeight: 54,
                maxHeight: 54,
                child: _blendedLogo(Image.asset(
                    'assets/digital_signature_logo.png',
                    fit: BoxFit.contain))),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Digitally Signed by', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            Text(_name.toUpperCase(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Text('Date: $_dateTime', style: const TextStyle(fontSize: 11, color: Color(0xFF4B5563))),
          ]),
        ]),
      );

  Widget _blendedLogo(Widget image) => ClipRect(
      child: Opacity(
          opacity: .8,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: .65, sigmaY: .65),
          child: Transform.scale(scale: 2.6, child: image),
          ),
        ),
      );
}

Map<String, dynamic> digitalSignaturePayload(AppUser? user, String action, DateTime signedAt) => {
      'signed_by': user?.name ?? user?.email ?? 'Current user',
      'action': action,
      'signed_at': signedAt.toUtc().toIso8601String(),
      'designation': user?.designation,
      'employee_id': user?.employeeId,
      'department': user?.department,
    };

/// Generates the SVG base64 signature image from a name, matching the web app format.
String generateSignatureSvg(String name) {
  final escaped = name
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
  final svg = '<svg xmlns="http://www.w3.org/2000/svg" width="520" height="180" viewBox="0 0 520 180">'
      '<rect width="520" height="180" fill="white"/>'
      '<g transform="rotate(-2 260 90)">'
      '<text x="24" y="112" fill="#14213d" font-family="Segoe Script, Brush Script MT, cursive" font-size="58" font-style="italic">$escaped</text>'
      '<path d="M24 132 C145 146 330 122 496 136" fill="none" stroke="#14213d" stroke-width="2"/>'
      '</g></svg>';
  return 'data:image/svg+xml;base64,${base64Encode(utf8.encode(svg))}';
}

/// Builds the exact payload the Athens add_signature endpoint expects.
/// For the verifier stage [approverType] and [approverId] are required;
/// pass null for both only when signing as approver.
Map<String, dynamic> buildAddSignaturePayload({
  required String signerName,
  required String signatureType,
  String comments = '',
  String? approverType,
  int? approverId,
}) {
  assert(
    signatureType == 'approver' || approverId != null,
    'approverId must be set for verifier signatures',
  );
  return {
    'signature_type': signatureType,
    'signature_method': 'name_generated',
    'generated_style': 'full_name',
    'signature_image': generateSignatureSvg(signerName),
    'signature_payload': {'type': 'image_v1', 'width': 520, 'height': 180},
    'consent_confirmed': true,
    'comments': comments,
    'payload_version': 1,
    if (approverType != null) 'approver_type': approverType,
    // The PTW workflow endpoint uses this explicit key when assigning the
    // next signer. `approver_id` is ignored by this action endpoint.
    if (approverId != null) 'selected_approver_id': approverId,
  };
}
