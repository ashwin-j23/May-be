class StringUtils {
  StringUtils._();

  static bool isEmpty(String? value) => value == null || value.trim().isEmpty;

  static bool isNotEmpty(String? value) => !isEmpty(value);

  static String capitalize(String value) {
    if (isEmpty(value)) return '';
    return value[0].toUpperCase() + value.substring(1);
  }

  static String capitalizeWords(String value) {
    if (isEmpty(value)) return '';
    return value.split(' ').map(capitalize).join(' ');
  }

  static String truncate(String value, int maxLength, {String suffix = '...'}) {
    if (value.length <= maxLength) return value;
    return value.substring(0, maxLength - suffix.length) + suffix;
  }

  static String removeSpecialCharacters(String value) {
    return value.replaceAll(RegExp(r'[^\w\s]'), '');
  }

  static bool isEmail(String value) {
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    return emailRegex.hasMatch(value);
  }

  static bool isUrl(String value) {
    final urlRegex = RegExp(
      r'^(https?:\/\/)?([\da-z\.-]+)\.([a-z\.]{2,6})([\/\w \.-]*)*\/?$',
    );
    return urlRegex.hasMatch(value);
  }

  static String sanitizeFilename(String filename) {
    return filename.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  }

  static List<String> splitAndTrim(String value, {String delimiter = ','}) {
    return value
        .split(delimiter)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static String joinWithAnd(List<String> items) {
    if (items.isEmpty) return '';
    if (items.length == 1) return items.first;
    if (items.length == 2) return '${items[0]} and ${items[1]}';
    return '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
  }
}
