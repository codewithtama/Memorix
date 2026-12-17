import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Halaman layar penuh untuk melihat foto kenangan secara utuh dan dapat diperbesar.
class FotoFullscreenPage extends StatefulWidget {
  const FotoFullscreenPage({
    super.key,
    required this.fotos,
    this.initialIndex = 0,
  });

  final List<Uint8List> fotos;
  final int initialIndex;

  @override
  State<FotoFullscreenPage> createState() => _FotoFullscreenPageState();
}

class _FotoFullscreenPageState extends State<FotoFullscreenPage> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.fotos.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            PageView.builder(
              controller: _pageController,
              itemCount: widget.fotos.length,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
              },
              itemBuilder: (context, index) {
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.memory(
                      widget.fotos[index],
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 12,
              left: 12,
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(),
                tooltip: 'Tutup',
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            if (widget.fotos.length > 1)
              Positioned(
                top: 18,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_currentIndex + 1} / ${widget.fotos.length}',
                    style: textTheme.labelMedium?.copyWith(color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
