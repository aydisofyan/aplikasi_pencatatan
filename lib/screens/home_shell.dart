import 'package:flutter/material.dart';

import 'beranda_screen.dart';
import 'kirim_screen.dart';
import 'nelayan_screen.dart';
import 'riwayat_screen.dart';
import 'timbang_screen.dart';

/// Navigasi bawah 5 menu (batas maksimal yang disarankan) — dangkal,
/// sehingga Timbang (inbound) & Kirim (outbound) selalu 1 ketukan.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack menjaga nota yang sedang diisi tidak hilang saat pindah tab.
      body: IndexedStack(
        index: _index,
        children: [
          BerandaScreen(onNavigate: _go),
          TimbangScreen(onDone: () => _go(0)),
          KirimScreen(onDone: () => _go(0)),
          const NelayanScreen(),
          const RiwayatScreen(),
        ],
      ),
      // Bilah navigasi bawah bersudut membulat dengan bayangan halus.
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _go,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.scale_outlined),
                selectedIcon: Icon(Icons.scale_rounded),
                label: 'Timbang',
              ),
              NavigationDestination(
                icon: Icon(Icons.local_shipping_outlined),
                selectedIcon: Icon(Icons.local_shipping_rounded),
                label: 'Kirim',
              ),
              NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups_rounded),
                label: 'Nelayan',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Riwayat',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
