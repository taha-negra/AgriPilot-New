// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'browser_photo_file.dart';

Future<BrowserPhotoFile?> pickBrowserPhoto() {
  final completer = Completer<BrowserPhotoFile?>();
  final input = html.FileUploadInputElement()
    ..accept = 'image/jpeg,image/png,image/webp'
    ..multiple = false;

  input.style.display = 'none';
  html.document.body?.append(input);

  void complete(BrowserPhotoFile? file) {
    if (!completer.isCompleted) {
      completer.complete(file);
    }
    input.remove();
  }

  void fail(Object error) {
    if (!completer.isCompleted) {
      completer.completeError(error);
    }
    input.remove();
  }

  input.onChange.first.then((_) {
    final files = input.files;
    if (files == null || files.isEmpty) {
      complete(null);
      return;
    }

    final file = files.first;
    final reader = html.FileReader();

    reader.onError.first.then((_) {
      fail('Impossible de lire le fichier sélectionné.');
    });

    reader.onLoadEnd.first.then((_) {
      final result = reader.result;
      if (result is! ByteBuffer) {
        fail('Le navigateur n’a pas retourné une image lisible.');
        return;
      }
      complete(
        BrowserPhotoFile(
          bytes: Uint8List.view(result),
          fileName: file.name,
          mimeType: file.type.isEmpty ? null : file.type,
        ),
      );
    });

    reader.readAsArrayBuffer(file);
  });

  input.click();
  return completer.future.timeout(
    const Duration(minutes: 2),
    onTimeout: () {
      input.remove();
      return null;
    },
  );
}
