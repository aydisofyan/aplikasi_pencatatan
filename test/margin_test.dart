import 'package:flutter_test/flutter_test.dart';

import 'package:pos_pengepul/app_state.dart';

void main() {
  test('Margin harian = uang pabrik − uang dibayar ke nelayan hari itu', () {
    final app = AppState();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));

    expect(
      app.marginOn(yesterday),
      app.revenueOn(yesterday) - app.purchaseOn(yesterday),
    );
    // Sebelum ada pengiriman hari ini, margin = − pembelian hari ini.
    expect(app.dayMargin, -app.dayPurchase);
  });

  test('Berat tidak wajar terdeteksi kritis dengan usulan koreksi', () {
    final app = AppState();
    final r = app.checkWeight(app.commodities.first, 85);
    expect(r.suggestion, 8.5);
  });
}
