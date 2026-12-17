import 'dart:convert' show utf8;
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/exam.dart';
import '../models/school_class.dart';
import '../models/student_result.dart';
import '../models/subject.dart';
import '../services/calculation_service.dart';
import '../services/csv_service.dart';
import '../services/excel_service.dart';
import '../services/file_service.dart';
import '../services/pdf_service.dart';
import '../theme/app_colors.dart';

class ResultsScreen extends StatefulWidget {
  final AppSettings? settings;
  final Exam exam;
  final SchoolClass schoolClass;
  final List<Subject> subjects;
  final List<StudentResult> results;
  final Function(StudentResult) onPreviewSingleStudent;
  final VoidCallback onPreviewAllStudentsA5;
  final VoidCallback onPreviewPvA4;

  const ResultsScreen({
    super.key,
    required this.settings,
    required this.exam,
    required this.schoolClass,
    required this.subjects,
    required this.results,
    required this.onPreviewSingleStudent,
    required this.onPreviewAllStudentsA5,
    required this.onPreviewPvA4,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  String _searchQuery = '';
  String _filterDecision = 'ALL'; // ALL, ADMIS, AJOURNE

  @override
  Widget build(BuildContext context) {
    final stats = CalculationService.computeStatistics(widget.results);
    final primaryColor = AppColors.fromHex(widget.settings?.primaryColorHex);
    final accentColor = AppColors.fromHex(widget.settings?.accentColorHex);
    final isAccentLight = accentColor.computeLuminance() > 0.65;
    final accentTextColor = isAccentLight ? Colors.black87 : Colors.white;

    // Filtrage
    final filtered = widget.results.where((r) {
      final matchesSearch = r.student.fullName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          r.student.tableNumber.contains(_searchQuery);

      if (!matchesSearch) return false;

      if (_filterDecision == 'ADMIS') return r.isAdmitted;
      if (_filterDecision == 'AJOURNE') return r.isFailed;
      if (_filterDecision == 'ABSENT') return !r.isRanked;
      return true;
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête + Boutons d'export & impression
          Container(
            padding: const EdgeInsets.all(20),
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
                final actionButtons = <Widget>[
                  // Menu Exporter Résultats (Excel prioritaire / CSV / PDF)
                  PopupMenuButton<String>(
                    tooltip: "Exporter les délibérations officielles",
                    onSelected: (val) {
                      if (val == 'xlsx') {
                        _exportXlsx(context);
                      } else if (val == 'csv') {
                        _exportCsv(context);
                      } else if (val == 'pdf') {
                        _exportPdf(context);
                      }
                    },
                    itemBuilder: (ctx) => [
                      PopupMenuItem(
                        value: 'xlsx',
                        child: Row(
                          children: [
                            Icon(Icons.table_chart_rounded, size: 18, color: Colors.green.shade700),
                            const SizedBox(width: 10),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text("Exporter en Excel (.xlsx)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text("Tableau complet avec moyennes et rangs", style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'csv',
                        child: Row(
                          children: [
                            Icon(Icons.description_outlined, size: 18, color: AppColors.textSecondary),
                            SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text("Exporter en CSV (.csv)", style: TextStyle(fontSize: 13)),
                                Text("Format universel texte délimité", style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'pdf',
                        child: Row(
                          children: [
                            Icon(Icons.picture_as_pdf_rounded, size: 18, color: Colors.red.shade700),
                            const SizedBox(width: 10),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text("Exporter le PV en PDF (.pdf)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text("Procès-verbal officiel avec signatures", style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    child: OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.file_download_outlined, size: 18),
                      label: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text("Exporter Résultats"),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_drop_down, size: 16),
                        ],
                      ),
                      style: OutlinedButton.styleFrom(
                        disabledForegroundColor: primaryColor,
                        foregroundColor: primaryColor,
                        side: BorderSide(color: primaryColor),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  // Bouton PV A4
                  ElevatedButton.icon(
                    onPressed: widget.onPreviewPvA4,
                    icon: const Icon(Icons.table_chart_rounded, size: 18),
                    label: const Text("Procès-Verbal (PV A4)"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color.lerp(primaryColor, Colors.black, 0.12) ?? primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                      ),
                      elevation: 0,
                    ),
                  ),
                  // Bouton Relevés A5 par lot
                  ElevatedButton.icon(
                    onPressed: widget.onPreviewAllStudentsA5,
                    icon: const Icon(Icons.print_rounded, size: 18),
                    label: const Text("Imprimer Tous les Relevés A5"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: accentTextColor,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                  ),
                ];

                final titleWidget = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Résultats & Classement — ${widget.schoolClass.name} (${widget.schoolClass.examType})",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${widget.exam.title} • Délibération officielle de la session de ${widget.exam.sessionDate}",
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actionButtons,
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Barre de synthèse et filtres
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 800;
                final searchField = TextField(
                  decoration: InputDecoration(
                    hintText: "Rechercher par nom ou numéro de table...",
                    prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textMuted),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    fillColor: Colors.white,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                );

                final filterSegment = SegmentedButton<String>(
                  segments: [
                    const ButtonSegment(value: 'ALL', label: Text("Tous")),
                    const ButtonSegment(value: 'ADMIS', label: Text("Admis")),
                    const ButtonSegment(value: 'AJOURNE', label: Text("Ajournés")),
                    ButtonSegment(
                      value: 'ABSENT',
                      label: Text("Non classés${stats.absentCount > 0 ? ' (${stats.absentCount})' : ''}"),
                    ),
                  ],
                  selected: {_filterDecision},
                  onSelectionChanged: (val) {
                    setState(() => _filterDecision = val.first);
                  },
                );

                final statsSummary = Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      stats.totalStudents > 0
                          ? "Taux de Réussite : ${stats.successRate} % (${stats.admittedCount}/${stats.totalStudents} classés)"
                          : "Aucun candidat classé (0/${stats.totalEnrolled})",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: stats.totalStudents == 0
                            ? AppColors.textSecondary
                            : (stats.successRate >= 50 ? AppColors.success : AppColors.error),
                      ),
                    ),
                    if (stats.totalStudents > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          "Moy: ${stats.classAverage.toStringAsFixed(2)} • Min: ${stats.lowestAverage.toStringAsFixed(2)} • Max: ${stats.highestAverage.toStringAsFixed(2)}",
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                        ),
                      ),
                    if (stats.absentCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.orange.shade300),
                        ),
                        child: Text(
                          "${stats.absentCount} absent(s) exclu(s) des relevés/PV",
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                        ),
                      ),
                  ],
                );

                if (isNarrow || constraints.maxWidth < 1180) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          filterSegment,
                          statsSummary,
                        ],
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: searchField,
                    ),
                    const SizedBox(width: 14),
                    filterSegment,
                    const SizedBox(width: 14),
                    Flexible(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: statsSummary,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Tableau complet des délibérations avec défilement horizontal fluide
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
                borderRadius: BorderRadius.circular(11),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final double minTableWidth = 55 + 65 + 230 + 45 + (widget.subjects.length * 62.0) + 80 + 80 + 95 + 135 + 80 + 32;
                    final double tableWidth = math.max(constraints.maxWidth, minTableWidth);

                    return Scrollbar(
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: tableWidth,
                          height: constraints.maxHeight,
                          child: Column(
                            children: [
                              // En-tête du tableau
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: primaryColor,
                                ),
                                child: Row(
                                  children: [
                                    const SizedBox(width: 55, child: Text("RANG", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                    const SizedBox(width: 65, child: Text("N° TABLE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                    const SizedBox(
                                      width: 230,
                                      child: Text(
                                        "NOM & PRÉNOMS",
                                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                      ),
                                    ),
                                    const SizedBox(width: 45, child: Text("SEXE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                    ...widget.subjects.map(
                                      (sub) {
                                        final coefStr = sub.coefficient % 1 == 0
                                            ? sub.coefficient.toInt().toString()
                                            : sub.coefficient.toStringAsFixed(1);
                                        return SizedBox(
                                          width: 62,
                                          child: Text(
                                            "${sub.code}\n($coefStr)",
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 80, child: Text("TOTAL PTS", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                    const SizedBox(width: 80, child: Text("MOYENNE", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                    const SizedBox(width: 95, child: Text("DÉCISION", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                    const SizedBox(width: 135, child: Text("MENTION / STATUT", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                    const SizedBox(width: 80, child: Text("ACTION", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
                                  ],
                                ),
                              ),

                              // Lignes des élèves
                              Expanded(
                                child: filtered.isEmpty
                                    ? const Center(child: Text("Aucun candidat trouvé."))
                                    : ListView.separated(
                                        itemCount: filtered.length,
                                        separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                                        itemBuilder: (context, index) {
                                          final r = filtered[index];
                                          return Container(
                                            color: index % 2 == 1 ? AppColors.surfaceSubtle.withValues(alpha: 0.5) : Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 55,
                                                  child: !r.isRanked
                                                      ? Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: Colors.orange.shade50,
                                                            borderRadius: BorderRadius.circular(4),
                                                            border: Border.all(color: Colors.orange.shade300),
                                                          ),
                                                          child: Text(
                                                            "NC",
                                                            textAlign: TextAlign.center,
                                                            style: TextStyle(
                                                              fontWeight: FontWeight.bold,
                                                              fontSize: 11,
                                                              color: Colors.orange.shade900,
                                                            ),
                                                          ),
                                                        )
                                                      : Text(
                                                          r.rankFormatted,
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 12,
                                                            color: r.rank <= 3 ? primaryColor : AppColors.textPrimary,
                                                          ),
                                                        ),
                                                ),
                                                SizedBox(
                                                  width: 65,
                                                  child: Text(
                                                    r.student.tableNumber,
                                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 230,
                                                  child: Text(
                                                    r.student.fullName,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 45,
                                                  child: Text(
                                                    r.student.gender,
                                                    style: const TextStyle(fontSize: 12),
                                                  ),
                                                ),
                                                // Notes par matière
                                                ...r.grades.map(
                                                  (g) => SizedBox(
                                                    width: 62,
                                                    child: Text(
                                                      g.scoreFormatted,
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w600,
                                                        color: g.isAbsent
                                                            ? AppColors.error
                                                            : ((g.score ?? 0) < 10 ? AppColors.error : AppColors.textPrimary),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                // Total Points
                                                SizedBox(
                                                  width: 80,
                                                  child: Text(
                                                    r.totalPointsFormatted,
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 12,
                                                      color: r.isRanked ? primaryColor : AppColors.textMuted,
                                                    ),
                                                  ),
                                                ),
                                                // Moyenne /20
                                                SizedBox(
                                                  width: 80,
                                                  child: Text(
                                                    r.isRanked ? "${r.averageFormatted} /20" : "-",
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 13,
                                                      color: !r.isRanked
                                                          ? AppColors.textMuted
                                                          : (r.isAdmitted ? AppColors.success : AppColors.error),
                                                    ),
                                                  ),
                                                ),
                                                // Décision
                                                SizedBox(
                                                  width: 95,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: !r.isRanked
                                                          ? Colors.orange.shade50
                                                          : (r.isAdmitted ? AppColors.successBg : AppColors.errorBg),
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: Text(
                                                      r.decision,
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                        color: !r.isRanked
                                                            ? Colors.orange.shade900
                                                            : (r.isAdmitted ? AppColors.success : AppColors.error),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                // Mention / Statut d'absence
                                                SizedBox(
                                                  width: 135,
                                                  child: !r.isRanked
                                                      ? Tooltip(
                                                          message: r.absenceReason,
                                                          child: Text(
                                                            r.mention,
                                                            textAlign: TextAlign.center,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w600,
                                                              color: Colors.orange.shade900,
                                                            ),
                                                          ),
                                                        )
                                                      : Text(
                                                          r.mention,
                                                          textAlign: TextAlign.center,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                                        ),
                                                ),
                                                // Bouton Action Relevé individuel
                                                SizedBox(
                                                  width: 80,
                                                  child: IconButton(
                                                    icon: Icon(
                                                      r.isRanked ? Icons.print_outlined : Icons.print_disabled_outlined,
                                                      size: 18,
                                                      color: r.isRanked ? primaryColor : AppColors.textMuted,
                                                    ),
                                                    tooltip: r.isRanked
                                                        ? "Imprimer Relevé A5"
                                                        : "Exclu du relevé (${r.absenceReason})",
                                                    onPressed: r.isRanked ? () => widget.onPreviewSingleStudent(r) : null,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportXlsx(BuildContext context) async {
    final bytes = ExcelService.exportClassResultsToXlsx(widget.subjects, widget.results);
    final savedPath = await FileService.saveFile(
      dialogTitle: "Enregistrer les résultats en Excel (.xlsx)",
      fileName: "Resultats_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.xlsx",
      bytes: bytes,
    );

    if (savedPath != null && mounted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Fichier Excel enregistré avec succès : $savedPath"),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _exportCsv(BuildContext context) async {
    final csvContent = CsvService.exportClassResultsToCsv(widget.subjects, widget.results);
    final savedPath = await FileService.saveFile(
      dialogTitle: "Enregistrer les résultats en CSV (.csv)",
      fileName: "Resultats_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.csv",
      bytes: Uint8List.fromList(utf8.encode(csvContent)),
    );

    if (savedPath != null && mounted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Fichier CSV enregistré avec succès : $savedPath"),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _exportPdf(BuildContext context) async {
    final ranked = widget.results.where((r) => r.isRanked).toList();
    if (ranked.isEmpty) {
      if (mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Aucun candidat classé à exporter dans le Procès-Verbal (absents exclus)."),
            backgroundColor: AppColors.warning,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    try {
      final settings = widget.settings ?? await DatabaseHelper.instance.getSettings();
      final bytes = await PdfService.generatePvReport(
        settings: settings,
        exam: widget.exam,
        schoolClass: widget.schoolClass,
        subjects: widget.subjects,
        results: widget.results,
        applySignatures: true,
      );

      final savedPath = await FileService.saveFile(
        dialogTitle: "Enregistrer le Procès-Verbal en PDF",
        fileName: "PV_Deliberation_${widget.schoolClass.name.replaceAll(' ', '_')}_${widget.exam.title.replaceAll(' ', '_')}.pdf",
        bytes: bytes,
      );

      if (savedPath != null && mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Procès-Verbal PDF enregistré avec succès : $savedPath"),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Erreur lors de l'exportation PDF : $e"),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}
