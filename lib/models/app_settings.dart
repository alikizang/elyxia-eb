class AppSettings {
  static const String defaultMinistryHeader = "MINISTÈRE DE L'ÉDUCATION NATIONALE";
  static const String defaultRepublicCountry = "RÉPUBLIQUE TOGOLAISE";
  static const String defaultRepublicMotto = "Travail - Liberté - Patrie";
  static const String defaultReportHeaderTitle = "RELEVÉ DE NOTES OFFICIEL";
  static const String defaultReportFooterNote =
      "NB : Il n'est délivré qu'un seul relevé officiel. Toute falsification l'annule.";

  final int id;
  final String schoolName;
  final String schoolSubTitle;
  final String schoolSlogan;
  final String schoolAddress;
  final String schoolPoBox;
  final String schoolCity;
  final String schoolPhone;
  final String schoolEmail;
  final String academicYear;
  final String republicHeader;
  final String republicCountry;
  final String republicMotto;
  final String ministryHeader;
  final String reportHeaderTitle;
  final String reportFooterNote;
  final bool showOfficialHeader;
  final bool showSchoolSubTitle;
  final bool showEmailInHeader;
  final String headerLogoPosition; // 'both', 'left', 'none'
  final String directorTitle;
  final String directorName;
  final String juryPresidentTitle;
  final String juryPresidentName;
  final String primaryColorHex;
  final String accentColorHex;
  final String? logoBase64;
  final String? directorSignatureBase64;
  final String? jurySignatureBase64;
  final String? schoolStampBase64;
  final bool autoApplyDirectorSignature;
  final bool autoApplyJurySignature;
  final bool autoApplyStamp;

  AppSettings({
    this.id = 1,
    required this.schoolName,
    this.schoolSubTitle = "Lycée Privé Laïc — BAC 1 & BAC 2",
    this.schoolSlogan = "Discipline - Travail - Succès",
    this.schoolAddress = "Zopomahé, Sanguéra",
    this.schoolPoBox = "23 BP 124 Lomé-TOGO",
    this.schoolCity = "Lomé",
    this.schoolPhone = "+228 90 41 07 07 / 90 12 34 56",
    this.schoolEmail = "contact@lesvictorieux.tg",
    required this.academicYear,
    this.republicHeader = "$defaultRepublicCountry\n$defaultRepublicMotto\n$defaultMinistryHeader",
    this.republicCountry = defaultRepublicCountry,
    this.republicMotto = defaultRepublicMotto,
    this.ministryHeader = defaultMinistryHeader,
    this.reportHeaderTitle = defaultReportHeaderTitle,
    this.reportFooterNote = defaultReportFooterNote,
    this.showOfficialHeader = true,
    this.showSchoolSubTitle = true,
    this.showEmailInHeader = false,
    this.headerLogoPosition = 'both',
    this.directorTitle = "Le Directeur / Chef d'Établissement",
    this.directorName = "Direction Générale",
    this.juryPresidentTitle = "Le Président du Jury",
    this.juryPresidentName = "",
    this.primaryColorHex = "#22577A",
    this.accentColorHex = "#3BCC97",
    this.logoBase64,
    this.directorSignatureBase64,
    this.jurySignatureBase64,
    this.schoolStampBase64,
    this.autoApplyDirectorSignature = true,
    this.autoApplyJurySignature = false,
    this.autoApplyStamp = true,
  });

  static ({String country, String motto, String ministry}) _parseLegacyHeader(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) {
      return (
        country: defaultRepublicCountry,
        motto: defaultRepublicMotto,
        ministry: defaultMinistryHeader,
      );
    }
    final lines = clean
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final country = lines.isNotEmpty ? lines[0] : defaultRepublicCountry;
    final motto = lines.length > 1 ? lines[1] : defaultRepublicMotto;
    final ministry = lines.length > 2 ? lines.sublist(2).join('\n') : defaultMinistryHeader;
    return (country: country, motto: motto, ministry: ministry);
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    final rawLegacyHeader = map['republic_header'] as String?;
    final parsedLegacy = _parseLegacyHeader(rawLegacyHeader);

    final country = (map['republic_country'] as String?) ?? parsedLegacy.country;
    final motto = (map['republic_motto'] as String?) ?? parsedLegacy.motto;
    final ministry = (map['ministry_header'] as String?) ?? parsedLegacy.ministry;

    final rawLogoPos = (map['header_logo_position'] as String?) ?? 'both';
    final logoPos = (rawLogoPos == 'left' || rawLogoPos == 'none' || rawLogoPos == 'both')
        ? rawLogoPos
        : 'both';

    return AppSettings(
      id: map['id'] ?? 1,
      schoolName: map['school_name'] ?? "COMPLEXE SCOLAIRE LES VICTORIEUX",
      schoolSubTitle: map['school_sub_title'] ?? "Lycée Privé Laïc — BAC 1 & BAC 2",
      schoolSlogan: map['school_slogan'] ?? "Discipline - Travail - Succès",
      schoolAddress: map['school_address'] ?? "Zopomahé, Sanguéra",
      schoolPoBox: map['school_po_box'] ?? "23 BP 124 Lomé-TOGO",
      schoolCity: map['school_city'] ?? "Lomé",
      schoolPhone: map['school_phone'] ?? "+228 90 41 07 07 / 90 12 34 56",
      schoolEmail: map['school_email'] ?? "contact@lesvictorieux.tg",
      academicYear: map['academic_year'] ?? "2025-2026",
      republicHeader: rawLegacyHeader ?? "$country\n$motto\n$ministry",
      republicCountry: country,
      republicMotto: motto,
      ministryHeader: ministry,
      reportHeaderTitle: (map['report_header_title'] as String?) ?? defaultReportHeaderTitle,
      reportFooterNote: (map['report_footer_note'] as String?) ?? defaultReportFooterNote,
      showOfficialHeader: (map['show_official_header'] ?? 1) == 1,
      showSchoolSubTitle: (map['show_school_subtitle'] ?? 1) == 1,
      showEmailInHeader: (map['show_email_in_header'] ?? 0) == 1,
      headerLogoPosition: logoPos,
      directorTitle: map['director_title'] ?? "Le Directeur / Chef d'Établissement",
      directorName: map['director_name'] ?? "Direction Générale",
      juryPresidentTitle: map['jury_president_title'] ?? "Le Président du Jury",
      juryPresidentName: (map['jury_president_name'] as String?) ?? "",
      primaryColorHex: map['primary_color'] ?? "#22577A",
      accentColorHex: map['accent_color'] ?? "#3BCC97",
      logoBase64: map['logo_base64'],
      directorSignatureBase64: map['director_signature_base64'],
      jurySignatureBase64: map['jury_signature_base64'],
      schoolStampBase64: map['school_stamp_base64'],
      autoApplyDirectorSignature: (map['auto_apply_director_sig'] ?? 1) == 1,
      autoApplyJurySignature: (map['auto_apply_jury_sig'] ?? 0) == 1,
      autoApplyStamp: (map['auto_apply_stamp'] ?? 1) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'school_name': schoolName,
      'school_sub_title': schoolSubTitle,
      'school_slogan': schoolSlogan,
      'school_address': schoolAddress,
      'school_po_box': schoolPoBox,
      'school_city': schoolCity,
      'school_phone': schoolPhone,
      'school_email': schoolEmail,
      'academic_year': academicYear,
      'republic_header': republicHeader,
      'republic_country': republicCountry,
      'republic_motto': republicMotto,
      'ministry_header': ministryHeader,
      'report_header_title': reportHeaderTitle,
      'report_footer_note': reportFooterNote,
      'show_official_header': showOfficialHeader ? 1 : 0,
      'show_school_subtitle': showSchoolSubTitle ? 1 : 0,
      'show_email_in_header': showEmailInHeader ? 1 : 0,
      'header_logo_position': headerLogoPosition,
      'director_title': directorTitle,
      'director_name': directorName,
      'jury_president_title': juryPresidentTitle,
      'jury_president_name': juryPresidentName,
      'primary_color': primaryColorHex,
      'accent_color': accentColorHex,
      'logo_base64': logoBase64,
      'director_signature_base64': directorSignatureBase64,
      'jury_signature_base64': jurySignatureBase64,
      'school_stamp_base64': schoolStampBase64,
      'auto_apply_director_sig': autoApplyDirectorSignature ? 1 : 0,
      'auto_apply_jury_sig': autoApplyJurySignature ? 1 : 0,
      'auto_apply_stamp': autoApplyStamp ? 1 : 0,
    };
  }

  AppSettings copyWith({
    String? schoolName,
    String? schoolSubTitle,
    String? schoolSlogan,
    String? schoolAddress,
    String? schoolPoBox,
    String? schoolCity,
    String? schoolPhone,
    String? schoolEmail,
    String? academicYear,
    String? republicHeader,
    String? republicCountry,
    String? republicMotto,
    String? ministryHeader,
    String? reportHeaderTitle,
    String? reportFooterNote,
    bool? showOfficialHeader,
    bool? showSchoolSubTitle,
    bool? showEmailInHeader,
    String? headerLogoPosition,
    String? directorTitle,
    String? directorName,
    String? juryPresidentTitle,
    String? juryPresidentName,
    String? primaryColorHex,
    String? accentColorHex,
    String? logoBase64,
    bool clearLogo = false,
    String? directorSignatureBase64,
    bool clearDirectorSignature = false,
    String? jurySignatureBase64,
    bool clearJurySignature = false,
    String? schoolStampBase64,
    bool clearSchoolStamp = false,
    bool? autoApplyDirectorSignature,
    bool? autoApplyJurySignature,
    bool? autoApplyStamp,
  }) {
    final nextCountry = republicCountry ?? this.republicCountry;
    final nextMotto = republicMotto ?? this.republicMotto;
    final nextMinistry = ministryHeader ?? this.ministryHeader;
    final syncedHeader = republicHeader ??
        [
          if (nextCountry.trim().isNotEmpty) nextCountry.trim(),
          if (nextMotto.trim().isNotEmpty) nextMotto.trim(),
          if (nextMinistry.trim().isNotEmpty) nextMinistry.trim(),
        ].join('\n');

    return AppSettings(
      id: id,
      schoolName: schoolName ?? this.schoolName,
      schoolSubTitle: schoolSubTitle ?? this.schoolSubTitle,
      schoolSlogan: schoolSlogan ?? this.schoolSlogan,
      schoolAddress: schoolAddress ?? this.schoolAddress,
      schoolPoBox: schoolPoBox ?? this.schoolPoBox,
      schoolCity: schoolCity ?? this.schoolCity,
      schoolPhone: schoolPhone ?? this.schoolPhone,
      schoolEmail: schoolEmail ?? this.schoolEmail,
      academicYear: academicYear ?? this.academicYear,
      republicHeader: syncedHeader,
      republicCountry: nextCountry,
      republicMotto: nextMotto,
      ministryHeader: nextMinistry,
      reportHeaderTitle: reportHeaderTitle ?? this.reportHeaderTitle,
      reportFooterNote: reportFooterNote ?? this.reportFooterNote,
      showOfficialHeader: showOfficialHeader ?? this.showOfficialHeader,
      showSchoolSubTitle: showSchoolSubTitle ?? this.showSchoolSubTitle,
      showEmailInHeader: showEmailInHeader ?? this.showEmailInHeader,
      headerLogoPosition: headerLogoPosition ?? this.headerLogoPosition,
      directorTitle: directorTitle ?? this.directorTitle,
      directorName: directorName ?? this.directorName,
      juryPresidentTitle: juryPresidentTitle ?? this.juryPresidentTitle,
      juryPresidentName: juryPresidentName ?? this.juryPresidentName,
      primaryColorHex: primaryColorHex ?? this.primaryColorHex,
      accentColorHex: accentColorHex ?? this.accentColorHex,
      logoBase64: clearLogo ? null : (logoBase64 ?? this.logoBase64),
      directorSignatureBase64: clearDirectorSignature
          ? null
          : (directorSignatureBase64 ?? this.directorSignatureBase64),
      jurySignatureBase64:
          clearJurySignature ? null : (jurySignatureBase64 ?? this.jurySignatureBase64),
      schoolStampBase64:
          clearSchoolStamp ? null : (schoolStampBase64 ?? this.schoolStampBase64),
      autoApplyDirectorSignature: autoApplyDirectorSignature ?? this.autoApplyDirectorSignature,
      autoApplyJurySignature: autoApplyJurySignature ?? this.autoApplyJurySignature,
      autoApplyStamp: autoApplyStamp ?? this.autoApplyStamp,
    );
  }
}
