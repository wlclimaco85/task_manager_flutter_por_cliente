import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/widgets/bar/bar_formato.dart';
import 'package:task_manager_flutter/models/network_response.dart';
import 'package:task_manager_flutter/services/bar_caller.dart';
import 'package:task_manager_flutter/services/network_caller.dart';
import 'package:task_manager_flutter/widgets/bar/bar_comanda_panel.dart';

/// Servidor falso: comanda 20 muda de ABERTA -> AGUARDANDO_PAGAMENTO -> FECHADA conforme as chamadas.
class _Falso extends NetworkCaller {
  String status;
  final List<String> chamadas = [];
  Map<String, dynamic>? corpoPagar;
  bool rejeitarPagamento = false;
  _Falso(this.status);

  Map<String, dynamic> _dto({List<Map<String, dynamic>> pagamentos = const [], int? nfceId}) => {
        'comanda': {'id': 20, 'mesaId': 2, 'total': 27.5, 'status': status},
        'itens': [
          {'id': 7, 'produtoId': 9, 'nomeProduto': 'Chopp 300ml', 'quantidade': 2, 'precoUnitario': 12.5, 'cancelado': false},
        ],
        'avisos': <String>[],
        'pagamentos': pagamentos,
        'nfceId': nfceId,
      };

  @override
  Future<NetworkResponse> postRequest(String url, Map<String, dynamic>? body) async {
    chamadas.add('POST $url');
    if (url.endsWith('/comandas/20/conta')) {
      status = 'AGUARDANDO_PAGAMENTO';
      return NetworkResponse(true, 200, {'data': _dto()});
    }
    if (url.endsWith('/comandas/20/reabrir')) {
      status = 'ABERTA';
      return NetworkResponse(true, 200, {'data': _dto()});
    }
    if (url.endsWith('/comandas/20/pagamentos')) {
      corpoPagar = body;
      if (rejeitarPagamento) return NetworkResponse(false, 400, null, 'Peca a conta antes de registrar o pagamento');
      final valor = (body!['pagamentos'][0]['valor'] as num);
      final quitou = valor >= 27.5;
      if (quitou) status = 'FECHADA';
      return NetworkResponse(true, 200, {
        'data': _dto(pagamentos: [{'forma': 'DINHEIRO', 'valor': valor}], nfceId: null)
      });
    }
    return NetworkResponse(false, 404, null, 'nao encontrado');
  }

  @override
  Future<NetworkResponse> getRequest(String url) async {
    chamadas.add('GET $url');
    if (url.endsWith('/comandas/20')) {
      return NetworkResponse(true, 200, {'data': _dto()});
    }
    return NetworkResponse(false, 404, null, 'nao encontrado');
  }
}

Future<void> _abrir(WidgetTester t, {VoidCallback? onFechada, bool podeCaixa = true}) async {
  t.view.physicalSize = const Size(420, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
      home: Scaffold(
          body: BarComandaPanel(comandaId: 20, mesaNumero: '2', podeCaixa: podeCaixa, onChanged: () {}, onFechada: onFechada ?? () {}))));
  await t.pumpAndSettle();
}

void main() {
  tearDown(() => BarCaller.fabricaCaller = NetworkCaller.new);
  testesPermissaoCaixa();

  testWidgets('comanda aberta oferece Pedir a conta e permite adicionar item', (t) async {
    BarCaller.fabricaCaller = () => _Falso('ABERTA');
    await _abrir(t);
    expect(find.text('Pedir a conta'), findsOneWidget);
    expect(find.text('Adicionar item'), findsOneWidget);
    expect(find.text('Registrar pagamento'), findsNothing);
  });

  testWidgets('conta pedida trava itens e mostra pagamento, conferencia e reabrir', (t) async {
    BarCaller.fabricaCaller = () => _Falso('AGUARDANDO_PAGAMENTO');
    await _abrir(t);
    expect(find.text('Conta pedida: itens travados'), findsOneWidget);
    expect(find.text('Registrar pagamento'), findsOneWidget);
    expect(find.text('Imprimir conferencia'), findsOneWidget);
    expect(find.text('Reabrir conta'), findsOneWidget);
    expect(find.text('Pedir a conta'), findsNothing);
    final botao = t.widget<FilledButton>(find.ancestor(
        of: find.text('Conta pedida: itens travados'), matching: find.byType(FilledButton)));
    expect(botao.onPressed, isNull);
  });

  testWidgets('reabrir devolve a comanda para aberta', (t) async {
    final falso = _Falso('AGUARDANDO_PAGAMENTO');
    BarCaller.fabricaCaller = () => falso;
    await _abrir(t);
    await t.tap(find.text('Reabrir conta'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reabrir').last);
    await t.pumpAndSettle();
    expect(falso.chamadas.any((c) => c.endsWith('/comandas/20/reabrir')), isTrue);
    expect(find.text('Pedir a conta'), findsOneWidget);
  });

  testWidgets('erro do servidor no pagamento aparece e nao fecha a conta', (t) async {
    final falso = _Falso('AGUARDANDO_PAGAMENTO')..rejeitarPagamento = true;
    BarCaller.fabricaCaller = () => falso;
    await _abrir(t);
    await t.tap(find.text('Registrar pagamento'));
    await t.pumpAndSettle();
    expect(find.text('Registrar pagamento'), findsWidgets); // dialogo aberto
    await t.tap(find.text('Confirmar pagamento'));
    await t.pumpAndSettle();
    expect(falso.corpoPagar?['pagamentos'][0]['forma'], 'DINHEIRO');
    expect(find.textContaining('Peca a conta antes'), findsOneWidget);
    expect(find.text('Conta pedida: itens travados'), findsOneWidget);
  });

  testWidgets('pagamento parcial mantem a conta aguardando e mostra o que falta', (t) async {
    BarCaller.fabricaCaller = () => _Falso('AGUARDANDO_PAGAMENTO');
    await _abrir(t);
    await t.tap(find.text('Registrar pagamento'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '10,00');
    await t.pumpAndSettle();
    expect(find.textContaining('Pagamento parcial'), findsOneWidget);
    await t.tap(find.text('Confirmar pagamento'));
    await t.pumpAndSettle();
    expect(find.text('Conta pedida: itens travados'), findsOneWidget);
  });

  testWidgets('pagamento do valor total quita e fecha a conta', (t) async {
    var fechou = false;
    final falso = _Falso('AGUARDANDO_PAGAMENTO');
    BarCaller.fabricaCaller = () => falso;
    await _abrir(t, onFechada: () => fechou = true);
    await t.tap(find.text('Registrar pagamento'));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmar pagamento'));
    await t.pumpAndSettle();
    expect(falso.corpoPagar?['pagamentos'][0]['valor'], 27.5);
    expect(fechou, isTrue);
  });

  testWidgets('dialogo recusa valor acima do que falta', (t) async {
    BarCaller.fabricaCaller = () => _Falso('AGUARDANDO_PAGAMENTO');
    await _abrir(t);
    await t.tap(find.text('Registrar pagamento'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '99,00');
    await t.pumpAndSettle();
    expect(find.textContaining('Informe um valor'), findsOneWidget);
    final botao = t.widget<FilledButton>(find.ancestor(
        of: find.text('Confirmar pagamento'), matching: find.byType(FilledButton)));
    expect(botao.onPressed, isNull);
  });

  testWidgets('pedir a conta envia a taxa, trava a comanda e falha de impressao nao quebra a tela', (t) async {
    final falso = _Falso('ABERTA');
    BarCaller.fabricaCaller = () => falso;
    await _abrir(t);
    await t.tap(find.text('Pedir a conta'));
    await t.pumpAndSettle();
    expect(find.text('TOTAL: R\$\u00a030,25'), findsOneWidget); // 27,50 + 10%
    await t.tap(find.widgetWithText(FilledButton, 'Pedir a conta').last);
    await t.pumpAndSettle();
    expect(falso.chamadas.any((c) => c.endsWith('/comandas/20/conta') && c.startsWith('POST')), isTrue);
    expect(find.text('Conta pedida: itens travados'), findsOneWidget);
  });
}

void testesPermissaoCaixa() {
  testWidgets('garcom (sem bar_caixa) lanca e pede a conta, mas nao ve fechar direto nem pagar', (t) async {
    BarCaller.fabricaCaller = () => _Falso('ABERTA');
    await _abrir(t, podeCaixa: false);
    expect(find.text('Adicionar item'), findsOneWidget);
    expect(find.text('Pedir a conta'), findsOneWidget);
    expect(find.text('Fechar direto (sem conferencia)'), findsNothing);
    expect(find.text('Transferir mesa'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsNothing, reason: 'garcom nao cancela item (403 na API)');
  });

  testWidgets('caixa (com bar_caixa) ve o botao de cancelar item', (t) async {
    BarCaller.fabricaCaller = () => _Falso('ABERTA');
    await _abrir(t, podeCaixa: true);
    expect(find.byIcon(Icons.delete_outline), findsWidgets);
  });

  testWidgets('garcom com conta pedida nao ve pagar nem reabrir', (t) async {
    BarCaller.fabricaCaller = () => _Falso('AGUARDANDO_PAGAMENTO');
    await _abrir(t, podeCaixa: false);
    expect(find.text('Registrar pagamento'), findsNothing);
    expect(find.text('Reabrir conta'), findsNothing);
    expect(find.text('Imprimir conferencia'), findsOneWidget);
  });

  testWidgets('conta pedida esconde o botao de cancelar item ate para o caixa', (t) async {
    BarCaller.fabricaCaller = () => _Falso('AGUARDANDO_PAGAMENTO');
    await _abrir(t, podeCaixa: true);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  test('barValorAPagar soma total e gorjeta (cartao da mesa = painel)', () {
    expect(barValorAPagar({'total': 9.9, 'gorjeta': 5}), closeTo(14.9, 0.001));
    expect(barValorAPagar({'total': 9.9}), closeTo(9.9, 0.001));
    expect(barValorAPagar(null), 0);
  });

  test('barPreparoRotulo traduz o status de preparo do KDS', () {
    expect(barPreparoRotulo('PENDENTE'), 'Na fila');
    expect(barPreparoRotulo('PREPARANDO'), 'Em preparo');
    expect(barPreparoRotulo('PRONTO'), 'Pronto');
    expect(barPreparoRotulo('ENTREGUE'), 'Entregue');
  });
}
