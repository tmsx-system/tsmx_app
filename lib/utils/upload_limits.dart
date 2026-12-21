import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class UploadLimits {
  static const int photoMaxMb = 5;
  static const int pdfMaxMb = 10;
  static const int photoMaxBytes = photoMaxMb * 1024 * 1024;
  static const int pdfMaxBytes = pdfMaxMb * 1024 * 1024;

  static const String photoHint = 'Maksimal foto 5 MB per file.';
  static const String pdfHint = 'Maksimal PDF 10 MB per file.';
  static const String attachmentHint =
      'Maksimal foto 5 MB dan PDF 10 MB per file.';

  static Future<String?> rejectionFor(String path, {String? name}) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final size = await file.length();
    final label = (name ?? path).toLowerCase();
    final isPdf = label.endsWith('.pdf');
    final maxBytes = isPdf ? pdfMaxBytes : photoMaxBytes;
    if (size <= maxBytes) return null;
    final kind = isPdf ? 'PDF' : 'foto';
    final maxMb = isPdf ? pdfMaxMb : photoMaxMb;
    return 'Ukuran $kind melebihi $maxMb MB.';
  }

  static Future<List<XFile>> keepAllowed(
    BuildContext context,
    List<XFile> files,
  ) async {
    final kept = <XFile>[];
    String? rejection;
    for (final file in files) {
      final message = await rejectionFor(file.path, name: file.name);
      if (message == null) {
        kept.add(file);
      } else {
        rejection = message;
      }
    }
    if (rejection != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(rejection), backgroundColor: Colors.redAccent),
      );
    }
    return kept;
  }
}
