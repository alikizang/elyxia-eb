import 'dart:convert' show base64Decode;
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/app_settings.dart';
import '../models/exam.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import '../models/student_result.dart';
import '../models/subject.dart';
import '../theme/app_colors.dart';

class PdfService {
  /// Nettoie les caractères typographiques complexes pour éviter les symboles bizarres
  static String sanitizeText(String text) {
    return text
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('…', '...')
        .replaceAll('\u00A0', ' '); // espace insécable
  }

  /// Charge les polices TTF Unicode (Roboto) pour un affichage parfait 100% hors-ligne
  static Future<pw.ThemeData> _loadPdfTheme() async {
    try {
      final regularData = await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
      final italicData = await rootBundle.load('assets/fonts/Roboto-Italic.ttf');

      final fontRegular = pw.Font.ttf(regularData);
      final fontBold = pw.Font.ttf(boldData);
      final fontItalic = pw.Font.ttf(italicData);

      return pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
        italic: fontItalic,
      );
    } catch (_) {
      return pw.ThemeData();
    }
  }

  /// Charge le logo de l'établissement (depuis la base SQLite en Base64 ou depuis les assets)
  static Future<Uint8List?> _loadSchoolLogo(AppSettings settings) async {
    if (settings.logoBase64 != null && settings.logoBase64!.isNotEmpty) {
      try {
        return base64Decode(settings.logoBase64!);
      } catch (_) {}
    }
    // Logo par défaut de l'établissement (Complexe Scolaire Les Victorieux)
    try {
      final byteData = await rootBundle.load('assets/images/school_logo_default.jpg');
      return byteData.buffer.asUint8List();
    } catch (_) {}
    return null;
  }

  /// Décode une chaîne Base64 en bytes
  static Uint8List? _decodeBase64(String? base64Str) {
    if (base64Str == null || base64Str.isEmpty) return null;
    try {
      return base64Decode(base64Str);
    } catch (_) {
      return null;
    }
  }

  /// Convertit une couleur Hex en PdfColor
  static PdfColor _getPdfPrimary(AppSettings settings) {
    final c = AppColors.fromHex(settings.primaryColorHex);
    return PdfColor(c.r, c.g, c.b);
  }

  static PdfColor _getPdfAccent(AppSettings settings) {
    final c = AppColors.fromHex(settings.accentColorHex);
    return PdfColor(c.r, c.g, c.b);
  }

  static String _formatCoef(double coef) {
    return coef % 1 == 0 ? coef.toInt().toString() : coef.toStringAsFixed(1);
  }

  static String _buildContactLine(AppSettings settings) {
    final parts = <String>[];
    if (settings.schoolAddress.trim().isNotEmpty) {
      parts.add(settings.schoolAddress.trim());
    }
    if (settings.schoolPoBox.trim().isNotEmpty &&
        !settings.schoolAddress.toLowerCase().contains(settings.schoolPoBox.trim().toLowerCase())) {
      parts.add(settings.schoolPoBox.trim());
    }
    if (settings.schoolPhone.trim().isNotEmpty) {
      parts.add("Tél : ${settings.schoolPhone.trim()}");
    }
    if (settings.showEmailInHeader && settings.schoolEmail.trim().isNotEmpty) {
      parts.add(settings.schoolEmail.trim());
    }
    return sanitizeText(parts.join(' • '));
  }

  static pw.Widget _buildMinistryBlock(
    AppSettings settings, {
    double fontSize = 7.0,
    PdfColor color = const PdfColor.fromInt(0xFF1E293B),
    pw.CrossAxisAlignment align = pw.CrossAxisAlignment.start,
  }) {
    final lines = settings.ministryHeader
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return pw.SizedBox.shrink();

    return pw.Column(
      crossAxisAlignment: align,
      children: lines.asMap().entries.map((entry) {
        final idx = entry.key;
        final text = sanitizeText(entry.value);
        return pw.Text(
          text,
          textAlign: align == pw.CrossAxisAlignment.end ? pw.TextAlign.right : pw.TextAlign.left,
          style: pw.TextStyle(
            fontSize: idx == 0 ? fontSize : (fontSize - 0.8).clamp(5.0, fontSize),
            fontWeight: idx == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: idx == 0 ? color : PdfColors.grey700,
          ),
        );
      }).toList(),
    );
  }

  static pw.Widget _buildRepublicBlock(
    AppSettings settings, {
    double titleSize = 7.0,
    double mottoSize = 5.6,
    PdfColor color = const PdfColor.fromInt(0xFF1E293B),
    pw.CrossAxisAlignment align = pw.CrossAxisAlignment.end,
  }) {
    final country = settings.republicCountry.trim();
    final motto = settings.republicMotto.trim();
    if (country.isEmpty && motto.isEmpty) return pw.SizedBox.shrink();

    return pw.Column(
      crossAxisAlignment: align,
      children: [
        if (country.isNotEmpty)
          pw.Text(
            sanitizeText(country),
            style: pw.TextStyle(fontSize: titleSize, fontWeight: pw.FontWeight.bold, color: color),
          ),
        if (motto.isNotEmpty)
          pw.Text(
            sanitizeText(motto),
            style: pw.TextStyle(fontSize: mottoSize, fontStyle: pw.FontStyle.italic, color: PdfColors.grey800),
          ),
      ],
    );
  }

  /// Génère le relevé individuel A5 pour un élève
  static Future<Uint8List> generateSingleReportCard({
    required AppSettings settings,
    required Exam exam,
    required StudentResult result,
    bool applySignatures = true,
  }) async {
    final theme = await _loadPdfTheme();
    final logoBytes = await _loadSchoolLogo(settings);
    final directorSigBytes = (applySignatures && settings.autoApplyDirectorSignature) ? _decodeBase64(settings.directorSignatureBase64) : null;
    final jurySigBytes = (applySignatures && settings.autoApplyJurySignature) ? _decodeBase64(settings.jurySignatureBase64) : null;
    final stampBytes = (applySignatures && settings.autoApplyStamp) ? _decodeBase64(settings.schoolStampBase64) : null;

    final pdf = pw.Document(
      title: "Relevé - ${result.student.fullName}",
      author: settings.schoolName,
      theme: theme,
    );

    if (!result.isRanked) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(24),
          build: (context) => pw.Center(
            child: pw.Text(
              sanitizeText(
                "Document non disponible : ${result.student.fullName} est marqué(e) absent(e) ou non classé(e) (${result.absenceLabel}).",
              ),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            ),
          ),
        ),
      );
      return pdf.save();
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        build: (context) => _buildReportCardContent(
          context: context,
          settings: settings,
          exam: exam,
          result: result,
          logoBytes: logoBytes,
          directorSigBytes: directorSigBytes,
          jurySigBytes: jurySigBytes,
          stampBytes: stampBytes,
          applySignatures: applySignatures,
        ),
      ),
    );

    return pdf.save();
  }

  /// Génère l'ensemble des relevés A5 de toute la classe (1 page par élève classé ; les absents sont exclus)
  static Future<Uint8List> generateBatchReportCards({
    required AppSettings settings,
    required Exam exam,
    required List<StudentResult> results,
    bool applySignatures = true,
  }) async {
    final eligibleResults = results.where((r) => r.isRanked).toList();
    final theme = await _loadPdfTheme();
    final logoBytes = await _loadSchoolLogo(settings);
    final directorSigBytes = (applySignatures && settings.autoApplyDirectorSignature) ? _decodeBase64(settings.directorSignatureBase64) : null;
    final jurySigBytes = (applySignatures && settings.autoApplyJurySignature) ? _decodeBase64(settings.jurySignatureBase64) : null;
    final stampBytes = (applySignatures && settings.autoApplyStamp) ? _decodeBase64(settings.schoolStampBase64) : null;

    final pdf = pw.Document(
      title: "Relevés de notes - ${eligibleResults.isNotEmpty ? eligibleResults.first.schoolClass.name : (results.isNotEmpty ? results.first.schoolClass.name : '')}",
      author: settings.schoolName,
      theme: theme,
    );

    if (eligibleResults.isEmpty) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(24),
          build: (context) => pw.Center(
            child: pw.Text(
              sanitizeText("Aucun relevé de notes à générer : aucun candidat classé pour cette session (absents exclus)."),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            ),
          ),
        ),
      );
      return pdf.save();
    }

    for (final result in eligibleResults) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          build: (context) => _buildReportCardContent(
            context: context,
            settings: settings,
            exam: exam,
            result: result,
            logoBytes: logoBytes,
            directorSigBytes: directorSigBytes,
            jurySigBytes: jurySigBytes,
            stampBytes: stampBytes,
            applySignatures: applySignatures,
          ),
        ),
      );
    }

    return pdf.save();
  }

  /// Contenu d'un Relevé de Notes A5 officiel, prestigieux et authentique
  static pw.Widget _buildReportCardContent({
    required pw.Context context,
    required AppSettings settings,
    required Exam exam,
    required StudentResult result,
    Uint8List? logoBytes,
    Uint8List? directorSigBytes,
    Uint8List? jurySigBytes,
    Uint8List? stampBytes,
    bool applySignatures = true,
  }) {
    final today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final cityClean = sanitizeText(settings.schoolCity)
        .replaceAll(RegExp(r'[-–—, ]*TOGO\b', caseSensitive: false), '')
        .trim();
    final displayCity = cityClean.isNotEmpty ? cityClean : 'Lomé';
    final primaryColor = _getPdfPrimary(settings);
    final accentColor = _getPdfAccent(settings);
    const darkColor = PdfColor.fromInt(0xFF1E293B);
    const borderColor = PdfColor.fromInt(0xFFCBD5E1);
    const successColor = PdfColor.fromInt(0xFF15803D);
    const errorColor = PdfColor.fromInt(0xFFB91C1C);

    // Ajustement dynamique équilibré et généreux selon le nombre de matières
    final numSubjects = result.grades.length;
    final isHeavy = numSubjects >= 11;
    final isMedium = numSubjects >= 9 && numSubjects < 11;

    final double sectionGap = isHeavy ? 5.5 : (isMedium ? 7.0 : 9.0);
    final double tableRowPad = isHeavy ? 2.8 : (isMedium ? 3.5 : 4.3);
    final double tableFontSize = isHeavy ? 7.1 : (isMedium ? 7.5 : 8.0);
    final double stampHeight = isHeavy ? 38.0 : (isMedium ? 44.0 : 50.0);
    const double signatureBoxWidth = 182.0;

    final showSubTitle = settings.showSchoolSubTitle && settings.schoolSubTitle.trim().isNotEmpty;
    final contactLine = _buildContactLine(settings);
    final logoPos = settings.headerLogoPosition;
    final showLeftLogo = logoBytes != null && (logoPos == 'both' || logoPos == 'left');
    final showRightLogo = logoBytes != null && logoPos == 'both';
    final docBannerTitle = settings.reportHeaderTitle.trim().isNotEmpty
        ? settings.reportHeaderTitle.trim().toUpperCase()
        : AppSettings.defaultReportHeaderTitle;
    final footerNotice = settings.reportFooterNote.trim().isNotEmpty
        ? settings.reportFooterNote.trim()
        : AppSettings.defaultReportFooterNote;

    return pw.Stack(
      children: [
        // 1. FILIGRANE CENTRAL DE L'ÉTABLISSEMENT (Sécurisé, authentique et visible à l'écran comme au papier)
        pw.Positioned.fill(
          child: pw.Center(
            child: pw.Opacity(
              opacity: 0.25,
              child: pw.Stack(
                alignment: pw.Alignment.center,
                children: [
                  // Anneau extérieur officiel (sécurité filigrane institutionnel)
                  pw.Container(
                    width: 260,
                    height: 260,
                    decoration: pw.BoxDecoration(
                      shape: pw.BoxShape.circle,
                      border: pw.Border.all(
                        color: primaryColor,
                        width: 2.4,
                      ),
                    ),
                  ),
                  // Anneau intérieur de sécurité
                  pw.Container(
                    width: 246,
                    height: 246,
                    decoration: pw.BoxDecoration(
                      shape: pw.BoxShape.circle,
                      border: pw.Border.all(
                        color: primaryColor,
                        width: 1.2,
                      ),
                    ),
                  ),
                  // Logo central de l'établissement ou Sceau textuel de secours
                  if (logoBytes != null)
                    pw.ClipOval(
                      child: pw.Image(
                        pw.MemoryImage(logoBytes),
                        width: 220,
                        height: 220,
                        fit: pw.BoxFit.contain,
                      ),
                    )
                  else
                    pw.Container(
                      width: 220,
                      height: 220,
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        sanitizeText(settings.schoolName.toUpperCase()),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          color: primaryColor,
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        // 2. CADRE DE SÉCURITÉ OFFICIEL (Double filet institutionnel de diplôme)
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: primaryColor, width: 1.0),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
          ),
          padding: const pw.EdgeInsets.all(2.0),
          child: pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: borderColor, width: 0.45),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
            ),
            padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 6),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // A. EN-TÊTE OFFICIEL DE L'ÉTABLISSEMENT
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // Logo Gauche
                    if (showLeftLogo)
                      pw.Container(
                        width: 44,
                        height: 44,
                        margin: const pw.EdgeInsets.only(right: 6),
                        child: pw.ClipOval(
                          child: pw.Image(pw.MemoryImage(logoBytes), fit: pw.BoxFit.contain),
                        ),
                      )
                    else if (logoPos == 'both')
                      pw.SizedBox(width: 44),

                    // Bloc Central : Ministère & Informations Établissement
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          if (settings.showOfficialHeader &&
                              (settings.ministryHeader.trim().isNotEmpty ||
                                  settings.republicCountry.trim().isNotEmpty ||
                                  settings.republicMotto.trim().isNotEmpty))
                            pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Flexible(
                                  child: _buildMinistryBlock(settings, fontSize: 6.8, color: darkColor),
                                ),
                                pw.SizedBox(width: 6),
                                pw.Flexible(
                                  child: _buildRepublicBlock(settings, titleSize: 6.8, mottoSize: 5.5, color: darkColor),
                                ),
                              ],
                            ),
                          pw.SizedBox(height: 2.0),
                          pw.Text(
                            sanitizeText(settings.schoolName),
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: 11.0, fontWeight: pw.FontWeight.bold, color: primaryColor),
                          ),
                          if (showSubTitle)
                            pw.Text(
                              sanitizeText(settings.schoolSubTitle),
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: darkColor),
                            ),
                          if (settings.schoolSlogan.trim().isNotEmpty)
                            pw.Text(
                              sanitizeText(settings.schoolSlogan),
                              textAlign: pw.TextAlign.center,
                              style: const pw.TextStyle(fontSize: 6.2, fontStyle: pw.FontStyle.italic, color: PdfColors.grey800),
                            ),
                          if (contactLine.isNotEmpty) ...[
                            pw.SizedBox(height: 1),
                            pw.Text(
                              contactLine,
                              textAlign: pw.TextAlign.center,
                              style: const pw.TextStyle(fontSize: 6.0, color: PdfColors.grey700),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Logo Droit
                    if (showRightLogo)
                      pw.Container(
                        width: 44,
                        height: 44,
                        margin: const pw.EdgeInsets.only(left: 6),
                        child: pw.ClipOval(
                          child: pw.Image(pw.MemoryImage(logoBytes), fit: pw.BoxFit.contain),
                        ),
                      )
                    else if (logoPos == 'both')
                      pw.SizedBox(width: 44),
                  ],
                ),

                pw.SizedBox(height: sectionGap),

                // B. BANNIÈRE TITRE DU RELEVÉ & SÉRIE
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                  decoration: pw.BoxDecoration(
                    color: primaryColor,
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2.5)),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          sanitizeText("$docBannerTitle — ${exam.title.toUpperCase()}"),
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8.8,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      pw.SizedBox(width: 6),
                      pw.Text(
                        sanitizeText("SÉRIE ${result.schoolClass.series.toUpperCase()} (${result.schoolClass.examType})"),
                        style: pw.TextStyle(
                          color: accentColor,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8.8,
                        ),
                      ),
                    ],
                  ),
                ),

                // Ligne Métadonnées Session & Promotion
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2.5, horizontal: 6),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: borderColor, width: 0.5),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        "Année Scolaire : ${exam.academicYear}",
                        style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                      pw.Text(
                        "Classe : ${result.schoolClass.name}",
                        style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                      pw.Text(
                        "Session : ${exam.sessionDate}",
                        style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                      pw.Text(
                        "Effectif : ${result.totalCandidates} candidats",
                        style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: sectionGap),

                // C. CARTOUCHE D'IDENTITÉ DU CANDIDAT
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: borderColor, width: 0.5),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2.5)),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Expanded(
                            flex: 6,
                            child: pw.RichText(
                              text: pw.TextSpan(
                                style: const pw.TextStyle(fontSize: 8.0, color: darkColor),
                                children: [
                                  const pw.TextSpan(text: "NOM ET PRÉNOMS : ", style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                                  pw.TextSpan(
                                    text: sanitizeText(result.student.fullName),
                                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.2, color: primaryColor),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: primaryColor, width: 0.6),
                              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
                            ),
                            child: pw.Text(
                              "N° TABLE : ${result.student.tableNumber.isNotEmpty ? result.student.tableNumber : '-'}",
                              style: pw.TextStyle(fontSize: 8.0, fontWeight: pw.FontWeight.bold, color: primaryColor),
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Text(
                            "Mtle : ${result.student.matricule.isNotEmpty ? result.student.matricule : '-'}",
                            style: const pw.TextStyle(fontSize: 7.5, color: darkColor),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 2.5),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            "Date et Lieu de Naissance : ${result.student.birthDate.isNotEmpty ? result.student.birthDate : '-'} à ${result.student.birthPlace.isNotEmpty ? result.student.birthPlace : '-'}",
                            style: const pw.TextStyle(fontSize: 7.0, color: PdfColors.grey800),
                          ),
                          pw.Text(
                            "Sexe : ${result.student.gender == 'M' ? 'Masculin' : 'Féminin'}    |    Doublant : ${result.student.isRepeater ? 'OUI' : 'NON'}",
                            style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: sectionGap),

                // D. TABLEAU OFFICIEL DES NOTES
                pw.Table(
                  border: pw.TableBorder.all(color: borderColor, width: 0.5),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.8), // N°
                    1: pw.FlexColumnWidth(4.6), // Matières
                    2: pw.FlexColumnWidth(1.8), // Note /20
                    3: pw.FlexColumnWidth(1.2), // Coef
                    4: pw.FlexColumnWidth(1.8), // Produit (Points)
                    5: pw.FlexColumnWidth(1.4), // Rang
                    6: pw.FlexColumnWidth(2.6), // Appréciation
                    7: pw.FlexColumnWidth(3.0), // Nom des Professeurs
                  },
                  children: [
                    // Ligne d'en-tête du tableau
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: primaryColor),
                      children: [
                        _buildTableHeader("N°", fontSize: tableFontSize, verticalPadding: tableRowPad),
                        _buildTableHeader("Matières", align: pw.TextAlign.left, fontSize: tableFontSize, verticalPadding: tableRowPad),
                        _buildTableHeader("Note /20", fontSize: tableFontSize, verticalPadding: tableRowPad),
                        _buildTableHeader("Coef.", fontSize: tableFontSize, verticalPadding: tableRowPad),
                        _buildTableHeader("Produit", fontSize: tableFontSize, verticalPadding: tableRowPad),
                        _buildTableHeader("Rang", fontSize: tableFontSize, verticalPadding: tableRowPad),
                        _buildTableHeader("Appréciation", fontSize: tableFontSize, verticalPadding: tableRowPad),
                        _buildTableHeader("Professeur", fontSize: tableFontSize, verticalPadding: tableRowPad),
                      ],
                    ),
                    // Lignes des matières
                    ...result.grades.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final g = entry.value;

                      return pw.TableRow(
                        decoration: const pw.BoxDecoration(),
                        children: [
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: tableRowPad),
                            child: pw.Text("${idx + 1}", textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: tableFontSize)),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(horizontal: 4, vertical: tableRowPad),
                            child: pw.Text(
                              sanitizeText(g.subject.name),
                              style: pw.TextStyle(fontSize: tableFontSize, fontWeight: pw.FontWeight.bold, color: darkColor),
                            ),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: tableRowPad),
                            child: pw.Text(
                              g.scoreFormatted,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                fontSize: tableFontSize + 0.3,
                                fontWeight: pw.FontWeight.bold,
                                color: g.isAbsent ? errorColor : ((g.score ?? 0) < 10 ? errorColor : darkColor),
                              ),
                            ),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: tableRowPad),
                            child: pw.Text(
                              _formatCoef(g.coefficient),
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: tableFontSize),
                            ),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: tableRowPad),
                            child: pw.Text(
                              g.pointsFormatted,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: tableFontSize, fontWeight: pw.FontWeight.bold),
                            ),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: tableRowPad),
                            child: pw.Text(
                              g.rankFormatted,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: tableFontSize),
                            ),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(horizontal: 2, vertical: tableRowPad),
                            child: pw.Text(
                              sanitizeText(g.appreciation),
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: tableFontSize - 0.2, color: g.isAbsent ? errorColor : darkColor),
                            ),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(horizontal: 2, vertical: tableRowPad),
                            child: pw.Text(
                              sanitizeText(g.subject.teacherName.isNotEmpty ? g.subject.teacherName : "-"),
                              textAlign: pw.TextAlign.left,
                              style: pw.TextStyle(fontSize: tableFontSize - 0.7),
                            ),
                          ),
                        ],
                      );
                    }),
                    // Ligne TOTAL DU RELEVÉ
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(
                          top: pw.BorderSide(color: borderColor, width: 0.7),
                          bottom: pw.BorderSide(color: borderColor, width: 0.7),
                        ),
                      ),
                      children: [
                        pw.Padding(padding: pw.EdgeInsets.all(tableRowPad), child: pw.Text("")),
                        pw.Padding(
                          padding: pw.EdgeInsets.symmetric(horizontal: 4, vertical: tableRowPad),
                          child: pw.Text(
                            "TOTAL GÉNÉRAL",
                            style: pw.TextStyle(fontSize: tableFontSize + 0.4, fontWeight: pw.FontWeight.bold, color: primaryColor),
                          ),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(tableRowPad),
                          child: pw.Text("-", textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: tableFontSize)),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(tableRowPad),
                          child: pw.Text(
                            result.totalCoefficientFormatted,
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: tableFontSize + 0.4, fontWeight: pw.FontWeight.bold, color: primaryColor),
                          ),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(tableRowPad),
                          child: pw.Text(
                            result.totalPointsFormatted,
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: tableFontSize + 0.4, fontWeight: pw.FontWeight.bold, color: primaryColor),
                          ),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(tableRowPad),
                          child: pw.Text("-", textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: tableFontSize)),
                        ),
                        pw.Padding(padding: pw.EdgeInsets.all(tableRowPad), child: pw.Text("")),
                        pw.Padding(padding: pw.EdgeInsets.all(tableRowPad), child: pw.Text("")),
                      ],
                    ),
                  ],
                ),

                pw.SizedBox(height: sectionGap),

                // F. BILAN DE DÉLIBÉRATION OFFICIEL & CLASSEMENT
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: primaryColor, width: 0.8),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                  ),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      // Bloc 1 : Moyenne Générale & En Lettres
                      pw.Expanded(
                        flex: 4,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              "MOYENNE GÉNÉRALE",
                              style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                            ),
                            pw.SizedBox(height: 1.5),
                            pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Text(
                                  result.averageFormatted,
                                  style: pw.TextStyle(
                                    fontSize: 16.0,
                                    fontWeight: pw.FontWeight.bold,
                                    color: result.isAdmitted ? primaryColor : errorColor,
                                  ),
                                ),
                                pw.Padding(
                                  padding: const pw.EdgeInsets.only(bottom: 2, left: 3),
                                  child: pw.Text("/ 20", style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700)),
                                ),
                              ],
                            ),
                            pw.Text(
                              "En Lettres : ${sanitizeText(result.averageInWords)}",
                              style: pw.TextStyle(fontSize: 6.8, fontStyle: pw.FontStyle.italic, color: darkColor),
                            ),
                            pw.SizedBox(height: 1.5),
                            pw.Text(
                              "RANG : ${result.rankFormatted} / ${result.totalCandidates} élèves",
                              style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold, color: darkColor),
                            ),
                          ],
                        ),
                      ),

                      pw.Container(width: 0.5, height: 44, color: borderColor, margin: const pw.EdgeInsets.symmetric(horizontal: 6)),

                      // Bloc 2 : Décision du Jury & Mentions
                      pw.Expanded(
                        flex: 4,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Text(
                              "DÉCISION DU JURY",
                              style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                            ),
                            pw.SizedBox(height: 2.5),
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: pw.BoxDecoration(
                                color: result.isAdmitted ? const PdfColor(0.85, 0.98, 0.90) : const PdfColor(0.99, 0.88, 0.88),
                                border: pw.Border.all(
                                  color: result.isAdmitted ? successColor : errorColor,
                                  width: 0.9,
                                ),
                                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2.5)),
                              ),
                              child: pw.Text(
                                result.decision,
                                style: pw.TextStyle(
                                  fontSize: 9.2,
                                  fontWeight: pw.FontWeight.bold,
                                  color: result.isAdmitted ? successColor : errorColor,
                                ),
                              ),
                            ),
                            pw.SizedBox(height: 2.5),
                            pw.Text(
                              "Mention : ${result.mention}",
                              style: pw.TextStyle(fontSize: 7.2, fontStyle: pw.FontStyle.italic, color: darkColor),
                            ),
                            if (result.specialDistinction != "-")
                              pw.Container(
                                margin: const pw.EdgeInsets.only(top: 2),
                                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: const pw.BoxDecoration(
                                  color: PdfColor(0.93, 0.97, 1.0),
                                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
                                ),
                                child: pw.Text(
                                  result.specialDistinction,
                                  style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: primaryColor),
                                ),
                              ),
                          ],
                        ),
                      ),

                      pw.Container(width: 0.5, height: 44, color: borderColor, margin: const pw.EdgeInsets.symmetric(horizontal: 6)),

                      // Bloc 3 : Profil de la Promotion
                      pw.Expanded(
                        flex: 4,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              "STATISTIQUES CLASSE",
                              style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                            ),
                            pw.SizedBox(height: 2.5),
                            _buildStatLine("Plus forte moyenne :", "${result.classMaxAverage.toStringAsFixed(2)} / 20"),
                            _buildStatLine("Moyenne de classe :", "${result.classAverage.toStringAsFixed(2)} / 20"),
                            _buildStatLine("Plus faible moyenne :", "${result.classMinAverage.toStringAsFixed(2)} / 20"),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: sectionGap),

                // G. SIGNATURES & VALIDATION OFFICIELLE (Grand espace réservé aux cachets et signatures)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Cadre Signature Gauche : Président du Jury
                    pw.Container(
                      width: signatureBoxWidth,
                      padding: const pw.EdgeInsets.all(5),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: borderColor, width: 0.5),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2.5)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Text(
                            "(Visa, Observations & Signature)",
                            style: const pw.TextStyle(fontSize: 6.0, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            sanitizeText(settings.juryPresidentTitle),
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                          ),
                          pw.SizedBox(height: 2),
                          if (applySignatures && jurySigBytes != null) ...[
                            pw.Container(
                              height: stampHeight,
                              child: pw.Image(pw.MemoryImage(jurySigBytes), fit: pw.BoxFit.contain),
                            ),
                          ] else ...[
                            pw.Container(
                              height: stampHeight,
                              alignment: pw.Alignment.bottomCenter,
                              padding: const pw.EdgeInsets.only(bottom: 4),
                              child: pw.Container(
                                width: 110,
                                height: 0.5,
                                color: borderColor,
                              ),
                            ),
                          ],
                          pw.SizedBox(height: 2),
                          pw.Text(
                            settings.juryPresidentName.trim().isNotEmpty
                                ? sanitizeText(settings.juryPresidentName.trim())
                                : " ",
                            style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                          ),
                        ],
                      ),
                    ),

                    // Cadre Signature Droit : Chef d'Établissement & Cachet
                    pw.Container(
                      width: signatureBoxWidth,
                      padding: const pw.EdgeInsets.all(5),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: borderColor, width: 0.5),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2.5)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Text(
                            "Fait à $displayCity, le $today",
                            style: const pw.TextStyle(fontSize: 6.8, fontStyle: pw.FontStyle.italic),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            sanitizeText(settings.directorTitle),
                            style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: darkColor),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Container(
                            height: stampHeight,
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              children: [
                                // Cachet officiel de l'établissement (espace réservé propre sans écriture ni cadre)
                                if (applySignatures && stampBytes != null)
                                  pw.Container(
                                    width: 58,
                                    height: stampHeight,
                                    margin: const pw.EdgeInsets.only(right: 6),
                                    child: pw.Image(pw.MemoryImage(stampBytes), fit: pw.BoxFit.contain),
                                  )
                                else
                                  pw.SizedBox(
                                    width: 58,
                                    height: stampHeight,
                                  ),

                                // Signature du Directeur
                                if (applySignatures && directorSigBytes != null)
                                  pw.Container(
                                    width: 65,
                                    height: stampHeight,
                                    child: pw.Image(pw.MemoryImage(directorSigBytes), fit: pw.BoxFit.contain),
                                  )
                                else
                                  pw.Container(
                                    width: 65,
                                    height: stampHeight,
                                    alignment: pw.Alignment.bottomCenter,
                                    padding: const pw.EdgeInsets.only(bottom: 4),
                                    child: pw.Container(
                                      width: 60,
                                      height: 0.5,
                                      color: borderColor,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            sanitizeText(settings.directorName),
                            style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                pw.SizedBox(height: isHeavy ? 3.0 : 4.5),

                // H. PIED DE PAGE SÉCURISÉ & RÉFÉRENCE OFFICIELLE
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        "Réf. Archive : EB-${exam.academicYear.replaceAll('/', '-')}-${result.schoolClass.series}-${result.student.tableNumber.isNotEmpty ? result.student.tableNumber : (result.student.id ?? 0)} • Document certifié conforme",
                        style: const pw.TextStyle(fontSize: 5.6, color: PdfColors.grey700),
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    pw.Text(
                      sanitizeText(footerNotice),
                      style: const pw.TextStyle(fontSize: 5.6, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Procès-Verbal (PV) / Fiche Récapitulative officielle en A4 Paysage (exclut les absents / non classés)
  static Future<Uint8List> generatePvReport({
    required AppSettings settings,
    required Exam exam,
    required SchoolClass schoolClass,
    required List<Subject> subjects,
    required List<StudentResult> results,
    bool applySignatures = true,
  }) async {
    final eligibleResults = results.where((r) => r.isRanked).toList();
    final excludedCount = results.length - eligibleResults.length;

    final theme = await _loadPdfTheme();
    final logoBytes = await _loadSchoolLogo(settings);
    final directorSigBytes = (applySignatures && settings.autoApplyDirectorSignature) ? _decodeBase64(settings.directorSignatureBase64) : null;
    final jurySigBytes = (applySignatures && settings.autoApplyJurySignature) ? _decodeBase64(settings.jurySignatureBase64) : null;
    final stampBytes = (applySignatures && settings.autoApplyStamp) ? _decodeBase64(settings.schoolStampBase64) : null;
    final primaryColor = _getPdfPrimary(settings);
    const darkColor = PdfColor.fromInt(0xFF1E293B);
    const headerBg = PdfColor.fromInt(0xFFF1F5F9);
    const borderColor = PdfColor.fromInt(0xFFCBD5E1);
    const successColor = PdfColor.fromInt(0xFF15803D);
    const errorColor = PdfColor.fromInt(0xFFB91C1C);

    final pdf = pw.Document(
      title: "PV Délibération - ${schoolClass.name} - ${exam.title}",
      author: settings.schoolName,
      theme: theme,
    );

    if (eligibleResults.isEmpty) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),
          build: (context) => pw.Center(
            child: pw.Text(
              sanitizeText("Aucun Procès-Verbal à générer : aucun candidat classé pour cette session (absents exclus)."),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
            ),
          ),
        ),
      );
      return pdf.save();
    }

    final today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final cityClean = sanitizeText(settings.schoolCity)
        .replaceAll(RegExp(r'[-–—, ]*TOGO\b', caseSensitive: false), '')
        .trim();
    final displayCity = cityClean.isNotEmpty ? cityClean : 'Lomé';

    int admitted = 0;
    for (final r in eligibleResults) {
      if (r.isAdmitted) admitted++;
    }
    final rate = eligibleResults.isNotEmpty ? (admitted / eligibleResults.length * 100).toStringAsFixed(1) : "0.0";
    final contactLine = _buildContactLine(settings);
    final showLogoInPv = logoBytes != null && settings.headerLogoPosition != 'none';
    final showSubTitle = settings.showSchoolSubTitle && settings.schoolSubTitle.trim().isNotEmpty;

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          buildBackground: (context) {
            return pw.Center(
              child: pw.Opacity(
                opacity: 0.22,
                child: pw.Stack(
                  alignment: pw.Alignment.center,
                  children: [
                    // Anneau extérieur officiel (sécurité filigrane institutionnel PV)
                    pw.Container(
                      width: 320,
                      height: 320,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        border: pw.Border.all(
                          color: primaryColor,
                          width: 2.2,
                        ),
                      ),
                    ),
                    // Anneau intérieur de sécurité
                    pw.Container(
                      width: 308,
                      height: 308,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        border: pw.Border.all(
                          color: primaryColor,
                          width: 1.0,
                        ),
                      ),
                    ),
                    // Logo central de l'établissement ou Sceau textuel
                    if (logoBytes != null)
                      pw.ClipOval(
                        child: pw.Image(
                          pw.MemoryImage(logoBytes),
                          width: 280,
                          height: 280,
                          fit: pw.BoxFit.contain,
                        ),
                      )
                    else
                      pw.Container(
                        width: 280,
                        height: 280,
                        alignment: pw.Alignment.center,
                        child: pw.Text(
                          sanitizeText(settings.schoolName.toUpperCase()),
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            color: primaryColor,
                            fontSize: 22,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        build: (context) => [
          // En-tête officiel du PV
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                flex: 3,
                child: pw.Row(
                  children: [
                    if (showLogoInPv)
                      pw.Container(
                        width: 38,
                        height: 38,
                        margin: const pw.EdgeInsets.only(right: 10),
                        child: pw.ClipOval(
                          child: pw.Image(pw.MemoryImage(logoBytes), fit: pw.BoxFit.contain),
                        ),
                      ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            sanitizeText(settings.schoolName),
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: primaryColor),
                          ),
                          if (showSubTitle)
                            pw.Text(
                              sanitizeText(settings.schoolSubTitle),
                              style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: darkColor),
                            ),
                          if (settings.schoolSlogan.trim().isNotEmpty)
                            pw.Text(
                              sanitizeText(settings.schoolSlogan),
                              style: const pw.TextStyle(fontSize: 6.3, fontStyle: pw.FontStyle.italic),
                            ),
                          if (contactLine.isNotEmpty)
                            pw.Text(
                              contactLine,
                              style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.Expanded(
                flex: 4,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      sanitizeText("PROCÈS-VERBAL DE DÉLIBÉRATION - ${exam.title.toUpperCase()}"),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: primaryColor),
                    ),
                    pw.Text(
                      sanitizeText("CLASSE : ${schoolClass.name.toUpperCase()} (${schoolClass.examType} - SÉRIE ${schoolClass.series})"),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: darkColor),
                    ),
                    pw.Text(
                      "Année Scolaire : ${exam.academicYear} | Session : ${exam.sessionDate}",
                      textAlign: pw.TextAlign.center,
                      style: const pw.TextStyle(fontSize: 7),
                    ),
                  ],
                ),
              ),
              pw.Expanded(
                flex: 2,
                child: settings.showOfficialHeader
                    ? pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          _buildMinistryBlock(
                            settings,
                            fontSize: 6.5,
                            color: darkColor,
                            align: pw.CrossAxisAlignment.end,
                          ),
                          pw.SizedBox(height: 1.5),
                          _buildRepublicBlock(
                            settings,
                            titleSize: 6.5,
                            mottoSize: 5.2,
                            color: darkColor,
                            align: pw.CrossAxisAlignment.end,
                          ),
                        ],
                      )
                    : pw.SizedBox.shrink(),
              ),
            ],
          ),

          pw.SizedBox(height: 8),

          // Tableau récapitulatif des élèves classés (absents exclus)
          pw.Table(
            border: pw.TableBorder.all(color: borderColor, width: 0.5),
            children: [
              // En-tête
              pw.TableRow(
                decoration: pw.BoxDecoration(color: primaryColor),
                children: [
                  _buildTableHeader("N° Table"),
                  _buildTableHeader("Nom & Prénoms", align: pw.TextAlign.left),
                  _buildTableHeader("Sexe"),
                  ...subjects.map((s) => _buildTableHeader("${s.code}\n(/20)")),
                  _buildTableHeader("Total\nPoints"),
                  _buildTableHeader("Moyenne\n(/20)"),
                  _buildTableHeader("Rang"),
                  _buildTableHeader("Décision"),
                ],
              ),
              // Lignes (strictement les candidats classés)
              ...eligibleResults.asMap().entries.map((entry) {
                final idx = entry.key;
                final r = entry.value;

                return pw.TableRow(
                  decoration: const pw.BoxDecoration(),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Text(
                        r.student.tableNumber.isNotEmpty ? r.student.tableNumber : "${idx + 1}",
                        textAlign: pw.TextAlign.center,
                        style: const pw.TextStyle(fontSize: 6.5),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
                      child: pw.Text(
                        sanitizeText(r.student.fullName),
                        style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Text(r.student.gender, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 6.5)),
                    ),
                    ...r.grades.map(
                      (g) => pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                        child: pw.Text(
                          g.scoreFormatted,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: 6.5,
                            fontWeight: pw.FontWeight.bold,
                            color: g.isAbsent ? errorColor : ((g.score ?? 0) < 10 ? errorColor : darkColor),
                          ),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Text(
                        r.totalPointsFormatted,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Text(
                        r.averageFormatted,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 7.2,
                          fontWeight: pw.FontWeight.bold,
                          color: r.isAdmitted ? primaryColor : errorColor,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Text(
                        r.rankFormatted,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Text(
                        r.decision,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 6.5,
                          fontWeight: pw.FontWeight.bold,
                          color: r.isAdmitted ? successColor : errorColor,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),

          pw.SizedBox(height: 10),

          // Résumé statistique et signatures
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderColor),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                  color: headerBg,
                ),
                child: pw.Row(
                  children: [
                    _buildPvStat("Classés :", "${eligibleResults.length}"),
                    if (excludedCount > 0) ...[
                      pw.SizedBox(width: 12),
                      _buildPvStat("Absents exclus :", "$excludedCount"),
                    ],
                    pw.SizedBox(width: 12),
                    _buildPvStat("Admis :", "$admitted"),
                    pw.SizedBox(width: 12),
                    _buildPvStat("Ajournés :", "${eligibleResults.length - admitted}"),
                    pw.SizedBox(width: 12),
                    _buildPvStat("Taux de réussite :", "$rate %"),
                  ],
                ),
              ),

              pw.Row(
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        sanitizeText(settings.juryPresidentTitle),
                        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                      if (applySignatures && jurySigBytes != null) ...[
                        pw.SizedBox(height: 1),
                        pw.Container(
                          height: 24,
                          child: pw.Image(pw.MemoryImage(jurySigBytes), fit: pw.BoxFit.contain),
                        ),
                      ] else ...[
                        pw.SizedBox(height: 24),
                      ],
                      pw.Text(
                        settings.juryPresidentName.trim().isNotEmpty
                            ? sanitizeText(settings.juryPresidentName.trim())
                            : "(Visa & Signature)",
                        style: settings.juryPresidentName.trim().isNotEmpty
                            ? pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)
                            : const pw.TextStyle(fontSize: 6, fontStyle: pw.FontStyle.italic),
                      ),
                    ],
                  ),
                  pw.SizedBox(width: 36),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text("Fait à $displayCity, le $today", style: const pw.TextStyle(fontSize: 7, fontStyle: pw.FontStyle.italic)),
                      pw.SizedBox(height: 1),
                      pw.Text(
                        sanitizeText(settings.directorTitle),
                        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                      if (applySignatures && (directorSigBytes != null || stampBytes != null)) ...[
                        pw.SizedBox(height: 1),
                        pw.Container(
                          height: 24,
                          child: pw.Row(
                            mainAxisSize: pw.MainAxisSize.min,
                            children: [
                              if (stampBytes != null)
                                pw.Container(
                                  width: 30,
                                  height: 24,
                                  margin: const pw.EdgeInsets.only(right: 6),
                                  child: pw.Image(pw.MemoryImage(stampBytes), fit: pw.BoxFit.contain),
                                ),
                              if (directorSigBytes != null)
                                pw.Container(
                                  width: 50,
                                  height: 24,
                                  child: pw.Image(pw.MemoryImage(directorSigBytes), fit: pw.BoxFit.contain),
                                ),
                            ],
                          ),
                        ),
                      ] else ...[
                        pw.SizedBox(height: 22),
                      ],
                      pw.Text(
                        sanitizeText(settings.directorName),
                        style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildTableHeader(
    String text, {
    pw.TextAlign align = pw.TextAlign.center,
    double fontSize = 6.5,
    double verticalPadding = 3,
  }) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: verticalPadding),
      child: pw.Text(
        sanitizeText(text),
        textAlign: align,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: fontSize,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _buildStatLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.5),
      child: pw.Row(
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 6.8, color: PdfColors.grey700)),
          pw.SizedBox(width: 3.5),
          pw.Text(value, style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  static pw.Widget _buildPvStat(String label, String val) {
    return pw.RichText(
      text: pw.TextSpan(
        style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800),
        children: [
          pw.TextSpan(text: "$label "),
          pw.TextSpan(text: val, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8)),
        ],
      ),
    );
  }

  /// Génère la fiche officielle des notes d'une matière (Format A4 Portrait)
  static Future<Uint8List> generateSubjectMarksReport({
    required AppSettings settings,
    required Exam exam,
    required SchoolClass schoolClass,
    required Subject subject,
    required List<Student> students,
    required Map<int, double?> marksByStudentId,
    required Map<int, bool> absentByStudentId,
    bool applySignatures = true,
  }) async {
    final theme = await _loadPdfTheme();
    final logoBytes = await _loadSchoolLogo(settings);
    final directorSigBytes = (applySignatures && settings.autoApplyDirectorSignature) ? _decodeBase64(settings.directorSignatureBase64) : null;
    final stampBytes = (applySignatures && settings.autoApplyStamp) ? _decodeBase64(settings.schoolStampBase64) : null;
    final primaryColor = _getPdfPrimary(settings);
    const darkColor = PdfColor.fromInt(0xFF1E293B);
    const borderColor = PdfColor.fromInt(0xFFCBD5E1);
    const successColor = PdfColor.fromInt(0xFF15803D);
    const errorColor = PdfColor.fromInt(0xFFB91C1C);

    final pdf = pw.Document(
      title: "Fiche de Notes - ${subject.name} - ${schoolClass.name} - ${exam.title}",
      author: settings.schoolName,
      theme: theme,
    );

    final today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final cityClean = sanitizeText(settings.schoolCity)
        .replaceAll(RegExp(r'[-–—, ]*TOGO\b', caseSensitive: false), '')
        .trim();
    final displayCity = cityClean.isNotEmpty ? cityClean : 'Lomé';

    int totalStudents = students.length;
    int absentCount = 0;
    int marksCount = 0;
    double sumMarks = 0;
    double? minMark;
    double? maxMark;
    int passCount = 0;

    for (final s in students) {
      final sid = s.id ?? -1;
      final isAbs = absentByStudentId[sid] ?? false;
      if (isAbs) {
        absentCount++;
      } else {
        final m = marksByStudentId[sid];
        if (m != null) {
          marksCount++;
          sumMarks += m;
          if (minMark == null || m < minMark) minMark = m;
          if (maxMark == null || m > maxMark) maxMark = m;
          if (m >= 10.0) passCount++;
        }
      }
    }

    final double classAvg = marksCount > 0 ? (sumMarks / marksCount) : 0.0;
    final double passRate = marksCount > 0 ? (passCount / marksCount * 100) : 0.0;

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          buildBackground: (context) {
            return pw.Center(
              child: pw.Opacity(
                opacity: 0.20,
                child: pw.Stack(
                  alignment: pw.Alignment.center,
                  children: [
                    pw.Container(
                      width: 280,
                      height: 280,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        border: pw.Border.all(
                          color: primaryColor,
                          width: 2.2,
                        ),
                      ),
                    ),
                    pw.Container(
                      width: 268,
                      height: 268,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        border: pw.Border.all(
                          color: primaryColor,
                          width: 1.0,
                        ),
                      ),
                    ),
                    if (logoBytes != null)
                      pw.ClipOval(
                        child: pw.Image(
                          pw.MemoryImage(logoBytes),
                          width: 180,
                          height: 180,
                          fit: pw.BoxFit.contain,
                        ),
                      )
                    else
                      pw.Container(
                        width: 200,
                        height: 200,
                        alignment: pw.Alignment.center,
                        child: pw.Text(
                          sanitizeText(settings.schoolName.toUpperCase()),
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            color: primaryColor,
                            fontSize: 16,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        header: (context) {
          if (context.pageNumber > 1) {
            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.only(bottom: 4),
              decoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: borderColor, width: 0.5)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    "Fiche de Notes : ${sanitizeText(subject.name)} (${schoolClass.name}) - ${sanitizeText(exam.title)}",
                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: primaryColor),
                  ),
                  pw.Text(
                    "Page ${context.pageNumber} / ${context.pagesCount}",
                    style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                  ),
                ],
              ),
            );
          }
          return pw.SizedBox.shrink();
        },
        footer: (context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(top: 8),
            padding: const pw.EdgeInsets.only(top: 4),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: borderColor, width: 0.5)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  "Édité le $today par Elyxia EB — Système de Gestion des Examens Blancs",
                  style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey600),
                ),
                pw.Text(
                  "Page ${context.pageNumber} sur ${context.pagesCount}",
                  style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey600),
                ),
              ],
            ),
          );
        },
        build: (context) => [
          // En-tête institutionnel
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Colonne Gauche : Établissement
              pw.Expanded(
                flex: 4,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (settings.showOfficialHeader) ...[
                      _buildMinistryBlock(settings, fontSize: 7.5, color: primaryColor),
                      pw.SizedBox(height: 3),
                    ],
                    pw.Text(
                      sanitizeText(settings.schoolName),
                      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                    ),
                    if (settings.showSchoolSubTitle && settings.schoolSubTitle.trim().isNotEmpty)
                      pw.Text(
                        sanitizeText(settings.schoolSubTitle),
                        style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700),
                      ),
                    if (_buildContactLine(settings).isNotEmpty)
                      pw.Text(
                        _buildContactLine(settings),
                        style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700),
                      ),
                  ],
                ),
              ),
              // Centre : Logo
              if (logoBytes != null && settings.headerLogoPosition != 'none')
                pw.Container(
                  width: 44,
                  height: 44,
                  margin: const pw.EdgeInsets.symmetric(horizontal: 8),
                  child: pw.ClipOval(
                    child: pw.Image(pw.MemoryImage(logoBytes), fit: pw.BoxFit.contain),
                  ),
                ),
              // Colonne Droite : République
              pw.Expanded(
                flex: 3,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    if (settings.showOfficialHeader) ...[
                      _buildRepublicBlock(
                        settings,
                        titleSize: 8.5,
                        mottoSize: 6.5,
                        color: primaryColor,
                        align: pw.CrossAxisAlignment.end,
                      ),
                      pw.SizedBox(height: 4),
                    ],
                    pw.Text(
                      "Année Académique : ${sanitizeText(exam.academicYear)}",
                      style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      "Session : ${sanitizeText(exam.title)}",
                      style: const pw.TextStyle(fontSize: 6.5),
                    ),
                  ],
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 8),

          // Bannière Titre
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 10),
            decoration: pw.BoxDecoration(
              color: primaryColor,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  "FICHE OFFICIELLE DES NOTES — ${sanitizeText(subject.name).toUpperCase()}",
                  style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9.5),
                ),
                pw.Text(
                  "Classe : ${sanitizeText(schoolClass.name)}  •  Code : ${sanitizeText(subject.code)}  •  Coef : ${_formatCoef(subject.coefficient)}",
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 5),

          // Barre d'informations complémentaires
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 8),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFF8FAFC),
              border: pw.Border.all(color: borderColor, width: 0.5),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  "Professeur titulaire : ${sanitizeText(subject.teacherName.isNotEmpty ? subject.teacherName : 'Non assigné')}",
                  style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  "Effectif : $totalStudents élève(s)  •  Présents : $marksCount  •  Absents : $absentCount",
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 8),

          // Tableau des notes des élèves
          pw.Table(
            border: pw.TableBorder.all(color: borderColor, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(22), // N°
              1: const pw.FixedColumnWidth(50), // N° Table
              2: const pw.FlexColumnWidth(1),   // Nom et Prénoms
              3: const pw.FixedColumnWidth(30), // Sexe
              4: const pw.FixedColumnWidth(42), // Statut
              5: const pw.FixedColumnWidth(52), // Note / 20
              6: const pw.FixedColumnWidth(75), // Appréciation
              7: const pw.FixedColumnWidth(65), // Émargement / Visa
            },
            children: [
              // Ligne d'en-tête du tableau
              pw.TableRow(
                decoration: pw.BoxDecoration(color: primaryColor),
                children: [
                  _buildTableHeader("N°", fontSize: 6.8, verticalPadding: 3.5),
                  _buildTableHeader("N° TABLE", fontSize: 6.8, verticalPadding: 3.5),
                  _buildTableHeader("NOM ET PRÉNOMS", align: pw.TextAlign.left, fontSize: 6.8, verticalPadding: 3.5),
                  _buildTableHeader("SEXE", fontSize: 6.8, verticalPadding: 3.5),
                  _buildTableHeader("STATUT", fontSize: 6.8, verticalPadding: 3.5),
                  _buildTableHeader("NOTE / 20", fontSize: 6.8, verticalPadding: 3.5),
                  _buildTableHeader("APPRÉCIATION", fontSize: 6.8, verticalPadding: 3.5),
                  _buildTableHeader("OBSERVATION", fontSize: 6.8, verticalPadding: 3.5),
                ],
              ),
              // Lignes élèves
              ...students.asMap().entries.map((entry) {
                final idx = entry.key;
                final s = entry.value;
                final sid = s.id ?? -1;
                final isAbs = absentByStudentId[sid] ?? false;
                final mark = marksByStudentId[sid];

                String noteStr = "-";
                String appreciation = "-";
                PdfColor noteColor = darkColor;

                if (isAbs) {
                  noteStr = "ABS";
                  appreciation = "ABSENT";
                  noteColor = errorColor;
                } else if (mark != null) {
                  noteStr = mark.toStringAsFixed(mark % 1 == 0 ? 0 : 2);
                  if (mark >= 16) {
                    appreciation = "Très Bien";
                    noteColor = successColor;
                  } else if (mark >= 14) {
                    appreciation = "Bien";
                    noteColor = successColor;
                  } else if (mark >= 12) {
                    appreciation = "Assez Bien";
                    noteColor = primaryColor;
                  } else if (mark >= 10) {
                    appreciation = "Passable";
                    noteColor = darkColor;
                  } else if (mark >= 8) {
                    appreciation = "Insuffisant";
                    noteColor = errorColor;
                  } else {
                    appreciation = "Médiocre";
                    noteColor = errorColor;
                  }
                }

                return pw.TableRow(
                  decoration: const pw.BoxDecoration(),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Text("${idx + 1}", textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 6.8)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Text(
                        s.tableNumber.isNotEmpty ? s.tableNumber : "${idx + 1}",
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      child: pw.Text(
                        sanitizeText(s.fullName),
                        style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: darkColor),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Text(s.gender, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 6.8)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Text(
                        s.isRepeater ? "Doubl." : "Nouv.",
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 6.5,
                          color: s.isRepeater ? const PdfColor.fromInt(0xFFC2410C) : PdfColors.grey700,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Text(
                        noteStr,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 7.2,
                          fontWeight: pw.FontWeight.bold,
                          color: noteColor,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 3),
                      child: pw.Text(
                        appreciation,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 6.5,
                          fontWeight: pw.FontWeight.bold,
                          color: noteColor,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Text("", style: const pw.TextStyle(fontSize: 6)),
                    ),
                  ],
                );
              }),
            ],
          ),

          pw.SizedBox(height: 10),

          // Résumé Statistique
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFF1F5F9),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              border: pw.Border.all(color: borderColor, width: 0.5),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _buildPvStat("Inscrits :", "$totalStudents"),
                _buildPvStat("Présents :", "$marksCount"),
                _buildPvStat("Absents :", "$absentCount"),
                _buildPvStat("Moyenne :", marksCount > 0 ? "${classAvg.toStringAsFixed(2)} / 20" : "-"),
                _buildPvStat("Min :", minMark != null ? "${minMark.toStringAsFixed(minMark % 1 == 0 ? 0 : 2)}/20" : "-"),
                _buildPvStat("Max :", maxMark != null ? "${maxMark.toStringAsFixed(maxMark % 1 == 0 ? 0 : 2)}/20" : "-"),
                _buildPvStat(">= 10/20 :", marksCount > 0 ? "$passCount (${passRate.toStringAsFixed(1)}%)" : "-"),
              ],
            ),
          ),

          pw.SizedBox(height: 14),

          // Signatures et Cachet
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Enseignant
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    "L'Enseignant(e) Titulaire",
                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 30),
                  pw.Text(
                    sanitizeText(subject.teacherName.isNotEmpty ? subject.teacherName : '(Signature)'),
                    style: const pw.TextStyle(fontSize: 7, fontStyle: pw.FontStyle.italic),
                  ),
                ],
              ),
              // Direction & Cachet
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    "Fait à $displayCity, le $today",
                    style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    sanitizeText(settings.directorTitle),
                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Stack(
                    alignment: pw.Alignment.center,
                    children: [
                      if (stampBytes != null)
                        pw.Opacity(
                          opacity: 0.85,
                          child: pw.Image(pw.MemoryImage(stampBytes), width: 50, height: 36, fit: pw.BoxFit.contain),
                        ),
                      if (directorSigBytes != null)
                        pw.Image(pw.MemoryImage(directorSigBytes), width: 52, height: 32, fit: pw.BoxFit.contain)
                      else if (stampBytes == null)
                        pw.SizedBox(height: 30),
                    ],
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    sanitizeText(settings.directorName),
                    style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }
}
