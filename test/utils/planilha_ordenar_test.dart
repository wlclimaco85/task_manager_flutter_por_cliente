import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/utils/planilha_estilo.dart';
import 'package:task_manager_flutter/utils/planilha_ordenar.dart';

void main() {
  const celulas = {
    'A1': 'Nome', 'B1': 'Qtd',
    'A2': 'Carla', 'B2': '10',
    'A3': 'ana', 'B3': '2',
    'A4': '', 'B4': '30',
    'A5': 'Bia', 'B5': '5',
    'B6': '=SOMA(B2:B5)',
  };

  test('ordena texto sem caixa, vazio no fim e formula fica no lugar; linha inteira acompanha', () {
    final r = ordenarLinhas(celulas, const {'A3': EstiloCelula(negrito: true)}, 0, true);
    expect([for (var l = 2; l <= 5; l++) r.celulas['A$l'] ?? ''], ['ana', 'Bia', 'Carla', '']);
    expect([for (var l = 2; l <= 5; l++) r.celulas['B$l']], ['2', '5', '10', '30']);
    expect(r.celulas['B6'], '=SOMA(B2:B5)');
    expect(r.celulas['A1'], 'Nome');
    expect(r.estilos['A2']?.negrito, isTrue);
  });

  test('ordena numero de verdade e decrescente mantem vazio no fim', () {
    final r = ordenarLinhas(celulas, const {}, 1, false);
    expect([for (var l = 2; l <= 5; l++) r.celulas['B$l']], ['30', '10', '5', '2']);
    final t = ordenarLinhas(celulas, const {}, 0, false);
    expect([for (var l = 2; l <= 5; l++) t.celulas['A$l'] ?? ''], ['Carla', 'Bia', 'ana', '']);
  });

  test('filtro por texto', () {
    String exibir(String ref) => celulas[ref] ?? '';
    expect(linhaPassaNosFiltros(1, {0: 'AR'}, exibir), isTrue);
    expect(linhaPassaNosFiltros(2, {0: 'AR'}, exibir), isFalse);
    expect(linhaPassaNosFiltros(1, {}, exibir), isTrue);
  });
}
