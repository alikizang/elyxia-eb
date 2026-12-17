import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../models/app_settings.dart';
import '../models/exam.dart';
import '../models/school_class.dart';
import '../models/student_result.dart';
import '../services/file_service.dart';
import '../services/pdf_service.dart';
import '../theme/app_colors.dart';
import '../widgets/fullscreen_pdf_viewer.dart';

class PrintReportCardScreen extends StatefulWidget {
  final AppSettings settings;
  final Exam exam;
  final SchoolClass schoolClass;
  final List<StudentResult> results;
  final StudentResult? initialSelectedStudent;

  const PrintReportCardScreen({
    super.key,
    required this.settings,
    required this.exam,
    required this.schoolClass,
    required this.results,
    this.initialSelectedStudent,
  });

  @override
  State<PrintReportCardScreen> createState() => _PrintReportCardScreenState();
}

class _PrintReportCardScreenState extends State<PrintReportCardScreen> {
  bool _isBatchMode = true; // true = toute la classe, false = élève individuel
  StudentResult? _selectedStudent;
  double _zoomWidth = 650; // Largeur par défaut permettant un affichage A5 net et lisible
  bool _includeSignatures = true;

  List<StudentResult> get _printableResults =>
      widget.results.where((r) => r.isRanked).toList();

  StudentResult? _resolveSelectedStudent(List<StudentResult> printable) {
    if (printable.isEmpty) return null;
    if (_selectedStudent != null) {
      final match = printable.cast<StudentResult?>().firstWhere(
            (r) => r != null && r.student.id == _selectedStudent!.student.id,
            orElse: () => null,
          );
      if (match != null) return match;
    }
    return printable.first;
  }

  @override
  void initState() {
    super.initState();
    final printable = _printableResults;
    if (widget.initialSelectedStudent != null && widget.initialSelectedStudent!.isRanked) {
      _isBatchMode = false;
      _selectedStudent = widget.initialSelectedStudent;
    } else if (printable.isNotEmpty) {
      _selectedStudent = printable.first;
    }
  }

  @override
  void didUpdateWidget(covariant PrintReportCardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final printable = _printableResults;
    if (widget.initialSelectedStudent != null &&
        widget.initialSelectedStudent != oldWidget.initialSelectedStudent &&
        widget.initialSelectedStudent!.isRanked) {
      _isBatchMode = false;
      _selectedStudent = widget.initialSelectedStudent;
    } else {
      _selectedStudent = _resolveSelectedStudent(printable);
    }
  }

  void _zoomIn() {
    setState(() {
      if (_zoomWidth < 1300) _zoomWidth += 75;
    });
  }

  void _zoomOut() {
    setState(() {
      if (_zoomWidth > 425) _zoomWidth -= 75;
    });
  }

  void _resetZoom() {
    setState(() {
      _zoomWidth = 650;
    });
  }

  Future<void> _savePdfToFile() async {
    final printable = _printableResults;
    if (printable.isEmpty) return;
    final currentStudent = _resolveSelectedStudent(printable) ?? printable.first;

    try {
      final fileName = _isBatchMode
          ? "Releves_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.pdf"
          : "Releve_${currentStudent.student.tableNumber}_${currentStudent.student.fullName.replaceAll(' ', '_')}.pdf";

      final bytes = _isBatchMode
          ? await PdfService.generateBatchReportCards(
              settings: widget.settings,
              exam: widget.exam,
              results: printable,
              applySignatures: _includeSignatures,
            )
          : await PdfService.generateSingleReportCard(
              settings: widget.settings,
              exam: widget.exam,
              result: currentStudent,
              applySignatures: _includeSignatures,
            );

      final savedPath = await FileService.saveFile(
        dialogTitle: "Enregistrer le relevé de notes en PDF",
        fileName: fileName,
        bytes: bytes,
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Relevé de notes PDF enregistré avec succès : $savedPath"),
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
    final currentStudent = _resolveSelectedStudent(printable) ?? printable.first;

    final title = _isBatchMode
        ? "Relevés de Notes A5 — ${widget.schoolClass.name}"
        : "Relevé de Notes A5 — ${currentStudent.student.fullName}";
    final subtitle = "${widget.exam.title} • Format standard officiel A5 Portrait • Signatures : ${_includeSignatures ? 'Activées' : 'Désactivées'}";
    final fileName = _isBatchMode
        ? "Releves_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.pdf"
        : "Releve_${currentStudent.student.tableNumber}_${currentStudent.student.fullName.replaceAll(' ', '_')}.pdf";

    FullscreenPdfViewer.open(
      context: context,
      title: title,
      subtitle: subtitle,
      pdfFileName: fileName,
      initialPageFormat: PdfPageFormat.a5,
      primaryColor: AppColors.fromHex(widget.settings.primaryColorHex),
      buildPdf: (format) async {
        if (_isBatchMode) {
          return PdfService.generateBatchReportCards(
            settings: widget.settings,
            exam: widget.exam,
            results: printable,
            applySignatures: _includeSignatures,
          );
        } else {
          return PdfService.generateSingleReportCard(
            settings: widget.settings,
            exam: widget.exam,
            result: currentStudent,
            applySignatures: _includeSignatures,
          );
        }
      },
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
              Icon(Icons.description_outlined, size: 46, color: primaryColor),
              const SizedBox(height: 14),
              Text(
                "Aucun relevé A5 à générer",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: primaryColor),
              ),
              const SizedBox(height: 8),
              Text(
                excludedCount > 0
                    ? "$excludedCount candidat(s) inscrit(s) sont absents (totalement ou sur certaines matières) et sont exclus des relevés officiels."
                    : "Aucun candidat classé pour cette classe. Veuillez d'abord saisir les notes.",
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    final currentStudent = _resolveSelectedStudent(printable);
    final zoomPercent = ((_zoomWidth / 650) * 100).round();

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Barre d'options et de contrôle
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Ligne 1 : Titre à gauche + Contrôles de Zoom à droite
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 820;
                    final titleCol = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Impression des Relevés de Notes (Format A5)",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${widget.schoolClass.name} • ${widget.exam.title} • ${printable.length} relevé(s) classé(s)${excludedCount > 0 ? ' ($excludedCount absent(s) exclu(s))' : ''}",
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    );

                    final zoomBar = Container(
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
                            onPressed: _zoomWidth > 425 ? _zoomOut : null,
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
                            onPressed: _zoomWidth < 1300 ? _zoomIn : null,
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
                            onPressed: _savePdfToFile,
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
                    );

                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleCol,
                          const SizedBox(height: 12),
                          zoomBar,
                        ],
                      );
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: titleCol),
                        const SizedBox(width: 16),
                        zoomBar,
                      ],
                    );
                  },
                ),

                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 14),

                // Ligne 2 : Sélecteur de Mode (Ensemble vs Unique) + Choix de l'élève
                LayoutBuilder(
                  builder: (context, constraints) {
                    final modeButton = SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.copy_all_rounded, size: 16),
                          label: Text("Toute la classe (Lot)"),
                        ),
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.person_rounded, size: 16),
                          label: Text("Par élève (Individuel)"),
                        ),
                      ],
                      selected: {_isBatchMode},
                      onSelectionChanged: (val) {
                        setState(() => _isBatchMode = val.first);
                      },
                    );

                    final signaturesSwitch = Container(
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
                    );

                    if (_isBatchMode) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          modeButton,
                          signaturesSwitch,
                        ],
                      );
                    }

                    final studentDropdown = Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<StudentResult>(
                          isExpanded: true,
                          value: currentStudent,
                          icon: Icon(Icons.arrow_drop_down, color: primaryColor),
                          items: printable.map((r) {
                            return DropdownMenuItem<StudentResult>(
                              value: r,
                              child: Text(
                                "[N° ${r.student.tableNumber}] ${r.student.fullName}  •  Moyenne : ${r.averageFormatted}/20  •  Rang : ${r.rankFormatted}",
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (newR) {
                            if (newR != null) {
                              setState(() => _selectedStudent = newR);
                            }
                          },
                        ),
                      ),
                    );

                    if (constraints.maxWidth < 950) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              modeButton,
                              signaturesSwitch,
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: studentDropdown,
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        modeButton,
                        const SizedBox(width: 16),
                        Expanded(child: studentDropdown),
                        const SizedBox(width: 16),
                        signaturesSwitch,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Zone de Prévisualisation interactive PDF (A5) avec support de Zoom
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
                  initialPageFormat: PdfPageFormat.a5,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  actions: [
                    PdfPreviewAction(
                      icon: const Icon(Icons.download_rounded),
                      onPressed: (context, build, pageFormat) => _savePdfToFile(),
                    ),
                    PdfPreviewAction(
                      icon: const Icon(Icons.fullscreen_rounded),
                      onPressed: (context, build, pageFormat) => _openFullscreen(),
                    ),
                  ],
                  pdfFileName: _isBatchMode
                      ? "Releves_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.pdf"
                      : "Releve_${currentStudent?.student.tableNumber}_${currentStudent?.student.fullName.replaceAll(' ', '_')}.pdf",
                  build: (format) async {
                    if (_isBatchMode) {
                      return PdfService.generateBatchReportCards(
                        settings: widget.settings,
                        exam: widget.exam,
                        results: printable,
                        applySignatures: _includeSignatures,
                      );
                    } else {
                      return PdfService.generateSingleReportCard(
                        settings: widget.settings,
                        exam: widget.exam,
                        result: currentStudent ?? printable.first,
                        applySignatures: _includeSignatures,
                      );
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
