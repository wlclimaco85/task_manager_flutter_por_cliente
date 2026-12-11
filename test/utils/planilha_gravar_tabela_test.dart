import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/utils/planilha_gravar_tabela.dart';

void main() {
  const fonte = FonteGravavel('A1', 'item', ['id', 'nome', 'qtd'], podeIncluir: true, podeEditar: true);
  const base = {'A1': 'id', 'B1': 'nome', 'C1': 'qtd', 'A2': '1', 'B2': 'Bone', 'C2': '5', 'A3': '2', 'B3': 'Meia', 'C3': '7'};

  test('so linhas alteradas e novas; update leva so o que mudou; formula de total fica fora', () {
    final atual = {
      ...base,
      'C2': '6', // alterada
      'B4': 'Camisa', 'C4': '3', // nova (sem id)
      'C5': '=SOMA(C2:C4)', // total
    };
    final l = linhasParaGravar(fonte, atual, base);
    expect(l.length, 2);
    expect(l[0].linha, 1);
    expect(l[0].id, '1');
    expect(l[0].valores, {'qtd': '6'});
    expect(l[1].id, '');
    expect(l[1].valores, {'nome': 'Camisa', 'qtd': '3'});
  });

  test('nada alterado nao envia nada; sem permissao de incluir/editar nao envia', () {
    expect(linhasParaGravar(fonte, base, base), isEmpty);
    const leitura = FonteGravavel('A1', 'item', ['id', 'nome', 'qtd']);
    expect(linhasParaGravar(leitura, {...base, 'C2': '9', 'B4': 'Nova'}, base), isEmpty);
  });

  test('sem coluna id so inclui; linha existente alterada e ignorada', () {
    const semId = FonteGravavel('A1', 'item', ['nome', 'qtd'], podeIncluir: true, podeEditar: true);
    const b = {'A1': 'nome', 'B1': 'qtd', 'A2': 'Bone', 'B2': '5'};
    final l = linhasParaGravar(semId, {...b, 'B2': '9', 'A3': 'Nova', 'B3': '1'}, b);
    expect(l.length, 1);
    expect(l.single.valores, {'nome': 'Nova', 'qtd': '1'});
  });

  test('ehId so vale na coluna id e nas linhas de dados', () {
    expect(fonte.ehId(1, 0), isTrue);
    expect(fonte.ehId(30, 0), isTrue);
    expect(fonte.ehId(0, 0), isFalse);
    expect(fonte.ehId(1, 1), isFalse);
  });
}
