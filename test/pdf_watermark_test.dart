import 'dart:convert' show latin1;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:elyxia_eb/services/pdf_service.dart';
import 'package:elyxia_eb/models/app_settings.dart';
import 'package:elyxia_eb/models/exam.dart';
import 'package:elyxia_eb/models/school_class.dart';
import 'package:elyxia_eb/models/student.dart';
import 'package:elyxia_eb/models/student_result.dart';
import 'package:elyxia_eb/models/subject.dart';

int _countPdfPages(List<int> bytes) {
  final raw = latin1.decode(bytes);
  final match = RegExp(r'/Type\s*/Pages\b[^]*?/Count\s+(\d+)').firstMatch(raw);
  if (match != null) {
    return int.parse(match.group(1)!);
  }
  return RegExp(r'/Type\s*/Page(?:\b|[^s])').allMatches(raw).length;
}

void main() {
  test('PageTheme buildBackground watermark test', () async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          buildBackground: (context) {
            return pw.Center(
              child: pw.Opacity(
                opacity: 0.05,
                child: pw.Text('WATERMARK'),
              ),
            );
          },
        ),
        build: (context) => [
          pw.Text('Hello PV'),
        ],
      ),
    );

    final bytes = await pdf.save();
    expect(bytes.isNotEmpty, true);
  });

  test('PdfService generates single report card and PV report with watermark', () async {
    final settings = AppSettings(
      schoolName: 'Complexe Scolaire Les Victorieux',
      academicYear: '2026-2027',
      primaryColorHex: '#4A148C',
      accentColorHex: '#6A1B9A',
    );
    final exam = Exam(
      id: 1,
      title: 'Examen Blanc Régional N°1',
      academicYear: '2026-2027',
      sessionDate: 'Mars 2026',
    );
    final schoolClass = SchoolClass(
      id: 1,
      name: 'Terminale D',
      level: 'Terminale',
      series: 'D',
      examType: 'BAC 2',
    );
    final student = Student(
      id: 1,
      classId: 1,
      lastName: 'KOUDOSSOU',
      firstName: 'Koffi',
      gender: 'M',
      tableNumber: '101',
      academicYear: '2026-2027',
    );
    final result = StudentResult(
      student: student,
      schoolClass: schoolClass,
      grades: [],
      totalPoints: 250.0,
      totalCoefficient: 20.0,
      average: 12.5,
      rank: 1,
    );

    final reportCardBytes = await PdfService.generateSingleReportCard(
      settings: settings,
      exam: exam,
      result: result,
      applySignatures: false,
    );
    expect(reportCardBytes.isNotEmpty, true);

    final pvBytes = await PdfService.generatePvReport(
      settings: settings,
      exam: exam,
      schoolClass: schoolClass,
      subjects: [],
      results: [result],
      applySignatures: false,
    );
    expect(pvBytes.isNotEmpty, true);
  });

  test('Batch report cards and PV exclude totally and partially absent students and support custom header & Jury President name', () async {
    final settings = AppSettings(
      schoolName: 'Complexe Scolaire Les Victorieux',
      schoolSubTitle: 'Lycée Privé Laïc — DRE Grand-Lomé',
      academicYear: '2026-2027',
      juryPresidentTitle: 'Le Président du Jury',
      juryPresidentName: 'Prof. ADJALLÉ Komlan',
      ministryHeader: "MINISTÈRE DE L'ÉDUCATION NATIONALE\nIESG LOMÉ-OUEST",
      republicCountry: 'RÉPUBLIQUE TOGOLAISE',
      republicMotto: 'Travail - Liberté - Patrie',
      reportHeaderTitle: 'RELEVÉ OFFICIEL PERSONNALISÉ',
      showOfficialHeader: true,
      showSchoolSubTitle: true,
      showEmailInHeader: true,
      headerLogoPosition: 'left',
    );

    final exam = Exam(
      id: 1,
      title: 'Examen Blanc N°2',
      academicYear: '2026-2027',
      sessionDate: 'Avril 2026',
    );
    final schoolClass = SchoolClass(
      id: 1,
      name: '1ère A4',
      level: '1ère',
      series: 'A4',
      examType: 'BAC 1',
    );
    final subjects = List.generate(
      11,
      (i) => Subject(
        id: i + 1,
        classId: 1,
        name: 'Matière ${i + 1}',
        code: 'M${i + 1}',
        coefficient: 2,
        orderIndex: i + 1,
        teacherName: 'Prof ${i + 1}',
      ),
    );
    final grades = subjects
        .map(
          (s) => SubjectGrade(
            subject: s,
            score: 13.5,
            coefficient: 2,
            points: 27.0,
            appreciation: 'Assez Bien',
            rank: 1,
          ),
        )
        .toList();

    final s1 = Student(id: 1, classId: 1, lastName: 'PRESENT', firstName: 'Koffi', gender: 'M', tableNumber: '101');
    final s2 = Student(id: 2, classId: 1, lastName: 'ABSENT_TOTAL', firstName: 'Ama', gender: 'F', tableNumber: '102');
    final s3 = Student(id: 3, classId: 1, lastName: 'ABSENT_PARTIEL', firstName: 'Yao', gender: 'M', tableNumber: '103');

    final results = [
      StudentResult(
        student: s1,
        schoolClass: schoolClass,
        grades: grades,
        totalPoints: 297.0,
        totalCoefficient: 22.0,
        average: 13.5,
        rank: 1,
        totalCandidates: 1,
        status: CandidateExamStatus.ranked,
      ),
      StudentResult(
        student: s2,
        schoolClass: schoolClass,
        grades: grades,
        totalPoints: 0.0,
        totalCoefficient: 0.0,
        average: 0.0,
        rank: 0,
        totalCandidates: 1,
        status: CandidateExamStatus.totallyAbsent,
      ),
      StudentResult(
        student: s3,
        schoolClass: schoolClass,
        grades: grades,
        totalPoints: 0.0,
        totalCoefficient: 0.0,
        average: 0.0,
        rank: 0,
        totalCandidates: 1,
        status: CandidateExamStatus.partiallyAbsent,
      ),
    ];

    final batchBytes = await PdfService.generateBatchReportCards(
      settings: settings,
      exam: exam,
      results: results,
      applySignatures: false,
    );
    expect(batchBytes.isNotEmpty, true);
    // Un seul élève classé (avec 11 matières + en-tête multiligne + sous-titre + nom président jury) => doit tenir sur 1 seule page A5 !
    expect(_countPdfPages(batchBytes), 1);

    final pvBytes = await PdfService.generatePvReport(
      settings: settings,
      exam: exam,
      schoolClass: schoolClass,
      subjects: subjects,
      results: results,
      applySignatures: false,
    );
    expect(pvBytes.isNotEmpty, true);

    // Cas où tous les candidats sont absents : ne crash pas
    final allAbsentBatch = await PdfService.generateBatchReportCards(
      settings: settings,
      exam: exam,
      results: [results[1], results[2]],
      applySignatures: false,
    );
    expect(allAbsentBatch.isNotEmpty, true);

    final allAbsentPv = await PdfService.generatePvReport(
      settings: settings,
      exam: exam,
      schoolClass: schoolClass,
      subjects: subjects,
      results: [results[1]],
      applySignatures: false,
    );
    expect(allAbsentPv.isNotEmpty, true);
  });
}
