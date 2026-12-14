import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'favorite_season_calendar.dart';

/// Écriture native (EventKit / CalendarContract). Un rappel à l’heure
/// de début : le début est déjà le coup d’envoi moins 30 minutes.
class DeviceSeasonCalendarGateway implements SeasonCalendarGateway {
  DeviceSeasonCalendarGateway({DeviceCalendarPlugin? plugin})
      : _plugin = plugin ?? DeviceCalendarPlugin();

  final DeviceCalendarPlugin _plugin;
  static bool _tzReady = false;

  static Location _paris() {
    if (!_tzReady) {
      tzdata.initializeTimeZones();
      _tzReady = true;
    }
    return getLocation('Europe/Paris');
  }

  static TZDateTime _at(DateTime instant) =>
      TZDateTime.from(instant.toUtc(), _paris());

  Event _event(
    String calendarId,
    SeasonCalendarDraft draft, {
    String? eventId,
  }) {
    final link = draft.url;
    return Event(
      calendarId,
      eventId: eventId,
      title: draft.title,
      description: draft.notes,
      location: draft.location,
      start: _at(draft.start),
      end: _at(draft.end),
      url: link == null ? null : Uri.tryParse(link),
      availability: Availability.Free,
      reminders: [Reminder(minutes: 0)],
    );
  }

  @override
  Future<SeasonCalendarAccess> ensureAccess() async {
    if (kIsWeb) return SeasonCalendarAccess.unsupported;
    final has = await _plugin.hasPermissions();
    if (has.data == true) return SeasonCalendarAccess.granted;
    final asked = await _plugin.requestPermissions();
    if (asked.data == true) return SeasonCalendarAccess.granted;
    return SeasonCalendarAccess.denied;
  }

  @override
  Future<String?> resolveCalendarId(String? preferredId) async {
    final result = await _plugin.retrieveCalendars();
    final calendars = result.data;
    if (calendars == null) return null;
    return pickSeasonCalendarId(
      [
        for (final c in calendars)
          if ((c.id ?? '').isNotEmpty)
            SeasonCalendarChoice(
              id: c.id!,
              isDefault: c.isDefault == true,
              readOnly: c.isReadOnly == true,
            ),
      ],
      preferredId,
    );
  }

  @override
  Future<String?> createEvent(
    String calendarId,
    SeasonCalendarDraft draft,
  ) async {
    final result = await _plugin.createOrUpdateEvent(
      _event(calendarId, draft),
    );
    final id = result?.data;
    if (id == null || id.isEmpty) return null;
    return id;
  }

  @override
  Future<bool> updateEvent(
    String calendarId,
    String eventId,
    SeasonCalendarDraft draft,
  ) async {
    final result = await _plugin.createOrUpdateEvent(
      _event(calendarId, draft, eventId: eventId),
    );
    return result?.isSuccess == true;
  }

  @override
  Future<bool> deleteEvent(String calendarId, String eventId) async {
    final result = await _plugin.deleteEvent(calendarId, eventId);
    return result.data == true;
  }
}
