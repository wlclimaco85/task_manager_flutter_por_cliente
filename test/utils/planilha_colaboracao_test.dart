import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/utils/planilha_colaboracao.dart';
import 'package:task_manager_flutter/utils/planilha_estilo.dart';

EstadoPlanilha _estado(Map<String, String> celulas, [Map<String, EstiloCelula> estilos = const {}]) =>
    EstadoPlanilha(celulas, estilos, const {});

RecebidaPlanilha _op(int seq, int autor, String chave, Object? valor, {String mapa = 'celula'}) =>
    RecebidaPlanilha(seq, autor, autor == 2 ? 'Maria' : 'Eu', mapa, chave, valor);

void main() {
  test('diferencas manda so o que mudou, incluindo remocao e estilo', () {
    final base = _estado({'A1': 'Data', 'B1': 'x'});
    final atual = _estado({'A1': 'Data', 'C1': 'Valor'}, {'A1': const EstiloCelula(negrito: true)});

    final ops = diferencas(base, atual);

    expect(ops.map((o) => '${o.mapa}:${o.chave}=${o.valor}'), unorderedEquals([
      'celula:B1=null',
      'celula:C1=Valor',
      'estilo:A1={negrito: true}',
    ]));
    expect(diferencas(atual, EstadoPlanilha(atual.celulas, atual.estilos, atual.colunas)), isEmpty);
  });

  test('alteracao de outra pessoa entra na tela onde nao ha edicao local', () {
    final base = _estado({'A1': 'Data'});
    final atual = _estado({'A1': 'Data'});

    final r = aplicarRecebidas(base, atual, [_op(5, 2, 'D2', 'Fornecedor')], 1);

    expect(atual.celulas['D2'], 'Fornecedor');
    expect(base.celulas['D2'], 'Fornecedor');
    expect(r.mudouTela, isTrue);
    expect(r.conflitos, isEmpty);
  });

  test('mesma celula com edicao local pendente: mantem a local e avisa quem mexeu', () {
    final base = _estado({});
    final atual = _estado({'D2': 'Meu texto'});

    final r = aplicarRecebidas(base, atual, [_op(5, 2, 'D2', 'Fornecedor')], 1);

    expect(atual.celulas['D2'], 'Meu texto');
    expect(base.celulas['D2'], 'Fornecedor');
    expect(r.conflitos.single, ('D2', 'Maria'));
    // a local continua pendente e sera enviada (vale por ultimo no servidor)
    expect(diferencas(base, atual).single.valor, 'Meu texto');
  });

  test('propria operacao devolvida pelo servidor so atualiza a base', () {
    final base = _estado({});
    final atual = _estado({'A1': 'ok'});

    final r = aplicarRecebidas(base, atual, [_op(7, 1, 'A1', 'ok')], 1);

    expect(r.conflitos, isEmpty);
    expect(diferencas(base, atual), isEmpty);
  });

  test('coluna de tenant trocada pelo servidor entra na tela e nao e reenviada', () {
    final base = _estado({});
    final atual = _estado({'C2': '99'});

    aplicarRecebidas(base, atual, [_op(8, 1, 'C2', '7')], 1, enviadas: {'C2': '99'});

    expect(atual.celulas['C2'], '7');
    expect(diferencas(base, atual), isEmpty);
  });

  test('estilo e remocao recebidos', () {
    final base = _estado({'A1': 'x'});
    final atual = _estado({'A1': 'x'});

    aplicarRecebidas(base, atual, [
      _op(1, 2, 'A1', null),
      _op(2, 2, 'B1', {'negrito': true, 'mesclar': 3}, mapa: 'estilo'),
    ], 1);

    expect(atual.celulas.containsKey('A1'), isFalse);
    expect(atual.estilos['B1']!.mesclar, 3);
  });

  test('sync le o JSON do servidor', () {
    final s = SyncPlanilha.fromJson({
      'seq': 12,
      'versao': 4,
      'ops': [
        {'seq': 12, 'autorId': 2, 'autorNome': 'Maria', 'mapa': 'celula', 'chave': 'D2', 'valor': 'x'}
      ],
      'presentes': [
        {'usuarioId': 2, 'nome': 'Maria', 'celula': 'D2'}
      ],
      'recarregar': false,
    });
    expect(s.seq, 12);
    expect(s.ops.single.autorNome, 'Maria');
    expect(s.presentes.single.celula, 'D2');
  });
}
