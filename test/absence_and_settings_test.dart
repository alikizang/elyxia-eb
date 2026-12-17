import 'package:flutter_test/flutter_test.dart';
import 'package:elyxia_eb/models/app_settings.dart';
import 'package:elyxia_eb/models/mark.dart';
import 'package:elyxia_eb/models/school_class.dart';
import 'package:elyxia_eb/models/student.dart';
import 'package:elyxia_eb/models/subject.dart';
import 'package:elyxia_eb/services/calculation_service.dart';
import 'package:elyxia_eb/services/csv_service.dart';
import 'package:elyxia_eb/services/excel_service.dart';

void main() {
  final schoolClass = SchoolClass(
    id: 1,
    name: 'Terminale D',
    level: 'Terminale',
    series: 'D',
    examType: 'BAC 2',
  );

  final subjects = [
    Subject(id: 1, classId: 1, name: 'Mathématiques', code: 'MATH', coefficient: 4, orderIndex: 1),
    Subject(id: 2, classId: 1, name: 'Français', code: 'FRA', coefficient: 2, orderIndex: 2),
  ];

  final students = [
    Student(id: 1, classId: 1, tableNumber: '101', lastName: 'KOFFI', firstName: 'A', gender: 'M'),
    Student(id: 2, classId: 1, tableNumber: '102', lastName: 'MENSAH', firstName: 'B', gender: 'F'),
    Student(id: 3, classId: 1, tableNumber: '103', lastName: 'LAWSON', firstName: 'C', gender: 'M'),
    Student(id: 4, classId: 1, tableNumber: '104', lastName: 'ABS_TOTAL', firstName: 'D', gender: 'M'),
    Student(id: 5, classId: 1, tableNumber: '105', lastName: 'ABS_PARTIEL', firstName: 'E', gender: 'F'),
    Student(id: 6, classId: 1, tableNumber: '106', lastName: 'NON_NOTE_PARTIEL', firstName: 'F', gender: 'M'),
    Student(id: 7, classId: 1, tableNumber: '107', lastName: 'VIDE_TOTAL', firstName: 'G', gender: 'F'),
  ];

  group('Absence & Non-Classés Guardrails', () {
    test('Cas 1 & Cas 2: totally/partially absent students are not ranked and do not pull min average to 0', () {
      final marks = [
        // Élève 1 : Math 16, Fra 13 -> (64+26)/6 = 15.00
        Mark(examId: 1, studentId: 1, subjectId: 1, score: 16.0),
        Mark(examId: 1, studentId: 1, subjectId: 2, score: 13.0),
        // Élève 2 : Math 11, Fra 11 -> 11.00
        Mark(examId: 1, studentId: 2, subjectId: 1, score: 11.0),
        Mark(examId: 1, studentId: 2, subjectId: 2, score: 11.0),
        // Élève 3 : Math 8, Fra 8 -> 8.00 (vrai minimum de classe, et non 0.00 !)
        Mark(examId: 1, studentId: 3, subjectId: 1, score: 8.0),
        Mark(examId: 1, studentId: 3, subjectId: 2, score: 8.0),
        // Élève 4 : Absent total
        Mark(examId: 1, studentId: 4, subjectId: 1, isAbsent: true),
        Mark(examId: 1, studentId: 4, subjectId: 2, isAbsent: true),
        // Élève 5 : Absent partiel (18 en Math, mais ABS en Français)
        Mark(examId: 1, studentId: 5, subjectId: 1, score: 18.0),
        Mark(examId: 1, studentId: 5, subjectId: 2, isAbsent: true),
        // Élève 6 : Note manquante en Français (14 en Math, vide en Français alors que la classe a composé Français)
        Mark(examId: 1, studentId: 6, subjectId: 1, score: 14.0),
        // Élève 7 : Aucune note saisie du tout
      ];

      final results = CalculationService.computeClassResults(
        schoolClass: schoolClass,
        subjects: subjects,
        students: students,
        marks: marks,
      );

      final ranked = results.where((r) => r.isRanked).toList();
      final nonRanked = results.where((r) => !r.isRanked).toList();

      expect(ranked.length, 3);
      expect(nonRanked.length, 4);

      // Ordre et rangs des classés
      expect(ranked[0].student.id, 1);
      expect(ranked[0].rank, 1);
      expect(ranked[0].rankFormatted, '1er');
      expect(ranked[0].totalCandidates, 3);
      expect(ranked[0].totalEnrolled, 7);

      expect(ranked[1].student.id, 2);
      expect(ranked[1].rank, 2);

      expect(ranked[2].student.id, 3);
      expect(ranked[2].rank, 3);

      // Moyennes de classe strictement calculées sur les 3 classés : (15 + 11 + 8) / 3 = 11.33
      expect(ranked.first.classMaxAverage, 15.0);
      expect(ranked.first.classMinAverage, 8.0);
      expect(ranked.first.classAverage, 11.33);

      // Élève 5 avait 18 en Math mais est exclu : il ne doit PAS voler le rang 1er en Math à l'élève 1 !
      expect(ranked[0].grades[0].rank, 1);
      expect(ranked[0].grades[0].rankFormatted, '1er');

      // Vérification des non-classés
      for (final nr in nonRanked) {
        expect(nr.rank, 0);
        expect(nr.rankFormatted, 'NC');
        expect(nr.isAdmitted, false);
        expect(nr.isFailed, false);
        expect(nr.decision, 'NON CLASSÉ');
        expect(nr.averageFormatted, '-');
        expect(nr.totalPointsFormatted, '-');
      }

      final absPartiel = nonRanked.firstWhere((r) => r.student.id == 5);
      expect(absPartiel.isPartiallyAbsent, true);
      expect(absPartiel.absenceReason.contains('FRA'), true);

      final manquantPartiel = nonRanked.firstWhere((r) => r.student.id == 6);
      expect(manquantPartiel.isPartiallyAbsent, true);
      expect(manquantPartiel.absenceReason.contains('FRA'), true);

      final absTotal = nonRanked.firstWhere((r) => r.student.id == 4);
      expect(absTotal.isTotallyAbsent, true);

      final stats = CalculationService.computeStatistics(results);
      expect(stats.totalStudents, 3);
      expect(stats.totalEnrolled, 7);
      expect(stats.absentCount, 4);
      expect(stats.totallyAbsentCount, 2);
      expect(stats.partiallyAbsentCount, 2);
      expect(stats.admittedCount, 2);
      expect(stats.failedCount, 1);
      expect(stats.successRate, 66.7);
      expect(stats.highestAverage, 15.0);
      expect(stats.lowestAverage, 8.0);
      expect(stats.classAverage, 11.33);

      // Export Excel & CSV ne mettent ni moyenne ni rang aux non classés
      final csvExport = CsvService.exportClassResultsToCsv(subjects, results);
      expect(csvExport.contains('NON CLASSÉ'), true);
      expect(csvExport.contains('NC;104'), true);

      final xlsxBytes = ExcelService.exportClassResultsToXlsx(subjects, results);
      expect(xlsxBytes.isNotEmpty, true);
    });

    test('Genuine 0.00 score (not absent) still counts as present and ranked', () {
      final subset = students.take(2).toList();
      final marks = [
        Mark(examId: 1, studentId: 1, subjectId: 1, score: 12.0),
        Mark(examId: 1, studentId: 1, subjectId: 2, score: 12.0),
        Mark(examId: 1, studentId: 2, subjectId: 1, score: 0.0),
        Mark(examId: 1, studentId: 2, subjectId: 2, score: 0.0),
      ];

      final results = CalculationService.computeClassResults(
        schoolClass: schoolClass,
        subjects: subjects,
        students: subset,
        marks: marks,
      );

      expect(results.every((r) => r.isRanked), true);
      expect(results[1].average, 0.0);
      expect(results[1].rankFormatted, '2e');
      expect(results[1].decision, 'AJOURNÉ(E)');
      expect(results.first.classMinAverage, 0.0);
    });

    test('Progressive grading ignores subjects not yet graded anywhere in the class', () {
      final subset = students.take(2).toList();
      // Seul Mathématiques a des notes, Français pas encore saisi du tout
      final marks = [
        Mark(examId: 1, studentId: 1, subjectId: 1, score: 14.0),
        Mark(examId: 1, studentId: 2, subjectId: 1, score: 10.0),
      ];

      final results = CalculationService.computeClassResults(
        schoolClass: schoolClass,
        subjects: subjects,
        students: subset,
        marks: marks,
      );

      expect(results.every((r) => r.isRanked), true);
      expect(results[0].average, 14.0);
      expect(results[1].average, 10.0);
    });

    test('Empty marks session yields 0 ranked and 0.00 safe stats', () {
      final results = CalculationService.computeClassResults(
        schoolClass: schoolClass,
        subjects: subjects,
        students: students.take(3).toList(),
        marks: [],
      );

      final stats = CalculationService.computeStatistics(results);
      expect(stats.totalStudents, 0);
      expect(stats.totalEnrolled, 3);
      expect(stats.absentCount, 3);
      expect(stats.classAverage, 0.0);
      expect(stats.highestAverage, 0.0);
      expect(stats.lowestAverage, 0.0);
    });
  });

  group('AppSettings Header Customization & Jury President Name', () {
    test('Legacy settings row maps republic_header cleanly to split fields', () {
      final legacy = AppSettings.fromMap({
        'id': 1,
        'school_name': 'LYCÉE MODERNE',
        'academic_year': '2025-2026',
        'republic_header': "RÉPUBLIQUE DU BÉNIN\nFraternité - Justice - Travail\nMINISTÈRE DES ENSEIGNEMENTS",
      });

      expect(legacy.republicCountry, 'RÉPUBLIQUE DU BÉNIN');
      expect(legacy.republicMotto, 'Fraternité - Justice - Travail');
      expect(legacy.ministryHeader, 'MINISTÈRE DES ENSEIGNEMENTS');
      expect(legacy.juryPresidentTitle, 'Le Président du Jury');
      expect(legacy.juryPresidentName, '');
      expect(legacy.headerLogoPosition, 'both');
    });

    test('toMap, fromMap and copyWith clear flags work properly', () {
      final settings = AppSettings(
        schoolName: 'COMPLEXE VICTORIEUX',
        academicYear: '2026-2027',
        juryPresidentTitle: 'La Présidente du Jury',
        juryPresidentName: 'Mme LAWSON Akouvi',
        ministryHeader: "MINISTÈRE DE L'ÉDUCATION\nDRE GRAND-LOMÉ",
        republicCountry: 'RÉPUBLIQUE TOGOLAISE',
        republicMotto: 'Travail - Liberté - Patrie',
        reportHeaderTitle: 'RELEVÉ DE NOTES D\'EXAMEN BLANC',
        reportFooterNote: 'Original unique certifié.',
        showOfficialHeader: true,
        showSchoolSubTitle: false,
        showEmailInHeader: true,
        headerLogoPosition: 'left',
        logoBase64: 'YWJj',
        directorSignatureBase64: 'ZGVm',
        jurySignatureBase64: 'Z2hp',
        schoolStampBase64: 'amts',
      );

      final roundTrip = AppSettings.fromMap(settings.toMap());
      expect(roundTrip.juryPresidentTitle, 'La Présidente du Jury');
      expect(roundTrip.juryPresidentName, 'Mme LAWSON Akouvi');
      expect(roundTrip.ministryHeader, "MINISTÈRE DE L'ÉDUCATION\nDRE GRAND-LOMÉ");
      expect(roundTrip.reportHeaderTitle, 'RELEVÉ DE NOTES D\'EXAMEN BLANC');
      expect(roundTrip.showSchoolSubTitle, false);
      expect(roundTrip.showEmailInHeader, true);
      expect(roundTrip.headerLogoPosition, 'left');

      final cleared = roundTrip.copyWith(
        clearLogo: true,
        clearDirectorSignature: true,
        clearJurySignature: true,
        clearSchoolStamp: true,
      );
      expect(cleared.logoBase64, isNull);
      expect(cleared.directorSignatureBase64, isNull);
      expect(cleared.jurySignatureBase64, isNull);
      expect(cleared.schoolStampBase64, isNull);
    });

    test('Marks CSV parser preserves >20 scores so MarksEntryScreen guardrail can highlight them', () {
      const csv = "N° Table;Nom & Prénoms;Note /20;Absent\n"
          "101;KOFFI;24.5;NON\n"
          "102;MENSAH;;OUI\n";
      final parsed = CsvService.parseMarksCsv(csv);
      expect(parsed.length, 2);
      expect(parsed[0].score, 24.5);
      expect(parsed[1].isAbsent, true);
    });
  });
}
