import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../format.dart';
import '../models.dart';

/// Nota berbentuk gambar, digambar di atas template asli
/// (`assets/nota_template.jpg`, 1414 × 2000 px). Semua posisi di file ini
/// memakai koordinat piksel template tersebut.
const notaTemplateAsset = 'assets/nota_template.jpg';
const notaWidth = 1414.0;
const notaHeight = 2000.0;

const _rowsPerPage = 10;
const _rowTop = 695.0;
const _rowHeight = 94.5;
// Batas kolom: NO | Nama Barang | Berat | Harga Satuan | Total
const _cols = [60.0, 173.0, 707.0, 865.0, 1108.0, 1351.0];

String _money(num v) => formatRupiah(v).substring(3); // "1.239.000"

/// Satu baris tabel nota.
class NotaRow {
  final String no;
  final String name;
  final String weight;
  final String price;
  final String total;
  final bool isHeader; // baris nama barang (contoh: "1 | Teri nasi")

  const NotaRow({
    this.no = '',
    required this.name,
    this.weight = '',
    this.price = '',
    this.total = '',
    this.isHeader = false,
  });
}

/// Susun baris nota: setiap barang punya baris judul bernomor, diikuti
/// satu baris rincian per harga (daftar timbangan, total berat, harga, total).
List<NotaRow> buildNotaRows(InboundTx tx) {
  final groups = <String, List<InboundLine>>{};
  for (final l in tx.lines) {
    groups.putIfAbsent(l.commodity.id, () => []).add(l);
  }
  final rows = <NotaRow>[];
  var no = 1;
  for (final lines in groups.values) {
    rows.add(
      NotaRow(no: '${no++}', name: lines.first.commodity.name, isHeader: true),
    );
    for (final l in lines) {
      rows.add(
        NotaRow(
          name: '${l.weighings.map(formatNumber).join(' + ')}  (${l.count}x)',
          weight: formatNumber(l.kg),
          price: _money(l.price),
          total: _money(l.subtotal),
        ),
      );
    }
  }
  return rows;
}

/// Bagi baris ke beberapa halaman (10 baris per lembar). Baris judul
/// barang tidak dibiarkan sendirian di bawah halaman.
List<List<NotaRow>> paginateNota(List<NotaRow> rows) {
  final pages = <List<NotaRow>>[[]];
  for (var i = 0; i < rows.length; i++) {
    final page = pages.last;
    final orphanHeader = rows[i].isHeader && page.length == _rowsPerPage - 1;
    if (page.length == _rowsPerPage || orphanHeader) pages.add([]);
    pages.last.add(rows[i]);
  }
  return pages;
}

/// Satu lembar nota ukuran asli template (1414 × 2000).
class NotaSheet extends StatelessWidget {
  final InboundTx tx;
  final List<NotaRow> rows;
  final int page;
  final int pageCount;

  const NotaSheet({
    super.key,
    required this.tx,
    required this.rows,
    this.page = 1,
    this.pageCount = 1,
  });

  @override
  Widget build(BuildContext context) {
    // Font tulisan tangan (Kalam) agar terlihat seperti nota yang
    // ditulis manual.
    const ink = Color(0xFF231F20);
    TextStyle style(double size, {FontWeight weight = FontWeight.w700}) =>
        TextStyle(
          fontFamily: 'Kalam',
          fontSize: size * 1.15,
          fontWeight: weight,
          color: ink,
          height: 1.0,
        );

    Widget box(
      double left,
      double top,
      double right,
      double bottom,
      String text, {
      TextStyle? textStyle,
      Alignment align = Alignment.centerLeft,
      EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 14),
    }) {
      return Positioned(
        left: left,
        top: top,
        width: right - left,
        height: bottom - top,
        child: Padding(
          padding: padding,
          child: Align(
            alignment: align,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: align,
              child: Text(text, maxLines: 1, style: textStyle ?? style(40)),
            ),
          ),
        ),
      );
    }

    final last = page == pageCount;
    final header = style(30, weight: FontWeight.w400);

    return SizedBox(
      width: notaWidth,
      height: notaHeight,
      child: DefaultTextStyle(
        style: style(40),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(notaTemplateAsset, fit: BoxFit.fill),
            ),

            // Kepala nota: Hari/Tgl, Kepada Yth (nama), perahu, no. HP
            box(
              1056,
              92,
              1352,
              130,
              formatDateLong(tx.date),
              textStyle: header,
            ),
            box(1056, 152, 1352, 190, tx.fisher.name, textStyle: header),
            box(830, 212, 1348, 250, tx.fisher.boat, textStyle: header),
            box(
              830,
              272,
              1348,
              310,
              'HP/WA ${tx.fisher.phone}',
              textStyle: header,
            ),

            // Nomor nota
            box(
              285,
              450,
              900,
              510,
              pageCount > 1 ? '${tx.id}  (lembar $page/$pageCount)' : tx.id,
              textStyle: style(40),
              padding: EdgeInsets.zero,
            ),

            // Isi tabel
            for (var i = 0; i < rows.length; i++) ...[
              if (rows[i].no.isNotEmpty)
                box(
                  _cols[0],
                  _rowTop + i * _rowHeight,
                  _cols[1],
                  _rowTop + (i + 1) * _rowHeight,
                  rows[i].no,
                  align: Alignment.center,
                ),
              box(
                _cols[1],
                _rowTop + i * _rowHeight,
                _cols[2],
                _rowTop + (i + 1) * _rowHeight,
                rows[i].name,
                padding: EdgeInsets.only(
                  left: rows[i].isHeader ? 40 : 150,
                  right: 14,
                ),
                textStyle: style(rows[i].isHeader ? 42 : 40),
              ),
              for (final (c, text) in [
                (2, rows[i].weight),
                (3, rows[i].price),
                (4, rows[i].total),
              ])
                if (text.isNotEmpty)
                  box(
                    _cols[c],
                    _rowTop + i * _rowHeight,
                    _cols[c + 1],
                    _rowTop + (i + 1) * _rowHeight,
                    text,
                    align: Alignment.center,
                  ),
            ],

            // Jumlah (hanya di lembar terakhir)
            if (last) ...[
              box(
                1040,
                1655,
                1350,
                1746,
                _money(tx.total),
                textStyle: style(44),
                align: Alignment.center,
              ),
              if (tx.savingsDeposit > 0) ...[
                box(
                  1000,
                  1760,
                  1352,
                  1800,
                  'Masuk tabungan: ${_money(tx.savingsDeposit)}',
                  textStyle: style(26, weight: FontWeight.w600),
                  align: Alignment.centerRight,
                ),
                box(
                  1000,
                  1802,
                  1352,
                  1842,
                  'Tunai diterima: ${_money(tx.cash)}',
                  textStyle: style(26, weight: FontWeight.w700),
                  align: Alignment.centerRight,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Ubah lembar nota yang ada di layar menjadi file PNG ukuran asli.
Future<Uint8List> captureNota(GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
