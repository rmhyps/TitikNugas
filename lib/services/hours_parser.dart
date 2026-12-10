class OpenStatus {
  const OpenStatus({required this.isOpen, required this.label});

  final bool isOpen;
  final String label;
}

/// Mem-parsing string jam operasional (mis. "09.00–22.00", "08:00-18:00 (Senin–Jumat)", "24 jam")
/// untuk menentukan apakah tempat sedang buka saat [now].
OpenStatus? parseOpenStatus(String rawHours, {DateTime? now}) {
  final text = rawHours.trim();
  if (text.isEmpty) return null;

  final lower = text.toLowerCase();
  if (lower.contains('24 jam') || lower.contains('24/7')) {
    return const OpenStatus(isOpen: true, label: 'Buka 24 jam');
  }

  final current = now ?? DateTime.now();

  final allowedDays = _parseAllowedWeekdays(lower);
  if (allowedDays != null && !allowedDays.contains(current.weekday)) {
    return const OpenStatus(isOpen: false, label: 'Tutup hari ini');
  }

  final timeRange = RegExp(
    r'(\d{1,2})[.:](\d{2})\s*(?:[-–—]|s\.?d\.?|sampai|hingga)\s*(\d{1,2})[.:](\d{2})',
  ).firstMatch(lower);
  if (timeRange == null) return null;

  final openHour = int.tryParse(timeRange.group(1)!);
  final openMin = int.tryParse(timeRange.group(2)!);
  final closeHour = int.tryParse(timeRange.group(3)!);
  final closeMin = int.tryParse(timeRange.group(4)!);
  if (openHour == null ||
      openMin == null ||
      closeHour == null ||
      closeMin == null) {
    return null;
  }
  if (openHour > 23 || openMin > 59 || closeHour > 24 || closeMin > 59) {
    return null;
  }

  final openTotal = openHour * 60 + openMin;
  final closeTotal = (closeHour == 24 ? 24 * 60 : closeHour * 60) + closeMin;
  final nowTotal = current.hour * 60 + current.minute;

  final bool isOpen;
  if (openTotal == closeTotal) {
    return const OpenStatus(isOpen: true, label: 'Buka 24 jam');
  } else if (closeTotal > openTotal) {
    isOpen = nowTotal >= openTotal && nowTotal < closeTotal;
  } else {
    // Operasional melewati tengah malam (mis. 16.00–02.00).
    isOpen = nowTotal >= openTotal || nowTotal < closeTotal;
  }

  final closeFormatted =
      '${closeHour.toString().padLeft(2, '0')}:${closeMin.toString().padLeft(2, '0')}';
  if (isOpen) {
    return OpenStatus(isOpen: true, label: 'Buka s.d $closeFormatted');
  }
  return const OpenStatus(isOpen: false, label: 'Tutup');
}

const _weekdayMap = <String, int>{
  'senin': DateTime.monday,
  'selasa': DateTime.tuesday,
  'rabu': DateTime.wednesday,
  'kamis': DateTime.thursday,
  'jumat': DateTime.friday,
  "jum'at": DateTime.friday,
  'sabtu': DateTime.saturday,
  'minggu': DateTime.sunday,
  'ahad': DateTime.sunday,
};

Set<int>? _parseAllowedWeekdays(String lower) {
  if (lower.contains('setiap hari') || lower.contains('tiap hari')) {
    return {1, 2, 3, 4, 5, 6, 7};
  }
  final dayPattern = _weekdayMap.keys.join('|');
  final rangeMatch = RegExp(
    '($dayPattern)\\s*(?:[-–—]|s\\.?d\\.?|sampai)\\s*($dayPattern)',
  ).firstMatch(lower);
  if (rangeMatch == null) return null;

  final start = _weekdayMap[rangeMatch.group(1)!];
  final end = _weekdayMap[rangeMatch.group(2)!];
  if (start == null || end == null) return null;

  final result = <int>{};
  var day = start;
  while (true) {
    result.add(day);
    if (day == end) break;
    day = day == 7 ? 1 : day + 1;
  }
  return result;
}
