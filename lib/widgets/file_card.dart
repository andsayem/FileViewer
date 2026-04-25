import 'package:flutter/material.dart';

import '../models/file_item.dart';
import '../utils/file_utils.dart';

enum FileMenuAction { open, share, delete, toggleFavorite }

class FileCard extends StatelessWidget {
  final FileItem file;
  final bool isFavorite;
  final ValueChanged<FileMenuAction> onMenuAction;
  final VoidCallback onTap;

  const FileCard({
    super.key,
    required this.file,
    required this.isFavorite,
    required this.onMenuAction,
    required this.onTap,
  });

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final modifiedText = _formatDate(file.modified);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: colorForFileType(file.type, theme).withAlpha((0.16 * 255).round()),
                child: Icon(iconForFileType(file.type), color: colorForFileType(file.type, theme), size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(file.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('${labelForFileType(file.type)} • ${formatBytes(file.size)}', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(modifiedText, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha((0.65 * 255).round()))),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () async {
                  final selected = await showMenu<FileMenuAction>(
                    context: context,
                    position: const RelativeRect.fromLTRB(1000, 80, 0, 0),
                    items: [
                      const PopupMenuItem(value: FileMenuAction.open, child: Text('Open')),
                      const PopupMenuItem(value: FileMenuAction.share, child: Text('Share')),
                      PopupMenuItem(value: FileMenuAction.toggleFavorite, child: Text(isFavorite ? 'Remove favorite' : 'Add favorite')),
                      const PopupMenuItem(value: FileMenuAction.delete, child: Text('Delete')),
                    ],
                  );
                  if (selected != null) {
                    onMenuAction(selected);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
