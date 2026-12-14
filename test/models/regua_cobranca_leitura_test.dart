import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/models/regua_cobranca_model.dart';

void main() {
  test('CobrancaRegua le entregueEm e lidaEm do historico', () {
    final c = CobrancaRegua.fromJson({
      'id': 1,
      'status': 'ENVIADA',
      'entregueEm': '2026-12-14T09:00:00',
      'lidaEm': '2026-12-14T09:30:00',
    });
    expect(c.entregueEm, DateTime(2026, 12, 14, 9, 0));
    expect(c.lidaEm, DateTime(2026, 12, 14, 9, 30));
  });

  test('sem rastreio os campos ficam nulos', () {
    final c = CobrancaRegua.fromJson({'id': 2, 'status': 'ENVIADA'});
    expect(c.entregueEm, isNull);
    expect(c.lidaEm, isNull);
  });
}
