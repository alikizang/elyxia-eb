import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../models/app_settings.dart';
import '../models/exam.dart';
import '../models/school_class.dart';
import '../models/student_result.dart';
import '../models/subject.dart';
import '../services/file_service.dart';
import '../services/pdf_service.dart';
import '../theme/app_colors.dart';
import '../widgets/fullscreen_pdf_viewer.dart';

class PrintPvScreen extends StatefulWidget {
  final AppSettings settings;
  final Exam exam;
  final SchoolClass schoolClass;
  final List<Subject> subjects;
  final List<StudentResult> results;

  const PrintPvScreen({
    super.key,
    required this.settings,
    required this.exam,
    required this.schoolClass,
    required this.subjects,
    required this.results,
  });

  @override
  State<PrintPvScreen> createState() => _PrintPvScreenState();
}

class _PrintPvScreenState extends State<PrintPvScreen> {
  double _zoomWidth = 950; // Largeur par défaut pour A4 Paysage
  bool _includeSignatures = true;

  void _zoomIn() {
    setState(() {
      if (_zoomWidth < 1800) _zoomWidth += 100;
    });
  }

  void _zoomOut() {
    setState(() {
      if (_zoomWidth > 600) _zoomWidth -= 100;
    });
  }

  void _resetZoom() {
    setState(() {
      _zoomWidth = 950;
    });
  }

  List<StudentResult> get _printableResults =>
      widget.results.where((r) => r.isRanked).toList();

  Future<void> _savePvToFile() async {
    final printable = _printableResults;
    if (printable.isEmpty) return;

    try {
      final fileName = "PV_Deliberation_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.pdf";
      final bytes = await PdfService.generatePvReport(
        settings: widget.settings,
        exam: widget.exam,
        schoolClass: widget.schoolClass,
        subjects: widget.subjects,
        results: widget.results,
        applySignatures: _includeSignatures,
      );

      final savedPath = await FileService.saveFile(
        dialogTitle: "Enregistrer le Procès-Verbal en PDF",
        fileName: fileName,
        bytes: bytes,
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Procès-Verbal PDF enregistré avec succès : $savedPath"),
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
    }
  }

  void _openFullscreen() {
    final printable = _printableResults;
    if (printable.isEmpty) return;

    final title = "Procès-Verbal de Délibération — ${widget.schoolClass.name}";
    final subtitle = "${widget.exam.title} • Format standard officiel A4 Paysage • Signatures : ${_includeSignatures ? 'Activées' : 'Désactivées'}";
    final fileName = "PV_Deliberation_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.pdf";

    FullscreenPdfViewer.open(
      context: context,
      title: title,
      subtitle: subtitle,
      pdfFileName: fileName,
      initialPageFormat: PdfPageFormat.a4.landscape,
      primaryColor: AppColors.fromHex(widget.settings.primaryColorHex),
      buildPdf: (format) => PdfService.generatePvReport(
        settings: widget.settings,
        exam: widget.exam,
        schoolClass: widget.schoolClass,
        subjects: widget.subjects,
        results: widget.results,
        applySignatures: _includeSignatures,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final printable = _printableResults;
    final excludedCount = widget.results.length - printable.length;
    final primaryColor = AppColors.fromHex(widget.settings.primaryColorHex);

    if (printable.isEmpty) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.all(28),
          margin: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.table_chart_outlined, size: 46, color: primaryColor),
              const SizedBox(height: 14),
              Text(
                "Aucun Procès-Verbal (PV) à générer",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: primaryColor),
              ),
              const SizedBox(height: 8),
              Text(
                excludedCount > 0
                    ? "$excludedCount candidat(s) inscrit(s) sont absents (totalement ou sur certaines matières) et ne figurent pas sur le Procès-Verbal."
                    : "Aucun candidat classé pour cette classe. Veuillez d'abord saisir les notes.",
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    final zoomPercent = ((_zoomWidth / 950) * 100).round();

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête avec Zoom
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
              ],
            ),
            child: Builder(
              builder: (context) {

                final titleCol = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Procès-Verbal de Délibération (Format A4 Paysage)",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${widget.schoolClass.name} (${widget.schoolClass.examType}) • ${widget.exam.title} • ${printable.length} classé(s)${excludedCount > 0 ? ' • $excludedCount absent(s) exclu(s)' : ''}",
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                );

                final controls = Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Interrupteur Signatures Numérisées
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.draw_rounded, size: 16, color: primaryColor),
                          const SizedBox(width: 6),
                          const Text("Signatures numérisées", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(width: 6),
                          Switch(
                            value: _includeSignatures,
                            activeThumbColor: primaryColor,
                            onChanged: (val) => setState(() => _includeSignatures = val),
                          ),
                        ],
                      ),
                    ),

                    // Barre de Zoom
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.zoom_in, size: 18, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(Icons.remove, size: 16),
                            tooltip: "Dézoomer",
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            onPressed: _zoomWidth > 600 ? _zoomOut : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              "$zoomPercent %",
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add, size: 16),
                            tooltip: "Zoomer",
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            onPressed: _zoomWidth < 1800 ? _zoomIn : null,
                          ),
                          const SizedBox(width: 4),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: _resetZoom,
                            child: const Text("100%", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                          Container(height: 18, width: 1, color: AppColors.border, margin: const EdgeInsets.symmetric(horizontal: 6)),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.download_rounded, size: 16),
                            label: const Text("Enregistrer PDF", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            onPressed: _savePvToFile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: primaryColor,
                              side: BorderSide(color: primaryColor),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              elevation: 0,
                            ),
                          ),
                          const SizedBox(width: 6),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.fullscreen_rounded, size: 16),
                            label: const Text("Plein écran", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            onPressed: _openFullscreen,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleCol,
                    const SizedBox(height: 12),
                    controls,
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Visualiseur PDF A4 Paysage
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: PdfPreview(
                  maxPageWidth: _zoomWidth,
                  initialPageFormat: PdfPageFormat.a4.landscape,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  actions: [
                    PdfPreviewAction(
                      icon: const Icon(Icons.download_rounded),
                      onPressed: (context, build, pageFormat) => _savePvToFile(),
                    ),
                    PdfPreviewAction(
                      icon: const Icon(Icons.fullscreen_rounded),
                      onPressed: (context, build, pageFormat) => _openFullscreen(),
                    ),
                  ],
                  pdfFileName: "PV_Deliberation_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.pdf",
                  build: (format) => PdfService.generatePvReport(
                    settings: widget.settings,
                    exam: widget.exam,
                    schoolClass: widget.schoolClass,
                    subjects: widget.subjects,
                    results: widget.results,
                    applySignatures: _includeSignatures,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
