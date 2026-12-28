import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robusta_mobile_admin/core/phone_format.dart';

/// `|` marks the caret.
TextEditingValue _at(String s) => TextEditingValue(
  text: s.replaceFirst('|', ''),
  selection: TextSelection.collapsed(offset: s.indexOf('|')),
);

String _edit(String was, String now) {
  final v = const PhoneInputFormatter().formatEditUpdate(_at(was), _at(now));
  return v.text.replaceRange(v.selection.end, v.selection.end, '|');
}

void main() {
  test('typing groups the digits after +998', () {
    var v = _at('+998 |');
    for (final d in '901234567'.split('')) {
      v = const PhoneInputFormatter().formatEditUpdate(
        v,
        TextEditingValue(
          text: v.text + d,
          selection: TextSelection.collapsed(offset: v.text.length + 1),
        ),
      );
    }
    expect(v.text, '+998 90 123 45 67');
    expect(v.selection.end, v.text.length);
  });

  test('edits', () {
    const full = '+998 90 123 45 67|';
    for (final (was, now, want) in [
      // The country code cannot be deleted, a tenth digit is not taken.
      ('+998 |', '+998|', '+998 |'),
      ('+998 90|', '|', '+998 |'),
      ('+99|8 90 123', '+9|8 90 123', '+998 |90 123'),
      (full, '+998 90 123 45 678|', full),
      // Backspace over a space steps past it, then takes the digit.
      ('+998 90 |123', '+998 90|123', '+998 90| 123'),
      ('+998 90| 123', '+998 9| 123', '+998 9|1 23'),
      // A digit in the middle keeps the caret after it.
      ('+998 90 1|34', '+998 90 12|34', '+998 90 12|3 4'),
      // An operator code of 99 is not taken for the country code.
      ('+998 99 8|', '+998 99 81|', '+998 99 81|'),
      ('+998 99 812 34 5|', '+998 99 812 34 56|', '+998 99 812 34 56|'),
      // Pasted or autofilled, however written.
      ('+998 |', '+998 +998901234567|', full),
      ('+998 |', '+998 998 90 123-45-67|', full),
      ('+998 |', '+998 901234567|', full),
      ('+998 |', '+998901234567|', full),
      ('+998 |', '998901234567|', full),
      ('+998 |', '00998901234567|', full),
      ('+998 91 000 00 00|', '+998 91 000 00 00901234567|', full),
      ('+998 |', '+998000000000|', '+998 00 000 00 00|'),
      ('+998 |', '000000000|', '+998 00 000 00 00|'),
      // Another country's number keeps its own shape.
      ('+998 |', '+7 999 123 45 67|', '+7 999 123 45 67|'),
      ('+7 9|', '|', '+998 |'),
    ]) {
      expect(_edit(was, now), want, reason: '$was -> $now');
    }
  });

  test('saved numbers', () {
    expect(formatPhone('998901234567'), '+998 90 123 45 67');
    expect(formatPhone('+998901234567'), '+998 90 123 45 67');
    expect(formatPhone('901234567'), '+998 90 123 45 67');
    expect(formatPhone('79991234567'), '+79991234567');
    expect(formatPhone(''), '');
    expect(phoneFieldText(null), '+998 ');
    expect(phoneFieldText('998901234567'), '+998 90 123 45 67');
  });

  test('an untouched field is empty, a half-typed number is not complete', () {
    expect(phoneValue('+998 '), '');
    expect(phoneValue('+998 90 1'), '+998 90 1');
    expect(isPhoneComplete('+998 '), isFalse);
    expect(isPhoneComplete('+998 90 123 45 6'), isFalse);
    expect(isPhoneComplete('+998 90 123 45 67'), isTrue);
    expect(isPhoneComplete('+7 999 123 45 67'), isTrue);
  });
}
