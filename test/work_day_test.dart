import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/format.dart';
import 'package:pos_pengepul/models.dart';

void main() {
  InboundLine teri(AppState app, double kg) => InboundLine(
    commodity: app.commodities.firstWhere((c) => c.id == 'trN'),
    weighings: [kg],
    price: 20000,
  );

  test('nota masuk ke hari kerja yang dipilih, bukan selalu hari ini', () {
    final app = AppState();
    final today = dateOnly(DateTime.now());
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final todayPurchase = app.dayPurchase;
    final budi = app.fishers.first;

    // Pindah ke hari berikutnya: ringkasan mulai dari nol.
    app.shiftWorkDay(1);
    expect(app.workDay, tomorrow);
    expect(app.isWorkDayToday, isFalse);
    expect(app.dayPurchase, 0);

    final tx = app.addInbound(
      fisher: budi,
      lines: [teri(app, 10)],
      savingsDeposit: 20000,
    );
    expect(isSameDay(tx.date, tomorrow), isTrue);
    expect(app.dayPurchase, 200000);
    expect(isSameDay(app.ledger.first.date, tomorrow), isTrue);

    // Kembali ke hari ini: catatan hari ini tidak berubah.
    app.setWorkDay(today);
    expect(app.dayPurchase, todayPurchase);
    expect(app.purchaseOn(tomorrow), 200000);
  });

  test('catatan susulan untuk kemarin tetap urut per tanggal', () {
    final app = AppState();
    final yesterday = dateOnly(DateTime.now())
        .subtract(const Duration(days: 1));
    final before = app.purchaseOn(yesterday);

    app.setWorkDay(yesterday);
    final tx = app.addInbound(
      fisher: app.fishers.first,
      lines: [teri(app, 5)],
      savingsDeposit: 0,
    );

    expect(app.purchaseOn(yesterday), before + 100000);
    // Daftar tetap urut dari terbaru: nota kemarin tidak naik ke atas
    // melewati nota hari ini.
    final dates = app.inbounds.map((t) => t.date).toList();
    for (var i = 1; i < dates.length; i++) {
      expect(dates[i - 1].isBefore(dates[i]), isFalse);
    }
    expect(app.inbounds.first.id, isNot(tx.id));
  });
}
