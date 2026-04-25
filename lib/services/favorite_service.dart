import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class FavoriteService {
  static const _fileName = 'favorites.json';

  Future<File> get _storageFile async {
    final directory = await getApplicationSupportDirectory();
    final file = File('${directory.path}/$_fileName');
    if (!file.existsSync()) {
      await file.create(recursive: true);
      await file.writeAsString(jsonEncode(<String>[]));
    }
    return file;
  }

  Future<Set<String>> loadFavorites() async {
    try {
      final file = await _storageFile;
      final content = await file.readAsString();
      final decoded = jsonDecode(content) as List<dynamic>;
      return decoded.whereType<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> saveFavorites(Set<String> favorites) async {
    final file = await _storageFile;
    await file.writeAsString(jsonEncode(favorites.toList()));
  }
}
