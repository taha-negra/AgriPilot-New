/// Remet un fichier à l'utilisateur : téléchargement dans le navigateur, choix
/// du dossier sur téléphone et sur ordinateur.
library;

export 'file_saver_io.dart' if (dart.library.js_interop) 'file_saver_web.dart';
