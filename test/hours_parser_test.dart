import 'package:flutter_test/flutter_test.dart';
import 'package:titik_nugas/services/hours_parser.dart';

void main() {
  group('parseOpenStatus', () {
    test('mendeteksi buka dan tutup pada rentang jam normal', () {
      final siang = DateTime(2026, 12, 7, 14, 0); // Senin 14:00
      final malam = DateTime(2026, 12, 7, 23, 0); // Senin 23:00

      final open = parseOpenStatus('09.00–22.00', now: siang);
      expect(open?.isOpen, isTrue);
      expect(open?.label, 'Buka s.d 22:00');

      final closed = parseOpenStatus('09.00–22.00', now: malam);
      expect(closed?.isOpen, isFalse);
      expect(closed?.label, 'Tutup');
    });

    test('mendeteksi jam operasional lewat tengah malam', () {
      final diniHari = DateTime(2026, 12, 7, 1, 0);
      final pagi = DateTime(2026, 12, 7, 9, 0);

      expect(parseOpenStatus('16:00 - 02:00', now: diniHari)?.isOpen, isTrue);
      expect(parseOpenStatus('16:00 - 02:00', now: pagi)?.isOpen, isFalse);
    });

    test('mendeteksi rentang hari Senin–Jumat', () {
      final sabtu = DateTime(2026, 12, 12, 10, 0); // Sabtu
      final rabu = DateTime(2026, 12, 9, 10, 0); // Rabu

      final closedWeekend = parseOpenStatus(
        '08.00–18.00 (Senin–Jumat)',
        now: sabtu,
      );
      expect(closedWeekend?.isOpen, isFalse);
      expect(closedWeekend?.label, 'Tutup hari ini');

      final openWeekday = parseOpenStatus(
        '08.00–18.00 (Senin–Jumat)',
        now: rabu,
      );
      expect(openWeekday?.isOpen, isTrue);
    });

    test('mendeteksi 24 jam dan mengembalikan null bila tidak valid', () {
      expect(parseOpenStatus('24 jam')?.isOpen, isTrue);
      expect(parseOpenStatus(''), isNull);
      expect(parseOpenStatus('Tergantung cuaca'), isNull);
    });
  });
}
