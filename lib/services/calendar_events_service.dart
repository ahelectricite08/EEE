import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../features/home/domain/home_affiche.dart';
import '../features/home/domain/home_calendar_event.dart';

/// Événements hors match (`calendar_events`) + catégories
/// (`app_config/calendar_categories`). Lectures ponctuelles uniquement :
/// une seule requête couvre toute la plage du bandeau semaine (−8 / +12 sem.),
/// rafraîchie au plus toutes les 15 min — aucun listener côté app.
class CalendarEventsService extends ChangeNotifier {
  CalendarEventsService._();
  static final CalendarEventsService instance = CalendarEventsService._();

  static const String collection = 'calendar_events';
  static const String categoriesDocId = 'calendar_categories';
  static const Duration _maxAge = Duration(minutes: 15);

  static CollectionReference<Map<String, dynamic>> get eventsRef =>
      FirebaseFirestore.instance.collection(collection);

  static DocumentReference<Map<String, dynamic>> get categoriesRef =>
      FirebaseFirestore.instance.collection('app_config').doc(categoriesDocId);

  List<CalendarCategory> _categories = kDefaultCalendarCategories;
  List<CalendarEvent> _events = const [];
  DateTime? _loadedAt;
  Future<void>? _inflight;

  List<CalendarCategory> get categories => _categories;
  List<CalendarEvent> get events => _events;

  Future<void> ensureLoaded({bool force = false}) {
    final at = _loadedAt;
    if (!force && at != null && DateTime.now().difference(at) < _maxAge) {
      return Future.value();
    }
    return _inflight ??= _load().whenComplete(() => _inflight = null);
  }

  Future<void> _load() async {
    final range = homeWeekStripFetchRange(DateTime.now());
    try {
      final results = await Future.wait([
        categoriesRef.get(),
        _fetchPublished(range.start, range.end),
      ]);
      final catSnap = results[0] as DocumentSnapshot<Map<String, dynamic>>;
      _categories = parseCalendarCategories(catSnap.data()?['items']);
      _events = results[1] as List<CalendarEvent>;
      _loadedAt = DateTime.now();
      notifyListeners();
    } catch (e) {
      debugPrint('[CalendarEvents] load: $e');
    }
  }

  static Future<List<CalendarEvent>> _fetchPublished(
    DateTime start,
    DateTime end,
  ) async {
    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await eventsRef
          .where('published', isEqualTo: true)
          .where('startsAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('startsAt', isLessThan: Timestamp.fromDate(end))
          .get();
    } on FirebaseException catch (e) {
      // Index composite pas encore construit : repli sans borne de date.
      if (e.code != 'failed-precondition') rethrow;
      snap = await eventsRef
          .where('published', isEqualTo: true)
          .limit(300)
          .get();
    }
    return [
      for (final d in snap.docs)
        if (fromDoc(d) case final e?)
          if (!e.startsAt.isBefore(start) && e.startsAt.isBefore(end)) e,
    ];
  }

  static CalendarEvent? fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data();
    if (m == null) return null;
    final starts = m['startsAt'];
    if (starts is! Timestamp) return null;
    final ends = m['endsAt'];
    String? opt(String k) {
      final v = (m[k] ?? '').toString().trim();
      return v.isEmpty ? null : v;
    }

    return CalendarEvent(
      id: doc.id,
      title: (m['title'] ?? '').toString().trim(),
      category: (m['category'] ?? '').toString().trim(),
      startsAt: starts.toDate(),
      endsAt: ends is Timestamp ? ends.toDate() : null,
      youtubeUrl: opt('youtubeUrl'),
      linkUrl: opt('linkUrl'),
      description: opt('description'),
      imageUrl: opt('imageUrl'),
      published: m['published'] == true,
    );
  }

  static Map<String, dynamic> toFirestore(CalendarEvent e) => {
        'title': e.title,
        'category': e.category,
        'startsAt': Timestamp.fromDate(e.startsAt),
        'endsAt': e.endsAt == null ? null : Timestamp.fromDate(e.endsAt!),
        'youtubeUrl': e.youtubeUrl ?? '',
        'linkUrl': e.linkUrl ?? '',
        'description': e.description ?? '',
        'imageUrl': e.imageUrl ?? '',
        'published': e.published,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  /// Création (id vide) ou mise à jour.
  static Future<void> save(CalendarEvent e) async {
    final data = toFirestore(e);
    if (e.id.isEmpty) {
      data['createdAt'] = FieldValue.serverTimestamp();
      await eventsRef.add(data);
    } else {
      await eventsRef.doc(e.id).set(data, SetOptions(merge: true));
    }
    instance._loadedAt = null;
  }

  static Future<void> delete(String id) async {
    await eventsRef.doc(id).delete();
    instance._loadedAt = null;
  }

  static Future<List<CalendarCategory>> fetchCategories() async {
    final snap = await categoriesRef.get();
    return parseCalendarCategories(snap.data()?['items']);
  }

  static Future<void> saveCategories(List<CalendarCategory> items) async {
    await categoriesRef.set({
      'items': [for (final c in items) c.toMap()],
      'updatedAt': FieldValue.serverTimestamp(),
    });
    instance
      .._categories = List.unmodifiable(items)
      .._loadedAt = null
      ..notifyListeners();
  }
}
