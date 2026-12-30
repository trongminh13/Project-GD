import 'dart:math';

import 'package:ashadeep/data/did_you_know.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DidYouKnow & DidYouKnowPicker', () {
    test('contains 48 facts evenly split across 4 game subject IDs', () {
      expect(kDidYouKnow.length, 48);
      for (final subject in const [
        'chemistry',
        'physics',
        'music_rhythm',
        'tech_lab',
      ]) {
        expect(
          kDidYouKnow.where((e) => e.subject == subject).length,
          12,
          reason: 'Expected 12 facts for $subject',
        );
      }
    });

    test('draws full bag without repeats and avoids immediate repeat on reshuffle', () {
      final picker = DidYouKnowPicker(random: Random(42));
      final firstRound = <String>[];
      for (var i = 0; i < 48; i++) {
        firstRound.add(picker.next().text);
      }
      expect(firstRound.toSet().length, 48);

      final nextAfterReshuffle = picker.next();
      expect(nextAfterReshuffle.text, isNot(equals(firstRound.last)));
    });

    test('falls back to all subjects when subject is null or unknown', () {
      final picker = DidYouKnowPicker(random: Random(7));
      final f1 = picker.next(subject: 'unknown_subject');
      expect(kDidYouKnow.any((e) => e.text == f1.text), isTrue);

      final chem = picker.next(subject: 'chemistry');
      expect(chem.subject, 'chemistry');
    });
  });
}
