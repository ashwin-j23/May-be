import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/shared/utils/date_formatter.dart';
import 'package:soundbridge/shared/utils/string_utils.dart';

void main() {
  group('DateFormatter', () {
    test('formatDuration converts milliseconds to mm:ss', () {
      expect(DateFormatter.formatDuration(0), '00:00');
      expect(DateFormatter.formatDuration(60000), '01:00');
      expect(DateFormatter.formatDuration(125000), '02:05');
      expect(DateFormatter.formatDuration(359999), '05:59');
    });

    test('formatDurationShort handles seconds', () {
      expect(DateFormatter.formatDurationShort(30000), '30s');
      expect(DateFormatter.formatDurationShort(60000), '1:00');
      expect(DateFormatter.formatDurationShort(90000), '1:30');
    });

    test('formatDate returns ISO format', () {
      final date = DateTime(2024, 1, 15);
      expect(DateFormatter.formatDate(date), '2024-01-15');
    });

    test('formatDateLong returns long format', () {
      final date = DateTime(2024, 1, 15);
      expect(DateFormatter.formatDateLong(date), 'January 15, 2024');
    });

    test('parseDate returns null for invalid input', () {
      expect(DateFormatter.parseDate(null), isNull);
      expect(DateFormatter.parseDate(''), isNull);
      expect(DateFormatter.parseDate('invalid'), isNull);
    });

    test('parseDate parses valid ISO date', () {
      final date = DateFormatter.parseDate('2024-01-15T00:00:00.000Z');
      expect(date, isNotNull);
      expect(date!.year, 2024);
      expect(date.month, 1);
      expect(date.day, 15);
    });
  });

  group('StringUtils', () {
    test('isEmpty handles null and empty strings', () {
      expect(StringUtils.isEmpty(null), isTrue);
      expect(StringUtils.isEmpty(''), isTrue);
      expect(StringUtils.isEmpty('   '), isTrue);
      expect(StringUtils.isEmpty('hello'), isFalse);
    });

    test('isNotEmpty is opposite of isEmpty', () {
      expect(StringUtils.isNotEmpty('hello'), isTrue);
      expect(StringUtils.isNotEmpty(null), isFalse);
      expect(StringUtils.isNotEmpty(''), isFalse);
    });

    test('capitalize capitalizes first letter', () {
      expect(StringUtils.capitalize('hello'), 'Hello');
      expect(StringUtils.capitalize('HELLO'), 'HELLO');
      expect(StringUtils.capitalize(''), '');
      expect(StringUtils.capitalize(null as String), '');
    });

    test('capitalizeWords capitalizes each word', () {
      expect(StringUtils.capitalizeWords('hello world'), 'Hello World');
      expect(StringUtils.capitalizeWords('HELLO WORLD'), 'HELLO WORLD');
      expect(StringUtils.capitalizeWords(''), '');
    });

    test('truncate shortens long strings', () {
      expect(StringUtils.truncate('hello world', 8), 'hello...');
      expect(StringUtils.truncate('hello', 10), 'hello');
      expect(StringUtils.truncate('hello world', 8, suffix: '!'), 'hello w!');
    });

    test('removeSpecialCharacters removes non-alphanumeric', () {
      expect(StringUtils.removeSpecialCharacters('hello!@#\$%'), 'hello');
      expect(StringUtils.removeSpecialCharacters('hello world'), 'hello world');
    });

    test('isEmail validates email format', () {
      expect(StringUtils.isEmail('test@example.com'), isTrue);
      expect(StringUtils.isEmail('invalid'), isFalse);
      expect(StringUtils.isEmail('test@'), isFalse);
    });

    test('sanitizeFilename removes invalid characters', () {
      expect(StringUtils.sanitizeFilename('file<name>.mp3'), 'file_name_.mp3');
      expect(StringUtils.sanitizeFilename('normal_file.mp3'), 'normal_file.mp3');
    });

    test('splitAndTrim splits and trims', () {
      expect(StringUtils.splitAndTrim('a, b, c'), ['a', 'b', 'c']);
      expect(StringUtils.splitAndTrim('  a  ,  b  ,  c  '), ['a', 'b', 'c']);
      expect(StringUtils.splitAndTrim('a,,b'), ['a', 'b']);
    });

    test('joinWithAnd joins list with proper grammar', () {
      expect(StringUtils.joinWithAnd([]), '');
      expect(StringUtils.joinWithAnd(['A']), 'A');
      expect(StringUtils.joinWithAnd(['A', 'B']), 'A and B');
      expect(StringUtils.joinWithAnd(['A', 'B', 'C']), 'A, B and C');
    });
  });
}
