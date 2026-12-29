import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Renvoie faux si l'utilisateur referme la fenêtre sans enregistrer.
Future<bool> saveFile(
  Uint8List bytes, {
  required String name,
  required String mimeType,
}) async {
  // Sur ordinateur, la fenêtre ne fait que choisir l'endroit.
  final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'Enregistrer le fichier',
    fileName: name,
    bytes: isDesktop ? null : bytes,
  );
  if (path == null) return false;
  if (isDesktop) await File(path).writeAsBytes(bytes);
  return true;
}
