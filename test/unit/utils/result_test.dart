import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/utils/result.dart';

void main() {
  group('FutureResultExtension', () {
    test('toResult wraps successful future in Success', () async {
      final result = await Future.value('hello').toResult();
      expect(result, isA<Success<String>>());
      expect((result as Success<String>).data, 'hello');
    });

    test('toResult wraps AppError in Failure', () async {
      final result = await Future<String>.error(AppError.network).toResult();
      expect(result, isA<Failure<String>>());
      expect((result as Failure<String>).error, AppError.network);
    });

    test('toResult wraps unexpected error in Failure with unknown', () async {
      final result = await Future<String>.error(Exception('oops')).toResult();
      expect(result, isA<Failure<String>>());
      expect((result as Failure<String>).error, AppError.unknown);
    });
  });

  group('ResultMapping', () {
    test('map transforms Success data', () {
      final result = Success<String>('hello').map((s) => s.length);
      expect(result, isA<Success<int>>());
      expect((result as Success<int>).data, 5);
    });

    test('map preserves Failure error', () {
      final result =
          const Failure<String>(AppError.network).map((s) => s.length);
      expect(result, isA<Failure<int>>());
      expect((result as Failure<int>).error, AppError.network);
    });

    test('asyncMap transforms Success data asynchronously', () async {
      final result =
          await Success<String>('hello').asyncMap((s) async => s.length * 2);
      expect(result, isA<Success<int>>());
      expect((result as Success<int>).data, 10);
    });

    test('asyncMap preserves Failure error', () async {
      final result = await const Failure<String>(AppError.network)
          .asyncMap((s) async => s.length);
      expect(result, isA<Failure<int>>());
      expect((result as Failure<int>).error, AppError.network);
    });

    test('asyncMap wraps async error in Failure', () async {
      final result =
          await const Success<String>('hello').asyncMap<int>((s) async {
        throw AppError.authExpired;
      });
      expect(result, isA<Failure<int>>());
      expect((result as Failure<int>).error, AppError.authExpired);
    });

    test('asyncMap wraps unexpected async error in Failure unknown', () async {
      final result =
          await const Success<String>('hello').asyncMap<int>((s) async {
        throw Exception('unexpected');
      });
      expect(result, isA<Failure<int>>());
      expect((result as Failure<int>).error, AppError.unknown);
    });
  });
}
