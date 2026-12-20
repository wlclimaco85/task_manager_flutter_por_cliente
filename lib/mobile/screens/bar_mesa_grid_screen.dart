import 'package:flutter/material.dart';
import '../../customization/dynamic_grid_dynamic_screen.dart';

/// Mesas do modulo Bar e Restaurante (grid dinamica via tela 'bar_mesa').
class MobileBarMesaGridScreen extends StatelessWidget {
  final bool Function(String)? hasPermission;

  const MobileBarMesaGridScreen({super.key, this.hasPermission});

  @override
  Widget build(BuildContext context) {
    return DynamicGridDynamicScreen(
      telaNome: 'bar_mesa',
      hasPermission: hasPermission ?? ((_) => true),
      showAppBar: true,
      useUserBannerAppBar: true,
    );
  }
}
