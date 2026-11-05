/// Helper format angka & tanggal gaya Indonesia (tanpa dependensi intl).
library;

String _group(String digits) {
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return buf.toString();
}

String formatRupiah(num amount) {
  final negative = amount < 0;
  return '${negative ? '-' : ''}Rp ${_group(amount.abs().round().toString())}';
}

/// Versi ringkas untuk kartu statistik: Rp 1,2 jt / Rp 450 rb.
String formatRupiahShort(num amount) {
  final v = amount.abs();
  final sign = amount < 0 ? '-' : '';
  if (v >= 1000000000) {
    return '${sign}Rp ${(v / 1000000000).toStringAsFixed(2).replaceAll('.', ',')} M';
  }
  if (v >= 1000000) {
    return '${sign}Rp ${(v / 1000000).toStringAsFixed(1).replaceAll('.', ',')} jt';
  }
  if (v >= 1000) return '${sign}Rp ${(v / 1000).round()} rb';
  return formatRupiah(amount);
}

String formatNumber(double value) {
  // Bulatkan ke 2 desimal dulu agar sisa floating point (26,799999…)
  // tidak tampil, lalu buang nol di belakang koma.
  final fixed = value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  final parts = fixed.split('.');
  final whole = _group(parts[0].replaceFirst('-', ''));
  final sign = parts[0].startsWith('-') ? '-' : '';
  return parts.length == 1 ? '$sign$whole' : '$sign$whole,${parts[1]}';
}

String formatKg(double kg) => '${formatNumber(kg)} kg';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String formatDateLong(DateTime d) =>
    '${_days[d.weekday - 1]}, ${formatDate(d)}';

String formatDateTime(DateTime d) => '${formatDate(d)} ${formatTime(d)} WIB';

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Hari ini", "Kemarin", "Besok", atau tanggal lengkap.
String relativeDay(DateTime d) {
  final now = DateTime.now();
  if (isSameDay(d, now)) return 'Hari ini';
  if (isSameDay(d, now.subtract(const Duration(days: 1)))) return 'Kemarin';
  if (isSameDay(d, now.add(const Duration(days: 1)))) return 'Besok';
  return formatDateLong(d);
}

/// Untuk kalimat: "hari ini", "kemarin", "besok", atau "tgl 3 Nov 2026".
String dayPhrase(DateTime d) {
  final r = relativeDay(d);
  return r.contains(',') ? 'tgl ${formatDate(d)}' : r.toLowerCase();
}

/// Tanggal tanpa jam.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String greeting(DateTime now) {
  final h = now.hour;
  if (h < 11) return 'Selamat pagi';
  if (h < 15) return 'Selamat siang';
  if (h < 18) return 'Selamat sore';
  return 'Selamat malam';
}
