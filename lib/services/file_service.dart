import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/file_item.dart';

class FileService {
  Future<List<FileItem>> scanAllFiles() async {
    if (Platform.isAndroid) {
      await _requestStoragePermission();
    }

    final rootPaths = await _discoverRootPaths();
    if (rootPaths.isEmpty) {
      return [];
    }

    final rawItems = await compute(_scanPaths, rootPaths);
    final items = rawItems
        .map(FileItem.fromMap)
        .toList()
      ..sort((a, b) => b.modified.compareTo(a.modified));
    return items;
  }

  /// Requests the appropriate storage permission based on Android SDK version.
  ///
  /// - Android 13+ (API 33+): Uses granular READ_MEDIA_* permissions.
  /// - Android 11–12 (API 30–32): Uses MANAGE_EXTERNAL_STORAGE for full
  ///   access, with READ_EXTERNAL_STORAGE as a fallback.
  /// - Android 10 and below (API ≤ 29): Uses READ_EXTERNAL_STORAGE.
  ///
  /// Opens app settings if the permission is permanently denied so the user
  /// can grant it without reinstalling the app.
  Future<void> _requestStoragePermission() async {
    // Determine Android SDK version via the environment variable set by Gradle.
    // We check MANAGE_EXTERNAL_STORAGE availability as a proxy for API 30+.
    final manageStatus = await Permission.manageExternalStorage.status;

    // --- Android 11+ (API 30+): Try MANAGE_EXTERNAL_STORAGE first ---
    if (manageStatus != PermissionStatus.permanentlyDenied) {
      final manageResult = await Permission.manageExternalStorage.request();
      if (manageResult.isGranted) return; // Full access granted, done.
    }

    // --- Android 13+ (API 33+): Try granular media permissions ---
    final mediaPermissions = [
      Permission.photos,   // READ_MEDIA_IMAGES
      Permission.videos,   // READ_MEDIA_VIDEO
      Permission.audio,    // READ_MEDIA_AUDIO
    ];
    final mediaStatuses = await mediaPermissions.request();
    final anyMediaGranted = mediaStatuses.values.any((s) => s.isGranted);
    if (anyMediaGranted) return;

    // --- Legacy fallback: READ_EXTERNAL_STORAGE (Android ≤ 12) ---
    final storageStatus = await Permission.storage.status;
    if (storageStatus.isPermanentlyDenied) {
      // User has permanently denied — send them to settings.
      await openAppSettings();
      throw Exception(
        'Storage permission permanently denied. '
        'Please enable it in Settings → App Info → Permissions.',
      );
    }

    final storageResult = await Permission.storage.request();
    if (storageResult.isGranted) return;

    // All permission attempts failed.
    throw Exception(
      'Storage permission denied. Please allow access to scan device storage.',
    );
  }

  Future<List<String>> _discoverRootPaths() async {
    final roots = <String>{};
    if (Platform.isAndroid) {
      final defaultPaths = <String>{'/storage/emulated/0', '/sdcard'};
      for (final path in defaultPaths) {
        final directory = Directory(path);
        if (directory.existsSync()) {
          roots.add(directory.path);
        }
      }

      try {
        final externalDir = await getExternalStorageDirectory();
        if (externalDir != null) {
          final path = externalDir.path.split('/Android').first;
          if (path.isNotEmpty) {
            roots.add(path);
          }
        }
      } catch (_) {
        // Fallback if path discovery fails.
      }
    }

    return roots.toList();
  }
}

List<Map<String, dynamic>> _scanPaths(List<String> rootPaths) {
  final items = <Map<String, dynamic>>[];
  for (final path in rootPaths) {
    final root = Directory(path);
    if (!root.existsSync()) {
      continue;
    }
    _collectFiles(root, items);
  }
  return items;
}

void _collectFiles(Directory directory, List<Map<String, dynamic>> items) {
  try {
    for (final entity in directory.listSync(followLinks: false)) {
      if (entity is File) {
        final extension = entity.path.split('.').last.toLowerCase();
        if (supportedExtensions.contains(extension)) {
          final stat = entity.statSync();
          items.add({
            'path': entity.path,
            'name': entity.uri.pathSegments.last,
            'size': stat.size,
            'modified': stat.modified.toIso8601String(),
            'extension': extension,
          });
        }
      } else if (entity is Directory) {
        if (_shouldSkipDirectory(entity.path)) {
          continue;
        }
        _collectFiles(entity, items);
      }
    }
  } catch (_) {
    // Ignore directories we cannot open.
  }
}

bool _shouldSkipDirectory(String path) {
  final normalized = path.replaceAll('\\', '/');
  final skipFolders = <String>[
    '/Android',
    '/data',
    '/proc',
    '/sys',
    '/mnt/obb',
    '/mnt/secure',
    '/storage/emulated/0/Android',
    '/storage/emulated/0/Android/data',
    '/storage/emulated/0/Android/obb',
  ];
  return skipFolders.any((folder) => normalized.contains(folder));
}
