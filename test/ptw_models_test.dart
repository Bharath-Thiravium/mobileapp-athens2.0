import 'package:athens_enterprise/features/ptw/ptw_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses an assigned uploaded PTW template schema', () {
    final template = PtwTemplate.fromJson({
      'id': 15,
      'name': 'Company General Work Permit',
      'template_type': 'general',
      'version': 2,
      'uploaded_template_file_url': '/media/ptw/template.pdf',
      'structure': {
        'sections': [
          {
            'section_key': 'job_details',
            'section_title': 'Details of job to be undertaken',
            'field_definitions': [
              {
                'field_key': 'project_name',
                'field_label': 'Project Name',
                'field_type': 'text',
                'required': true,
              },
              {
                'field_key': 'ppe_requirements',
                'field_label': 'Protective Equipment',
                'field_type': 'checkbox',
                'dropdown_values': ['Safety Helmet', 'Hand Gloves'],
              },
            ],
          },
        ],
      },
    });

    expect(template.id, 15);
    expect(template.sections.single.title, 'Details of job to be undertaken');
    expect(template.sections.single.fields, hasLength(2));
    expect(template.sections.single.fields.first.required, isTrue);
    expect(template.sections.single.fields.last.options, contains('Safety Helmet'));
  });
}
