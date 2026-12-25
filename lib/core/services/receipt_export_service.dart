import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Captures the rendered Manikutti receipt widget as a high-res PNG and shares
/// it directly to WhatsApp (with chooser fallback) or saves it locally.
class ReceiptExportService {
  ReceiptExportService._();

  static final ReceiptExportService instance = ReceiptExportService._();

  static const MethodChannel _shareChannel = MethodChannel(
    'com.abhilash.manikutti/share',
  );

  /// Renders a [RepaintBoundary] identified by [boundaryKey] into PNG bytes.
  Future<Uint8List> capturePng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final context = boundaryKey.currentContext;
    if (context == null) {
      throw StateError('Receipt preview is not ready yet.');
    }

    final renderObject = context.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Could not locate receipt boundary for capture.');
    }

    final ui.Image image = await renderObject.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (byteData == null) {
      throw StateError('Failed to encode receipt image.');
    }
    return byteData.buffer.asUint8List();
  }

  /// Writes PNG bytes to a temporary cache file and invokes the Android share
  /// bridge. Returns `'com.whatsapp'`, `'com.whatsapp.w4b'`, or `'chooser'`.
  Future<String> sharePng({
    required Uint8List pngBytes,
    required String billNumber,
    String? caption,
    bool preferWhatsApp = true,
  }) async {
    final cacheDir = await getTemporaryDirectory();
    final safeName = billNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File(p.join(cacheDir.path, 'manikutti_bill_$safeName.png'));
    await file.writeAsBytes(pngBytes, flush: true);

    final target = await _shareChannel.invokeMethod<String>('shareImage', {
      'path': file.path,
      'text': caption,
      'preferWhatsApp': preferWhatsApp,
    });
    return target ?? 'chooser';
  }

  /// Saves the receipt PNG into `/storage/emulated/0/Download/Manikutti` on
  /// Android, falling back to the app documents/external directory if blocked.
  Future<({String filePath, bool usedPublicDownloads})> savePng({
    required Uint8List pngBytes,
    required String billNumber,
  }) async {
    final safeName = billNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = 'manikutti_bill_$safeName.png';
    final target = await _resolveSaveDirectory();
    final file = File(p.join(target.directory.path, fileName));
    await file.writeAsBytes(pngBytes, flush: true);
    return (filePath: file.path, usedPublicDownloads: target.isPublicDownloads);
  }

  Future<({Directory directory, bool isPublicDownloads})>
  _resolveSaveDirectory() async {
    if (Platform.isAndroid) {
      try {
        final publicDir = Directory('/storage/emulated/0/Download/Manikutti');
        if (!await publicDir.exists()) {
          await publicDir.create(recursive: true);
        }
        final probe = File(p.join(publicDir.path, '.write_check'));
        await probe.writeAsString('ok', flush: true);
        await probe.delete();
        return (directory: publicDir, isPublicDownloads: true);
      } catch (_) {
        // Scoped storage fallback below.
      }
      final external = await getExternalStorageDirectory();
      if (external != null) {
        final dir = Directory(p.join(external.path, 'receipts'));
        if (!await dir.exists()) await dir.create(recursive: true);
        return (directory: dir, isPublicDownloads: false);
      }
    }

    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'receipts'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return (directory: dir, isPublicDownloads: false);
  }
}
