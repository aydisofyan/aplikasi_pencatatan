import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../theme.dart';

/// Pemilih hari kerja: ◀ tanggal ▶. Transaksi baru dicatat ke hari ini,
/// dan ringkasan (pembelian, margin) dihitung untuk hari ini.
class DayBar extends StatelessWidget {
  const DayBar({super.key});

  Future<void> _pick(BuildContext context, AppState app) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: app.workDay,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day + 30),
      helpText: 'Pilih hari pencatatan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null) app.setWorkDay(picked);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final today = app.isWorkDayToday;
    final label = relativeDay(app.workDay);
    final fg = today ? cs.onSurface : status.onWarningContainer;
    final muted = today ? cs.onSurfaceVariant : status.onWarningContainer;

    Widget arrow(IconData icon, String tip, int days) => IconButton(
      tooltip: tip,
      onPressed: () => app.shiftWorkDay(days),
      style: IconButton.styleFrom(
        backgroundColor: today
            ? cs.surfaceContainerHighest
            : Colors.white.withValues(alpha: 0.35),
        foregroundColor: fg,
      ),
      icon: Icon(icon),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: today ? cs.surface : status.warningContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: today ? cs.outlineVariant : status.warning,
          width: today ? 1 : 1.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              arrow(Icons.chevron_left_rounded, 'Hari sebelumnya', -1),
              Expanded(
                child: Semantics(
                  button: true,
                  label:
                      'Hari pencatatan: ${formatDateLong(app.workDay)}. '
                      'Ketuk untuk memilih tanggal.',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _pick(context, app),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.calendar_month_rounded,
                                size: 17,
                                color: today ? cs.primary : fg,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  label.contains(',')
                                      ? label
                                      : '$label · ${formatDateLong(app.workDay)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: fg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'Catatan baru masuk ke hari ini',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              arrow(Icons.chevron_right_rounded, 'Hari berikutnya', 1),
            ],
          ),
          if (!today)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 4, 0),
              child: Row(
                children: [
                  Icon(Icons.info_rounded, size: 16, color: status.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Bukan hari ini — nota baru bertanggal '
                      '${formatDate(app.workDay)}.',
                      style: TextStyle(fontSize: 12, color: fg),
                    ),
                  ),
                  TextButton(
                    onPressed: () => app.setWorkDay(DateTime.now()),
                    style: TextButton.styleFrom(foregroundColor: fg),
                    child: const Text('Ke hari ini'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
