import 'dart:io';

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../models/file_item.dart';

class PdfViewerScreen extends StatelessWidget {
  final FileItem file;

  const PdfViewerScreen({super.key, required this.file});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(file.name)),
      body: SafeArea(
        child: SfPdfViewer.file(File(file.path)),
      ),
    );
  }
}
