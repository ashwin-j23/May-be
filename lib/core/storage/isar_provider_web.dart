// Web Isar provider. Isar 3 has no web storage backend, and importing the
// generated schema (offline_schema.g.dart) breaks dart2js because its 64-bit
// ids cannot be represented in JavaScript. Offline storage is therefore
// unavailable on web and this provider always resolves to null.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';

final isarProvider = Provider<Future<Isar?>>((ref) async => null);
