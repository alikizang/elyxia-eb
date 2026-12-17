import '../services/french_number_words.dart';
import 'school_class.dart';
import 'student.dart';
import 'subject.dart';

enum CandidateExamStatus {
  /// A composé toutes les épreuves évaluées (classé, éligible relevé A5 & PV A4)
  ranked,
  /// Absent à certaines matières ou notes manquantes (non classé, exclu relevé & PV)
  partiallyAbsent,
  /// Totalement absent à l'examen ou aucune note saisie (non classé, exclu relevé & PV)
  totallyAbsent,
}

class SubjectGrade {
  final Subject subject;
  final double? score; // Note sur 20
  final bool isAbsent;
  final double coefficient;
  final double points; // score * coefficient (Produit)
  final String appreciation;
  int rank; // Rang dans la matière
  bool isExAequo;

  SubjectGrade({
    required this.subject,
    this.score,
    this.isAbsent = false,
    required this.coefficient,
    required this.points,
    required this.appreciation,
    this.rank = 1,
    this.isExAequo = false,
  });

  String get scoreFormatted {
    if (isAbsent) return "ABS";
    if (score == null) return "-";
    return score!.toStringAsFixed(2);
  }

  String get pointsFormatted {
    if (isAbsent || score == null) return "-";
    return points.toStringAsFixed(2);
  }

  String get rankFormatted {
    if (score == null || isAbsent || rank <= 0) return "-";
    final suffix = rank == 1 ? "er" : "e";
    return "$rank$suffix${isExAequo ? ' ex' : ''}";
  }
}

class StudentResult {
  final Student student;
  final SchoolClass schoolClass;
  final List<SubjectGrade> grades;
  final double totalPoints; // Somme des points (Produit)
  final double totalCoefficient; // Somme des coefficients
  final double average; // Note moyenne sur 20
  int rank;
  bool isExAequo;
  final int totalCandidates; // Nombre de candidats classés (présents complets)
  final int totalEnrolled; // Effectif total inscrit dans la classe
  final CandidateExamStatus status;
  final String absenceReason;
  final int absentSubjectCount;
  final int missingSubjectCount;
  final double classAverage;
  final double classMaxAverage;
  final double classMinAverage;

  StudentResult({
    required this.student,
    required this.schoolClass,
    required this.grades,
    required this.totalPoints,
    required this.totalCoefficient,
    required this.average,
    this.rank = 1,
    this.isExAequo = false,
    this.totalCandidates = 1,
    int? totalEnrolled,
    this.status = CandidateExamStatus.ranked,
    this.absenceReason = '',
    this.absentSubjectCount = 0,
    this.missingSubjectCount = 0,
    this.classAverage = 10.0,
    this.classMaxAverage = 10.0,
    this.classMinAverage = 10.0,
  }) : totalEnrolled = totalEnrolled ?? totalCandidates;

  bool get isRanked => status == CandidateExamStatus.ranked;
  bool get isTotallyAbsent => status == CandidateExamStatus.totallyAbsent;
  bool get isPartiallyAbsent => status == CandidateExamStatus.partiallyAbsent;

  bool get isAdmitted => isRanked && average >= 10.00;
  bool get isFailed => isRanked && average < 10.00;

  String get decision {
    if (!isRanked) return "NON CLASSÉ";
    return isAdmitted ? "ADMIS(E)" : "AJOURNÉ(E)";
  }

  String get absenceLabel {
    if (isTotallyAbsent) {
      return absentSubjectCount > 0 ? "Absent total" : "Non composé";
    }
    if (isPartiallyAbsent) {
      final totalMissed = absentSubjectCount + missingSubjectCount;
      if (absentSubjectCount > 0 && missingSubjectCount == 0) {
        return "Absent partiel ($absentSubjectCount mat.)";
      }
      if (missingSubjectCount > 0 && absentSubjectCount == 0) {
        return "Notes incomplètes ($missingSubjectCount mat.)";
      }
      return "Absent / Incomplet ($totalMissed mat.)";
    }
    return "-";
  }

  String get mention {
    if (!isRanked) return absenceLabel;
    if (average >= 16.0) return "Très Bien";
    if (average >= 14.0) return "Bien";
    if (average >= 12.0) return "Assez Bien";
    if (average >= 10.0) return "Passable";
    if (average >= 8.0) return "Insuffisant";
    return "Médiocre";
  }

  /// Distinctions Spéciales de l'Élève (comme sur le bulletin test.pdf)
  String get specialDistinction {
    if (!isRanked) return "-";
    if (average >= 16.0) return "Félicitations du Jury";
    if (average >= 14.0) return "Encouragements du Jury";
    if (average >= 12.0) return "Tableau d'Honneur";
    return "-";
  }

  bool get hasTableauHonneur => isRanked && average >= 12.0;
  bool get hasEncouragement => isRanked && average >= 14.0;
  bool get hasFelicitation => isRanked && average >= 16.0;

  String get rankFormatted {
    if (!isRanked || rank <= 0) return "NC";
    final suffix = rank == 1 ? "er" : "e";
    return "$rank$suffix${isExAequo ? ' ex' : ''}";
  }

  String get averageFormatted => isRanked ? average.toStringAsFixed(2) : "-";
  String get totalPointsFormatted => isRanked ? totalPoints.toStringAsFixed(2) : "-";
  String get totalCoefficientFormatted {
    if (!isRanked) return "-";
    return totalCoefficient % 1 == 0
        ? totalCoefficient.toInt().toString()
        : totalCoefficient.toStringAsFixed(1);
  }

  /// Moyenne écrite en lettres (ex: 12.6 -> "douze virgule six")
  String get averageInWords => isRanked ? FrenchNumberWords.convertAverage(average) : "-";
}
