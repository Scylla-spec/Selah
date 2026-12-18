import 'package:flutter_test/flutter_test.dart';
import 'package:selah/features/prayer/domain/prayer_request.dart';

void main() {
  test('PrayerRequest defaults to private ongoing content', () {
    final request = PrayerRequest.fromJson({
      'id': 'prayer-1',
      'title': 'Wisdom',
      'description': 'For the week ahead',
      'created_at': '2026-12-13T12:00:00Z',
    });

    expect(request.status, 'ongoing');
    expect(request.visibility, 'private');
    expect(request.title, 'Wisdom');
  });

  test('PrayerRequest parses explicitly selected status', () {
    final request = PrayerRequest.fromJson({
      'id': 'prayer-2',
      'owner_id': 'owner-1',
      'space_id': 'space-1',
      'title': 'Healing',
      'description': '',
      'status': 'answered',
      'visibility': 'shared',
      'created_at': '2026-12-13T12:00:00Z',
    });

    expect(request.status, 'answered');
    expect(request.visibility, 'shared');
    expect(request.ownerId, 'owner-1');
    expect(request.spaceId, 'space-1');
  });

  test('PrayerRequest retains archived timestamp in its local cache model', () {
    final archivedAt = DateTime.parse('2026-12-14T09:30:00Z');
    final request = PrayerRequest.fromJson({
      'id': 'prayer-3',
      'title': 'Peace',
      'description': '',
      'status': 'archived',
      'visibility': 'private',
      'created_at': '2026-12-13T12:00:00Z',
      'archived_at': archivedAt.toIso8601String(),
    });

    expect(request.archivedAt, archivedAt);
  });
}
