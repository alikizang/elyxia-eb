import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import '../services/file_service.dart';
import '../theme/app_colors.dart';

class FullscreenPdfViewer extends StatefulWidget {
  final String title;
  final String subtitle;
  final String pdfFileName;
  final PdfPageFormat initialPageFormat;
  final Future<Uint8List> Function(PdfPageFormat format) buildPdf;
  final Color? primaryColor;

  const FullscreenPdfViewer({
    super.key,
    required this.title,
    required this.subtitle,
    required this.pdfFileName,
    required this.initialPageFormat,
    required this.buildPdf,
    this.primaryColor,
  });

  static Future<void> open({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String pdfFileName,
    required PdfPageFormat initialPageFormat,
    required Future<Uint8List> Function(PdfPageFormat format) buildPdf,
    Color? primaryColor,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => FullscreenPdfViewer(
          title: title,
          subtitle: subtitle,
          pdfFileName: pdfFileName,
          initialPageFormat: initialPageFormat,
          buildPdf: buildPdf,
          primaryColor: primaryColor,
        ),
      ),
    );
  }

  @override
  State<FullscreenPdfViewer> createState() => _FullscreenPdfViewerState();
}

class _FullscreenPdfViewerState extends State<FullscreenPdfViewer> {
  late double _zoomWidth;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _resetZoom();
  }

  void _zoomIn() => setState(() => _zoomWidth = (_zoomWidth + 120).clamp(500, 2600));
  void _zoomOut() => setState(() => _zoomWidth = (_zoomWidth - 120).clamp(500, 2600));
  void _resetZoom() {
    setState(() {
      _zoomWidth = widget.initialPageFormat == PdfPageFormat.a5 ? 780 : 1150;
    });
  }

  Future<void> _savePdf() async {
    setState(() => _isSaving = true);
    try {
      final bytes = await widget.buildPdf(widget.initialPageFormat);
      final savedPath = await FileService.saveFile(
        dialogTitle: "Enregistrer le document en PDF",
        fileName: widget.pdfFileName,
        bytes: bytes,
      );
      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Document PDF enregistré avec succès : $savedPath"),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Erreur lors de l'enregistrement PDF : $e"),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.primaryColor ?? AppColors.primary;
    final zoomPercent = ((_zoomWidth / (widget.initialPageFormat == PdfPageFormat.a5 ? 780 : 1150)) * 100).round();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: const Color(0xFF0F172A),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1E293B),
            foregroundColor: Colors.white,
            elevation: 3,
            leading: IconButton(
              icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white, size: 24),
              tooltip: "Quitter le plein écran (Échap)",
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                Text(
                  widget.subtitle,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            actions: [
              // Zoom Controls
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.zoom_in, size: 16, color: Colors.white70),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.remove, size: 16, color: Colors.white),
                      tooltip: "Dézoomer",
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: _zoomWidth > 520 ? _zoomOut : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        "$zoomPercent %",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add, size: 16, color: Colors.white),
                      tooltip: "Zoomer",
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: _zoomWidth < 2500 ? _zoomIn : null,
                    ),
                    const SizedBox(width: 4),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: _resetZoom,
                      child: const Text("100%", style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: _isSaving
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.download_rounded, size: 16),
                label: const Text("Enregistrer PDF"),
                onPressed: _isSaving ? null : _savePdf,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.15),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text("Fermer"),
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: PdfPreview(
              maxPageWidth: _zoomWidth,
              initialPageFormat: widget.initialPageFormat,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              pdfFileName: widget.pdfFileName,
              build: widget.buildPdf,
            ),
          ),
        ),
      ),
    );
  }
}
