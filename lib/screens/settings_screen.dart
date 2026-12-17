import 'dart:convert' show base64Decode, base64Encode, utf8;
import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/academic_year.dart';
import '../models/app_settings.dart';
import '../models/app_user.dart';
import '../models/exam.dart';
import '../models/school_class.dart';
import '../models/subject.dart';
import '../services/file_service.dart';
import '../theme/app_colors.dart';

class SettingsScreen extends StatefulWidget {
  final AppSettings settings;
  final List<AcademicYear> academicYears;
  final AcademicYear? activeYear;
  final List<Exam> exams;
  final Exam? activeExam;
  final List<SchoolClass> classes;
  final AppUser? currentUser;
  final VoidCallback onSettingsUpdated;
  final Function(AcademicYear) onYearChanged;
  final Function(Exam) onExamChanged;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.academicYears,
    required this.activeYear,
    required this.exams,
    required this.activeExam,
    required this.classes,
    required this.currentUser,
    required this.onSettingsUpdated,
    required this.onYearChanged,
    required this.onExamChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Controllers Identité & Couleurs
  late TextEditingController _schoolNameCtrl;
  late TextEditingController _subTitleCtrl;
  late TextEditingController _sloganCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _poBoxCtrl;
  late TextEditingController _cityCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _directorTitleCtrl;
  late TextEditingController _directorNameCtrl;
  late TextEditingController _juryPresidentCtrl;
  late TextEditingController _juryPresidentNameCtrl;
  late TextEditingController _republicCountryCtrl;
  late TextEditingController _republicMottoCtrl;
  late TextEditingController _ministryHeaderCtrl;
  late TextEditingController _reportHeaderTitleCtrl;
  late TextEditingController _reportFooterNoteCtrl;
  late bool _showOfficialHeader;
  late bool _showSchoolSubTitle;
  late bool _showEmailInHeader;
  late String _headerLogoPosition;
  late String _selectedPrimaryHex;
  late String _selectedAccentHex;
  String? _customLogoBase64;
  String? _directorSigBase64;
  String? _jurySigBase64;
  String? _schoolStampBase64;
  late bool _autoApplyDirectorSig;
  late bool _autoApplyJurySig;
  late bool _autoApplyStamp;

  // Matières
  SchoolClass? _selectedClass;
  List<Subject> _classSubjects = [];
  bool _isLoadingSubjects = false;

  // Utilisateurs
  List<AppUser> _users = [];
  bool _isLoadingUsers = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);

    _schoolNameCtrl = TextEditingController(text: widget.settings.schoolName);
    _subTitleCtrl = TextEditingController(text: widget.settings.schoolSubTitle);
    _sloganCtrl = TextEditingController(text: widget.settings.schoolSlogan);
    _addressCtrl = TextEditingController(text: widget.settings.schoolAddress);
    _poBoxCtrl = TextEditingController(text: widget.settings.schoolPoBox);
    _cityCtrl = TextEditingController(text: widget.settings.schoolCity);
    _phoneCtrl = TextEditingController(text: widget.settings.schoolPhone);
    _emailCtrl = TextEditingController(text: widget.settings.schoolEmail);
    _directorTitleCtrl = TextEditingController(text: widget.settings.directorTitle);
    _directorNameCtrl = TextEditingController(text: widget.settings.directorName);
    _juryPresidentCtrl = TextEditingController(text: widget.settings.juryPresidentTitle);
    _juryPresidentNameCtrl = TextEditingController(text: widget.settings.juryPresidentName);
    _republicCountryCtrl = TextEditingController(text: widget.settings.republicCountry);
    _republicMottoCtrl = TextEditingController(text: widget.settings.republicMotto);
    _ministryHeaderCtrl = TextEditingController(text: widget.settings.ministryHeader);
    _reportHeaderTitleCtrl = TextEditingController(text: widget.settings.reportHeaderTitle);
    _reportFooterNoteCtrl = TextEditingController(text: widget.settings.reportFooterNote);
    _showOfficialHeader = widget.settings.showOfficialHeader;
    _showSchoolSubTitle = widget.settings.showSchoolSubTitle;
    _showEmailInHeader = widget.settings.showEmailInHeader;
    _headerLogoPosition = widget.settings.headerLogoPosition;
    _selectedPrimaryHex = widget.settings.primaryColorHex;
    _selectedAccentHex = widget.settings.accentColorHex;
    _customLogoBase64 = widget.settings.logoBase64;
    _directorSigBase64 = widget.settings.directorSignatureBase64;
    _jurySigBase64 = widget.settings.jurySignatureBase64;
    _schoolStampBase64 = widget.settings.schoolStampBase64;
    _autoApplyDirectorSig = widget.settings.autoApplyDirectorSignature;
    _autoApplyJurySig = widget.settings.autoApplyJurySignature;
    _autoApplyStamp = widget.settings.autoApplyStamp;

    if (widget.classes.isNotEmpty) {
      _selectedClass = widget.classes.first;
      _loadSubjects();
    }
    _loadUsers();
  }

  Future<void> _loadSubjects() async {
    if (_selectedClass == null || _selectedClass!.id == null) return;
    setState(() => _isLoadingSubjects = true);
    final subs = await DatabaseHelper.instance.getSubjectsForClass(_selectedClass!.id!);
    if (mounted) {
      setState(() {
        _classSubjects = subs;
        _isLoadingSubjects = false;
      });
    }
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoadingUsers = true);
    final users = await DatabaseHelper.instance.getUsers();
    if (mounted) {
      setState(() {
        _users = users;
        _isLoadingUsers = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _schoolNameCtrl.dispose();
    _subTitleCtrl.dispose();
    _sloganCtrl.dispose();
    _addressCtrl.dispose();
    _poBoxCtrl.dispose();
    _cityCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _directorTitleCtrl.dispose();
    _directorNameCtrl.dispose();
    _juryPresidentCtrl.dispose();
    _juryPresidentNameCtrl.dispose();
    _republicCountryCtrl.dispose();
    _republicMottoCtrl.dispose();
    _ministryHeaderCtrl.dispose();
    _reportHeaderTitleCtrl.dispose();
    _reportFooterNoteCtrl.dispose();
    super.dispose();
  }

  // ==================== SAUVEGARDE IDENTITÉ & COULEURS ====================
  Future<void> _saveIdentitySettings() async {
    final current = await DatabaseHelper.instance.getSettings();
    final updated = current.copyWith(
      schoolName: _schoolNameCtrl.text.trim(),
      schoolSubTitle: _subTitleCtrl.text.trim(),
      schoolSlogan: _sloganCtrl.text.trim(),
      schoolAddress: _addressCtrl.text.trim(),
      schoolPoBox: _poBoxCtrl.text.trim(),
      schoolCity: _cityCtrl.text.trim(),
      schoolPhone: _phoneCtrl.text.trim(),
      schoolEmail: _emailCtrl.text.trim(),
      directorTitle: _directorTitleCtrl.text.trim(),
      directorName: _directorNameCtrl.text.trim(),
      juryPresidentTitle: _juryPresidentCtrl.text.trim(),
      juryPresidentName: _juryPresidentNameCtrl.text.trim(),
      republicCountry: _republicCountryCtrl.text.trim(),
      republicMotto: _republicMottoCtrl.text.trim(),
      ministryHeader: _ministryHeaderCtrl.text.trim(),
      reportHeaderTitle: _reportHeaderTitleCtrl.text.trim().isNotEmpty
          ? _reportHeaderTitleCtrl.text.trim()
          : AppSettings.defaultReportHeaderTitle,
      reportFooterNote: _reportFooterNoteCtrl.text.trim().isNotEmpty
          ? _reportFooterNoteCtrl.text.trim()
          : AppSettings.defaultReportFooterNote,
      showOfficialHeader: _showOfficialHeader,
      showSchoolSubTitle: _showSchoolSubTitle,
      showEmailInHeader: _showEmailInHeader,
      headerLogoPosition: _headerLogoPosition,
      primaryColorHex: _selectedPrimaryHex,
      accentColorHex: _selectedAccentHex,
      logoBase64: _customLogoBase64,
      clearLogo: _customLogoBase64 == null,
      directorSignatureBase64: _directorSigBase64,
      clearDirectorSignature: _directorSigBase64 == null,
      jurySignatureBase64: _jurySigBase64,
      clearJurySignature: _jurySigBase64 == null,
      schoolStampBase64: _schoolStampBase64,
      clearSchoolStamp: _schoolStampBase64 == null,
      autoApplyDirectorSignature: _autoApplyDirectorSig,
      autoApplyJurySignature: _autoApplyJurySig,
      autoApplyStamp: _autoApplyStamp,
    );

    await DatabaseHelper.instance.updateSettings(updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Paramètres, en-têtes des relevés et charte graphique enregistrés avec succès !"),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onSettingsUpdated();
    }
  }

  Future<void> _saveSignaturesSettings() async {
    final current = await DatabaseHelper.instance.getSettings();
    final updated = current.copyWith(
      directorSignatureBase64: _directorSigBase64,
      clearDirectorSignature: _directorSigBase64 == null,
      jurySignatureBase64: _jurySigBase64,
      clearJurySignature: _jurySigBase64 == null,
      schoolStampBase64: _schoolStampBase64,
      clearSchoolStamp: _schoolStampBase64 == null,
      autoApplyDirectorSignature: _autoApplyDirectorSig,
      autoApplyJurySignature: _autoApplyJurySig,
      autoApplyStamp: _autoApplyStamp,
    );

    await DatabaseHelper.instance.updateSettings(updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Signatures officielles et cachet enregistrés avec succès !"),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onSettingsUpdated();
    }
  }

  Future<void> _pickSchoolLogo() async {
    final picked = await FileService.pickFile(
      dialogTitle: "Sélectionnez le logo de l'établissement",
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );

    if (picked != null) {
      final base64String = base64Encode(picked.bytes);
      setState(() {
        _customLogoBase64 = base64String;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Nouveau logo sélectionné ! N'oubliez pas d'enregistrer."),
            backgroundColor: AppColors.info,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _resetSchoolLogo() {
    setState(() {
      _customLogoBase64 = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Logo réinitialisé au logo officiel du Complexe."),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickDirectorSignature() async {
    final picked = await FileService.pickFile(
      dialogTitle: "Sélectionnez la signature du Chef d'Établissement",
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (picked != null) {
      setState(() {
        _directorSigBase64 = base64Encode(picked.bytes);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Signature du Chef d'Établissement importée ! Enregistrez pour valider."),
            backgroundColor: AppColors.info,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pickJurySignature() async {
    final picked = await FileService.pickFile(
      dialogTitle: "Sélectionnez la signature du Président du Jury",
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (picked != null) {
      setState(() {
        _jurySigBase64 = base64Encode(picked.bytes);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Signature du Président du Jury importée ! Enregistrez pour valider."),
            backgroundColor: AppColors.info,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pickSchoolStamp() async {
    final picked = await FileService.pickFile(
      dialogTitle: "Sélectionnez le cachet officiel de l'école",
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (picked != null) {
      setState(() {
        _schoolStampBase64 = base64Encode(picked.bytes);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Cachet officiel de l'école importé ! Enregistrez pour valider."),
            backgroundColor: AppColors.info,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = AppColors.fromHex(_selectedPrimaryHex);
    final accentColor = AppColors.fromHex(_selectedAccentHex);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Titre & Sous-titre
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Configuration & Personnalisation Générale",
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: primaryColor),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        "Personnalisez l'identité de l'établissement, les couleurs, les années académiques, les matières et la sauvegarde SQL.",
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Onglets de configuration
            Container(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                labelColor: primaryColor,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: primaryColor,
                indicatorWeight: 3,
                tabs: const [
                  Tab(icon: Icon(Icons.palette_outlined, size: 18), text: "Identité & Couleurs"),
                  Tab(icon: Icon(Icons.draw_outlined, size: 18), text: "Signatures & Cachet"),
                  Tab(icon: Icon(Icons.calendar_month_outlined, size: 18), text: "Années Académiques"),
                  Tab(icon: Icon(Icons.menu_book_outlined, size: 18), text: "Matières & Coefs"),
                  Tab(icon: Icon(Icons.event_note_outlined, size: 18), text: "Sessions d'Examens"),
                  Tab(icon: Icon(Icons.security_outlined, size: 18), text: "Utilisateurs & Accès"),
                  Tab(icon: Icon(Icons.storage_outlined, size: 18), text: "Sauvegarde & Portabilité SQL"),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Contenu des onglets
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildIdentityAndColorsTab(primaryColor, accentColor),
                  _buildSignaturesTab(primaryColor, accentColor),
                  _buildAcademicYearsTab(primaryColor, accentColor),
                  _buildSubjectsTab(primaryColor),
                  _buildExamsTab(primaryColor),
                  _buildUsersTab(primaryColor),
                  _buildDatabasePortabilityTab(primaryColor),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== ONGLET 1 : IDENTITÉ & COULEURS ====================
  Widget _buildIdentityAndColorsTab(Color primaryColor, Color accentColor) {
    // Palettes de couleurs prédéfinies
    final primaryPresets = [
      {'name': 'Bleu Elyxia', 'hex': '#22577A'},
      {'name': 'Bleu Marine', 'hex': '#0F172A'},
      {'name': 'Bleu Nuit', 'hex': '#1E3A8A'},
      {'name': 'Vert Forêt', 'hex': '#065F46'},
      {'name': 'Bordeaux', 'hex': '#881337'},
      {'name': 'Violet Impérial', 'hex': '#581C87'},
    ];

    final accentPresets = [
      {'name': 'Blanc Pur', 'hex': '#FFFFFF'},
      {'name': 'Blanc Ivoire', 'hex': '#F8FAFC'},
      {'name': 'Émeraude', 'hex': '#3BCC97'},
      {'name': 'Vert Menthe', 'hex': '#10B981'},
      {'name': 'Or / Ambre', 'hex': '#F59E0B'},
      {'name': 'Jaune Soleil', 'hex': '#FACC15'},
      {'name': 'Cyan Océan', 'hex': '#0284C7'},
      {'name': 'Bleu Ciel', 'hex': '#38BDF8'},
      {'name': 'Corail', 'hex': '#E11D48'},
      {'name': 'Rose Fuchsia', 'hex': '#EC4899'},
      {'name': 'Violet', 'hex': '#A855F7'},
    ];

    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section 1 : Logo & Couleurs
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Logo de l'établissement
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Text(
                      "Logo de l'Établissement",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: primaryColor, width: 2),
                        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
                      ),
                      child: ClipOval(
                        child: _customLogoBase64 != null
                            ? Image.memory(base64Decode(_customLogoBase64!), fit: BoxFit.contain)
                            : Image.asset('assets/images/school_logo_default.jpg', fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _pickSchoolLogo,
                      icon: const Icon(Icons.upload_file, size: 16),
                      label: const Text("Changer le logo", style: TextStyle(fontSize: 11)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    ),
                    if (_customLogoBase64 != null) ...[
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _resetSchoolLogo,
                        child: const Text("Logo par défaut", style: TextStyle(fontSize: 11, color: Colors.red)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(width: 32),

                // Palette de Couleurs
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Couleur Principale de l'Application & des Relevés",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: primaryPresets.map((p) {
                          final isSelected = _selectedPrimaryHex == p['hex'];
                          final c = AppColors.fromHex(p['hex']!);
                          return InkWell(
                            onTap: () => setState(() => _selectedPrimaryHex = p['hex']!),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: c,
                                borderRadius: BorderRadius.circular(8),
                                border: isSelected ? Border.all(color: Colors.white, width: 3) : null,
                                boxShadow: isSelected
                                    ? [const BoxShadow(color: Colors.black45, blurRadius: 6)]
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isSelected) const Icon(Icons.check, size: 14, color: Colors.white),
                                  if (isSelected) const SizedBox(width: 4),
                                  Text(
                                    p['name']!,
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 18),

                      const Text(
                        "Couleur d'Accentuation (Badges, Mentions, Surlignages)",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: accentPresets.map((p) {
                          final isSelected = _selectedAccentHex == p['hex'];
                          final c = AppColors.fromHex(p['hex']!);
                          final isLight = c.computeLuminance() > 0.65;
                          final contentColor = isLight ? Colors.black87 : Colors.white;

                          return InkWell(
                            onTap: () => setState(() => _selectedAccentHex = p['hex']!),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: c,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? Colors.black
                                      : (isLight ? Colors.grey.shade400 : Colors.transparent),
                                  width: isSelected ? 2.5 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isSelected) Icon(Icons.check, size: 14, color: contentColor),
                                  if (isSelected) const SizedBox(width: 4),
                                  Text(
                                    p['name']!,
                                    style: TextStyle(
                                      color: contentColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),
            const Divider(color: AppColors.border),
            const SizedBox(height: 16),

            // Section 2 : Coordonnées de l'Établissement & Responsables
            const Text(
              "Informations Officielles & Responsables de l'Établissement",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _buildFormField(
                    label: "Nom de l'Établissement",
                    controller: _schoolNameCtrl,
                    hint: "COMPLEXE SCOLAIRE LES VICTORIEUX",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: _buildFormField(
                    label: "Sous-titre / Type / Inspection",
                    controller: _subTitleCtrl,
                    hint: "Lycée Privé Laïc — BAC 1 & BAC 2",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 1,
                  child: _buildFormField(
                    label: "Devise / Slogan",
                    controller: _sloganCtrl,
                    hint: "Discipline - Travail - Succès",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _buildFormField(
                    label: "Adresse & Localisation",
                    controller: _addressCtrl,
                    hint: "Zopomahé, Sanguéra",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: _buildFormField(
                    label: "Boîte Postale",
                    controller: _poBoxCtrl,
                    hint: "23 BP 124 Lomé-TOGO",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 1,
                  child: _buildFormField(
                    label: "Ville (« Fait à ... »)",
                    controller: _cityCtrl,
                    hint: "Lomé",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: _buildFormField(
                    label: "Téléphone(s)",
                    controller: _phoneCtrl,
                    hint: "+228 90 41 07 07 / 90 12 34 56",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildFormField(
                    label: "Email de l'Établissement",
                    controller: _emailCtrl,
                    hint: "direction@lesvictorieux.tg",
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: _buildFormField(
                    label: "Titre du Directeur / Proviseur",
                    controller: _directorTitleCtrl,
                    hint: "Le Directeur / Chef d'Établissement",
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildFormField(
                    label: "Nom & Prénoms du Directeur",
                    controller: _directorNameCtrl,
                    hint: "Ex: M. KOUDOSSOU Komi",
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: _buildFormField(
                    label: "Titre du Président du Jury",
                    controller: _juryPresidentCtrl,
                    hint: "Le Président du Jury",
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildFormField(
                    label: "Nom & Prénoms du Président du Jury",
                    controller: _juryPresidentNameCtrl,
                    hint: "Ex: Prof. ADJALLÉ Kodjo",
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),
            const Divider(color: AppColors.border),
            const SizedBox(height: 16),

            // Section 3 : Personnalisation de l'En-tête des Relevés & PV
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Personnalisation de l'En-tête des Relevés & Documents PDF",
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      SizedBox(height: 2),
                      Text(
                        "Adaptez les mentions officielles (Ministère, République, DRE/IESG), le titre des relevés et la disposition du logo.",
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _showOfficialHeader = true;
                      _showSchoolSubTitle = true;
                      _showEmailInHeader = false;
                      _headerLogoPosition = 'both';
                      _ministryHeaderCtrl.text = AppSettings.defaultMinistryHeader;
                      _republicCountryCtrl.text = AppSettings.defaultRepublicCountry;
                      _republicMottoCtrl.text = AppSettings.defaultRepublicMotto;
                      _reportHeaderTitleCtrl.text = AppSettings.defaultReportHeaderTitle;
                      _reportFooterNoteCtrl.text = AppSettings.defaultReportFooterNote;
                    });
                  },
                  icon: const Icon(Icons.restore_rounded, size: 16),
                  label: const Text("Réinitialiser l'en-tête"),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Aperçu en direct de l'en-tête du Relevé A5
            _buildHeaderLivePreview(primaryColor, accentColor),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeThumbColor: primaryColor,
                    value: _showOfficialHeader,
                    title: const Text(
                      "Afficher l'en-tête institutionnelle (Ministère / République)",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    subtitle: const Text(
                      "Désactivez si vous souhaitez imprimer uniquement avec l'en-tête propre de votre établissement.",
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                    onChanged: (v) => setState(() => _showOfficialHeader = v),
                  ),
                  if (_showOfficialHeader) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: _buildFormField(
                            label: "Ministère / Tutelle / Inspection (Gauche, 1 ou 2 lignes)",
                            controller: _ministryHeaderCtrl,
                            hint: "MINISTÈRE DE L'ÉDUCATION NATIONALE\nDIRECTION RÉGIONALE DE L'ÉDUCATION",
                            maxLines: 2,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _buildFormField(
                            label: "Pays / République (Droite)",
                            controller: _republicCountryCtrl,
                            hint: "RÉPUBLIQUE TOGOLAISE",
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _buildFormField(
                            label: "Devise Nationale",
                            controller: _republicMottoCtrl,
                            hint: "Travail - Liberté - Patrie",
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _buildFormField(
                          label: "Titre sur la bannière du Relevé A5",
                          controller: _reportHeaderTitleCtrl,
                          hint: "RELEVÉ DE NOTES OFFICIEL",
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: _buildFormField(
                          label: "Mention officielle en pied de page (Relevé A5)",
                          controller: _reportFooterNoteCtrl,
                          hint: "NB : Il n'est délivré qu'un seul relevé officiel. Toute falsification l'annule.",
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 24,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Position du logo dans l'en-tête",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'both', label: Text("Gauche & Droite")),
                              ButtonSegment(value: 'left', label: Text("Gauche seul")),
                              ButtonSegment(value: 'none', label: Text("Masqué")),
                            ],
                            selected: {_headerLogoPosition},
                            onSelectionChanged: (val) => setState(() => _headerLogoPosition = val.first),
                          ),
                        ],
                      ),
                      SizedBox(
                        width: 310,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeThumbColor: primaryColor,
                          value: _showSchoolSubTitle,
                          title: const Text("Afficher le sous-titre / cycle", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          onChanged: (v) => setState(() => _showSchoolSubTitle = v),
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeThumbColor: primaryColor,
                          value: _showEmailInHeader,
                          title: const Text("Afficher l'email en en-tête", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          onChanged: (v) => setState(() => _showEmailInHeader = v),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: _saveIdentitySettings,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text("Enregistrer les Paramètres et En-têtes"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== ONGLET : SIGNATURES & CACHET ====================
  Widget _buildSignaturesTab(Color primaryColor, Color accentColor) {
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Signatures Numérisées & Cachet Officiel",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        "Configurez les signatures et le sceau de l'école pour les apposer automatiquement sur les relevés de notes A5 et les PV A4.",
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: _saveSignaturesSettings,
                  icon: const Icon(Icons.save_rounded, size: 18),
                  label: const Text("Enregistrer les Signatures"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Cartes en grille
            Wrap(
              spacing: 24,
              runSpacing: 24,
              children: [
                // 1. Signature du Proviseur / Chef d'établissement
                _buildSignatureCard(
                  title: "Signature du Chef d'Établissement",
                  subtitle: widget.settings.directorName.trim().isNotEmpty
                      ? "${widget.settings.directorTitle} — ${widget.settings.directorName}"
                      : widget.settings.directorTitle,
                  imageBytesBase64: _directorSigBase64,
                  autoApply: _autoApplyDirectorSig,
                  primaryColor: primaryColor,
                  onPick: _pickDirectorSignature,
                  onClear: () => setState(() => _directorSigBase64 = null),
                  onToggleAutoApply: (val) => setState(() => _autoApplyDirectorSig = val),
                  toggleLabel: "Apposer automatiquement sur les relevés A5 et PV A4",
                ),

                // 2. Signature du Président du Jury
                _buildSignatureCard(
                  title: "Signature du Président du Jury",
                  subtitle: widget.settings.juryPresidentName.trim().isNotEmpty
                      ? "${widget.settings.juryPresidentTitle} — ${widget.settings.juryPresidentName}"
                      : widget.settings.juryPresidentTitle,
                  imageBytesBase64: _jurySigBase64,
                  autoApply: _autoApplyJurySig,
                  primaryColor: primaryColor,
                  onPick: _pickJurySignature,
                  onClear: () => setState(() => _jurySigBase64 = null),
                  onToggleAutoApply: (val) => setState(() => _autoApplyJurySig = val),
                  toggleLabel: "Apposer automatiquement sur les relevés A5 et PV A4",
                ),

                // 3. Cachet / Sceau Officiel de l'Établissement
                _buildSignatureCard(
                  title: "Cachet / Sceau Officiel de l'École",
                  subtitle: "Tampon officiel rond ou rectangulaire de l'établissement",
                  imageBytesBase64: _schoolStampBase64,
                  autoApply: _autoApplyStamp,
                  primaryColor: primaryColor,
                  onPick: _pickSchoolStamp,
                  onClear: () => setState(() => _schoolStampBase64 = null),
                  onToggleAutoApply: (val) => setState(() => _autoApplyStamp = val),
                  toggleLabel: "Apposer automatiquement le cachet officiel",
                ),
              ],
            ),

            const SizedBox(height: 28),

            // Note informative
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: primaryColor.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: primaryColor, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Souplesse d'Apposition (Mode Automatique ou Manuel)",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: primaryColor),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          "Vous gardez le contrôle total : lors de chaque aperçu avant impression d'un relevé A5 ou d'un Procès-Verbal A4, vous disposez d'un interrupteur direct pour inclure ou retirer les signatures d'un simple clic.",
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignatureCard({
    required String title,
    required String subtitle,
    required String? imageBytesBase64,
    required bool autoApply,
    required Color primaryColor,
    required VoidCallback onPick,
    required VoidCallback onClear,
    required ValueChanged<bool> onToggleAutoApply,
    required String toggleLabel,
  }) {
    return Container(
      width: 380,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.draw_rounded, color: primaryColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
          const SizedBox(height: 14),

          // Zone d'aperçu de l'image
          Container(
            height: 110,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: imageBytesBase64 != null
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Image.memory(
                          base64Decode(imageBytesBase64),
                          fit: BoxFit.contain,
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.white.withValues(alpha: 0.9),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
                            tooltip: "Supprimer",
                            onPressed: onClear,
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.image_not_supported_outlined, size: 28, color: Colors.grey.shade400),
                        const SizedBox(height: 6),
                        Text(
                          "Aucune image importée\n(Signature manuscrite)",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 12),

          // Bouton importer
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.upload_file_rounded, size: 16),
              label: Text(imageBytesBase64 == null ? "Importer l'image" : "Changer l'image"),
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryColor,
                side: BorderSide(color: primaryColor),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Switch apposer automatiquement
          SwitchListTile(
            value: autoApply,
            activeThumbColor: primaryColor,
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              toggleLabel,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            onChanged: onToggleAutoApply,
          ),
        ],
      ),
    );
  }

  // ==================== ONGLET 2 : ANNÉES ACADÉMIQUES ====================
  Widget _buildAcademicYearsTab(Color primaryColor, Color accentColor) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Gestion & Clôture des Années Académiques",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Définissez librement les années scolaires, changez l'année active ou clôturez une année pour verrouiller les données.",
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _showAddAcademicYearDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text("Nouvelle Année"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          Expanded(
            child: ListView.separated(
              itemCount: widget.academicYears.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final yr = widget.academicYears[index];
                final isCurrent = yr.id == widget.activeYear?.id;

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isCurrent ? primaryColor.withValues(alpha: 0.05) : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isCurrent ? primaryColor : AppColors.border,
                      width: isCurrent ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        yr.isClosed ? Icons.lock : Icons.school,
                        color: yr.isClosed ? Colors.red : (isCurrent ? primaryColor : Colors.grey),
                        size: 24,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  yr.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                const SizedBox(width: 10),
                                if (isCurrent)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      "ANNÉE EN COURS",
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green.shade800),
                                    ),
                                  ),
                                if (yr.isClosed) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      "CLÔTURÉE (LECTURE SEULE)",
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.red.shade800),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (yr.notes != null && yr.notes!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(yr.notes!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            ],
                          ],
                        ),
                      ),

                      // Actions
                      if (!isCurrent)
                        OutlinedButton(
                          onPressed: () async {
                            await DatabaseHelper.instance.setCurrentAcademicYear(yr.id!);
                            widget.onYearChanged(yr);
                            widget.onSettingsUpdated();
                          },
                          child: const Text("Définir active", style: TextStyle(fontSize: 11)),
                        ),
                      const SizedBox(width: 10),

                      // Bouton Clôturer / Rouvrir
                      if (!yr.isClosed)
                        ElevatedButton.icon(
                          onPressed: () => _confirmCloseAcademicYear(yr),
                          icon: const Icon(Icons.lock_outline, size: 14),
                          label: const Text("Clôturer l'année", style: TextStyle(fontSize: 11)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade800,
                            foregroundColor: Colors.white,
                          ),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: () => _confirmReopenAcademicYear(yr),
                          icon: const Icon(Icons.lock_open, size: 14),
                          label: const Text("Rouvrir", style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.blue.shade700,
                          ),
                        ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                        tooltip: "Supprimer cette année académique",
                        onPressed: () => _confirmDeleteAcademicYear(yr),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAcademicYear(AcademicYear yr) async {
    // Garde-fou 1 : Interdiction de supprimer si c'est la seule année
    if (widget.academicYears.length <= 1) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: const Row(
            children: [
              Icon(Icons.block, color: AppColors.error),
              SizedBox(width: 8),
              Text("Action impossible"),
            ],
          ),
          content: const Text(
            "Vous ne pouvez pas supprimer la seule année académique configurée.\n"
            "Le système doit toujours comporter au moins une année scolaire active.",
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Compris"),
            ),
          ],
        ),
      );
      return;
    }

    // Récupérer les statistiques associées à cette année
    final stats = await DatabaseHelper.instance.getAcademicYearStats(yr.name);
    final studentCount = stats['students'] ?? 0;
    final examCount = stats['exams'] ?? 0;
    final marksCount = stats['marks'] ?? 0;
    final isCurrent = yr.id == widget.activeYear?.id;

    if (!mounted) return;

    bool confirmChecked = studentCount == 0 && examCount == 0 && marksCount == 0;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDlgState) {
          final hasData = studentCount > 0 || examCount > 0 || marksCount > 0;
          final canDelete = !hasData ? true : confirmChecked;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.delete_forever_rounded, color: AppColors.error, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Supprimer l'année ${yr.name} ?",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Vous êtes sur le point de supprimer définitivement l'année académique '${yr.name}'."),
                  if (isCurrent) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.amber.shade900, size: 18),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              "Cette année est actuellement l'année active. Une autre année deviendra automatiquement active.",
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (hasData) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                              SizedBox(width: 8),
                              Text(
                                "Garde-fou : Données associées détectées",
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.error),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text("• $studentCount élève(s) inscrit(s) dans cette année", style: const TextStyle(fontSize: 12)),
                          Text("• $examCount session(s) d'examen créée(s)", style: const TextStyle(fontSize: 12)),
                          Text("• $marksCount note(s) et délibérations", style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 8),
                          const Text(
                            "La suppression de cette année effacera définitivement toutes ces données liées.",
                            style: TextStyle(fontSize: 11.5, color: AppColors.error, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => setDlgState(() => confirmChecked = !confirmChecked),
                      child: Row(
                        children: [
                          Checkbox(
                            value: confirmChecked,
                            activeColor: AppColors.error,
                            onChanged: (v) => setDlgState(() => confirmChecked = v ?? false),
                          ),
                          const Expanded(
                            child: Text(
                              "Je confirme avoir compris et souhaite supprimer cette année et toutes ses données.",
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.error),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    const Text(
                      "Cette année ne contient aucun élève, session ni note. Elle peut être supprimée en toute sécurité.",
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
                onPressed: !canDelete
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        await DatabaseHelper.instance.deleteAcademicYear(yr.id!, yearName: yr.name);
                        final remainingYears = await DatabaseHelper.instance.getAcademicYears();
                        if (isCurrent && remainingYears.isNotEmpty) {
                          final nextActive = remainingYears.first;
                          await DatabaseHelper.instance.setCurrentAcademicYear(nextActive.id!);
                          widget.onYearChanged(nextActive);
                        }
                        if (mounted) {
                          widget.onSettingsUpdated();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("Année académique '${yr.name}' supprimée."),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      },
                child: const Text("Supprimer Définitivement"),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddAcademicYearDialog() {
    final nameCtrl = TextEditingController(text: '2026-2027');
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Nouvelle Année Académique"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: "Libellé de l'année (ex: 2026-2027)"),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(labelText: "Notes ou observations (optionnel)"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isNotEmpty) {
                final newYr = AcademicYear(name: name, notes: notesCtrl.text.trim());
                await DatabaseHelper.instance.addAcademicYear(newYr);
                if (mounted) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  widget.onSettingsUpdated();
                }
              }
            },
            child: const Text("Créer"),
          ),
        ],
      ),
    );
  }

  void _confirmCloseAcademicYear(AcademicYear yr) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Clôturer l'année ${yr.name} ?"),
        content: const Text(
          "Attention : La clôture verrouille définitivement l'année en mode lecture seule.\n"
          "Les enseignants et administrateurs ne pourront plus ajouter, modifier ou supprimer d'élèves ou de notes pour cette session.\n\n"
          "Confirmez-vous la clôture officielle ?",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            onPressed: () async {
              await DatabaseHelper.instance.toggleCloseAcademicYear(yr.id!, true);
              if (mounted) {
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onSettingsUpdated();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text("Oui, Clôturer l'Année"),
          ),
        ],
      ),
    );
  }

  void _confirmReopenAcademicYear(AcademicYear yr) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Rouvrir l'année ${yr.name} ?"),
        content: const Text(
          "La réouverture autorisera à nouveau les modifications sur les notes et les candidats de cette année.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            onPressed: () async {
              await DatabaseHelper.instance.toggleCloseAcademicYear(yr.id!, false);
              if (mounted) {
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onSettingsUpdated();
              }
            },
            child: const Text("Rouvrir"),
          ),
        ],
      ),
    );
  }

  // ==================== ONGLET 3 : MATIÈRES & COEFS ====================
  Widget _buildSubjectsTab(Color primaryColor) {
    double totalCoef = _classSubjects.fold(0.0, (prev, s) => prev + s.coefficient);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Matières et Coefficients par Classe",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      "Sélectionnez une classe pour ajuster ses matières, coefficients et professeurs.",
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              // Sélecteur de classe
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<SchoolClass>(
                    value: _selectedClass,
                    icon: Icon(Icons.arrow_drop_down, color: primaryColor),
                    style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                    items: widget.classes.map((c) {
                      return DropdownMenuItem<SchoolClass>(
                        value: c,
                        child: Text("${c.name} (${c.examType})"),
                      );
                    }).toList(),
                    onChanged: (newC) {
                      if (newC != null) {
                        setState(() => _selectedClass = newC);
                        _loadSubjects();
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _showAddSubjectDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text("Ajouter une matière"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Total coef bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Classe : ${_selectedClass?.name ?? ''} (Série ${_selectedClass?.series ?? ''})",
                  style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor),
                ),
                Text(
                  "Total Coefficients : ${totalCoef.toStringAsFixed(1)}",
                  style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor, fontSize: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Expanded(
            child: _isLoadingSubjects
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    itemCount: _classSubjects.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final sub = _classSubjects[index];
                      return ListTile(
                        dense: true,
                        title: Text(sub.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          "Code: ${sub.code} • Professeur: ${sub.teacherName.isNotEmpty ? sub.teacherName : 'Non assigné'}",
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                "Coef. ${sub.coefficient.toStringAsFixed(1)}",
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.edit, size: 18),
                              tooltip: "Modifier la matière",
                              onPressed: () => _showEditSubjectDialog(sub),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                              tooltip: "Supprimer la matière",
                              onPressed: () => _confirmDeleteSubject(sub),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteSubject(Subject sub) async {
    final marksCount = await DatabaseHelper.instance.getMarksCountForSubject(sub.id!);
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(child: Text("Supprimer '${sub.name}' ?")),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Voulez-vous supprimer définitivement la matière '${sub.name}' (${sub.code}) de la classe ${_selectedClass?.name ?? ''} ?"),
            if (marksCount > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Attention : $marksCount note(s) déjà enregistrée(s) pour cette matière seront également supprimées.",
                        style: const TextStyle(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await DatabaseHelper.instance.deleteSubject(sub.id!);
              if (mounted) {
                _loadSubjects();
                widget.onSettingsUpdated();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Matière '${sub.name}' supprimée avec succès."),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            child: const Text("Supprimer"),
          ),
        ],
      ),
    );
  }

  void _showAddSubjectDialog() {
    if (_selectedClass == null || _selectedClass!.id == null) return;
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final coefCtrl = TextEditingController(text: "2.0");
    final teacherCtrl = TextEditingController();
    final primaryColor = AppColors.fromHex(_selectedPrimaryHex);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(Icons.add_circle_outline_rounded, color: primaryColor),
            const SizedBox(width: 8),
            const Text("Ajouter une matière"),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: "Nom de la matière",
                  hintText: "Ex: Mathématiques",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.book_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: TextField(
                      controller: codeCtrl,
                      decoration: InputDecoration(
                        labelText: "Code court (ex: MATH)",
                        hintText: "Ex: MATH",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        prefixIcon: const Icon(Icons.tag_rounded, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: coefCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: "Coefficient",
                        hintText: "Ex: 2.0",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        prefixIcon: const Icon(Icons.calculate_outlined, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: teacherCtrl,
                decoration: InputDecoration(
                  labelText: "Nom du Professeur (Optionnel)",
                  hintText: "Ex: M. ADJAMAGBO",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton.icon(
            icon: const Icon(Icons.add, size: 16),
            label: const Text("Enregistrer"),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Le nom de la matière est obligatoire."),
                    backgroundColor: AppColors.error,
                  ),
                );
                return;
              }
              final coef = double.tryParse(coefCtrl.text.replaceAll(',', '.')) ?? 1.0;
              final newSub = Subject(
                classId: _selectedClass!.id!,
                name: name,
                code: codeCtrl.text.trim().toUpperCase(),
                coefficient: coef,
                orderIndex: _classSubjects.length + 1,
                teacherName: teacherCtrl.text.trim(),
              );
              await DatabaseHelper.instance.addSubject(newSub);
              if (mounted) {
                if (ctx.mounted) Navigator.pop(ctx);
                _loadSubjects();
                widget.onSettingsUpdated();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Matière '${newSub.name}' ajoutée avec succès."),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _showEditSubjectDialog(Subject sub) {
    final nameCtrl = TextEditingController(text: sub.name);
    final codeCtrl = TextEditingController(text: sub.code);
    final coefCtrl = TextEditingController(
      text: sub.coefficient % 1 == 0 ? sub.coefficient.toInt().toString() : sub.coefficient.toString(),
    );
    final teacherCtrl = TextEditingController(text: sub.teacherName);
    final primaryColor = AppColors.fromHex(_selectedPrimaryHex);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(Icons.edit_note_rounded, color: primaryColor),
            const SizedBox(width: 8),
            Expanded(child: Text("Modifier '${sub.name}'")),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: "Nom de la matière",
                  hintText: "Ex: Français",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.book_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: TextField(
                      controller: codeCtrl,
                      decoration: InputDecoration(
                        labelText: "Code court",
                        hintText: "Ex: FRA",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        prefixIcon: const Icon(Icons.tag_rounded, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: coefCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: "Coefficient",
                        hintText: "Ex: 2.0",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        prefixIcon: const Icon(Icons.calculate_outlined, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: teacherCtrl,
                decoration: InputDecoration(
                  labelText: "Nom du Professeur (Optionnel)",
                  hintText: "Ex: M. KOFFI",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _confirmDeleteSubject(sub);
            },
            icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
            label: const Text("Supprimer", style: TextStyle(color: AppColors.error)),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Annuler"),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.check, size: 16),
                label: const Text("Mettre à jour"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Le nom de la matière est obligatoire."),
                        backgroundColor: AppColors.error,
                      ),
                    );
                    return;
                  }
                  final coef = double.tryParse(coefCtrl.text.replaceAll(',', '.')) ?? sub.coefficient;
                  final updated = sub.copyWith(
                    name: name,
                    code: codeCtrl.text.trim().toUpperCase(),
                    coefficient: coef,
                    teacherName: teacherCtrl.text.trim(),
                  );
                  await DatabaseHelper.instance.updateSubject(updated);
                  if (mounted) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    _loadSubjects();
                    widget.onSettingsUpdated();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Matière '${updated.name}' mise à jour avec succès."),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== ONGLET 4 : SESSIONS D'EXAMENS ====================
  Widget _buildExamsTab(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Sessions d'Examens Blancs",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor),
              ),
              ElevatedButton.icon(
                onPressed: _showAddExamDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text("Nouvelle session"),
                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: widget.exams.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.event_busy_rounded, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text("Aucune session d'examen configurée.", style: TextStyle(color: AppColors.textSecondary)),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: widget.exams.length,
                    separatorBuilder: (context, index) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final ex = widget.exams[index];
                      final isActive = ex.id == widget.activeExam?.id;

                      return ListTile(
                        dense: true,
                        leading: Icon(
                          isActive ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: isActive ? Colors.green : Colors.grey,
                        ),
                        title: Text(ex.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("Session: ${ex.sessionDate} • Année: ${ex.academicYear}"),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isActive)
                              const Chip(label: Text("Active", style: TextStyle(fontSize: 10)))
                            else
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                onPressed: () async {
                                  await DatabaseHelper.instance.setActiveExam(ex.id!, ex.academicYear);
                                  widget.onExamChanged(ex.copyWith(isActive: true));
                                  widget.onSettingsUpdated();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text("Session '${ex.title}' (${ex.sessionDate}) activée avec succès !"),
                                        backgroundColor: AppColors.success,
                                      ),
                                    );
                                  }
                                },
                                child: const Text("Activer"),
                              ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                              tooltip: "Supprimer cette session",
                              onPressed: () => _confirmDeleteExam(ex),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteExam(Exam ex) async {
    final marksCount = await DatabaseHelper.instance.getMarksCountForExam(ex.id!);
    if (!mounted) return;

    bool confirmChecked = marksCount == 0;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.error),
              const SizedBox(width: 8),
              Expanded(child: Text("Supprimer '${ex.title}' ?")),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Voulez-vous supprimer la session d'examen '${ex.title}' (${ex.sessionDate}) de l'année ${ex.academicYear} ?"),
              const SizedBox(height: 12),
              if (marksCount > 0) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "Garde-fou : $marksCount notes d'élèves enregistrées !",
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.error),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "Toutes les notes et délibérations saisies dans cette session seront effacées.",
                        style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => setDlgState(() => confirmChecked = !confirmChecked),
                  child: Row(
                    children: [
                      Checkbox(
                        value: confirmChecked,
                        activeColor: AppColors.error,
                        onChanged: (v) => setDlgState(() => confirmChecked = v ?? false),
                      ),
                      const Expanded(
                        child: Text(
                          "Je confirme la suppression de cette session et de ses notes.",
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                const Text(
                  "Cette session ne contient aucune note enregistrée. Elle peut être supprimée sans risque.",
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
              onPressed: !confirmChecked
                  ? null
                  : () async {
                      Navigator.pop(ctx);
                      await DatabaseHelper.instance.deleteExam(ex.id!);
                      if (mounted) {
                        widget.onSettingsUpdated();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("Session '${ex.title}' supprimée avec succès."),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      }
                    },
              child: const Text("Supprimer"),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddExamDialog() {
    final titleCtrl = TextEditingController(text: "Examen Blanc Régional N°2");
    final dateCtrl = TextEditingController(text: "Avril 2026");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Nouvelle Session d'Examen"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: "Intitulé de l'examen")),
            const SizedBox(height: 10),
            TextField(controller: dateCtrl, decoration: const InputDecoration(labelText: "Période / Date (ex: Avril 2026)")),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            onPressed: () async {
              final newEx = Exam(
                title: titleCtrl.text.trim(),
                sessionDate: dateCtrl.text.trim(),
                academicYear: widget.settings.academicYear,
                isActive: true,
              );
              await DatabaseHelper.instance.addExam(newEx);
              if (mounted) {
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onSettingsUpdated();
              }
            },
            child: const Text("Créer"),
          ),
        ],
      ),
    );
  }

  // ==================== ONGLET 5 : UTILISATEURS & ACCÈS ====================
  Widget _buildUsersTab(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Gestion des Accès & Comptes Locaux",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Gérez les identifiants d'accès pour les enseignants et la direction.",
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _showAddUserDialog,
                icon: const Icon(Icons.person_add, size: 16),
                label: const Text("Ajouter un compte"),
                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Expanded(
            child: _isLoadingUsers
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    itemCount: _users.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final u = _users[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: primaryColor,
                          child: Text(
                            u.fullName.isNotEmpty ? u.fullName[0].toUpperCase() : 'U',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        title: Text("${u.fullName} (${u.username})", style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("Rôle : ${u.roleLabel}"),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _showChangePasswordDialog(u),
                              icon: const Icon(Icons.key, size: 14),
                              label: const Text("Changer MDP", style: TextStyle(fontSize: 11)),
                            ),
                            if (u.username != 'admin') ...[
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                onPressed: () => _confirmDeleteUser(u),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showAddUserDialog() {
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String role = 'teacher';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) => AlertDialog(
          title: const Text("Ajouter un Compte Utilisateur"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Nom complet")),
              const SizedBox(height: 10),
              TextField(controller: userCtrl, decoration: const InputDecoration(labelText: "Identifiant de connexion")),
              const SizedBox(height: 10),
              TextField(controller: passCtrl, decoration: const InputDecoration(labelText: "Mot de passe")),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: const InputDecoration(labelText: "Rôle"),
                items: const [
                  DropdownMenuItem(value: 'teacher', child: Text("Enseignant / Saisie")),
                  DropdownMenuItem(value: 'admin', child: Text("Administrateur")),
                  DropdownMenuItem(value: 'secretary', child: Text("Secrétariat")),
                ],
                onChanged: (val) {
                  if (val != null) setDState(() => role = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
            ElevatedButton(
              onPressed: () async {
                final username = userCtrl.text.trim();
                final password = passCtrl.text;
                final fullName = nameCtrl.text.trim();
                if (username.isNotEmpty && password.isNotEmpty) {
                  final newUser = AppUser(
                    username: username,
                    password: password,
                    fullName: fullName.isNotEmpty ? fullName : username,
                    role: role,
                    createdAt: DateTime.now().toIso8601String(),
                  );
                  await DatabaseHelper.instance.addUser(newUser);
                  if (mounted) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    _loadUsers();
                  }
                }
              },
              child: const Text("Créer"),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog(AppUser user) {
    final passCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Changer le mot de passe de '${user.username}'"),
        content: TextField(
          controller: passCtrl,
          decoration: const InputDecoration(labelText: "Nouveau mot de passe"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            onPressed: () async {
              if (passCtrl.text.isNotEmpty && user.id != null) {
                await DatabaseHelper.instance.updatePassword(user.id!, passCtrl.text);
                if (mounted) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Mot de passe mis à jour avec succès !"), backgroundColor: AppColors.success),
                    );
                  }
                  _loadUsers();
                }
              }
            },
            child: const Text("Enregistrer"),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteUser(AppUser user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Supprimer l'utilisateur '${user.username}' ?"),
        content: const Text("Cette action est irréversible."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            onPressed: () async {
              if (user.id != null) {
                await DatabaseHelper.instance.deleteUser(user.id!);
                if (mounted) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  _loadUsers();
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text("Supprimer"),
          ),
        ],
      ),
    );
  }

  // ==================== ONGLET 6 : SAUVEGARDE & PORTABILITÉ SQL ====================
  Widget _buildDatabasePortabilityTab(Color primaryColor) {
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.save_alt, color: primaryColor, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Sauvegarde & Portabilité SQL Complète (Windows <-> macOS)",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        "Exportez votre base sur clé USB et ouvrez-la sur n'importe quel ordinateur Windows ou Mac sans connexion Internet.",
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Cartes d'action
            Row(
              children: [
                // Export .db
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.file_download_outlined,
                    iconColor: primaryColor,
                    title: "Exporter la Base Complète (.db)",
                    desc: "Sauvegarde intégrale autonome prête à être transférée par clé USB vers un autre PC.",
                    buttonText: "Exporter .db",
                    onPressed: _exportDatabase,
                  ),
                ),
                const SizedBox(width: 20),

                // Import .db
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.file_upload_outlined,
                    iconColor: AppColors.accent,
                    title: "Importer une Base (.db)",
                    desc: "Restaure immédiatement l'ensemble des données, couleurs, logos, années et notes.",
                    buttonText: "Importer .db",
                    onPressed: _importDatabase,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            Row(
              children: [
                // Export .sql
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.code,
                    iconColor: Colors.blue.shade700,
                    title: "Exporter en Script SQL (.sql)",
                    desc: "Fichier texte SQL universel lisible contenant toutes les requêtes INSERT OR REPLACE.",
                    buttonText: "Exporter .sql",
                    onPressed: _exportSql,
                  ),
                ),
                const SizedBox(width: 20),

                // Informations
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.verified, color: Colors.green, size: 20),
                            SizedBox(width: 8),
                            Text("100% Hors-Ligne & Zéro Perte", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                        SizedBox(height: 8),
                        Text(
                          "La base SQLite est nativement binaire-compatible entre Windows et macOS. Le logo de l'établissement et les couleurs personnalisées voyagent automatiquement avec le fichier .db.",
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),
            const Divider(color: AppColors.border),
            const SizedBox(height: 20),

            // Section Zone de Maintenance & Purge des données de test
            Row(
              children: [
                const Icon(Icons.cleaning_services_rounded, color: Colors.orange, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Zone de Maintenance & Mise en Production (Raser les données de test)",
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Après vos démonstrations aux équipes pédagogiques, videz les notes et candidats fictifs pour démarrer sur des données réelles.",
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                // Option 1 : Vider les données de test
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.person_remove_rounded, color: Colors.orange.shade800, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Vider les Données de Test (Notes & Candidats)",
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.orange.shade900),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "Supprime uniquement les candidats et notes d'exemples. Vos classes, matières, coefficients, logo et configurations sont conservés.",
                          style: TextStyle(fontSize: 11.5, color: Colors.black87),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.delete_sweep, size: 16),
                          label: const Text("Nettoyer pour la Production"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          onPressed: _confirmClearDemoData,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 20),

                // Option 2 : Reset Usine Complet
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.restart_alt_rounded, color: Colors.red.shade800, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Réinitialisation Complète d'Usine",
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.red.shade900),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "Remet à zéro l'ensemble de la base de données SQLite et réinstalle la structure par défaut.",
                          style: TextStyle(fontSize: 11.5, color: Colors.black87),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.warning, size: 16),
                          label: const Text("Reset Usine"),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade800,
                            side: BorderSide(color: Colors.red.shade400),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          onPressed: _confirmResetToFactoryDefaults,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String desc,
    required String buttonText,
    required VoidCallback onPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(desc, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: iconColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: Text(buttonText, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _exportDatabase() async {
    try {
      final bytes = await DatabaseHelper.instance.exportDatabaseBytes();
      final dateStr = DateTime.now().toIso8601String().split('T').first;
      final defaultName = "elyxia_eb_backup_$dateStr.db";

      final savedPath = await FileService.saveFile(
        dialogTitle: "Enregistrer la sauvegarde SQLite (.db)",
        fileName: defaultName,
        bytes: Uint8List.fromList(bytes),
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Base de données exportée avec succès : $savedPath"),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erreur lors de l'export : $e"), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _importDatabase() async {
    try {
      final picked = await FileService.pickFile(
        dialogTitle: "Sélectionnez le fichier de sauvegarde SQLite (.db)",
        allowedExtensions: ['db', 'sqlite', 'sqlite3'],
      );

      if (picked != null) {
        await DatabaseHelper.instance.importDatabaseBytes(picked.bytes);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Base restaurée avec succès ! Rechargement des données..."),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
          widget.onSettingsUpdated();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erreur lors de l'import : $e"), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _exportSql() async {
    try {
      final sqlScript = await DatabaseHelper.instance.exportSqlScript();
      final dateStr = DateTime.now().toIso8601String().split('T').first;
      final defaultName = "elyxia_eb_script_$dateStr.sql";

      final savedPath = await FileService.saveFile(
        dialogTitle: "Enregistrer le script SQL (.sql)",
        fileName: defaultName,
        bytes: Uint8List.fromList(utf8.encode(sqlScript)),
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Script SQL exporté avec succès : $savedPath"),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erreur : $e"), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Widget _buildHeaderLivePreview(Color primaryColor, Color accentColor) {
    final ministryLines = _ministryHeaderCtrl.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final country = _republicCountryCtrl.text.trim();
    final motto = _republicMottoCtrl.text.trim();
    final schoolName = _schoolNameCtrl.text.trim();
    final subTitle = _subTitleCtrl.text.trim();
    final slogan = _sloganCtrl.text.trim();

    final contactParts = <String>[];
    if (_addressCtrl.text.trim().isNotEmpty) contactParts.add(_addressCtrl.text.trim());
    if (_poBoxCtrl.text.trim().isNotEmpty &&
        !_addressCtrl.text.toLowerCase().contains(_poBoxCtrl.text.trim().toLowerCase())) {
      contactParts.add(_poBoxCtrl.text.trim());
    }
    if (_phoneCtrl.text.trim().isNotEmpty) contactParts.add("Tél : ${_phoneCtrl.text.trim()}");
    if (_showEmailInHeader && _emailCtrl.text.trim().isNotEmpty) contactParts.add(_emailCtrl.text.trim());

    final bannerTitle = _reportHeaderTitleCtrl.text.trim().isNotEmpty
        ? _reportHeaderTitleCtrl.text.trim().toUpperCase()
        : AppSettings.defaultReportHeaderTitle;

    Widget buildLogoCircle() {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
        ),
        child: ClipOval(
          child: _customLogoBase64 != null
              ? Image.memory(base64Decode(_customLogoBase64!), fit: BoxFit.contain)
              : Image.asset('assets/images/school_logo_default.jpg', fit: BoxFit.contain),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: primaryColor, width: 1.3),
        boxShadow: [
          BoxShadow(color: primaryColor.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.visibility_outlined, size: 15, color: primaryColor),
              const SizedBox(width: 6),
              Text(
                "Aperçu en direct de l'en-tête du Relevé A5",
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (_headerLogoPosition == 'both' || _headerLogoPosition == 'left') ...[
                buildLogoCircle(),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (_showOfficialHeader && (ministryLines.isNotEmpty || country.isNotEmpty || motto.isNotEmpty)) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: ministryLines.asMap().entries.map((entry) {
                                return Text(
                                  entry.value,
                                  style: TextStyle(
                                    fontSize: entry.key == 0 ? 10 : 9,
                                    fontWeight: entry.key == 0 ? FontWeight.bold : FontWeight.normal,
                                    color: AppColors.textPrimary,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (country.isNotEmpty)
                                  Text(
                                    country,
                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                  ),
                                if (motto.isNotEmpty)
                                  Text(
                                    motto,
                                    style: const TextStyle(fontSize: 9, fontStyle: FontStyle.italic, color: AppColors.textSecondary),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      schoolName.isNotEmpty ? schoolName : "NOM DE L'ÉTABLISSEMENT",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryColor),
                    ),
                    if (_showSchoolSubTitle && subTitle.isNotEmpty)
                      Text(
                        subTitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    if (slogan.isNotEmpty)
                      Text(
                        slogan,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: AppColors.textSecondary),
                      ),
                    if (contactParts.isNotEmpty)
                      Text(
                        contactParts.join(' • '),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary),
                      ),
                  ],
                ),
              ),
              if (_headerLogoPosition == 'both') ...[
                const SizedBox(width: 12),
                buildLogoCircle(),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: primaryColor,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    "$bannerTitle — EXAMEN BLANC RÉGIONAL",
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  "SÉRIE D (BAC 2)",
                  style: TextStyle(color: accentColor, fontWeight: FontWeight.bold, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormField({
    required String label,
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ),
      ],
    );
  }

  void _confirmClearDemoData() {
    final confirmCtrl = TextEditingController();
    bool deleteExamsToo = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.cleaning_services_rounded, color: Colors.orange),
              SizedBox(width: 10),
              Text("Vider les données de test"),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Cette opération va supprimer définitivement les élèves et notes d'exemples actuels pour vous permettre de démarrer immédiatement sur des données réelles.\n",
                style: TextStyle(fontSize: 13),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle, size: 20, color: Colors.green),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Vos classes (1ère, Terminale), matières officielles, coefficients, logo et comptes utilisateurs sont intégralement conservés.",
                        style: TextStyle(fontSize: 11.5, color: Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: deleteExamsToo,
                title: const Text("Supprimer également les sessions d'examens existantes", style: TextStyle(fontSize: 12)),
                onChanged: (val) => setDialogState(() => deleteExamsToo = val ?? false),
              ),
              const SizedBox(height: 10),
              const Text("Pour confirmer, tapez le mot VIDER ci-dessous :", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 6),
              TextField(
                controller: confirmCtrl,
                decoration: const InputDecoration(
                  hintText: "Tapez VIDER",
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
              onPressed: () async {
                if (confirmCtrl.text.trim().toUpperCase() == 'VIDER') {
                  await DatabaseHelper.instance.clearDemoData(deleteExams: deleteExamsToo);
                  if (mounted) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Données de test supprimées avec succès ! Vous pouvez maintenant saisir vos données réelles."),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    }
                    widget.onSettingsUpdated();
                  }
                } else {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Mot de confirmation incorrect. Tapez VIDER."), backgroundColor: AppColors.error),
                    );
                  }
                }
              },
              child: const Text("Confirmer le Nettoyage"),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmResetToFactoryDefaults() {
    final confirmCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 10),
            Text("Réinitialisation Usine Complète"),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Attention : Toutes les données, années, matières, notes, élèves et paramètres personnalisés seront effacés et réinitialisés aux valeurs d'origine d'installation.\n",
              style: TextStyle(fontSize: 13, color: Colors.red),
            ),
            const Text("Pour confirmer, tapez le mot RESET ci-dessous :", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 6),
            TextField(
              controller: confirmCtrl,
              decoration: const InputDecoration(
                hintText: "Tapez RESET",
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Annuler")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              if (confirmCtrl.text.trim().toUpperCase() == 'RESET') {
                await DatabaseHelper.instance.resetToFactoryDefaults();
                if (mounted) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Application réinitialisée aux paramètres d'origine."),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                  widget.onSettingsUpdated();
                }
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Mot de confirmation incorrect. Tapez RESET."), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            child: const Text("Réinitialiser Complètement"),
          ),
        ],
      ),
    );
  }
}
