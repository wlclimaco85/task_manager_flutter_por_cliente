import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/widgets/pecuaria/grade_sistema.dart';

void main() {
  group('rotuloDaReferencia (texto que a grade mostra no lugar do id)', () {
    test('animal usa o brinco', () {
      expect(rotuloDaReferencia({'id': 1, 'brinco': 'BR-10', 'codigo': 'X'}), 'BR-10');
    });
    test('dieta mostra codigo e versao', () {
      expect(rotuloDaReferencia({'id': 2, 'codigo': 'D-1', 'versao': 3}), 'D-1 v3');
    });
    test('lote mostra codigo e descricao', () {
      expect(rotuloDaReferencia({'id': 3, 'codigo': 'PC-1', 'descricao': 'Corte'}), 'PC-1 - Corte');
    });
    test('sem nada conhecido cai no id', () {
      expect(rotuloDaReferencia({'id': 9}), '9');
    });
  });
}
