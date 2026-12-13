import 'package:flutter/material.dart';

Future<void> precacheNetworkImage(BuildContext context, String url) async {
  if (url.isEmpty) return;
  try {
    final imageProvider = NetworkImage(url);
    await precacheImage(imageProvider, context);
  } catch (e) {
    debugPrint('Failed to precache image: $e');
  }
}

Future<void> precacheMultipleImages(
    BuildContext context, List<String> urls) async {
  await Future.wait(
    urls.map((url) => precacheNetworkImage(context, url)),
  );
}
