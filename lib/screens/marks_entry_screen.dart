import 'dart:convert' show utf8;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/exam.dart';
import '../models/mark.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import '../models/subject.dart';
import '../services/calculation_service.dart';
import '../services/csv_service.dart';
import '../services/excel_service.dart';
import '../services/file_service.dart';
import '../services/pdf_service.dart';
import '../theme/app_colors.dart';

class MarksEntryScreen extends StatefulWidget {
  final AppSettings? settings;
  final Exam exam;
  final SchoolClass schoolClass;
  final List<Subject> subjects;
  final List<Student> students;
  final VoidCallback onMarksSaved;
  final bool isReadOnly;

  const MarksEntryScreen({
    super.key,
    this.settings,
    required this.exam,
    required this.schoolClass,
    required this.subjects,
    required this.students,
    required this.onMarksSaved,
    this.isReadOnly = false,
  });

  @override
  State<MarksEntryScreen> createState() => _MarksEntryScreenState();
}

class _MarksEntryScreenState extends State<MarksEntryScreen> {
  Subject? _selectedSubject;
  final Map<int, TextEditingController> _controllers = {};
  final Map<int, FocusNode> _focusNodes = {};
  final Map<int, bool> _absentStates = {};
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.subjects.isNotEmpty) {
      _selectedSubject = widget.subjects.first;
    }
    _initControllers();
    _loadExistingMarks();
  }

  @override
  void didUpdateWidget(covariant MarksEntryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final classOrExamChanged =
        oldWidget.schoolClass.id != widget.schoolClass.id || oldWidget.exam.id != widget.exam.id;
    final listsChanged =
        oldWidget.students.length != widget.students.length ||
        oldWidget.subjects.length != widget.subjects.length;

    if (classOrExamChanged || listsChanged) {
      if (widget.subjects.isNotEmpty) {
        final keepCurrent = !classOrExamChanged &&
            _selectedSubject != null &&
            widget.subjects.any((s) => s.id == _selectedSubject!.id);
        _selectedSubject = keepCurrent
            ? widget.subjects.firstWhere((s) => s.id == _selectedSubject!.id)
            : widget.subjects.first;
      } else {
        _selectedSubject = null;
      }
      _initControllers();
      _loadExistingMarks();
    }
  }

  void _initControllers() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    _controllers.clear();
    _focusNodes.clear();
    _absentStates.clear();

    for (final s in widget.students) {
      if (s.id != null) {
        _controllers[s.id!] = TextEditingController();
        _focusNodes[s.id!] = FocusNode();
        _absentStates[s.id!] = false;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExistingMarks() async {
    if (_selectedSubject == null) return;
    setState(() => _isLoading = true);

    final marks = await DatabaseHelper.instance.getMarksForExamAndClass(
      widget.exam.id!,
      widget.schoolClass.id!,
    );

    // Filtrer pour la matière sélectionnée
    for (final s in widget.students) {
      final sid = s.id;
      if (sid == null) continue;

      final mark = marks.firstWhere(
        (m) => m.studentId == sid && m.subjectId == _selectedSubject!.id,
        orElse: () => Mark(
          examId: widget.exam.id!,
          studentId: sid,
          subjectId: _selectedSubject!.id!,
        ),
      );

      _absentStates[sid] = mark.isAbsent;
      if (mark.isAbsent) {
        _controllers[sid]?.text = "";
      } else if (mark.score != null) {
        _controllers[sid]?.text = mark.score!.toStringAsFixed(mark.score! % 1 == 0 ? 0 : 2);
      } else {
        _controllers[sid]?.text = "";
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  /// Détecte toutes les notes extravagantes (> 20 ou < 0) actuellement saisies
  List<Map<String, dynamic>> _getInvalidMarks() {
    final list = <Map<String, dynamic>>[];
    for (final s in widget.students) {
      final sid = s.id;
      if (sid == null || (_absentStates[sid] ?? false)) continue;
      final text = _controllers[sid]?.text.trim().replaceAll(',', '.') ?? '';
      if (text.isEmpty) continue;
      final val = double.tryParse(text);
      if (val != null && (val < 0.0 || val > 20.0)) {
        list.add({
          'student': s,
          'score': val,
        });
      }
    }
    return list;
  }

  /// Alerte modale bloquante empêchant l'enregistrement de notes hors barème
  void _showInvalidMarksDialog(List<Map<String, dynamic>> invalidMarks) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_rounded, color: AppColors.error, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                "Garde-Fou : Notes Extravagantes Détectées !",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.error),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: AppColors.error, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Attention : Le barème officiel est strictement sur 20 points. ${invalidMarks.length} note(s) saisie(s) dépassent la note maximale de 20/20 ou sont négatives.",
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                "L'enregistrement est bloqué. Veuillez corriger les notes suivantes :",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: invalidMarks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final item = invalidMarks[index];
                    final student = item['student'] as Student;
                    final score = item['score'] as double;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  "Table ${student.tableNumber}",
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                student.fullName,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.red.shade100,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.error),
                            ),
                            child: Text(
                              "${score % 1 == 0 ? score.toInt() : score.toStringAsFixed(2)} / 20",
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.error),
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
        actions: [
          ElevatedButton.icon(
            icon: const Icon(Icons.edit_note_rounded, size: 18),
            label: const Text("Corriger les notes"),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              if (invalidMarks.isNotEmpty) {
                final firstStudent = invalidMarks.first['student'] as Student;
                if (firstStudent.id != null) {
                  _focusNodes[firstStudent.id]?.requestFocus();
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _saveAllMarks() async {
    if (_selectedSubject == null) return;

    // GARDE-FOU STRICT : Interdiction absolue d'enregistrer des notes > 20
    final invalidMarks = _getInvalidMarks();
    if (invalidMarks.isNotEmpty) {
      try {
        SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
      _showInvalidMarksDialog(invalidMarks);
      return;
    }

    setState(() => _isSaving = true);

    final marksToSave = <Mark>[];

    for (final s in widget.students) {
      final sid = s.id;
      if (sid == null) continue;

      final isAbsent = _absentStates[sid] ?? false;
      final text = _controllers[sid]?.text.trim().replaceAll(',', '.') ?? '';
      final score = (text.isNotEmpty && !isAbsent) ? double.tryParse(text) : null;

      marksToSave.add(
        Mark(
          examId: widget.exam.id!,
          studentId: sid,
          subjectId: _selectedSubject!.id!,
          score: score,
          isAbsent: isAbsent,
        ),
      );
    }

    await DatabaseHelper.instance.saveMarksBatch(marksToSave);

    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Notes de '${_selectedSubject!.name}' enregistrées avec succès !"),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onMarksSaved();
    }
  }

  Future<void> _downloadMarksTemplate({required bool isExcel}) async {
    if (_selectedSubject == null) return;

    final subjectName = _selectedSubject!.name;
    final className = widget.schoolClass.name;
    final examTitle = widget.exam.title;

    Uint8List bytes;
    String fileName;

    if (isExcel) {
      bytes = ExcelService.generateMarksTemplateXlsx(
        subjectName: subjectName,
        className: className,
        examTitle: examTitle,
        students: widget.students,
      );
      fileName = "fiche_notes_${_cleanFileName(subjectName)}_${_cleanFileName(className)}.xlsx";
    } else {
      final csvString = CsvService.generateMarksTemplateCsv(students: widget.students);
      bytes = Uint8List.fromList(utf8.encode(csvString));
      fileName = "fiche_notes_${_cleanFileName(subjectName)}_${_cleanFileName(className)}.csv";
    }

    final savedPath = await FileService.saveFile(
      dialogTitle: "Enregistrer la fiche de notes",
      fileName: fileName,
      bytes: bytes,
    );

    if (savedPath != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Fiche de notes enregistrée avec succès : $savedPath"),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _exportMarksToPdf() async {
    if (_selectedSubject == null) return;

    try {
      final settings = widget.settings ?? await DatabaseHelper.instance.getSettings();

      // Collecter les notes actuelles depuis les contrôleurs et les états d'absence
      final Map<int, double?> marksMap = {};
      final Map<int, bool> absentMap = {};

      for (final s in widget.students) {
        if (s.id == null) continue;
        final sid = s.id!;
        final isAbs = _absentStates[sid] ?? false;
        absentMap[sid] = isAbs;

        if (isAbs) {
          marksMap[sid] = null;
        } else {
          final text = _controllers[sid]?.text.replaceAll(',', '.').trim() ?? '';
          if (text.isNotEmpty) {
            marksMap[sid] = double.tryParse(text);
          } else {
            marksMap[sid] = null;
          }
        }
      }

      final bytes = await PdfService.generateSubjectMarksReport(
        settings: settings,
        exam: widget.exam,
        schoolClass: widget.schoolClass,
        subject: _selectedSubject!,
        students: widget.students,
        marksByStudentId: marksMap,
        absentByStudentId: absentMap,
        applySignatures: true,
      );

      final subjectClean = _cleanFileName(_selectedSubject!.name);
      final classClean = _cleanFileName(widget.schoolClass.name);
      final examClean = _cleanFileName(widget.exam.title);
      final fileName = "Notes_${subjectClean}_${classClean}_$examClean.pdf";

      final savedPath = await FileService.saveFile(
        dialogTitle: "Enregistrer la fiche de notes en PDF",
        fileName: fileName,
        bytes: bytes,
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Fiche de notes PDF enregistrée avec succès : $savedPath"),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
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

  Future<void> _importMarks({required bool isExcel}) async {
    if (_selectedSubject == null) return;

    final picked = await FileService.pickFile(
      dialogTitle: isExcel
          ? "Sélectionnez le fichier Excel des notes (.xlsx / .xls)"
          : "Sélectionnez le fichier CSV des notes (.csv / .txt)",
      allowedExtensions: isExcel ? ['xlsx', 'xls'] : ['csv', 'txt'],
    );

    if (picked != null) {
      List<ParsedMarkEntry> entries;

      if (isExcel) {
        entries = ExcelService.parseMarksXlsx(picked.bytes);
      } else {
        final content = FileService.decodeTextBytes(picked.bytes);
        entries = CsvService.parseMarksCsv(content);
      }

      if (entries.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Aucune note valide trouvée dans le fichier sélectionné."),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }

      int matchedCount = 0;
      final invalidImportedNotes = <String>[];
      for (final entry in entries) {
        Student? matchedStudent;
        if (entry.tableNumber.isNotEmpty) {
          final entryTableClean = entry.tableNumber.trim().toLowerCase();
          final entryTableInt = int.tryParse(entry.tableNumber.trim());

          matchedStudent = widget.students.cast<Student?>().firstWhere(
            (s) {
              if (s == null) return false;
              final sTableClean = s.tableNumber.trim().toLowerCase();
              if (sTableClean == entryTableClean) return true;
              final sTableInt = int.tryParse(s.tableNumber.trim());
              if (entryTableInt != null && sTableInt != null && entryTableInt == sTableInt) {
                return true;
              }
              return false;
            },
            orElse: () => null,
          );
        }
        if (matchedStudent == null && entry.studentName.isNotEmpty) {
          final cleanEntry = _normalizeName(entry.studentName);
          matchedStudent = widget.students.cast<Student?>().firstWhere(
            (s) => s != null && _normalizeName(s.fullName) == cleanEntry,
            orElse: () => null,
          );
        }

        if (matchedStudent != null && matchedStudent.id != null) {
          final sid = matchedStudent.id!;
          _absentStates[sid] = entry.isAbsent;
          if (entry.isAbsent) {
            _controllers[sid]?.text = '';
          } else if (entry.score != null) {
            if (entry.score! < 0.0 || entry.score! > 20.0) {
              invalidImportedNotes.add("${matchedStudent.fullName} (${entry.score} / 20)");
            }
            _controllers[sid]?.text = entry.score! % 1 == 0
                ? entry.score!.toInt().toString()
                : entry.score!.toStringAsFixed(2);
          }
          matchedCount++;
        }
      }

      setState(() {});

      if (mounted) {
        if (matchedCount == 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "${entries.length} ligne(s) lue(s) dans le fichier, mais aucun candidat ne correspond aux N° de Table ou Noms des élèves de cette classe.",
              ),
              backgroundColor: AppColors.warning,
              duration: const Duration(seconds: 5),
            ),
          );
        } else {
          if (invalidImportedNotes.isNotEmpty) {
            try {
              SystemSound.play(SystemSoundType.alert);
            } catch (_) {}
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                title: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 26),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Garde-Fou : Notes Hors Barème Détectées !",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.error),
                      ),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "$matchedCount note(s) ont été importées, mais ${invalidImportedNotes.length} note(s) dépassent le barème légal de 20/20 :",
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: invalidImportedNotes
                            .take(6)
                            .map((item) => Text("• $item", style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.error, fontSize: 12)))
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      "Ces notes ont été surlignées en rouge dans le tableau. L'enregistrement est bloqué tant qu'elles ne sont pas rectifiées.",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                actions: [
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
                    child: const Text("Compris, je vais corriger"),
                  ),
                ],
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  "$matchedCount note(s) chargée(s) avec succès pour '${_selectedSubject!.name}' ! Cliquez sur 'Enregistrer les Notes' pour sauvegarder.",
                ),
                backgroundColor: AppColors.success,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      }
    }
  }

  String _normalizeName(String text) {
    var s = text.trim().toLowerCase();
    s = s.replaceAll(RegExp(r'[éèêë]'), 'e');
    s = s.replaceAll(RegExp(r'[àâä]'), 'a');
    s = s.replaceAll(RegExp(r'[îï]'), 'i');
    s = s.replaceAll(RegExp(r'[ôö]'), 'o');
    s = s.replaceAll(RegExp(r'[ùûü]'), 'u');
    s = s.replaceAll(RegExp(r'[ç]'), 'c');
    s = s.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return s;
  }

  String _cleanFileName(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]+'), '')
        .replaceAll(RegExp(r'\s+'), '_');
  }

  Future<void> _showGlobalAbsenceDialog() async {
    if (widget.students.isEmpty || widget.subjects.isEmpty || widget.exam.id == null) return;

    final primaryColor = AppColors.fromHex(widget.settings?.primaryColorHex);
    final marks = await DatabaseHelper.instance.getMarksForExamAndClass(
      widget.exam.id!,
      widget.schoolClass.id!,
    );

    final marksByKey = <String, Mark>{};
    for (final m in marks) {
      marksByKey['${m.studentId}_${m.subjectId}'] = m;
    }

    final initialTotallyAbsent = <int>{};
    final partialCounts = <int, int>{};
    final presentCounts = <int, int>{};

    for (final s in widget.students) {
      final sid = s.id;
      if (sid == null) continue;
      int absCnt = 0;
      int presCnt = 0;
      for (final sub in widget.subjects) {
        final m = marksByKey['${sid}_${sub.id}'];
        if (m != null && m.isAbsent) {
          absCnt++;
        } else if (m != null && m.score != null) {
          presCnt++;
        }
      }
      partialCounts[sid] = absCnt;
      presentCounts[sid] = presCnt;
      if (absCnt == widget.subjects.length) {
        initialTotallyAbsent.add(sid);
      }
    }

    final selectedAbsentIds = Set<int>.from(initialTotallyAbsent);

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Icon(Icons.person_off_outlined, color: AppColors.error, size: 24),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  "Absences Générales (Tout l'Examen)",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: const Text(
                    "Cochez les candidats totalement absents à l'examen : ils seront marqués ABS dans toutes les matières, exclus du classement, des moyennes de classe, des relevés A5 et du PV.",
                    style: TextStyle(fontSize: 12, color: AppColors.textPrimary, height: 1.35),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: widget.students.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final s = widget.students[index];
                      final sid = s.id;
                      if (sid == null) return const SizedBox.shrink();
                      final isChecked = selectedAbsentIds.contains(sid);
                      final pres = presentCounts[sid] ?? 0;
                      final abs = partialCounts[sid] ?? 0;

                      return CheckboxListTile(
                        value: isChecked,
                        activeColor: AppColors.error,
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                        title: Text(
                          "[${s.tableNumber}] ${s.fullName}",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: isChecked ? AppColors.error : AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          isChecked
                              ? "Sera marqué absent à toutes les matières (${widget.subjects.length}/${widget.subjects.length})"
                              : (abs > 0
                                  ? "Absent partiel ($abs matière(s) ABS • $pres note(s))"
                                  : "$pres note(s) enregistrée(s)"),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: (isChecked || abs > 0) ? Colors.orange.shade900 : AppColors.textSecondary,
                          ),
                        ),
                        onChanged: (val) {
                          setDlgState(() {
                            if (val == true) {
                              selectedAbsentIds.add(sid);
                            } else {
                              selectedAbsentIds.remove(sid);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Annuler"),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text("Appliquer à l'examen"),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                final marksToUpdate = <Mark>[];

                // Nouveaux absents totaux cochés -> ABS sur toutes les matières
                for (final sid in selectedAbsentIds) {
                  for (final sub in widget.subjects) {
                    if (sub.id == null) continue;
                    marksToUpdate.add(
                      Mark(
                        examId: widget.exam.id!,
                        studentId: sid,
                        subjectId: sub.id!,
                        score: null,
                        isAbsent: true,
                      ),
                    );
                  }
                }

                // Décochés alors qu'ils étaient totalement absents -> retirer ABS
                for (final sid in initialTotallyAbsent) {
                  if (!selectedAbsentIds.contains(sid)) {
                    for (final sub in widget.subjects) {
                      if (sub.id == null) continue;
                      marksToUpdate.add(
                        Mark(
                          examId: widget.exam.id!,
                          studentId: sid,
                          subjectId: sub.id!,
                          score: null,
                          isAbsent: false,
                        ),
                      );
                    }
                  }
                }

                if (marksToUpdate.isNotEmpty) {
                  await DatabaseHelper.instance.saveMarksBatch(marksToUpdate);
                }

                if (!mounted) return;
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadExistingMarks();
                widget.onMarksSaved();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        "Absences générales mises à jour (${selectedAbsentIds.length} candidat(s) absent(s) total).",
                      ),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.subjects.isEmpty) {
      return const Center(
        child: Text("Aucune matière configurée pour cette classe."),
      );
    }

    // Statistiques rapides de la matière sélectionnée
    double sum = 0;
    int gradedCount = 0;
    int absentCount = 0;
    double? maxScore;
    double? minScore;

    for (final s in widget.students) {
      final sid = s.id;
      if (sid == null) continue;
      if (_absentStates[sid] == true) {
        absentCount++;
        continue;
      }
      final val = double.tryParse(_controllers[sid]?.text.replaceAll(',', '.') ?? '');
      if (val != null) {
        sum += val;
        gradedCount++;
        if (maxScore == null || val > maxScore) maxScore = val;
        if (minScore == null || val < minScore) minScore = val;
      }
    }

    final subjectAvg = gradedCount > 0 ? (sum / gradedCount) : 0.0;
    final primaryColor = AppColors.fromHex(widget.settings?.primaryColorHex);

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.isReadOnly) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock, color: Colors.red.shade700, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Année Académique Clôturée (Mode Consultation)",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.red.shade900),
                        ),
                        Text(
                          "Cette année scolaire est archivée. La saisie et modification des notes sont verrouillées.",
                          style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          // En-tête : Sélecteur de Matière + Boutons d'Action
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
            child: LayoutBuilder(
              builder: (context, constraints) {
                final actionWidgets = <Widget>[
                  // Sélecteur de matière
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Subject>(
                        value: _selectedSubject,
                        icon: Icon(Icons.arrow_drop_down, color: primaryColor),
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                        items: widget.subjects.map((sub) {
                          final coefStr = sub.coefficient % 1 == 0
                              ? sub.coefficient.toInt().toString()
                              : sub.coefficient.toStringAsFixed(1);
                          return DropdownMenuItem<Subject>(
                            value: sub,
                            child: Text(
                              "${sub.name} (Coef: $coefStr)",
                            ),
                          );
                        }).toList(),
                        onChanged: (newSub) {
                          if (newSub != null) {
                            setState(() => _selectedSubject = newSub);
                            _loadExistingMarks();
                          }
                        },
                      ),
                    ),
                  ),
                  // Menu Modèle de Saisie (Excel / CSV / PDF)
                  PopupMenuButton<String>(
                    tooltip: "Télécharger la fiche de notes pré-remplie ou exporter en PDF",
                    onSelected: (val) {
                      if (val == 'xlsx') {
                        _downloadMarksTemplate(isExcel: true);
                      } else if (val == 'csv') {
                        _downloadMarksTemplate(isExcel: false);
                      } else if (val == 'pdf') {
                        _exportMarksToPdf();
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
                                Text("Modèle Excel (.xlsx)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text("Fiche pré-remplie avec les élèves de la classe", style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
                                Text("Modèle Texte CSV (.csv)", style: TextStyle(fontSize: 13)),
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
                                Text("Fiche de Notes PDF (.pdf)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text("Document officiel avec notes et signatures", style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
                          Text("Fiche de Notes"),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_drop_down, size: 16),
                        ],
                      ),
                      style: OutlinedButton.styleFrom(
                        disabledForegroundColor: AppColors.textSecondary,
                        foregroundColor: AppColors.textSecondary,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  // Bouton direct Exporter Notes PDF
                  OutlinedButton.icon(
                    onPressed: _exportMarksToPdf,
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 18, color: Colors.red),
                    label: const Text("Exporter Notes (PDF)"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade800,
                      side: BorderSide(color: Colors.red.shade400),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  // Menu Importer les Notes (Excel / CSV)
                  PopupMenuButton<String>(
                    tooltip: "Importer les notes depuis un fichier Excel ou CSV",
                    enabled: !widget.isReadOnly,
                    onSelected: (val) {
                      if (val == 'xlsx') {
                        _importMarks(isExcel: true);
                      } else if (val == 'csv') {
                        _importMarks(isExcel: false);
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
                                Text("Importer fichier Excel (.xlsx)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text("Remplissage automatique par N° de Table", style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
                            Icon(Icons.upload_file_rounded, size: 18, color: AppColors.textSecondary),
                            SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text("Importer fichier CSV (.csv)", style: TextStyle(fontSize: 13)),
                                Text("Import délimité par virgule ou point-virgule", style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    child: OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text("Importer Notes"),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_drop_down, size: 16),
                        ],
                      ),
                      style: OutlinedButton.styleFrom(
                        disabledForegroundColor: widget.isReadOnly ? AppColors.textMuted : primaryColor,
                        foregroundColor: primaryColor,
                        side: BorderSide(color: widget.isReadOnly ? AppColors.border : primaryColor),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  // Bouton Absences Générales (Cas 1 : Absent à tout l'examen)
                  OutlinedButton.icon(
                    onPressed: widget.isReadOnly ? null : _showGlobalAbsenceDialog,
                    icon: const Icon(Icons.person_off_outlined, size: 18),
                    label: const Text("Absence Examen"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.orange.shade800,
                      side: BorderSide(
                        color: widget.isReadOnly ? AppColors.border : Colors.orange.shade400,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  // Bouton Enregistrer avec garde-fou dynamique
                  Builder(
                    builder: (context) {
                      final invalidList = _getInvalidMarks();
                      final int invalidCount = invalidList.length;

                      return ElevatedButton.icon(
                        onPressed: (widget.isReadOnly || _isSaving) ? null : _saveAllMarks,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Icon(invalidCount > 0 ? Icons.gpp_bad_rounded : Icons.save_rounded, size: 18),
                        label: Text(
                          _isSaving
                              ? "Enregistrement..."
                              : (invalidCount > 0
                                  ? "Bloqué ($invalidCount note${invalidCount > 1 ? 's' : ''} > 20)"
                                  : "Enregistrer les Notes"),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: invalidCount > 0 ? AppColors.error : primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                      );
                    },
                  ),
                ];

                final titleWidget = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Saisie des Notes — ${widget.schoolClass.name}",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${widget.exam.title} • Navigation clavier : Appuyez sur [Entrée] pour passer au candidat suivant",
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
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actionWidgets,
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Mini bar des indicateurs de la matière
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Wrap(
              spacing: 24,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  "Matière : ${_selectedSubject?.name ?? ''} (Coef : ${(_selectedSubject?.coefficient ?? 1) % 1 == 0 ? (_selectedSubject?.coefficient ?? 1).toInt() : (_selectedSubject?.coefficient ?? 1).toStringAsFixed(1)})",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: primaryColor),
                ),
                Text(
                  "Présents saisis : $gradedCount / ${widget.students.length}${absentCount > 0 ? ' • Absents : $absentCount' : ''}",
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                Text(
                  "Moyenne matière : ${gradedCount > 0 ? '${subjectAvg.toStringAsFixed(2)} / 20' : '-'}",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: gradedCount == 0
                        ? AppColors.textSecondary
                        : (subjectAvg >= 10 ? AppColors.success : AppColors.error),
                  ),
                ),
                Text(
                  "Note Max : ${maxScore != null ? (maxScore > 20 ? '⚠️ ${maxScore.toStringAsFixed(2)} (>20)' : maxScore.toStringAsFixed(2)) : '-'} | Min : ${minScore != null ? minScore.toStringAsFixed(2) : '-'}",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: (maxScore != null && maxScore > 20) ? FontWeight.bold : FontWeight.normal,
                    color: (maxScore != null && maxScore > 20) ? AppColors.error : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          // Bannière d'alerte visible dès qu'une note dépasse 20/20
          Builder(
            builder: (context) {
              final activeInvalidList = _getInvalidMarks();
              if (activeInvalidList.isEmpty) return const SizedBox.shrink();

              return Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.error, width: 1.5),
                  boxShadow: [
                    BoxShadow(color: AppColors.error.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, 2)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.red.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "GARDE-FOU ACTIVÉ : ${activeInvalidList.length} note(s) dépassent le barème légal de 20/20 !",
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppColors.error),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            "Toutes les notes surlignées en rouge dans le tableau doivent être rectifiées. L'enregistrement est verrouillé.",
                            style: TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.search, size: 16),
                      label: const Text("Aller à l'erreur"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () {
                        if (activeInvalidList.isNotEmpty) {
                          final s = activeInvalidList.first['student'] as Student;
                          if (s.id != null) {
                            _focusNodes[s.id]?.requestFocus();
                          }
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Table de saisie
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Container(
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
                          const double minTableWidth = 860;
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
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: primaryColor,
                                      ),
                          child: const Row(
                            children: [
                              SizedBox(width: 60, child: Text("N° TABLE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              SizedBox(width: 110, child: Text("MATRICULE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              Expanded(flex: 3, child: Text("NOM & PRÉNOMS", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              SizedBox(width: 60, child: Text("SEXE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              SizedBox(width: 90, child: Text("ABSENT ?", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              SizedBox(width: 140, child: Text("NOTE /20", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              SizedBox(width: 100, child: Text("POINTS (N×C)", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                              Expanded(flex: 2, child: Text("APPRÉCIATION", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                            ],
                          ),
                        ),
                        // Liste des élèves
                        Expanded(
                          child: ListView.separated(
                            itemCount: widget.students.length,
                            separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                            itemBuilder: (context, index) {
                              final student = widget.students[index];
                              final sid = student.id!;
                              final controller = _controllers[sid]!;
                              final focusNode = _focusNodes[sid]!;
                              final isAbsent = _absentStates[sid] ?? false;

                              final score = !isAbsent ? double.tryParse(controller.text.replaceAll(',', '.')) : null;
                              final coef = _selectedSubject?.coefficient ?? 1.0;
                              final points = score != null ? (score * coef) : null;
                              final appreciation = CalculationService.getAppreciation(score, isAbsent);
                              final isInvalidScore = score != null && (score < 0.0 || score > 20.0);

                              return Container(
                                color: isInvalidScore
                                    ? const Color(0xFFFEF2F2)
                                    : (index % 2 == 1 ? AppColors.surfaceSubtle.withValues(alpha: 0.5) : Colors.white),
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 60,
                                      child: Text(
                                        student.tableNumber,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: isInvalidScore ? AppColors.error : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 110,
                                      child: Text(
                                        student.matricule,
                                        style: TextStyle(
                                          color: isInvalidScore ? AppColors.error : AppColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        student.fullName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: isInvalidScore ? AppColors.error : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 60,
                                      child: Text(
                                        student.gender,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                    // Checkbox Absent
                                    SizedBox(
                                      width: 90,
                                      child: Row(
                                        children: [
                                          Checkbox(
                                            value: isAbsent,
                                            activeColor: AppColors.error,
                                            onChanged: widget.isReadOnly
                                                ? null
                                                : (val) {
                                                    setState(() {
                                                      _absentStates[sid] = val ?? false;
                                                      if (val == true) {
                                                        controller.text = "";
                                                      }
                                                    });
                                                  },
                                          ),
                                          const Text("ABS", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                    // Saisie de la Note
                                    SizedBox(
                                      width: 140,
                                      child: TextField(
                                        controller: controller,
                                        focusNode: focusNode,
                                        enabled: !isAbsent && !widget.isReadOnly,
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: isAbsent
                                              ? AppColors.textMuted
                                              : (isInvalidScore
                                                  ? AppColors.error
                                                  : (score != null && score < 10 ? AppColors.error : primaryColor)),
                                        ),
                                        decoration: InputDecoration(
                                          hintText: isAbsent ? "ABSENT" : "Ex: 14.5",
                                          isDense: true,
                                          filled: isInvalidScore,
                                          fillColor: isInvalidScore ? Colors.red.shade50 : null,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(6),
                                            borderSide: BorderSide(
                                              color: isInvalidScore ? AppColors.error : AppColors.border,
                                              width: isInvalidScore ? 1.8 : 1.0,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(6),
                                            borderSide: BorderSide(
                                              color: isInvalidScore ? AppColors.error : AppColors.border,
                                              width: isInvalidScore ? 1.8 : 1.0,
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(6),
                                            borderSide: BorderSide(
                                              color: isInvalidScore ? AppColors.error : primaryColor,
                                              width: 2,
                                            ),
                                          ),
                                          suffixText: isAbsent ? null : "/20",
                                          suffixIcon: isInvalidScore
                                              ? const Tooltip(
                                                  message: "Note invalide ! Ne doit pas dépasser 20/20.",
                                                  child: Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
                                                )
                                              : null,
                                        ),
                                        onChanged: (text) {
                                          setState(() {}); // Recalcul visuel direct
                                        },
                                        onSubmitted: (_) {
                                          if (isInvalidScore) {
                                            try {
                                              SystemSound.play(SystemSoundType.alert);
                                            } catch (_) {}
                                            focusNode.requestFocus();
                                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Row(
                                                  children: [
                                                    const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 24),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      child: Text(
                                                        "⚠️ Note impossible (${score % 1 == 0 ? score.toInt() : score}/20) pour ${student.fullName} ! Le barème légal ne doit pas dépasser 20/20.",
                                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                backgroundColor: AppColors.error,
                                                behavior: SnackBarBehavior.floating,
                                                duration: const Duration(seconds: 4),
                                              ),
                                            );
                                            return;
                                          }
                                          // Aller automatiquement au candidat suivant avec [Entrée] !
                                          if (index + 1 < widget.students.length) {
                                            final nextSid = widget.students[index + 1].id;
                                            if (nextSid != null) {
                                              _focusNodes[nextSid]?.requestFocus();
                                            }
                                          }
                                        },
                                      ),
                                    ),
                                    // Points calculés
                                    SizedBox(
                                      width: 100,
                                      child: isInvalidScore
                                          ? Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.red.shade100,
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: const Text(
                                                "⚠️ > 20",
                                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.error),
                                              ),
                                            )
                                          : Text(
                                              isAbsent ? "-" : (points != null ? points.toStringAsFixed(2) : "-"),
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: primaryColor),
                                            ),
                                    ),
                                    // Appréciation
                                    Expanded(
                                      flex: 2,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: isInvalidScore
                                              ? Colors.red.shade100
                                              : (isAbsent
                                                  ? AppColors.errorBg
                                                  : (score != null && score >= 10 ? AppColors.successBg : AppColors.surfaceSubtle)),
                                          borderRadius: BorderRadius.circular(4),
                                          border: isInvalidScore ? Border.all(color: AppColors.error, width: 1.0) : null,
                                        ),
                                        child: Text(
                                          isInvalidScore ? "⚠️ HORS BARÈME (> 20)" : appreciation,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isInvalidScore
                                                ? AppColors.error
                                                : (isAbsent
                                                    ? AppColors.error
                                                    : (score != null && score >= 10 ? AppColors.success : AppColors.textSecondary)),
                                          ),
                                        ),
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
}
