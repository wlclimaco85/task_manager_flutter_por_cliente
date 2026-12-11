import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/menu_publicado_service.dart';
import 'package:task_manager_flutter/services/planilha_service.dart';
import 'package:task_manager_flutter/utils/planilha_estilo.dart';
import 'package:task_manager_flutter/utils/planilha_mover_coluna.dart';

void main() {
  test('novoIndiceDaColuna desliza as outras colunas', () {
    // A (0) vai para C (2): B vira A, C vira B
    expect(novoIndiceDaColuna(0, 0, 2), 2);
    expect(novoIndiceDaColuna(1, 0, 2), 0);
    expect(novoIndiceDaColuna(2, 0, 2), 1);
    expect(novoIndiceDaColuna(3, 0, 2), 3);
    // C (2) vai para A (0): A vira B, B vira C
    expect(novoIndiceDaColuna(0, 2, 0), 1);
    expect(novoIndiceDaColuna(1, 2, 0), 2);
    expect(novoIndiceDaColuna(2, 2, 0), 0);
  });

  test('move celulas, formula, formatacao e tipo de coluna junto', () {
    final r = moverColuna(
      {'A1': '1', 'B1': '2', 'C1': '=A1+B1'},
      {'A1': const EstiloCelula(negrito: true)},
      {'A': const ColunaPlanilha('soma')},
      const [],
      0,
      2,
    );

    expect(r.celulas, {'C1': '1', 'A1': '2', 'B1': '=C1+A1'});
    expect(r.estilos.keys, ['C1']);
    expect(r.estilos['C1']!.negrito, isTrue);
    expect(r.colunas.keys, ['C']);
  });

  test('texto entre aspas nao e reescrito dentro da formula', () {
    final r = moverColuna({'B1': '="A1"&B1'}, const {}, const {}, const [], 0, 2);

    // B -> A; o "A1" dentro das aspas fica como esta
    expect(r.celulas, {'A1': '="A1"&A1'});
  });

  test('fonte de dados acompanha a celula inicial e os parametros', () {
    final r = moverColuna(
      const {},
      const {},
      const {},
      const [FonteModelo(celula: 'B2', sql: 'SELECT 1', parametros: {'x': 'A'})],
      0,
      2,
    );

    expect(r.fontes.single.celula, 'A2');
    expect(r.fontes.single.parametros, {'x': 'C'});
  });

  test('reordenarSelect troca a ordem das colunas do SELECT e preserva o resto', () {
    const sql = 'SELECT id, cod_personal, cod_produtor\nFROM parceiro\nWHERE empresa_id = :empresaId';
    expect(reordenarSelect(sql, 1, 2),
        'SELECT id, cod_produtor, cod_personal\nFROM parceiro\nWHERE empresa_id = :empresaId');
    expect(colunasDoSelect(sql), ['id', 'cod_personal', 'cod_produtor']);
  });

  test('SELECT com funcao ou * nao e reordenado', () {
    expect(reordenarSelect('SELECT * FROM t', 0, 1), isNull);
    expect(reordenarSelect('SELECT sum(a), b FROM t', 0, 1), isNull);
  });
}
