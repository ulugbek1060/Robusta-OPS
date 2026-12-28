import 'package:flutter/services.dart';

/// Uzbek phone numbers, shown and typed as `+998 90 123 45 67`.
///
/// A phone field starts as [phoneFieldText] with a [PhoneInputFormatter], and
/// is read back with [phoneValue]. Numbers from other countries, already saved
/// or pasted with their `+`, are kept as they are.
/// Same file in the customer app, same rules on the website (client/src/lib/phone.ts).
const _country = '+998';
const _prefix = '$_country ';

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// The 9 local digits when [raw] is a whole Uzbek number, however written.
String? _wholeLocal(String raw) {
  var d = _digits(raw);
  if (d.length == 14 && d.startsWith('00')) d = d.substring(2);
  if (d.length == 12 && d.startsWith('998')) return d.substring(3);
  if (d.length == 9 && !raw.trimLeft().startsWith('+')) return d;
  return null;
}

String _group(String local) {
  final b = StringBuffer(_prefix);
  for (var i = 0; i < local.length; i++) {
    if (i == 2 || i == 5 || i == 7) b.write(' ');
    b.write(local[i]);
  }
  return b.toString();
}

/// A saved number for reading: `998901234567` → `+998 90 123 45 67`.
String formatPhone(String raw) {
  final local = _wholeLocal(raw);
  if (local != null) return _group(local);
  // The server keeps digits only; a foreign number gets its + back.
  return RegExp(r'^\d{10,15}$').hasMatch(raw) ? '+$raw' : raw;
}

/// What a phone field shows for a saved number: `+998 ` when there is none.
String phoneFieldText(String? raw) =>
    raw == null || raw.trim().isEmpty ? _prefix : formatPhone(raw);

/// What was typed, or '' while the field holds nothing but the country code.
String phoneValue(String text) {
  final t = text.trim();
  return t == _country || _digits(t).isEmpty ? '' : t;
}

/// All 9 digits after +998, or a plausible number from another country.
bool isPhoneComplete(String text) {
  final n = _digits(text).length;
  return text.trimLeft().startsWith(_country) ? n == 12 : n >= 7 && n <= 15;
}

/// Keeps `+998 ` in place and groups the digits as they are typed or pasted.
class PhoneInputFormatter extends TextInputFormatter {
  const PhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) {
    final was = old.text, raw = next.text;

    // What this edit put in, between the parts it left alone.
    var p = 0;
    while (p < was.length && p < raw.length && was[p] == raw[p]) {
      p++;
    }
    var s = 0;
    while (s < was.length - p &&
        s < raw.length - p &&
        was[was.length - 1 - s] == raw[raw.length - 1 - s]) {
      s++;
    }
    final put = raw.substring(p, raw.length - s);

    // A whole number pasted or autofilled replaces whatever was there.
    final whole = _wholeLocal(put);
    if (whole != null) return _uzbek(whole, whole.length);

    final caret = next.selection.isValid
        ? next.selection.extentOffset
        : raw.length;
    if (raw.startsWith(_country)) {
      final local = _digits(raw.substring(_country.length));
      if (local.length > 9 && _digits(was).length >= 12) return old;
      return _uzbek(local, _digits(raw.substring(0, caret)).length - 3);
    }
    if (was.startsWith(_country)) {
      if (raw.startsWith('+') && _digits(put).length >= 2) {
        return _foreign(next);
      }
      // The edit ran into the country code: put the code back.
      final from = was.length - s;
      final kept = was.substring(from < _prefix.length ? _prefix.length : from);
      final typed = _digits(put);
      if (typed.length + _digits(kept).length > 9) return old;
      return _uzbek(typed + _digits(kept), typed.length);
    }
    if (!raw.startsWith('+') && _digits(raw).length <= 9) {
      return _uzbek(_digits(raw), _digits(raw.substring(0, caret)).length);
    }
    return _digits(raw).length > 15 ? old : _foreign(next);
  }

  static TextEditingValue _foreign(TextEditingValue v) =>
      FilteringTextInputFormatter.allow(
        RegExp(r'[0-9+\s()-]'),
      ).formatEditUpdate(v, v);

  /// The caret goes right after the [before]th local digit.
  static TextEditingValue _uzbek(String digits, int before) {
    final local = digits.length > 9 ? digits.substring(0, 9) : digits;
    final n = before.clamp(0, local.length);
    return TextEditingValue(
      text: _group(local),
      selection: TextSelection.collapsed(
        offset: _group(local.substring(0, n)).length,
      ),
    );
  }
}
