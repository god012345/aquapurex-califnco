import 'package:flutter_test/flutter_test.dart';
import 'package:aquapurex_admin/services/admin_api.dart';

void main() {
  test('AdminApi has default base URL configured', () {
    expect(AdminApi.apiBaseUrl.startsWith('http'), isTrue);
  });
}
