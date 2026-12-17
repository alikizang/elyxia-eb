import '../models/mark.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import '../models/student_result.dart';
import '../models/subject.dart';

class ClassStatistics {
  /// Nombre de candidats classés (ayant composé toutes les matières évaluées)
  final int totalStudents;

  /// Effectif total inscrit dans la classe pour l'année
  final int totalEnrolled;

  /// Candidats non classés (absents totaux + absents partiels / notes manquantes)
  final int absentCount;
  final int totallyAbsentCount;
  final int partiallyAbsentCount;

  final int admittedCount;
  final int failedCount;
  final double successRate;
  final double classAverage;
  final double highestAverage;
  final double lowestAverage;

  ClassStatistics({
    required this.totalStudents,
    int? totalEnrolled,
    this.absentCount = 0,
    this.totallyAbsentCount = 0,
    this.partiallyAbsentCount = 0,
    required this.admittedCount,
    required this.failedCount,
    required this.successRate,
    required this.classAverage,
    required this.highestAverage,
    required this.lowestAverage,
  }) : totalEnrolled = totalEnrolled ?? totalStudents;
}

class CalculationService {
  static String getAppreciation(double? score, bool isAbsent) {
    if (isAbsent) return "Absent";
    if (score == null) return "Non noté";
    if (score < 0.0 || score > 20.0) return "⚠️ Invalide (>20)";
    if (score >= 16.0) return "Très Bien";
    if (score >= 14.0) return "Bien";
    if (score >= 12.0) return "Assez Bien";
    if (score >= 10.0) return "Passable";
    if (score >= 8.0) return "Insuffisant";
    return "Médiocre";
  }

  static List<StudentResult> computeClassResults({
    required SchoolClass schoolClass,
    required List<Subject> subjects,
    required List<Student> students,
    required List<Mark> marks,
  }) {
    if (students.isEmpty) return [];

    final studentIds = students.where((s) => s.id != null).map((s) => s.id!).toSet();
    final marksMap = <String, Mark>{};
    final touchedSubjectIds = <int>{};
    bool hasAnyNumericScoreInClass = false;

    for (final m in marks) {
      marksMap['${m.studentId}_${m.subjectId}'] = m;
      if (studentIds.contains(m.studentId) && m.score != null && !m.isAbsent) {
        touchedSubjectIds.add(m.subjectId);
        hasAnyNumericScoreInClass = true;
      }
    }

    final rawResults = <StudentResult>[];

    // 1. Calcul individuel des notes, statuts d'absence et moyennes brutes
    for (final student in students) {
      final grades = <SubjectGrade>[];
      double totalPoints = 0.0;
      double totalCoef = 0.0;
      int presentCount = 0;
      final absentSubjects = <String>[];
      final missingSubjects = <String>[];

      for (final subject in subjects) {
        final mark = marksMap['${student.id}_${subject.id}'];
        final isAbsent = mark?.isAbsent ?? false;
        final score = isAbsent ? null : mark?.score;

        final coef = subject.coefficient;
        final points = (score != null && !isAbsent) ? (score * coef) : 0.0;

        if (score != null && !isAbsent) {
          presentCount++;
          totalPoints += points;
          totalCoef += coef;
        } else if (!subject.isOptional) {
          final label = subject.code.trim().isNotEmpty ? subject.code.trim() : subject.name.trim();
          if (isAbsent) {
            absentSubjects.add(label);
          } else if (subject.id != null && touchedSubjectIds.contains(subject.id!)) {
            missingSubjects.add(label);
          }
        }

        grades.add(
          SubjectGrade(
            subject: subject,
            score: score,
            isAbsent: isAbsent,
            coefficient: coef,
            points: points,
            appreciation: getAppreciation(score, isAbsent),
            rank: 0,
          ),
        );
      }

      CandidateExamStatus status;
      String absenceReason = '';
      final totalAbsentCount = grades.where((g) => g.isAbsent).length;

      if (presentCount == 0 || !hasAnyNumericScoreInClass) {
        status = CandidateExamStatus.totallyAbsent;
        if (totalAbsentCount > 0) {
          absenceReason = "Absent à toutes les épreuves";
        } else if (hasAnyNumericScoreInClass) {
          absenceReason = "Aucune note enregistrée (absent)";
        } else {
          absenceReason = "En attente de saisie des notes";
        }
      } else if (absentSubjects.isNotEmpty || missingSubjects.isNotEmpty) {
        status = CandidateExamStatus.partiallyAbsent;
        final parts = <String>[];
        if (absentSubjects.isNotEmpty) {
          parts.add("Absent : ${absentSubjects.join(', ')}");
        }
        if (missingSubjects.isNotEmpty) {
          parts.add("Note manquante : ${missingSubjects.join(', ')}");
        }
        absenceReason = parts.join(' • ');
      } else {
        status = CandidateExamStatus.ranked;
      }

      final isRanked = status == CandidateExamStatus.ranked;
      final average = (isRanked && totalCoef > 0) ? (totalPoints / totalCoef) : 0.0;
      final roundedAverage = isRanked ? (average * 100).round() / 100.0 : 0.0;

      rawResults.add(
        StudentResult(
          student: student,
          schoolClass: schoolClass,
          grades: grades,
          totalPoints: isRanked ? totalPoints : 0.0,
          totalCoefficient: isRanked ? totalCoef : 0.0,
          average: roundedAverage,
          rank: 0,
          isExAequo: false,
          status: status,
          absenceReason: absenceReason,
          absentSubjectCount: status == CandidateExamStatus.totallyAbsent
              ? totalAbsentCount
              : absentSubjects.length,
          missingSubjectCount: missingSubjects.length,
          totalCandidates: 0,
          totalEnrolled: students.length,
        ),
      );
    }

    // 2. Séparation Classés vs Absents/Incomplets & Classement strict sur les classés uniquement
    final rankedResults = rawResults.where((r) => r.isRanked).toList();
    final nonRankedResults = rawResults.where((r) => !r.isRanked).toList();

    rankedResults.sort((a, b) => b.average.compareTo(a.average));

    for (int i = 0; i < rankedResults.length; i++) {
      if (i == 0) {
        rankedResults[i].rank = 1;
        rankedResults[i].isExAequo = false;
      } else {
        if (rankedResults[i].average == rankedResults[i - 1].average) {
          rankedResults[i].rank = rankedResults[i - 1].rank;
          rankedResults[i].isExAequo = true;
          rankedResults[i - 1].isExAequo = true;
        } else {
          rankedResults[i].rank = i + 1;
          rankedResults[i].isExAequo = false;
        }
      }
    }

    nonRankedResults.sort((a, b) {
      if (a.status != b.status) {
        return a.status == CandidateExamStatus.partiallyAbsent ? -1 : 1;
      }
      final aNum = int.tryParse(a.student.tableNumber);
      final bNum = int.tryParse(b.student.tableNumber);
      if (aNum != null && bNum != null && aNum != bNum) {
        return aNum.compareTo(bNum);
      }
      return a.student.tableNumber.compareTo(b.student.tableNumber);
    });

    // 3. Calcul du rang par matière (uniquement parmi les candidats classés et présents dans la matière)
    for (final subject in subjects) {
      final subjectEntries = <_StudentSubjectScore>[];
      for (final res in rankedResults) {
        final g = res.grades.firstWhere((element) => element.subject.id == subject.id);
        if (g.score != null && !g.isAbsent) {
          subjectEntries.add(_StudentSubjectScore(res, g));
        } else {
          g.rank = 0;
          g.isExAequo = false;
        }
      }

      subjectEntries.sort((a, b) => (b.grade.score ?? 0.0).compareTo(a.grade.score ?? 0.0));

      for (int i = 0; i < subjectEntries.length; i++) {
        final current = subjectEntries[i].grade;
        if (i == 0) {
          current.rank = 1;
          current.isExAequo = false;
        } else {
          final prev = subjectEntries[i - 1].grade;
          if (prev.score == current.score) {
            current.rank = prev.rank;
            current.isExAequo = true;
            prev.isExAequo = true;
          } else {
            current.rank = i + 1;
            current.isExAequo = false;
          }
        }
      }
    }

    // 4. Statistiques globales de la classe (uniquement sur les candidats classés — exclut les 0 d'absents)
    final rankedAverages = rankedResults.map((e) => e.average).toList();
    final highestAvg = rankedAverages.isNotEmpty ? rankedAverages.first : 0.0;
    final lowestAvg = rankedAverages.isNotEmpty ? rankedAverages.last : 0.0;
    final sumAvg = rankedAverages.fold(0.0, (prev, elem) => prev + elem);
    final classAvg = rankedAverages.isNotEmpty ? (sumAvg / rankedAverages.length) : 0.0;
    final roundedClassAvg = (classAvg * 100).round() / 100.0;

    final rankedCount = rankedResults.length;

    StudentResult withClassStats(StudentResult r) {
      return StudentResult(
        student: r.student,
        schoolClass: r.schoolClass,
        grades: r.grades,
        totalPoints: r.totalPoints,
        totalCoefficient: r.totalCoefficient,
        average: r.average,
        rank: r.rank,
        isExAequo: r.isExAequo,
        totalCandidates: rankedCount,
        totalEnrolled: students.length,
        status: r.status,
        absenceReason: r.absenceReason,
        absentSubjectCount: r.absentSubjectCount,
        missingSubjectCount: r.missingSubjectCount,
        classAverage: roundedClassAvg,
        classMaxAverage: highestAvg,
        classMinAverage: lowestAvg,
      );
    }

    return [
      ...rankedResults.map(withClassStats),
      ...nonRankedResults.map(withClassStats),
    ];
  }

  static ClassStatistics computeStatistics(List<StudentResult> results) {
    final totalEnrolled = results.length;
    final ranked = results.where((r) => r.isRanked).toList();
    final totallyAbsentCount = results.where((r) => r.isTotallyAbsent).length;
    final partiallyAbsentCount = results.where((r) => r.isPartiallyAbsent).length;
    final absentCount = totalEnrolled - ranked.length;

    if (ranked.isEmpty) {
      return ClassStatistics(
        totalStudents: 0,
        totalEnrolled: totalEnrolled,
        absentCount: absentCount,
        totallyAbsentCount: totallyAbsentCount,
        partiallyAbsentCount: partiallyAbsentCount,
        admittedCount: 0,
        failedCount: 0,
        successRate: 0.0,
        classAverage: 0.0,
        highestAverage: 0.0,
        lowestAverage: 0.0,
      );
    }

    int admitted = 0;
    for (final r in ranked) {
      if (r.isAdmitted) admitted++;
    }
    final failed = ranked.length - admitted;
    final rate = (admitted / ranked.length) * 100.0;

    return ClassStatistics(
      totalStudents: ranked.length,
      totalEnrolled: totalEnrolled,
      absentCount: absentCount,
      totallyAbsentCount: totallyAbsentCount,
      partiallyAbsentCount: partiallyAbsentCount,
      admittedCount: admitted,
      failedCount: failed,
      successRate: (rate * 10).round() / 10.0,
      classAverage: ranked.first.classAverage,
      highestAverage: ranked.first.classMaxAverage,
      lowestAverage: ranked.first.classMinAverage,
    );
  }
}

class _StudentSubjectScore {
  final StudentResult result;
  final SubjectGrade grade;
  _StudentSubjectScore(this.result, this.grade);
}
