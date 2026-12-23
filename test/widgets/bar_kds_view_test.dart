import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/models/network_response.dart';
import 'package:task_manager_flutter/services/bar_caller.dart';
import 'package:task_manager_flutter/services/network_caller.dart';
import 'package:task_manager_flutter/widgets/bar/bar_comanda_extras.dart';
import 'package:task_manager_flutter/widgets/bar/bar_kds_view.dart';

class _Kds extends NetworkCaller {
  String status = 'PENDENTE';
  Map<String, dynamic>? corpo;

  @override
  Future<NetworkResponse> getRequest(String url) async {
    if (url.contains('/pracas')) {
      return NetworkResponse(true, 200, {'data': [{'id': 1, 'nome': 'Cozinha'}]});
    }
    if (url.contains('/kds')) {
      return NetworkResponse(true, 200, {
        'data': status == 'ENTREGUE'
            ? []
            : [
                {'id': 5, 'comandaId': 20, 'mesaNumero': '4', 'pracaId': 1, 'pracaNome': 'Cozinha',
                  'nomeProduto': 'Picanha', 'quantidade': 2, 'observacao': 'ao ponto', 'statusPreparo': status}
              ]
      });
    }
    return NetworkResponse(false, 404, null, 'nao encontrado');
  }

  @override
  Future<NetworkResponse> postRequest(String url, Map<String, dynamic>? body) async {
    corpo = body;
    status = body!['status'] as String;
    return NetworkResponse(true, 200, {'data': {'id': 5, 'statusPreparo': status}});
  }
}

void main() {
  tearDown(() => BarCaller.fabricaCaller = NetworkCaller.new);

  testWidgets('KDS mostra item sem preco e avanca PENDENTE -> PREPARANDO', (t) async {
    final falso = _Kds();
    BarCaller.fabricaCaller = () => falso;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: BarKdsView(intervalo: const Duration(hours: 1)))));
    await t.pumpAndSettle();
    expect(find.textContaining('Picanha'), findsOneWidget);
    expect(find.textContaining('R\$'), findsNothing);
    await t.tap(find.text('Iniciar preparo'));
    await t.pumpAndSettle();
    expect(falso.corpo, {'status': 'PREPARANDO'});
    expect(find.text('Marcar pronto'), findsOneWidget);
  });

  testWidgets('KDS sem permissao de edicao nao mostra botao de avancar', (t) async {
    BarCaller.fabricaCaller = _Kds.new;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: BarKdsView(intervalo: const Duration(hours: 1), hasPermission: (a) => a == 'view'))));
    await t.pumpAndSettle();
    expect(find.text('Iniciar preparo'), findsNothing);
  });

  testWidgets('KDS negado nao consulta o backend', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: BarKdsView(hasPermission: (_) => false))));
    expect(find.textContaining('Sem permissao'), findsOneWidget);
  });

  testWidgets('divisao por itens exige todos os grupos preenchidos', (t) async {
    t.view.physicalSize = const Size(600, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    BarDivisao? resp;
    await t.pumpWidget(MaterialApp(
        home: Builder(
            builder: (ctx) => TextButton(
                onPressed: () async => resp = await showDialog<BarDivisao>(
                    context: ctx,
                    builder: (_) => const BarDividirDialog(totalAPagar: 30, itensAtivos: [
                          {'id': 1, 'quantidade': 1, 'nomeProduto': 'A'},
                          {'id': 2, 'quantidade': 1, 'nomeProduto': 'B'},
                        ])),
                child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Por itens'));
    await t.pumpAndSettle();
    expect(find.text('Cada grupo precisa de ao menos um item.'), findsOneWidget);
    await t.tap(find.text('Grupo 1').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Grupo 2').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Dividir'));
    await t.pumpAndSettle();
    expect(resp?.grupos?.length, 2);
    expect(resp!.grupos!.expand((g) => g['itemIds'] as List).toSet(), {1, 2});
  });
}
