import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('Extensions (MOD-NET-0030..0033)', () {
    test(
      '[TC-NET-0063] LikeDateTimeExtension calendar boundaries & timeAgo',
      () {
        final jan31 = DateTime.utc(2024, 1, 31, 10, 30);
        final feb = jan31.nextMonth;
        expect(feb.year, 2024);
        expect(feb.month, 2);
        expect(feb.day, 29);

        expect(jan31.startOfDay.hour, 0);
        expect(jan31.endOfDay.hour, 23);
        expect(
          DateTime.now().add(const Duration(seconds: 30)).timeAgo,
          'just now',
        );
      },
    );

    test('[TC-NET-0064] JsonParse safe coercion and malformed inputs', () {
      final map = <String, dynamic>{
        'i': '42',
        'd': '3.14',
        'b': 'true',
        'c1': '#FF112233',
        'c2': '#123',
        'dt': 'invalid',
      };

      expect(JsonParse.integer(map['i']), 42);
      expect(JsonParse.decimal(map['d']), closeTo(3.14, 0.001));
      expect(JsonParse.boolean(map['b']), isTrue);
      expect(JsonParse.color(map['c1']), const Color(0xFF112233));
      expect(JsonParse.color(map['c2']), const Color(0x00000123));
      expect(JsonParse.nullableDateTime(map['dt']), isNull);
      expect(jsonMap('not-a-map'), isEmpty);
    });

    test(
      '[TC-NET-0065] LikeNumExtension null fallbacks and non-finite clean',
      () {
        const num? nul = null;
        expect(nul.orZero, 0);
        expect(nul.intOrZero, 0);
        expect(nul.doubleOrZero, 0.0);
        expect(12.0.clean, '12');
        expect(12.5.clean, '12.5');
        expect(12.5.toCurrency(), r'$12.50');
        expect(() => double.nan.clean, throwsUnsupportedError);
        expect(() => double.infinity.clean, throwsUnsupportedError);
      },
    );

    test(
      '[TC-NET-0066] LikeStringExtension validation and casing edge cases',
      () {
        const String? nul = null;
        expect(nul.isNullOrEmpty, isTrue);
        expect(''.isNullOrEmpty, isTrue);
        expect('hello world'.titleCase, 'Hello World');
        expect('a@b.com'.isEmail, isTrue);
        expect('a@b.digital'.isEmail, isTrue);
        expect('https://example.com'.isUrl, isTrue);
        expect('not a url'.isUrl, isFalse);
      },
    );
  });
}
