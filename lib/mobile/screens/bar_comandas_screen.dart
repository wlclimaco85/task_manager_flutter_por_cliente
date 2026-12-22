import 'package:flutter/material.dart';
import '../../widgets/bar/bar_mesas_view.dart';

/// Mapa de mesas e comanda (modulo Bar e Restaurante) em tela cheia no mobile.
class MobileBarComandasScreen extends StatelessWidget {
  final bool Function(String)? hasPermission;

  const MobileBarComandasScreen({super.key, this.hasPermission});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Comandas')),
        body: SafeArea(child: BarMesasView(hasPermission: hasPermission)),
      );
}
