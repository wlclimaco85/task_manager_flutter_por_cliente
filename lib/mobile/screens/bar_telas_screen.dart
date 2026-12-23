import 'package:flutter/material.dart';
import '../../customization/dynamic_grid_dynamic_screen.dart';
import '../../widgets/bar/bar_cardapio_view.dart';
import '../../widgets/bar/bar_kds_view.dart';
import '../../widgets/bar/bar_mesas_view.dart';

/// Telas do Bar em tela cheia no mobile: Caixa, Cozinha (KDS), Pracas e Cardapio QR.
class MobileBarCaixaScreen extends StatelessWidget {
  final bool Function(String)? hasPermission;
  const MobileBarCaixaScreen({super.key, this.hasPermission});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Caixa')),
        body: SafeArea(child: BarMesasView(hasPermission: hasPermission, modoCaixa: true)),
      );
}

class MobileBarKdsScreen extends StatelessWidget {
  final bool Function(String)? hasPermission;
  const MobileBarKdsScreen({super.key, this.hasPermission});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cozinha (KDS)')),
        body: SafeArea(child: BarKdsView(hasPermission: hasPermission)),
      );
}

class MobileBarPracasScreen extends StatelessWidget {
  final bool Function(String)? hasPermission;
  const MobileBarPracasScreen({super.key, this.hasPermission});

  @override
  Widget build(BuildContext context) => DynamicGridDynamicScreen(
        telaNome: 'bar_praca',
        hasPermission: hasPermission ?? ((_) => true),
        showAppBar: true,
        useUserBannerAppBar: true,
      );
}

class MobileBarCardapioScreen extends StatelessWidget {
  final bool Function(String)? hasPermission;
  const MobileBarCardapioScreen({super.key, this.hasPermission});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cardapio QR')),
        body: SafeArea(child: BarCardapioView(hasPermission: hasPermission)),
      );
}
