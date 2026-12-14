import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/auth_screens/login_videos_strip.dart';
import 'package:task_manager_flutter/utils/api_links.dart';

void main() {
  testWidgets('faixa de videos mostra os 4 videos', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SizedBox(width: 900, child: LoginVideosStrip()))));
    expect(find.text('Veja o sistema em ação'), findsOneWidget);
    for (final t in ['Tour pelo sistema', 'Emitir NF-e de saída', 'Importar XML de NF-e', 'Régua de cobrança']) {
      expect(find.text(t), findsOneWidget);
    }
  });

  testWidgets('com width conhecida nao quebra dentro de IntrinsicHeight (vitrine desktop)',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: IntrinsicHeight(
                    child: Row(children: [
      Expanded(child: LoginVideosStrip(width: 600)),
    ]))))));
    expect(tester.takeException(), isNull);
    expect(find.text('Régua de cobrança'), findsOneWidget);
  });

  test('videoUrl aponta para /videos/<arquivo>.mp4', () {
    expect(ApiLinks.videoUrl('nfe_saida'), endsWith('/videos/nfe_saida.mp4'));
  });
}
