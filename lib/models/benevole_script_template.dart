/// Surcharge admin du script jour de match — `app_config/benevole_script_template`.
class BenevoleScriptTemplate {
  static const firestoreDocId = 'benevole_script_template';
  static const defaultDocumentTitle = 'Script - Jour de Match DVCR';

  final String documentTitle;
  final List<String> introNotes;
  final List<String> globalNotes;
  final bool overrideSections;
  final List<Map<String, dynamic>>? sections;

  const BenevoleScriptTemplate({
    this.documentTitle = '',
    this.introNotes = const [],
    this.globalNotes = const [],
    this.overrideSections = false,
    this.sections,
  });

  factory BenevoleScriptTemplate.fromMap(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) {
      return const BenevoleScriptTemplate();
    }
    List<String> notesOf(dynamic raw) {
      if (raw is String) {
        return raw
            .split(RegExp(r'\r?\n'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .take(40)
            .toList();
      }
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .take(40)
          .toList();
    }

    List<Map<String, dynamic>>? sections;
    final rawSections = data['sections'];
    if (rawSections is List) {
      sections = rawSections
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    return BenevoleScriptTemplate(
      documentTitle: (data['documentTitle'] ?? '').toString().trim(),
      introNotes: notesOf(data['introNotes']),
      globalNotes: notesOf(data['globalNotes']),
      overrideSections: data['overrideSections'] == true,
      sections: sections,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'documentTitle': documentTitle.trim(),
      'introNotes': introNotes,
      'globalNotes': globalNotes,
      'overrideSections': overrideSections,
    };
    if (overrideSections && sections != null) {
      map['sections'] = sections;
    }
    return map;
  }

  bool get hasCustomContent =>
      documentTitle.isNotEmpty ||
      introNotes.isNotEmpty ||
      globalNotes.isNotEmpty ||
      overrideSections;
}
