class BenevoleAvailabilityBoard {
  final String email;
  final List<String> posts;
  final List<String> myPostes;
  final List<BenevoleMatchDispo> matches;

  const BenevoleAvailabilityBoard({
    required this.email,
    required this.posts,
    this.myPostes = const [],
    required this.matches,
  });

  factory BenevoleAvailabilityBoard.fromMap(Map<String, dynamic> raw) {
    final posts = (raw['posts'] as List<dynamic>? ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final myPostes = (raw['myPostes'] as List<dynamic>? ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final matches = (raw['matches'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => BenevoleMatchDispo.fromMap(Map<String, dynamic>.from(e)))
        .where((m) => m.putId.isNotEmpty)
        .toList();
    return BenevoleAvailabilityBoard(
      email: (raw['email'] ?? '').toString(),
      posts: posts,
      myPostes: myPostes,
      matches: matches,
    );
  }
}

class BenevoleMatchDispo {
  final String id;
  final String putId;
  final String title;
  final String homeTeam;
  final String awayTeam;
  final DateTime? kickoffAt;
  final String? venue;
  final String? city;
  final String? competition;
  final String? round;
  final String? extraInfo;
  final String? status;
  final bool open;
  final List<String> posts;
  final List<String> wishes;
  final String? assignment;

  const BenevoleMatchDispo({
    required this.id,
    required this.putId,
    this.title = '',
    required this.homeTeam,
    required this.awayTeam,
    this.kickoffAt,
    this.venue,
    this.city,
    this.competition,
    this.round,
    this.extraInfo,
    this.status,
    this.open = true,
    this.posts = const [],
    this.wishes = const [],
    this.assignment,
  });

  factory BenevoleMatchDispo.fromMap(Map<String, dynamic> raw) {
    DateTime? kick;
    final kickRaw = raw['kickoffAt'];
    if (kickRaw is String && kickRaw.trim().isNotEmpty) {
      kick = DateTime.tryParse(kickRaw.trim());
    } else if (kickRaw is DateTime) {
      kick = kickRaw;
    }
    final posts = (raw['posts'] as List<dynamic>? ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return BenevoleMatchDispo(
      id: (raw['id'] ?? '').toString(),
      putId: (raw['putId'] ?? raw['externalId'] ?? raw['id'] ?? '').toString(),
      title: (raw['title'] ?? '').toString().trim(),
      homeTeam: (raw['homeTeam'] ?? '').toString(),
      awayTeam: (raw['awayTeam'] ?? '').toString(),
      kickoffAt: kick,
      venue: _nz(raw['venue']),
      city: _nz(raw['city']),
      competition: _nz(raw['competition']),
      round: _nz(raw['round']),
      extraInfo: _nz(raw['extraInfo']),
      status: _nz(raw['status'])?.toUpperCase(),
      open: raw['open'] == null ? true : raw['open'] == true,
      posts: posts,
      wishes: (raw['wishes'] as List<dynamic>? ?? [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      assignment: _nz(raw['assignment']),
    );
  }

  static String? _nz(dynamic v) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? null : s;
  }
}

class BenevolePresenceStatus {
  static const present = 'PRESENT';
  static const absent = 'ABSENT';

  static const labels = {
    present: 'Présent',
    absent: 'Absent',
  };
}
