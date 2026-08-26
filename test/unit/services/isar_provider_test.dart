import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/storage/isar_provider.dart';

void main() {
  group('isarProvider', () {
    test('isarProvider is a Provider', () {
      expect(isarProvider, isNotNull);
    });
  });
}
