import 'dart:io';

enum FileType { pdf, excel, csv, ppt, unknown }

const supportedExtensions = <String>{
  'pdf',
  'xls',
  'xlsx',
  'csv',
  'ppt',
  'pptx',
};

FileType fileTypeFromExtension(String extension) {
  final ext = extension.toLowerCase();
  if (ext == 'pdf') return FileType.pdf;
  if (ext == 'csv') return FileType.csv;
  if (ext == 'ppt' || ext == 'pptx') return FileType.ppt;
  if (ext == 'xls' || ext == 'xlsx') return FileType.excel;
  return FileType.unknown;
}

class FileItem {
  final String path;
  final String name;
  final int size;
  final DateTime modified;
  final FileType type;

  FileItem({
    required this.path,
    required this.name,
    required this.size,
    required this.modified,
    required this.type,
  });

  String get extension => path.split('.').last.toLowerCase();

  factory FileItem.fromMap(Map<String, dynamic> map) {
    return FileItem(
      path: map['path'] as String,
      name: map['name'] as String,
      size: map['size'] as int,
      modified: DateTime.parse(map['modified'] as String),
      type: fileTypeFromExtension(map['extension'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'path': path,
      'name': name,
      'size': size,
      'modified': modified.toIso8601String(),
      'extension': extension,
    };
  }

  File get file => File(path);
}
