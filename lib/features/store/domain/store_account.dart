/// Nomor HP sebagai kunci login toko: hanya angka, awalan 62 / +62 menjadi 0.
/// Mengembalikan string kosong bila bukan nomor HP yang masuk akal (8–15 digit).
String normalizePhone(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('62')) digits = '0${digits.substring(2)}';
  if (digits.startsWith('8')) digits = '0$digits';
  if (digits.length < 9 || digits.length > 15 || !digits.startsWith('0')) return '';
  return digits;
}
