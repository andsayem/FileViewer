import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';

import '../models/file_item.dart';

class TableViewerScreen extends StatefulWidget {
  final FileItem file;

  const TableViewerScreen({super.key, required this.file});

  @override
  State<TableViewerScreen> createState() => _TableViewerScreenState();
}

class _TableViewerScreenState extends State<TableViewerScreen> {
  late final Future<List<List<String>>> _tableData;

  @override
  void initState() {
    super.initState();
    _tableData = _loadTableData();
  }

  Future<List<List<String>>> _loadTableData() async {
    final file = File(widget.file.path);
    if (!(await file.exists())) {
      return [];
    }

    if (widget.file.type == FileType.csv) {
      final content = await file.readAsString();
      return _parseCsv(content);
    }

    final bytes = await file.readAsBytes();
    final excel = Excel.decodeBytes(bytes);
    final sheets = excel.tables.keys.toList();
    if (sheets.isEmpty) {
      return [];
    }

    final table = excel.tables[sheets.first]!;
    final rows = <List<String>>[];
    for (final excelRow in table.rows) {
      rows.add(excelRow.map((cell) => cell?.value?.toString() ?? '').toList());
    }
    return rows;
  }

  List<List<String>> _parseCsv(String content) {
    final lines = const LineSplitter().convert(content);
    final rows = <List<String>>[];
    for (final line in lines) {
      rows.add(_splitCsv(line));
    }
    return rows;
  }

  List<String> _splitCsv(String line) {
    final values = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i += 1;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        values.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    values.add(buffer.toString());
    return values;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.file.name)),
      body: FutureBuilder<List<List<String>>>(
        future: _tableData,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Failed to load table: ${snapshot.error}'));
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('No table data available.'));
          }

          final header = rows.first;
          final contentRows = rows.length > 100 ? rows.sublist(1, 100) : rows.sublist(1);

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: header.length * 160.0,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.primary.withAlpha((0.12 * 255).round())),
                      columns: header
                          .map((column) => DataColumn(label: Text(column.isEmpty ? 'Column' : column, style: const TextStyle(fontWeight: FontWeight.w600))))
                          .toList(),
                      rows: contentRows
                          .map((row) => DataRow(cells: row.map((cell) => DataCell(Text(cell))).toList()))
                          .toList(),
                    ),
                  ),
                  if (rows.length > 101)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text('Showing first 100 rows of ${rows.length - 1}.', style: Theme.of(context).textTheme.bodySmall),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
