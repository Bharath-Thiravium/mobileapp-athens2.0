import 'package:athens_enterprise/core/models/domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mobile role gate', () {
    test('maps company admin to Project Admin', () {
      final user = AppUser.fromJson(const {
        'id': 1,
        'email': 'admin@example.com',
        'user_type': 'companyuser',
        'role_type': 'admin',
      });
      expect(user.role, UserRole.projectAdmin);
    });

    test('maps company user to Project User', () {
      final user = AppUser.fromJson(const {
        'id': 2,
        'email': 'user@example.com',
        'user_type': 'companyuser',
        'role_type': 'user',
      });
      expect(user.role, UserRole.projectUser);
    });

    test('rejects non-mobile roles', () {
      expect(
          () => AppUser.fromJson(const {
                'id': 3,
                'user_type': 'superadmin',
                'role_type': 'admin',
              }),
          throwsFormatException);
    });
  });

  test('only enabled module payloads are representable by their server code',
      () {
    final module = AppModule.fromJson(const {'module_code': 'ptw'});
    expect(module.name, 'Permit to Work');
  });
}
