import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/auth_screens/login_landing_sections.dart';

void main() {
  const palette = LoginLandingPalette(
    fundo: Color(0xFF123456),
    fundoAlt: Color(0xFF0A1B2C),
    destaque: Color(0xFFAA0000),
  );

  Future<void> monta(WidgetTester t, double largura, VoidCallback onP) async {
    t.view.physicalSize = Size(largura, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final compact = largura < 1000;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            LoginHero(
              palette: palette,
              compact: compact,
              eyebrow: 'Marca',
              titulo: 'Titulo do hero',
              subtitulo: 'Subtitulo',
              rotuloPrimaria: 'Primaria',
              onPrimaria: onP,
              rotuloSecundaria: 'Secundaria',
              onSecundaria: () {},
              painelItens: const [LoginPainelItem(Icons.chat, 'Chat')],
            ),
            LoginNumerosFaixa(
                palette: palette,
                compact: compact,
                itens: const [LoginNumero('7', 'modulos'), LoginNumero('3', 'plataformas')]),
            LoginPorQueEscolher(
                palette: palette,
                compact: compact,
                titulo: 'Por que',
                argumentos: const [LoginArgumento(Icons.bolt, 'A', 'desc A')]),
            LoginChamadaFinal(
                palette: palette,
                compact: compact,
                titulo: 'Comece',
                subtitulo: 'sub',
                rotuloPrimaria: 'Go',
                onPrimaria: () {},
                onEntrar: () {}),
          ]),
        ),
      ),
    ));
  }

  for (final w in [360.0, 768.0, 1366.0]) {
    testWidgets('renderiza sem excecao em $w px e dispara CTA', (t) async {
      var clicou = false;
      await monta(t, w, () => clicou = true);
      expect(t.takeException(), isNull);
      expect(find.text('Titulo do hero'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      await t.tap(find.byKey(const Key('login_hero_primaria')));
      expect(clicou, isTrue);
    });
  }
}
