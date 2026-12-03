import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/services/downloads/downloaded_item.dart';
import '../../../../core/services/downloads/downloads_service.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';

/// In-app Google Pixel Material You PDF Viewer for offline course materials
/// and hostel outpasses.
class PdfViewerPage extends ConsumerStatefulWidget {
  final DownloadedItem item;

  const PdfViewerPage({
    super.key,
    required this.item,
  });

  @override
  ConsumerState<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends ConsumerState<PdfViewerPage> {
  final PdfViewerController _controller = PdfViewerController();
  int _currentPage = 1;
  int _totalPages = 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top Pixel App Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                12,
                AppSpacing.gutter,
                10,
              ),
              child: Row(
                children: [
                  RoundedIconButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.item.title,
                          style: context.rowTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${widget.item.fileName} · ${widget.item.formattedSize}',
                          style: context.meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (_totalPages > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: AppRadii.pillBorder,
                      ),
                      child: Text(
                        '$_currentPage / $_totalPages',
                        style: context.meta.copyWith(
                          color: colors.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  RoundedIconButton(
                    icon: Icons.ios_share_rounded,
                    tintColor: colors.primaryContainer,
                    onTap: () => ref
                        .read(downloadsServiceProvider)
                        .shareOrOpen(widget.item),
                  ),
                ],
              ),
            ),

            // PDF Document Canvas
            Expanded(
              child: PdfViewer.file(
                widget.item.filePath,
                controller: _controller,
                params: PdfViewerParams(
                  backgroundColor: context.canvasColor,
                  onViewerReady: (document, controller) {
                    if (mounted) {
                      setState(() {
                        _totalPages = document.pages.length;
                        _currentPage = controller.pageNumber ?? 1;
                      });
                    }
                  },
                  onPageChanged: (pageNumber) {
                    if (mounted && pageNumber != null) {
                      setState(() => _currentPage = pageNumber);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
