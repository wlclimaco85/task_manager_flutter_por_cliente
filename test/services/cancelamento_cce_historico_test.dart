import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/cancelamento_cce_caller.dart';

void main() {
  test('junta cancelamentos e cartas de correção, da mais nova para a mais antiga', () {
    final itens = itensDoHistorico({
      'cancelamentos': [
        {'dataHora': '2026-11-01T10:00:00', 'status': 'NAO_TRANSMITIDO_SEFAZ'}
      ],
      'cartasCorrecao': [
        {'dataHora': '2026-11-05T10:00:00', 'status': 'APROVADO'}
      ],
    });

    expect(itens.map((i) => i['tipo']), ['Carta de correção', 'Cancelamento']);
    expect(itens.last['status'], 'NAO_TRANSMITIDO_SEFAZ');
  });

  test('sem registros devolve lista vazia', () {
    expect(itensDoHistorico({'cancelamentos': [], 'cartasCorrecao': []}), isEmpty);
    expect(itensDoHistorico({}), isEmpty);
  });
}
