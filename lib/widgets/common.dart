import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

const tabular = [FontFeature.tabularFigures()];

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Label langkah bernomor (1 → 2 → 3) agar alur timbang terasa terpandu.
class StepLabel extends StatelessWidget {
  final int step;
  final String title;
  final bool done;

  const StepLabel(this.step, this.title, {super.key, this.done = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              color: done ? status.success : cs.primary,
            ),
            child: done
                ? Icon(Icons.check_rounded, size: 16, color: cs.surface)
                : Text(
                    '$step',
                    style: TextStyle(
                      color: cs.onPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;
  final Color? valueColor;

  const InfoRow(
    this.label,
    this.value, {
    super.key,
    this.emphasize = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: (emphasize ? t.titleSmall : t.bodyMedium)?.copyWith(
                color: emphasize ? cs.onSurface : cs.onSurfaceVariant,
                fontWeight: emphasize ? FontWeight.w700 : null,
              ),
            ),
          ),
          Text(
            value,
            style: (emphasize ? t.titleLarge : t.bodyMedium)?.copyWith(
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(icon, size: 32, color: cs.primary),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class FisherAvatar extends StatelessWidget {
  final Fisher fisher;
  final double radius;

  const FisherAvatar(this.fisher, {super.key, this.radius = 22});

  // Pasangan warna gradasi; dipilih tetap per nelayan dari namanya.
  static const _palettes = [
    [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
    [Color(0xFF06B6D4), Color(0xFF0E7490)],
    [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
    [Color(0xFFF59E0B), Color(0xFFD97706)],
    [Color(0xFF10B981), Color(0xFF047857)],
    [Color(0xFFEC4899), Color(0xFFBE185D)],
  ];

  @override
  Widget build(BuildContext context) {
    final colors =
        _palettes[fisher.name.codeUnits.fold(0, (a, b) => a + b) %
            _palettes.length];
    return ExcludeSemantics(
      child: Container(
        width: radius * 2,
        height: radius * 2,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius * 0.7),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: Text(
          fisher.initials,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: radius * 0.68,
          ),
        ),
      ),
    );
  }
}

class CommodityIcon extends StatelessWidget {
  final Commodity commodity;
  final double size;

  const CommodityIcon(this.commodity, {super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isTeri = commodity.category == 'Teri';
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isTeri ? cs.tertiaryContainer : cs.secondaryContainer,
          borderRadius: BorderRadius.circular(size * 0.34),
        ),
        child: Icon(
          commodity.icon,
          size: size * 0.52,
          color: isTeri ? cs.onTertiaryContainer : cs.onSecondaryContainer,
        ),
      ),
    );
  }
}

/// Lencana kecil berwarna (status, tabungan, anomali).
class Pill extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  const Pill(
    this.label, {
    super.key,
    required this.background,
    required this.foreground,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kotak yang terlihat seperti field input tapi membuka numpad saat ditekan.
class ValueField extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool missing;

  const ValueField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.missing = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    return Semantics(
      button: true,
      label: '$label: $value. Ketuk untuk mengubah',
      excludeSemantics: true,
      child: Material(
        color: missing
            ? status.warningContainer
            : Theme.of(context).inputDecorationTheme.fillColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            color: missing
                                ? status.onWarningContainer
                                : cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: missing
                                ? status.onWarningContainer
                                : cs.onSurface,
                            fontFeatures: tabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.edit_rounded,
                    size: 18,
                    color: missing
                        ? status.onWarningContainer
                        : cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu utama bergradasi biru laut dengan ornamen lingkaran transparan.
class GradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const GradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    final status = context.status;
    Widget bubble(double size, double alpha) => IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: alpha),
        ),
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: status.heroGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: status.hero.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(right: -40, top: -50, child: bubble(170, 0.08)),
          Positioned(right: 50, bottom: -70, child: bubble(140, 0.06)),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Kotak transparan di atas [GradientCard] (efek kaca).
class GlassBox extends StatelessWidget {
  final Widget child;

  const GlassBox({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: child,
    );
  }
}

/// Tombol menu cepat bergaya e-wallet: ikon di kotak berwarna + label.
class QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: dark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  icon,
                  color: dark ? color.withValues(alpha: 0.95) : color,
                  size: 26,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
