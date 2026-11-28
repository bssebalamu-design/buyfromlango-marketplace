import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

Future<void> captureAndShareScreenshot({
  required BuildContext context,
  required GlobalKey boundaryKey,
  required String fileName,
  String? text,
}) async {
  final RenderObject? renderObject = boundaryKey.currentContext
      ?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    throw StateError('The screen is not ready for capture.');
  }

  final ui.Image image = await renderObject.toImage(
    pixelRatio: MediaQuery.devicePixelRatioOf(context) * 2,
  );
  try {
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (data == null) {
      throw StateError('The screenshot could not be encoded.');
    }

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(
            data.buffer.asUint8List(),
            mimeType: 'image/png',
            name: fileName,
          ),
        ],
        fileNameOverrides: <String>[fileName],
        text: text,
      ),
    );
  } finally {
    image.dispose();
  }
}
