import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:xml/xml.dart';

import '../models/file_item.dart';

/// Data extracted from a single PPTX slide.
class SlideData {
  final int slideNumber;
  final List<String> textBlocks;
  final Uint8List? backgroundImage;

  SlideData({
    required this.slideNumber,
    required this.textBlocks,
    this.backgroundImage,
  });

  String get plainText => textBlocks.join('\n');
  bool get isEmpty => textBlocks.every((t) => t.trim().isEmpty);
}

class PptViewerScreen extends StatefulWidget {
  final FileItem file;

  const PptViewerScreen({super.key, required this.file});

  @override
  State<PptViewerScreen> createState() => _PptViewerScreenState();
}

class _PptViewerScreenState extends State<PptViewerScreen> {
  List<SlideData> _slides = [];
  bool _isLoading = true;
  String _errorMessage = '';
  final PageController _pageController = PageController();
  int _currentSlide = 0;

  @override
  void initState() {
    super.initState();
    _parsePptx();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _parsePptx() async {
    try {
      final file = File(widget.file.path);
      final bytes = await file.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);

      // Collect slide XML files sorted by slide number.
      final slideEntries = <int, ArchiveFile>{};
      final imageEntries = <String, ArchiveFile>{};

      for (final entry in archive) {
        final name = entry.name.toLowerCase();
        if (name.startsWith('ppt/slides/slide') && name.endsWith('.xml')) {
          // Extract slide number from filename, e.g. ppt/slides/slide1.xml
          final numStr = name
              .replaceAll('ppt/slides/slide', '')
              .replaceAll('.xml', '');
          final num = int.tryParse(numStr);
          if (num != null) {
            slideEntries[num] = entry;
          }
        } else if (name.startsWith('ppt/media/')) {
          imageEntries[entry.name] = entry;
        }
      }

      final sortedKeys = slideEntries.keys.toList()..sort();
      final slides = <SlideData>[];

      for (final key in sortedKeys) {
        final entry = slideEntries[key]!;
        final content = entry.content as List<int>;
        final xmlString = String.fromCharCodes(content);
        final textBlocks = _extractTextFromSlideXml(xmlString);

        slides.add(SlideData(
          slideNumber: key,
          textBlocks: textBlocks,
        ));
      }

      setState(() {
        _slides = slides;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to parse PPTX: $e';
        _isLoading = false;
      });
    }
  }

  /// Extracts text content from a PPTX slide XML.
  /// Text is stored in <a:t> tags within the DrawingML namespace.
  List<String> _extractTextFromSlideXml(String xmlString) {
    try {
      final document = XmlDocument.parse(xmlString);
      final textBlocks = <String>[];

      // Find all shape tree elements (<p:sp>) which contain text frames.
      // Each shape's text paragraphs are collected into one block.
      final shapeElements = document.findAllElements('p:sp');

      for (final shape in shapeElements) {
        final txBody = shape.findAllElements('p:txBody');
        for (final body in txBody) {
          final paragraphs = body.findAllElements('a:p');
          final shapeText = <String>[];

          for (final para in paragraphs) {
            final runs = para.findAllElements('a:t');
            final paraText = runs.map((r) => r.innerText).join('');
            if (paraText.isNotEmpty) {
              shapeText.add(paraText);
            }
          }

          if (shapeText.isNotEmpty) {
            textBlocks.add(shapeText.join('\n'));
          }
        }
      }

      // Also check for group shapes <p:grpSp>
      if (textBlocks.isEmpty) {
        final allTextNodes = document.findAllElements('a:t');
        final fullText = allTextNodes.map((n) => n.innerText).join(' ');
        if (fullText.trim().isNotEmpty) {
          textBlocks.add(fullText);
        }
      }

      return textBlocks;
    } catch (e) {
      return ['[Error parsing slide: $e]'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.file.name,
          style: const TextStyle(fontSize: 16),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_slides.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '${_currentSlide + 1} / ${_slides.length}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
                        const SizedBox(height: 16),
                        Text(_errorMessage, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                )
              : _slides.isEmpty
                  ? const Center(child: Text('No slides found in this presentation.'))
                  : Column(
                      children: [
                        Expanded(
                          child: PageView.builder(
                            controller: _pageController,
                            itemCount: _slides.length,
                            onPageChanged: (index) {
                              setState(() => _currentSlide = index);
                            },
                            itemBuilder: (context, index) {
                              return _buildSlideCard(_slides[index], theme);
                            },
                          ),
                        ),
                        _buildSlideNavigator(theme),
                      ],
                    ),
    );
  }

  Widget _buildSlideCard(SlideData slide, ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Card(
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [const Color(0xFF1E1E2E), const Color(0xFF2D2D44)]
                  : [Colors.white, const Color(0xFFF5F5FA)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Slide number header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withAlpha(20),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.slideshow, color: theme.colorScheme.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Slide ${slide.slideNumber}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Slide content
              Expanded(
                child: slide.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.image_outlined, size: 48, color: theme.colorScheme.onSurface.withAlpha(80)),
                            const SizedBox(height: 8),
                            Text(
                              'This slide contains no text content\n(may contain images or shapes only)',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface.withAlpha(120),
                              ),
                            ),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: slide.textBlocks.map((block) {
                            // First block is likely the title
                            final isTitle = block == slide.textBlocks.first &&
                                block.length < 100;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                block,
                                style: isTitle
                                    ? theme.textTheme.headlineSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      )
                                    : theme.textTheme.bodyLarge?.copyWith(
                                        height: 1.6,
                                      ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlideNavigator(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton.filled(
            onPressed: _currentSlide > 0
                ? () => _pageController.previousPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    )
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          const SizedBox(width: 12),
          // Dot indicators (show max 10 dots)
          Row(
            children: List.generate(
              _slides.length > 10 ? 10 : _slides.length,
              (index) {
                final dotIndex = _slides.length > 10
                    ? ((_currentSlide / (_slides.length - 1)) * 9).round()
                    : index;
                final isActive = _slides.length > 10
                    ? dotIndex == index
                    : _currentSlide == index;

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: isActive ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: isActive
                        ? theme.colorScheme.primary
                        : theme.colorScheme.primary.withAlpha(60),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          IconButton.filled(
            onPressed: _currentSlide < _slides.length - 1
                ? () => _pageController.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    )
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
