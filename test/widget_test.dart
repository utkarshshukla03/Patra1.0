import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patra_initial/config/profile_options.dart';
import 'package:patra_initial/resources/auth_method.dart';
import 'package:patra_initial/utils/profile_utils.dart';

void main() {
  group('ProfileUtils.isCollegeEmail', () {
    test('accepts thapar.edu addresses, case-insensitively', () {
      expect(ProfileUtils.isCollegeEmail('student_be22@thapar.edu'), isTrue);
      expect(ProfileUtils.isCollegeEmail('  Student@Thapar.EDU '), isTrue);
    });

    test('rejects other and look-alike domains', () {
      expect(ProfileUtils.isCollegeEmail('someone@thapr.edu'), isFalse);
      expect(ProfileUtils.isCollegeEmail('someone@gmail.com'), isFalse);
      expect(ProfileUtils.isCollegeEmail('someone@thapar.edu.evil.com'),
          isFalse);
      expect(ProfileUtils.isCollegeEmail('@thapar.edu'), isFalse);
    });
  });

  test('pairId is the same regardless of order', () {
    expect(ProfileUtils.pairId('bbb', 'aaa'), 'aaa_bbb');
    expect(ProfileUtils.pairId('aaa', 'bbb'), 'aaa_bbb');
  });

  group('ProfileUtils.calculateAge', () {
    test('counts a birthday that is today', () {
      final now = DateTime.now();
      final dob = DateTime(now.year - 18, now.month, now.day);
      expect(ProfileUtils.calculateAge(dob), 18);
      expect(ProfileUtils.calculateAge(Timestamp.fromDate(dob)), 18);
    });

    test('does not count a birthday that is tomorrow', () {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final dob = DateTime(tomorrow.year - 18, tomorrow.month, tomorrow.day);
      expect(ProfileUtils.calculateAge(dob), 17);
    });

    test('returns null for missing values', () {
      expect(ProfileUtils.calculateAge(null), isNull);
    });
  });

  test('publicSnapshot never copies private fields', () {
    final snapshot = ProfileUtils.publicSnapshot({
      'username': 'asha',
      'email': 'asha@thapar.edu',
      'dateOfBirth': Timestamp.fromDate(DateTime(2004, 1, 1)),
      'location': 'Hostel J',
      'photoUrls': ['', 'https://example.com/a.jpg'],
      'bio': 'hi',
    });
    expect(snapshot.keys, unorderedEquals(['name', 'photo', 'age', 'bio']));
    expect(snapshot['name'], 'asha');
    expect(snapshot['photo'], 'https://example.com/a.jpg');
  });

  test('snapshot readers handle legacy and current shapes', () {
    expect(ProfileUtils.snapshotName({'username': 'old'}), 'old');
    expect(ProfileUtils.snapshotName({'name': 'new'}), 'new');
    expect(ProfileUtils.snapshotName(null), 'Unknown');
    expect(
        ProfileUtils.snapshotPhoto(
            {'photoUrl': 'https://via.placeholder.com/400x600?text=No+Image'}),
        '');
  });

  test('password strength matches the sign-up form', () {
    expect(AuthMethods.isStrongPassword('Passw0rd'), isTrue);
    expect(AuthMethods.isStrongPassword('password1'), isFalse);
    expect(AuthMethods.isStrongPassword('Pass1'), isFalse);
  });

  group('ProfileOptions (shared by sign-up and the profile editor)', () {
    test('"Open" is exclusive in looking-for', () {
      expect(ProfileOptions.toggleLookingFor(['Friends', 'Fun'], 'Open'),
          ['Open']);
      expect(ProfileOptions.toggleLookingFor(['Open'], 'Friends'), ['Friends']);
      expect(ProfileOptions.toggleLookingFor(['Open'], 'Open'), isEmpty);
      expect(ProfileOptions.toggleLookingFor(['Friends'], 'Friends'), isEmpty);
    });

    test('interests stop at the limit but can always be removed', () {
      final full = ProfileOptions.interests
          .take(ProfileOptions.maxInterests)
          .map((o) => o.value)
          .toList();
      expect(ProfileOptions.toggleInterest(full, 'Volunteering'), isNull);
      expect(ProfileOptions.toggleInterest(full, full.first)!.length,
          ProfileOptions.maxInterests - 1);
    });

    test('older values that are no longer offered still show up', () {
      final values = ProfileOptions.valuesWithSelected(
          ProfileOptions.interests, ['Swimming', 'Music']);
      expect(values, contains('Swimming'));
      expect(values.where((v) => v == 'Music').length, 1);
    });
  });
}
