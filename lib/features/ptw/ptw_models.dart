class PtwTemplate {
  const PtwTemplate(
      {required this.id,
      required this.name,
      required this.type,
      required this.version,
      required this.sections,
      this.description = '',
      this.pdfUrl});
  final int id;
  final String name;
  final String type;
  final int version;
  final String description;
  final String? pdfUrl;
  final List<PtwSection> sections;

  factory PtwTemplate.fromJson(Map<String, dynamic> json) {
    final structure = _map(json['structure']);
    final metadata = _map(structure['metadata']);
    final rawSections = structure['sections'];
    final pdf = json['uploaded_template_file_url'] ??
        json['original_file_path'] ??
        metadata['reference_pdf'];
    return PtwTemplate(
      id: (json['id'] as num).toInt(),
      name: '${json['name'] ?? 'PTW Template'}',
      type: '${json['template_type'] ?? ''}',
      version: (json['version'] as num?)?.toInt() ?? 1,
      description: '${json['description'] ?? ''}',
      pdfUrl: pdf == null ? null : '$pdf',
      sections: rawSections is List
          ? rawSections
              .whereType<Map>()
              .map((e) => PtwSection.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class PtwSection {
  const PtwSection(
      {required this.key,
      required this.title,
      required this.fields,
      this.instructions});
  final String key;
  final String title;
  final String? instructions;
  final List<PtwField> fields;
  factory PtwSection.fromJson(Map<String, dynamic> json) {
    final raw = json['field_definitions'] is List
        ? json['field_definitions']
        : json['fields'];
    return PtwSection(
      key: '${json['section_key'] ?? json['key'] ?? json['id'] ?? ''}',
      title: '${json['section_title'] ?? json['title'] ?? 'Template Section'}',
      instructions: json['instructions']?.toString(),
      fields: raw is List
          ? raw
              .map((e) => e is String
                  ? PtwField(key: e, label: _title(e))
                  : PtwField.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : const [],
    );
  }
}

class PtwField {
  const PtwField(
      {required this.key,
      required this.label,
      this.type = 'text',
      this.required = false,
      this.options = const [],
      this.defaultValue});
  final String key;
  final String label;
  final String type;
  final bool required;
  final List<String> options;
  final dynamic defaultValue;
  factory PtwField.fromJson(Map<String, dynamic> json) {
    final label =
        '${json['source_label'] ?? json['field_label'] ?? json['label'] ?? json['target_field'] ?? 'Field'}';
    final rawKey =
        json['target_field'] ?? json['field_key'] ?? json['key'] ?? label;
    final rawOptions = json['options'] ?? json['dropdown_values'];
    return PtwField(
      key: '$rawKey'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
      label: label,
      type: '${json['type'] ?? json['field_type'] ?? 'text'}'.toLowerCase(),
      required: json['required'] == true,
      options: rawOptions is List
          ? rawOptions
              .map((e) => e is Map ? '${e['value'] ?? e['label'] ?? ''}' : '$e')
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      defaultValue: json['default_value'],
    );
  }
}

class PtwPermitType {
  const PtwPermitType(
      {required this.id, required this.name, required this.category});
  final int id;
  final String name;
  final String category;
  factory PtwPermitType.fromJson(Map<String, dynamic> json) => PtwPermitType(
      id: (json['id'] as num).toInt(),
      name: '${json['name'] ?? 'Permit'}',
      category: '${json['category'] ?? ''}');
}

/// Immutable signing metadata returned with a PTW permit.
class PtwSignature {
  const PtwSignature({this.signerName = '', this.signedAt = '', this.image = ''});
  final String signerName;
  final String signedAt;
  final String image;

  factory PtwSignature.fromJson(Map<String, dynamic> json) => PtwSignature(
        signerName: '${json['signer_name'] ?? json['signed_by'] ?? ''}',
        signedAt: '${json['signed_at'] ?? ''}',
        image: '${json['signature_image'] ?? json['signature_image_url'] ?? ''}',
      );
}

class PtwPermit {
  const PtwPermit(
      {required this.id,
      required this.number,
      required this.status,
      required this.location,
      this.createdBy = '',
      this.requestor = '',
      this.verifier = '',
      this.approver = '',
      this.workflow = '',
      this.type = '',
      this.verifierStatus = '',
      this.approvalStatus = '',
      this.approverType = '',
      this.plannedStart = '',
      this.plannedEnd = '',
      this.verifierSignedAt = '',
      this.approverSignedAt = '',
      this.verifierSignature,
      this.approverSignature,
      this.formData = const {}});
  final int id;
  final String number,
      status,
      location,
      createdBy,
      requestor,
      verifier,
      approver,
      workflow,
      type,
      verifierStatus,
      approvalStatus,
      approverType,
      plannedStart,
      plannedEnd,
      verifierSignedAt,
      approverSignedAt;
  final PtwSignature? verifierSignature;
  final PtwSignature? approverSignature;
  final Map<String, dynamic> formData;
  factory PtwPermit.fromJson(Map<String, dynamic> json) => PtwPermit(
      id: (json['id'] as num).toInt(),
      number: '${json['permit_number'] ?? json['permit_no'] ?? json['number'] ?? ''}',
      status: '${json['status'] ?? ''}',
      location: '${json['location'] ?? ''}',
      createdBy: _id(json['created_by'] ?? json['created_by_id'] ?? json['requestor_id']),
      requestor: '${json['requestor_name'] ?? json['requester_name'] ?? json['created_by_name'] ?? ''}',
      verifier: '${json['verifier_name'] ?? ''}',
      approver: '${json['approver_name'] ?? ''}',
      workflow:
          '${json['workflow_status'] ?? _map(json['permit_parameters'])['workflow_status'] ?? ''}',
      type: _permitType(json['permit_type_name'] ?? json['permit_type'] ?? json['type']),
      verifierStatus: _verifierStatus(json),
      approvalStatus: '${json['approval_status'] ?? json['approver_status'] ?? ''}',
      approverType: '${json['approver_type'] ?? ''}',
      plannedStart: '${json['planned_start_time'] ?? json['planned_start'] ?? ''}',
      plannedEnd: '${json['planned_end_time'] ?? json['planned_end'] ?? ''}',
      verifierSignedAt: '${json['verifier_signed_at'] ?? json['verification_date'] ?? json['verified_at'] ?? ''}',
      approverSignedAt: '${json['approver_signed_at'] ?? json['approval_date'] ?? json['approved_at'] ?? ''}',
      verifierSignature: _signature(json, 'verifier'),
      approverSignature: _signature(json, 'approver'),
      formData: _map(json['form_data']).isNotEmpty
          ? _map(json['form_data'])
          : _map(_map(json['permit_parameters'])['form_data']));

  static String _permitType(dynamic value) => value is Map
      ? '${value['name'] ?? value['category'] ?? ''}'
      : '${value ?? ''}';

  static String _verifierStatus(Map<String, dynamic> json) {
    final explicit = '${json['verifier_status'] ?? json['verification_status'] ?? ''}'.trim();
    if (explicit.isNotEmpty && explicit.toLowerCase() != 'null') return explicit;
    final workflow = '${json['workflow_status'] ?? _map(json['permit_parameters'])['workflow_status'] ?? ''}'.toLowerCase();
    final status = '${json['status'] ?? ''}'.toLowerCase();
    // A permit cannot enter approval or become approved before verification.
    if (workflow.contains('approval') || workflow.contains('approved') ||
        status == 'approved' || status == 'active' || status == 'completed' ||
        status == 'closed') {
      return 'verified';
    }
    if (status == 'rejected' && '${json['verifier_name'] ?? ''}'.trim().isNotEmpty) {
      return 'rejected';
    }
    return 'pending';
  }

  static PtwSignature? _signature(Map<String, dynamic> json, String type) {
    final signatures = _map(json['signatures_by_type']);
    final detail = _map(signatures[type]).isNotEmpty
        ? _map(signatures[type])
        : _map(json['${type}_signature_details']);
    if (detail.isEmpty) return null;
    return PtwSignature.fromJson(detail);
  }
}

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
String _id(dynamic value) => value is Map
    ? '${value['id'] ?? value['pk'] ?? ''}'
    : '${value ?? ''}';
String _title(String value) => value
    .split('_')
    .map((e) => e.isEmpty ? e : '${e[0].toUpperCase()}${e.substring(1)}')
    .join(' ');
