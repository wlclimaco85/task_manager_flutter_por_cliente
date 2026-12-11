import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_manager_flutter/services/planilha_service.dart';
import 'package:task_manager_flutter/utils/api_links.dart';
import 'package:task_manager_flutter/utils/planilha_colaboracao.dart';

void main() {
  test('edicao simultanea chama a URL com alvo, id, sequencia e celula', () async {
    final pedidos = <http.Request>[];
    final cliente = MockClient((r) async {
      pedidos.add(r);
      return http.Response(jsonEncode({'seq': 3, 'ops': [], 'presentes': []}), 200,
          headers: {'content-type': 'application/json'});
    });

    await http.runWithClient(() async {
      await PlanilhaService().colaboracao('planilha', 7, 2, 'B3');
      await PlanilhaService()
          .enviarColaboracao('modelo', 4, 5, null, [const OperacaoPlanilha('celula', 'A1', 'x')]);
    }, () => cliente);

    expect(pedidos[0].method, 'GET');
    expect(pedidos[0].url.path, endsWith('${Uri.parse(ApiLinks.planilhas).path}/colaboracao/planilha/7'));
    expect(pedidos[0].url.queryParameters, {'desde': '2', 'celula': 'B3'});
    expect(pedidos[1].method, 'POST');
    expect(pedidos[1].url.path, endsWith('/colaboracao/modelo/4'));
    expect(jsonDecode(pedidos[1].body)['ops'][0], {'mapa': 'celula', 'chave': 'A1', 'valor': 'x'});
  });
}
