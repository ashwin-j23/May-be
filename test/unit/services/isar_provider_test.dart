import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/storage/isar_provider.dart';

void main() {
  group('isarProvider', () {
    test('isarProvider is a Provider', () {
      expect(isarProvider, isNotNull);
    });
  });
}
