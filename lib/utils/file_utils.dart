import 'package:flutter/material.dart';
import '../models/file_item.dart';

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var index = 0;
  double size = bytes.toDouble();
  while (size >= 1024 && index < units.length - 1) {
    size /= 1024;
    index += 1;
  }
  return '${size.toStringAsFixed(size < 10 ? 2 : 0)} ${units[index]}';
}

IconData iconForFileType(FileType type) {
  switch (type) {
    case FileType.pdf:
      return Icons.picture_as_pdf;
    case FileType.excel:
      return Icons.grid_on;
    case FileType.csv:
      return Icons.table_chart;
    case FileType.ppt:
      return Icons.slideshow;
    case FileType.unknown:
      return Icons.insert_drive_file;
  }
}

Color colorForFileType(FileType type, ThemeData theme) {
  switch (type) {
    case FileType.pdf:
      return Colors.redAccent;
    case FileType.excel:
      return Colors.green.shade700;
    case FileType.csv:
      return Colors.orange.shade700;
    case FileType.ppt:
      return Colors.deepPurple;
    case FileType.unknown:
      return theme.colorScheme.primary;
  }
}

String labelForFileType(FileType type) {
  switch (type) {
    case FileType.pdf:
      return 'PDF';
    case FileType.excel:
      return 'Excel';
    case FileType.csv:
      return 'CSV';
    case FileType.ppt:
      return 'PPT';
    case FileType.unknown:
      return 'File';
  }
}
