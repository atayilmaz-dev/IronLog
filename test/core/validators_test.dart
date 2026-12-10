import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/text_utils.dart';
import 'package:ironlog/core/validators.dart';

void main() {
  group('validateReps', () {
    test('accepts 1..100', () {
      expect(Validators.validateReps('1'), isNull);
      expect(Validators.validateReps(' 12 '), isNull);
      expect(Validators.validateReps('100'), isNull);
    });

    test('rejects empty, zero, negative, decimal, too large', () {
      for (final bad in [null, '', '  ', '0', '-5', '8.5', '101', 'abc']) {
        expect(Validators.validateReps(bad), isNotNull, reason: '$bad');
      }
    });
  });

  group('validateWeight', () {
    test('accepts 0..1000 with up to 2 decimals, dot or comma', () {
      for (final ok in ['0', '20', '62.5', '62,5', '102.25', '1000']) {
        expect(Validators.validateWeight(ok), isNull, reason: ok);
      }
      expect(Validators.parseWeight('62,5'), 62.5);
    });

    test('rejects empty, negative, NaN, too many decimals, too large', () {
      for (final bad in ['', '-5', 'NaN', '1.234', '99999', '1000.01', 'x']) {
        expect(Validators.validateWeight(bad), isNotNull, reason: bad);
      }
    });
  });

  group('normalizeNote', () {
    test('trims, returns null when empty, caps length', () {
      expect(Validators.normalizeNote('  leg day  '), 'leg day');
      expect(Validators.normalizeNote('   '), isNull);
      expect(Validators.normalizeNote('a' * 500)!.length, 200);
    });
  });

  group('stripHtml', () {
    test('removes tags and decodes entities', () {
      const html = '<ol>\n<li>Stand &amp; brace.</li>\n<li>Lift&nbsp;it.</li></ol>';
      expect(stripHtml(html), 'Stand & brace.\nLift it.');
    });

    test('handles null and blank', () {
      expect(stripHtml(null), '');
      expect(stripHtml('   '), '');
    });
  });
}
