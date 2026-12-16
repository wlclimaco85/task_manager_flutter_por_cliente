/// Telas 8 a 10: pesagens e desempenho, saida e abate, custos e resultados.
library;

import 'package:flutter/material.dart';

import 'confinamento_base.dart';
import 'confinamento_campos.dart';
import 'confinamento_modelo.dart';
import 'pecuaria_kit.dart';

String _hoje(Ctx x) => x.c.hoje.toIso8601String().substring(0, 10);

// --------------------------------------------------- 8. pesagens e desempenho
List<Widget> telaDesempenho(Ctx x) {
  final t = Totais(x.lotes);
  final pesagens = x.c.lista('pesagens').where((p) => x.lotes.any((l) => l.pk == id(p['loteId']))).toList()
    ..sort((a, b) => '${b['data']}'.compareTo('${a['data']}'));
  final ranking = [...x.lotes]..sort((a, b) => b.gmd.compareTo(a.gmd));
  final serie = x.c.serie();
  return [
    Faixa([
      Indicador('GMD médio', '${nf(t.gmd, 3)} kg/dia', destaque: true),
      Indicador('Melhor lote', ranking.isEmpty ? '-' : ranking.first.codigo, sub: ranking.isEmpty ? null : '${nf(ranking.first.gmd, 3)} kg/dia', tom: Tom.bom),
      Indicador('Pior lote', ranking.isEmpty ? '-' : ranking.last.codigo, sub: ranking.isEmpty ? null : '${nf(ranking.last.gmd, 3)} kg/dia', tom: Tom.atencao),
      Indicador('Conversão alimentar', '${nf(t.ca)} : 1'),
      Indicador('@ produzidas', nf(t.arrobas, 0)),
      Indicador('Prontos para abate', '${x.lotes.where((l) => l.prontoAbate).length} lotes'),
    ]),
    const SizedBox(height: 8),
    Grade<Lote>(linhas: ranking, colunas: [
      Coluna.texto('Posição', (l) => '${ranking.indexOf(l) + 1}º', numero: true),
      Coluna.texto('Lote', (l) => l.codigo),
      Coluna.texto('Peso de entrada', (l) => nf(l.pesoEnt, 1), numero: true),
      Coluna.texto('Peso estimado hoje', (l) => nf(l.pesoHoje, 1), numero: true),
      Coluna.texto('Ganho por cabeça', (l) => nf(l.pesoHoje - l.pesoEnt, 1), numero: true),
      Coluna.texto('Ganho total do lote', (l) => nf(l.ganhoLote, 0), numero: true),
      Coluna.texto('Eficiência alimentar', (l) => l.ca > 0 ? nf(1 / l.ca, 3) : '-', numero: true),
      Coluna.texto('Dias p/ alvo', (l) => l.gmd > 0 ? '${(l.faltaKg / l.gmd).ceil()}' : '-', numero: true),
      Coluna.texto('R\$ alim/dia', (l) => moeda(l.custoAlimCabDia), numero: true),
    ]),
    const SizedBox(height: 8),
    Cartao('Distribuição dos lotes por faixa de peso',
        child: Column(children: [
          for (final f in const [(0, 360), (360, 420), (420, 480), (480, 540), (540, 2000)])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${f.$2 >= 2000 ? 'Acima de ${f.$1}' : '${f.$1} a ${f.$2}'} kg · ${x.lotes.where((l) => l.pesoHoje >= f.$1 && l.pesoHoje < f.$2).length} lote(s)'),
                Barra(x.lotes.isEmpty ? 0 : (x.lotes.where((l) => l.pesoHoje >= f.$1 && l.pesoHoje < f.$2).length * 100 / x.lotes.length).round(), tom: Tom.bom),
              ]),
            ),
        ])),
    const SizedBox(height: 8),
    Cartao('Ganho diário por lote',
        child: Column(children: [
          for (final l in ranking)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${l.codigo} · ${nf(l.gmd, 3)} kg/dia · ${l.dias} dias'),
                Barra((l.gmd / 2 * 100).round(), tom: l.gmd >= 1.4 ? Tom.bom : l.gmd < 1.1 ? Tom.ruim : Tom.atencao),
              ]),
            ),
        ])),
    const SizedBox(height: 8),
    Cartao('Evolução do peso médio',
        child: GraficoLinhas(rotulos: [for (final p in serie) dataBr(p.data)], series: [Serie('Peso médio (kg)', [for (final p in serie) p.peso])])),
    Secao('Desempenho por lote', total: x.lotes.length),
    Grade<Lote>(linhas: x.lotes, aoAbrir: (l) => x.irPara('lotes', l.pk), colunas: [
      Coluna.texto('Lote', (l) => l.codigo),
      Coluna.texto('Entrada kg', (l) => nf(l.pesoEnt, 1), numero: true),
      Coluna.texto('Hoje kg', (l) => nf(l.pesoHoje, 1), numero: true),
      Coluna.texto('GMD', (l) => nf(l.gmd, 3), numero: true),
      Coluna.texto('CA', (l) => nf(l.ca), numero: true),
      Coluna.texto('Eficiência', (l) => nf(l.ims > 0 ? l.gmd / l.ims : 0, 3), numero: true),
      Coluna.texto('RC estimado', (l) => '${nf(l.rc, 1)}%', numero: true),
      Coluna.texto('@ produzidas', (l) => nf(l.arrobasProduzidas, 0), numero: true),
    ]),
    Secao('Pesagens', total: pesagens.length, acoes: [
      x.novo('Registrar pesagem', () => x.editar('pesagens', 'Registrar pesagem', camposPesagem, null, {'data': _hoje(x), 'tipo': 'Intermediária'})),
    ]),
    Grade<Reg>(linhas: pesagens, acoes: (p) => x.linha('pesagens', 'Pesagem', camposPesagem, p), colunas: [
      Coluna.texto('Data', (p) => dataBr(data(p['data']))),
      Coluna.texto('Lote', (p) => x.codigoDoLote(p['loteId'])),
      Coluna.texto('Brinco', (p) => '${x.c.porId('animais', p['animalId'])?['brinco'] ?? 'lote'}'),
      Coluna.texto('Tipo', (p) => '${p['tipo'] ?? '-'}'),
      Coluna.texto('Cabeças', (p) => '${p['cabecas'] ?? '-'}', numero: true),
      Coluna.texto('Peso médio', (p) => nf(n(p['pesoMedio']), 1), numero: true),
      Coluna.texto('Jejum', (p) => '${p['jejum'] ?? '-'}'),
    ]),
  ];
}

// --------------------------------------------------------- 9. saida e abate
List<Widget> telaSaida(Ctx x) {
  final embarques = x.c.lista('embarques');
  final escala = x.lotes.where((l) => l.prontoAbate || (l.previsaoSaida != null && diasEntre(x.c.hoje, l.previsaoSaida!) <= 45)).toList()
    ..sort((a, b) => (a.previsaoSaida ?? x.c.hoje).compareTo(b.previsaoSaida ?? x.c.hoje));
  final abatidos = embarques.where((e) => e['status'] == 'Abate confirmado').toList();
  final valor = abatidos.fold(0.0, (a, e) => a + n(e['valor']));
  final carcaca = abatidos.fold(0.0, (a, e) => a + n(e['pesoCarcaca']));
  final vivo = abatidos.fold(0.0, (a, e) => a + n(e['pesoVivo']));
  final carencia = x.c.emCarencia.map((e) => id(e.registro['loteId'])).toSet();
  return [
    Faixa([
      Indicador('Prontos para abate', '${x.lotes.where((l) => l.prontoAbate).length} lotes', destaque: true,
          sub: '${x.lotes.where((l) => l.prontoAbate).fold(0, (a, l) => a + l.qtd)} cabeças'),
      Indicador('Embarques planejados', '${embarques.where((e) => e['status'] == 'Planejado').length}'),
      Indicador('Aguardando abate', '${embarques.where((e) => e['status'] == 'Embarcado').length}'),
      Indicador('Arrobas abatidas', nf(carcaca / 15, 0)),
      Indicador('Rendimento de carcaça', vivo > 0 ? '${nf(carcaca * 100 / vivo, 1)}%' : '-'),
      Indicador('Faturado', moeda(valor)),
      Indicador('Animais bloqueados', '${x.lotes.where((l) => carencia.contains(l.pk)).fold<int>(0, (a, l) => a + l.qtd)}', sub: 'lotes em carência', tom: carencia.isEmpty ? Tom.bom : Tom.ruim),
      Indicador('Receita estimada', moeda(escala.fold<double>(0, (a, l) => a + l.receitaProj)), sub: 'lotes da escala'),
      Indicador('Margem estimada', moeda(escala.fold<double>(0, (a, l) => a + l.margem))),
    ]),
    const Secao('Escala de abate sugerida'),
    Grade<Lote>(
        linhas: escala,
        acoes: (l) => [
              TextButton(
                onPressed: carencia.contains(l.pk)
                    ? null
                    : () => x.editar('embarques', 'Planejar embarque', camposEmbarque, null, {
                          'data': _hoje(x),
                          'loteId': l.pk,
                          'cabecas': l.qtd,
                          'pesoSaidaMedio': l.pesoHoje.round(),
                          'precoArroba': x.c.premissas.precoArroba,
                          'status': 'Planejado',
                        }),
                child: Text(carencia.contains(l.pk) ? 'Em carência' : 'Planejar embarque'),
              ),
            ],
        colunas: [
          Coluna.texto('Lote', (l) => l.codigo),
          Coluna.texto('Cabeças', (l) => '${l.qtd}', numero: true),
          Coluna.texto('Peso hoje', (l) => nf(l.pesoHoje, 0), numero: true),
          Coluna.texto('Alvo', (l) => nf(l.pesoAlvo, 0), numero: true),
          Coluna.texto('Previsão', (l) => dataBr(l.previsaoSaida)),
          Coluna.texto('Receita projetada', (l) => moeda(l.receitaProj), numero: true),
          Coluna.texto('@ estimadas', (l) => nf(l.arrobasHoje * l.qtd, 0), numero: true),
          Coluna.texto('Margem por cabeça', (l) => moeda(l.qtd > 0 ? l.margem / l.qtd : 0), numero: true),
          Coluna.texto('Bloqueios', (l) => carencia.contains(l.pk) ? 'Carência sanitária' : '-'),
          Coluna('Situação', (l) => selo(l.prontoAbate ? 'Pronto para abate' : 'Em engorda')),
        ]),
    Secao('Embarques e abates', total: embarques.length, acoes: [
      x.novo('Planejar embarque', () => x.editar('embarques', 'Planejar embarque', camposEmbarque, null, {'data': _hoje(x), 'status': 'Planejado'})),
    ]),
    Grade<Reg>(
        linhas: embarques,
        acoes: (e) => [
              IconButton(
                  tooltip: 'Confirmar dados de abate',
                  icon: const Icon(Icons.fact_check_outlined),
                  onPressed: () => x.editar('embarques', 'Confirmar dados de abate', camposAbate, {
                        ...e,
                        'status': 'Abate confirmado',
                        'dtAbate': e['dtAbate'] ?? _hoje(x),
                      })),
              ...x.linha('embarques', 'Embarque', camposEmbarque, e),
            ],
        colunas: [
          Coluna.texto('Data', (e) => dataBr(data(e['data']))),
          Coluna.texto('Lote', (e) => x.codigoDoLote(e['loteId'])),
          Coluna.texto('Cabeças', (e) => '${e['cabecas']}', numero: true),
          Coluna.texto('Comprador', (e) => '${e['comprador'] ?? '-'}'),
          Coluna.texto('Transportadora', (e) => '${e['transportadora'] ?? '-'}'),
          Coluna.texto('Carcaça média', (e) => n(e['cabecas']) > 0 && n(e['pesoCarcaca']) > 0 ? nf(n(e['pesoCarcaca']) / n(e['cabecas']), 1) : '-', numero: true),
          Coluna.texto('Tipificação', (e) => '${e['tipificacao'] ?? '-'}'),
          Coluna.texto('Valor', (e) => e['valor'] == null ? '-' : moeda(n(e['valor'])), numero: true),
          Coluna('Situação', (e) => selo('${e['status'] ?? 'Planejado'}')),
        ]),
    const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Text('A saída das cabeças do rebanho acontece pela NF-e de venda autorizada.'),
    ),
  ];
}

// ---------------------------------------------------- 10. custos e resultados
List<Widget> telaCustos(Ctx x) => [_Custos(x)];

class _Custos extends StatelessWidget {
  final Ctx x;
  const _Custos(this.x);

  List<Widget> _porGrupo(String titulo, Map<String, List<Lote>> grupos) => [
        Secao(titulo),
        Grade<MapEntry<String, List<Lote>>>(linhas: grupos.entries.toList(), colunas: [
          Coluna.texto('Curral', (e) => e.key),
          Coluna.texto('Cabeças', (e) => '${Totais(e.value).cabecas}', numero: true),
          Coluna.texto('Engorda', (e) => moeda(Totais(e.value).engorda), numero: true),
          Coluna.texto('R\$/cab/dia', (e) => nf(Totais(e.value).custoCabDia), numero: true),
          Coluna.texto('R\$/@', (e) => nf(Totais(e.value).custoArroba), numero: true),
          Coluna.texto('Resultado projetado', (e) => moeda(Totais(e.value).receita - Totais(e.value).capital), numero: true),
        ]),
      ];

  @override
  Widget build(BuildContext context) {
    final lotes = x.lotes;
    final t = Totais(lotes);
    double soma(double Function(Lote) f) => lotes.fold(0.0, (a, l) => a + f(l));
    final naturezas = <String, double>{
      'Aquisição': soma((l) => l.aquisicao),
      'Alimentação': soma((l) => l.alimentar),
      'Sanidade': soma((l) => l.sanitario),
      'Operacional': soma((l) => l.operacional),
      'Financeiro': soma((l) => l.financeiro),
    };
    final total = naturezas.values.fold(0.0, (a, v) => a + v);
    final porCurral = <String, List<Lote>>{};
    for (final l in lotes) {
      final baia = x.c.porId('locais', l.reg['localId']);
      final curral = x.c.porId('locais', baia?['paiId']) ?? baia;
      porCurral.putIfAbsent('${curral?['codigo'] ?? 'Sem curral'}', () => []).add(l);
    }
    final custos = x.c.lista('custos');
    final p = x.c.premissas;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Faixa([
        Indicador('Custo total', moeda(total), destaque: true, sub: 'aquisição + engorda'),
        Indicador('Engorda', moeda(t.engorda)),
        Indicador('Receita projetada', moeda(t.receita), sub: 'a ${moeda(p.precoArroba)}/@'),
        Indicador('Margem projetada', moeda(t.receita - total), tom: t.receita >= total ? Tom.bom : Tom.ruim),
        Indicador('Arroba de equilíbrio', moeda(t.arrobasEstoque > 0 ? total / t.arrobasEstoque : 0), sub: 'preço que zera o resultado'),
      ]),
      const Secao('Por Lote'),
      Grade<Lote>(linhas: lotes, colunas: [
        Coluna.texto('Lote', (l) => l.codigo),
        Coluna.texto('Aquisição', (l) => moeda(l.aquisicao), numero: true),
        Coluna.texto('Alimentar', (l) => moeda(l.alimentar), numero: true),
        Coluna.texto('Sanitário', (l) => moeda(l.sanitario), numero: true),
        Coluna.texto('Operacional', (l) => moeda(l.operacional), numero: true),
        Coluna.texto('Financeiro', (l) => moeda(l.financeiro), numero: true),
        Coluna.texto('R\$/@ produzida', (l) => nf(l.custoArroba), numero: true),
        Coluna.texto('R\$/kg ganho', (l) => nf(l.custoKgGanho), numero: true),
        Coluna.texto('Margem', (l) => moeda(l.margem), numero: true),
      ]),
      ..._porGrupo('Por Curral', porCurral),
      const Secao('Por Natureza de Custo'),
      Grade<MapEntry<String, double>>(linhas: naturezas.entries.toList(), colunas: [
        Coluna.texto('Natureza do custo', (e) => e.key),
        Coluna.texto('Valor', (e) => moeda(e.value), numero: true),
        Coluna.texto('% da engorda', (e) => e.key != 'Aquisição' && t.engorda > 0 ? '${nf(e.value * 100 / t.engorda, 1)}%' : '-', numero: true),
        Coluna.texto('% do total', (e) => total > 0 ? '${nf(e.value * 100 / total, 1)}%' : '-', numero: true),
      ]),
      Cartao('Composição do custo',
          child: Column(children: [
            for (final e in naturezas.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${e.key} · ${moeda(e.value)}'),
                  Barra(total > 0 ? (e.value * 100 / total).round() : 0, tom: Tom.bom),
                ]),
              ),
          ])),
      const Secao('Comparativo de Lotes'),
      Cartao('Margem projetada por cabeça',
          child: Grade<Lote>(linhas: [...lotes]..sort((a, b) => (b.qtd > 0 ? b.margem / b.qtd : 0.0).compareTo(a.qtd > 0 ? a.margem / a.qtd : 0.0)), colunas: [
            Coluna.texto('Lote', (l) => l.codigo),
            Coluna.texto('Margem/cab', (l) => moeda(l.qtd > 0 ? l.margem / l.qtd : 0), numero: true),
            Coluna.texto('Margem %', (l) => '${nf(l.receitaProj > 0 ? l.margem * 100 / l.receitaProj : 0, 1)}%', numero: true),
            Coluna.texto('Equilíbrio R\$/@', (l) => nf(l.arrobasHoje * l.qtd > 0 ? l.total / (l.arrobasHoje * l.qtd) : 0), numero: true),
          ])),
      Secao('Custos lançados', total: custos.length, acoes: [
        x.novo('Custo', () => x.editar('custos', 'Lançar custo', camposCusto, null, {'competencia': _hoje(x).substring(0, 7)})),
      ]),
      Grade<Reg>(linhas: custos, acoes: (r) => x.linha('custos', 'Custo', camposCusto, r), colunas: [
        Coluna.texto('Competência', (r) => '${r['competencia']}'),
        Coluna.texto('Lote', (r) => r['loteId'] == null ? 'Fixo (rateado)' : x.codigoDoLote(r['loteId'])),
        Coluna.texto('Natureza', (r) => '${r['natureza'] ?? '-'}'),
        Coluna.texto('Descrição', (r) => '${r['descricao']}'),
        Coluna.texto('Valor', (r) => moeda(n(r['valor'])), numero: true),
      ]),
      Secao('Premissas e Fórmulas', acoes: [
        OutlinedButton(
            onPressed: () {
              final atual = x.c.lista('premissas');
              x.editar('premissas', 'Premissas', camposPremissas, atual.isEmpty ? null : atual.first, {
                'precoArroba': p.precoArroba,
                'custoFinanceiroAm': p.custoFinanceiroAM,
                'rcNelore': p.rcNelore,
                'rcCruzado': p.rcCruzado,
                'quebraTransporte': p.quebra,
              });
            },
            child: const Text('Editar premissas')),
      ]),
      Cartao('Como os números são calculados',
          child: Text('1 @ = 15 kg de carcaça · arroba de referência ${moeda(p.precoArroba)} · '
              'custo financeiro ${nf(p.custoFinanceiroAM)}% ao mês · rendimento Nelore ${nf(p.rcNelore, 1)}% e cruzado ${nf(p.rcCruzado, 1)}%.\n'
              'GMD = (peso atual − peso de entrada) ÷ dias de cocho.\n'
              'Conversão alimentar = kg de MS consumida ÷ kg ganho, sempre por lote.\n'
              'Custo por arroba = custo de engorda ÷ arrobas produzidas (a aquisição fica fora).')),
    ]);
  }
}
