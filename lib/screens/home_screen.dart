import 'dart:io';

import 'package:fileviewer/common/admob_helper.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../models/file_item.dart';
import '../services/file_service.dart';
import '../services/favorite_service.dart';
import '../utils/file_utils.dart';
import '../widgets/file_card.dart';
import 'pdf_viewer_screen.dart';
import 'table_viewer_screen.dart';

const categoryLabels = ['All', 'PDF', 'Excel', 'CSV', 'PPT'];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FileService _fileService = FileService();
  final FavoriteService _favoriteService = FavoriteService();
  final TextEditingController _searchController = TextEditingController();

  List<FileItem> _allFiles = [];
  Set<String> _favoritePaths = {};
  bool _isLoading = true;
  bool _refreshing = false;
  String _errorMessage = '';
  int _bottomIndex = 0;
  String _selectedCategory = 'All';
 BannerAd? _bannerAd;
  bool _isAdLoaded = false;
  @override
  void initState() {
    super.initState();
    _loadInitialData();
      Future.delayed(const Duration(seconds: 1), () {
    if (!mounted) return;

    final width = MediaQuery.of(context).size.width.toInt();

    _bannerAd = BannerAd(
      size: AdSize(width: width - 27, height: 220),
      adUnitId: AdmobHelper.bannerAdUnitId, // তোমার helper থেকে নাও
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) return;
          setState(() {
            _isAdLoaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          print('Ad failed: $error');
        },
      ),
    );

    _bannerAd!.load(); // 🔥 MUST
  });
  }

void dispose() {
  _bannerAd?.dispose();
  super.dispose();
}
  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    await Future.wait([_loadFavorites(), _refreshFiles()]);
    setState(() => _isLoading = false);
  }

  Future<void> _loadFavorites() async {
    final favorites = await _favoriteService.loadFavorites();
    setState(() {
      _favoritePaths = favorites;
    });
  }

  Future<void> _refreshFiles() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _errorMessage = '';
    });
    try {
      final files = await _fileService.scanAllFiles();
      setState(() {
        _allFiles = files;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    } finally {
      setState(() {
        _refreshing = false;
      });
    }
  }

  Future<void> _toggleFavorite(FileItem file) async {
    final isFavorite = _favoritePaths.contains(file.path);
    final updated = Set<String>.from(_favoritePaths);
    if (isFavorite) {
      updated.remove(file.path);
    } else {
      updated.add(file.path);
    }
    await _favoriteService.saveFavorites(updated);
    setState(() {
      _favoritePaths = updated;
    });
  }

  Future<void> _deleteFile(FileItem file) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete file'),
          content: const Text(
            'Delete this file from device? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirm != true) return;
    try {
      final fileEntity = File(file.path);
      if (await fileEntity.exists()) {
        await fileEntity.delete();
      }
      final updated = _allFiles
          .where((item) => item.path != file.path)
          .toList();
      final favoriteUpdate = Set<String>.from(_favoritePaths)
        ..remove(file.path);
      await _favoriteService.saveFavorites(favoriteUpdate);
      setState(() {
        _allFiles = updated;
        _favoritePaths = favoriteUpdate;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not delete file: $e')));
      }
    }
  }

  Future<void> _shareFile(FileItem file) async {
    try {
      await Share.shareXFiles([XFile(file.path)], text: file.name);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Share failed: $e')));
      }
    }
  }

  void _openFile(FileItem file) {
    if (file.type == FileType.pdf) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => PdfViewerScreen(file: file)));
      return;
    }
    if (file.type == FileType.csv || file.type == FileType.excel) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => TableViewerScreen(file: file)));
      return;
    }
    OpenFilex.open(file.path);
  }

  List<FileItem> _applySearchAndCategory(List<FileItem> input) {
    final query = _searchController.text.toLowerCase().trim();
    return input.where((file) {
      final matchesCategory =
          _selectedCategory == 'All' ||
          labelForFileType(file.type) == _selectedCategory;
      final matchesSearch =
          query.isEmpty || file.name.toLowerCase().contains(query);
      return matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _errorMessage.isNotEmpty
        ? _buildErrorWidget()
        : _buildCurrentPage(theme);

    return Scaffold(
      appBar: AppBar(
        title: const Text('All File Viewer'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refreshFiles),
        ],
      ),
      body: RefreshIndicator(onRefresh: _refreshFiles, child: content),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _bottomIndex,
        onTap: (value) => setState(() => _bottomIndex = value),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'Recent'),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite),
            label: 'Favorites',
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    final theme = Theme.of(context);
    final isPermissionError = _errorMessage.toLowerCase().contains(
      'permission',
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isPermissionError
                  ? Icons.folder_off_rounded
                  : Icons.error_outline_rounded,
              size: 64,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              isPermissionError
                  ? 'Storage Access Required'
                  : 'Something went wrong',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isPermissionError
                  ? 'This app needs storage permission to scan and display files on your device.'
                  : _errorMessage,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _loadInitialData,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
            if (isPermissionError) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => openAppSettings(),
                icon: const Icon(Icons.settings),
                label: const Text('Open Settings'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentPage(ThemeData theme) {
    switch (_bottomIndex) {
      case 1:
        return _buildRecentPage(theme);
      case 2:
        return _buildFavoritesPage(theme);
      default:
        return _buildHomePage(theme);
    }
  }

  Widget _buildHomePage(ThemeData theme) {
    final filteredFiles = _applySearchAndCategory(_allFiles);
    final recentFiles = _allFiles.take(3).toList();

    return ListView(
      padding: const EdgeInsets.only(top: 16, bottom: 80),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search files by name',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              prefixIcon: const Icon(Icons.search),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildCategoryChips(),
        const SizedBox(height: 24),
        if (recentFiles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Recent files',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        if (recentFiles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(children: recentFiles.map(_buildQuickTile).toList()),
          ),

       _isAdLoaded && _bannerAd != null
        ? Container(
            width: double.infinity,
            height: _bannerAd!.size.height.toDouble(),
            alignment: Alignment.center,
            child: AdWidget(ad: _bannerAd!),
          )
        : const SizedBox(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'All files',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (filteredFiles.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No files found yet. Pull down to refresh.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          )
        else
          ...filteredFiles.map(
            (file) => FileCard(
              file: file,
              isFavorite: _favoritePaths.contains(file.path),
              onTap: () => _openFile(file),
              onMenuAction: (action) => _handleMenuAction(action, file),
            ),
          ),
      ],
    );
  }

  Widget _buildRecentPage(ThemeData theme) {
    final recentFiles = _allFiles.take(20).toList();
    return recentFiles.isEmpty
        ? Center(
            child: Text(
              'No recent files available.',
              style: theme.textTheme.bodyLarge,
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.only(bottom: 80, top: 16),
            itemCount: recentFiles.length,
            itemBuilder: (context, index) {
              final file = recentFiles[index];
              return FileCard(
                file: file,
                isFavorite: _favoritePaths.contains(file.path),
                onTap: () => _openFile(file),
                onMenuAction: (action) => _handleMenuAction(action, file),
              );
            },
          );
  }

  Widget _buildFavoritesPage(ThemeData theme) {
    final favoriteFiles = _allFiles
        .where((file) => _favoritePaths.contains(file.path))
        .toList();
    return favoriteFiles.isEmpty
        ? Center(
            child: Text(
              'No favorites yet. Mark files as favorite to see them here.',
              style: theme.textTheme.bodyLarge,
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.only(bottom: 80, top: 16),
            itemCount: favoriteFiles.length,
            itemBuilder: (context, index) {
              final file = favoriteFiles[index];
              return FileCard(
                file: file,
                isFavorite: true,
                onTap: () => _openFile(file),
                onMenuAction: (action) => _handleMenuAction(action, file),
              );
            },
          );
  }

  Widget _buildQuickTile(FileItem file) {
    return InkWell(
      onTap: () => _openFile(file),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: Colors.blue.withAlpha((0.12 * 255).round()),
          child: Icon(iconForFileType(file.type), color: Colors.blue),
        ),
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(labelForFileType(file.type)),
        trailing: Text(formatBytes(file.size)),
      ),
    );
  }

  Widget _buildCategoryChips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: categoryLabels.map((label) {
          final selected = label == _selectedCategory;
          return ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => setState(() => _selectedCategory = label),
          );
        }).toList(),
      ),
    );
  }

  void _handleMenuAction(FileMenuAction action, FileItem file) {
    switch (action) {
      case FileMenuAction.open:
        _openFile(file);
        break;
      case FileMenuAction.share:
        _shareFile(file);
        break;
      case FileMenuAction.delete:
        _deleteFile(file);
        break;
      case FileMenuAction.toggleFavorite:
        _toggleFavorite(file);
        break;
    }
  }
}
