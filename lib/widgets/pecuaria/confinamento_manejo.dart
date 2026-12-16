/// Telas 4 a 7: dietas, tratos, manejo diario, ronda sanitaria.
library;

import 'package:flutter/material.dart';

import 'confinamento_base.dart';
import 'confinamento_campos.dart';
import 'confinamento_modelo.dart';
import 'pecuaria_kit.dart';

String _produto(Ctx x, int produtoId) {
  final i = x.c.ingrediente(produtoId);
  return '${i?['produtoNome'] ?? 'Produto $produtoId'}';
}

String _dieta(Ctx x, dynamic pk) {
  final d = x.c.porId('dietas', pk);
  return d == null ? '-' : '${d['codigo']} v${d['versao']}';
}

// ------------------------------------------------- 4. dietas e protocolos
List<Widget> telaDietas(Ctx x) => [_Dietas(x)];

class _Dietas extends StatefulWidget {
  final Ctx x;
  const _Dietas(this.x);
  @override
  State<_Dietas> createState() => _DietasState();
}

class _DietasState extends State<_Dietas> {
  int? _sel;
  double _peso = 450;
  int _cabecas = 100;

  @override
  Widget build(BuildContext context) {
    final x = widget.x;
    final dietas = x.c.lista('dietas');
    final dieta = x.c.porId('dietas', _sel ?? (dietas.isEmpty ? null : dietas.first['id']));
    final itens = dieta == null ? <Reg>[] : x.c.itensDa(dieta['id']);
    final ms = dieta == null ? 0.0 : x.c.msDaDieta(dieta['id']);
    final msCab = n(dieta?['imsAlvo']) / 100 * _peso;
    final mnCab = ms > 0 ? msCab / ms : 0.0;
    final preco = dieta == null ? 0.0 : x.c.precoMnDaDieta(dieta['id']);
    final mistura = dieta == null
        ? const <({int produtoId, double kg, double valor})>[]
        : x.c.ingredientesDe(dieta['id'], mnCab * _cabecas);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Secao('Dietas', total: dietas.length, acoes: [
        x.novo('Nova dieta', () => x.editar('dietas', 'Nova dieta', camposDieta, null, {'versao': 1, 'status': 'Vigente'})),
      ]),
      Grade<Reg>(
          linhas: dietas,
          aoAbrir: (d) => setState(() => _sel = id(d['id'])),
          acoes: (d) => x.linha('dietas', 'Dieta', camposDieta, d),
          colunas: [
            Coluna.texto('Código', (d) => '${d['codigo']}'),
            Coluna.texto('Versão', (d) => '${d['versao']}', numero: true),
            Coluna.texto('Descrição', (d) => '${d['descricao']}'),
            Coluna.texto('Fase', (d) => '${d['fase'] ?? '-'}'),
            Coluna.texto('MS', (d) => '${nf(x.c.msDaDieta(d['id']) * 100, 1)}%', numero: true),
            Coluna.texto('Consumo alvo', (d) => '${nf(n(d['imsAlvo']))}% PV', numero: true),
            Coluna.texto('R\$/kg MN', (d) => nf(x.c.precoMnDaDieta(d['id']), 3), numero: true),
            Coluna('Situação', (d) => selo('${d['status'] ?? 'Vigente'}')),
          ]),
      if (dieta != null) ...[
        Secao('Composição de ${dieta['codigo']} v${dieta['versao']}', total: itens.length, acoes: [
          x.novo('Ingrediente', () => x.editar('itens', 'Ingrediente da dieta', camposItemDieta, null, {'dietaId': dieta['id']})),
        ]),
        Grade<Reg>(
            linhas: itens,
            acoes: (i) => x.linha('itens', 'Ingrediente da dieta', camposItemDieta, i),
            colunas: [
              Coluna.texto('Ingrediente', (i) => _produto(x, id(i['produtoId']) ?? 0)),
              Coluna.texto('% da MS', (i) => nf(n(i['percentual']), 1), numero: true),
              Coluna.texto('MS do insumo', (i) => '${nf(n(x.c.ingrediente(i['produtoId'])?['ms'] ?? 100), 1)}%', numero: true),
              Coluna.texto('Preço/kg', (i) => moeda(n(x.c.ingrediente(i['produtoId'])?['precoKg'])), numero: true),
            ]),
        const SizedBox(height: 8),
        Cartao('Simulação de dieta — ${dieta['codigo']}',
            sub: 'Quanto preparar para um lote com este peso médio.',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Peso vivo médio: ${nf(_peso, 0)} kg'),
              Slider(value: _peso, min: 200, max: 650, divisions: 90, label: '${_peso.round()} kg', onChanged: (v) => setState(() => _peso = v)),
              Text('Cabeças: $_cabecas'),
              Slider(value: _cabecas.toDouble(), min: 10, max: 500, divisions: 49, label: '$_cabecas', onChanged: (v) => setState(() => _cabecas = v.round())),
              Faixa([
                Indicador('MS por cabeça', '${nf(msCab)} kg'),
                Indicador('Matéria natural por cabeça', '${nf(mnCab)} kg'),
                Indicador('Custo por cabeça/dia', moeda(mnCab * preco)),
                Indicador('Total do lote', '${nf(mnCab * _cabecas, 0)} kg', sub: moeda(mnCab * _cabecas * preco), destaque: true),
              ]),
              Grade<({int produtoId, double kg, double valor})>(linhas: mistura, colunas: [
                Coluna.texto('Ingrediente', (m) => _produto(x, m.produtoId)),
                Coluna.texto('kg', (m) => nf(m.kg, 1), numero: true),
                Coluna.texto('Valor', (m) => moeda(m.valor), numero: true),
              ]),
            ])),
      ],
      Secao('Protocolos', total: x.c.lista('protocolos').length, acoes: [
        x.novo('Fase', () => x.editar('protocolos', 'Fase do protocolo', camposProtocolo)),
      ]),
      Grade<Reg>(
          linhas: [...x.c.lista('protocolos')]..sort((a, b) => '${a['codigo']}${'${a['diaInicio']}'.padLeft(4, '0')}'.compareTo('${b['codigo']}${'${b['diaInicio']}'.padLeft(4, '0')}')),
          acoes: (p) => x.linha('protocolos', 'Fase do protocolo', camposProtocolo, p),
          colunas: [
            Coluna.texto('Protocolo', (p) => '${p['codigo']}'),
            Coluna.texto('Fase', (p) => '${p['fase']}'),
            Coluna.texto('Dias', (p) => '${p['diaInicio']} a ${p['diaFim']}'),
            Coluna.texto('Dieta', (p) => _dieta(x, p['dietaId'])),
          ]),
      Secao('Insumos', total: x.c.lista('ingredientes').length, acoes: [
        x.novo('Insumo', () => x.editar('ingredientes', 'Insumo da dieta', camposIngrediente)),
      ]),
      Grade<Reg>(
          linhas: x.c.lista('ingredientes'),
          acoes: (i) => x.linha('ingredientes', 'Insumo da dieta', camposIngrediente, i),
          colunas: [
            Coluna.texto('Insumo', (i) => '${i['produtoNome'] ?? i['produtoId']}'),
            Coluna.texto('Grupo', (i) => '${i['grupo'] ?? '-'}'),
            Coluna.texto('MS %', (i) => nf(n(i['ms']), 1), numero: true),
            Coluna.texto('Preço/kg', (i) => moeda(n(i['precoKg'])), numero: true),
            Coluna.texto('PB %', (i) => nf(n(i['pb']), 1), numero: true),
            Coluna.texto('NDT %', (i) => nf(n(i['ndt']), 1), numero: true),
            Coluna.texto('Estoque', (i) => nf(n(i['estoque']), 0), numero: true),
          ]),
    ]);
  }
}

List<Reg> _tratosDoDia(Ctx x) => x.c.lista('tratos').where((t) {
      final d = data(t['data']);
      return d != null && diasEntre(d, x.c.hoje) == 0 && x.lotes.any((l) => l.pk == id(t['loteId']));
    }).toList()
  ..sort((a, b) => '${x.codigoDoLote(a['loteId'])}${a['ordem']}'.compareTo('${x.codigoDoLote(b['loteId'])}${b['ordem']}'));

bool _executado(Reg t) => t['status'] == 'EXECUTADO';

Future<void> _executar(Ctx x, Reg t) => x.formulario('Execução de trato', camposExecucao, null,
    (dados) => x.servico.agir('confinamento/tratos/${t['id']}/executar', corpo: dados));

Future<void> _estornar(Ctx x, Reg t) async {
  if (!await x.confirmar('Estornar o trato? O estoque dos ingredientes volta.')) return;
  x.avisar(await x.servico.agir('confinamento/tratos/${t['id']}/estornar'));
  await x.recarregar();
}

List<Widget> _acoesDoTrato(Ctx x, Reg t) => [
      if (!_executado(t)) ...[
        IconButton(tooltip: 'Executar', icon: const Icon(Icons.play_arrow), onPressed: () => _executar(x, t)),
        ...x.linha('tratos', 'Trato', camposTrato, t),
      ] else
        IconButton(tooltip: 'Estornar', icon: const Icon(Icons.undo), onPressed: () => _estornar(x, t)),
    ];

List<Coluna<Reg>> _colunasTrato(Ctx x) => [
      Coluna.texto('Lote', (t) => x.codigoDoLote(t['loteId'])),
      Coluna.texto('Trato', (t) => '${t['ordem'] ?? '-'}º ${t['hora'] ?? ''}'),
      Coluna.texto('Dieta', (t) => _dieta(x, t['dietaId'])),
      Coluna.texto('Previsto kg', (t) => nf(n(t['kgPrevisto']), 0), numero: true),
      Coluna.texto('Ajuste', (t) => '${nf(n(t['ajustePercentual']), 0)}%', numero: true),
      Coluna.texto('Executado kg', (t) => t['kgExecutado'] == null ? '-' : nf(n(t['kgExecutado']), 0), numero: true),
      Coluna.texto('Vagão', (t) => '${t['vagao'] ?? '-'}'),
      Coluna.texto('Operador', (t) => '${t['operador'] ?? '-'}'),
      Coluna('Situação', (t) => selo('${t['status'] ?? 'Planejado'}')),
    ];

// ---------------------------------------------- 5. planejamento de tratos
List<Widget> telaTratos(Ctx x) {
  final tratos = _tratosDoDia(x);
  final previsto = tratos.fold(0.0, (a, t) => a + n(t['kgPrevisto']));
  final preparo = <int, double>{};
  for (final t in tratos) {
    for (final i in x.c.ingredientesDe(t['dietaId'], n(t['kgPrevisto']))) {
      preparo[i.produtoId] = (preparo[i.produtoId] ?? 0) + i.kg;
    }
  }
  final semPlano = x.lotes.where((l) => !tratos.any((t) => id(t['loteId']) == l.pk)).toList();
  return [
    Faixa([
      Indicador('Tratos do dia', '${tratos.length}', sub: dataBr(x.c.hoje), destaque: true),
      Indicador('Matéria natural prevista', '${nf(previsto, 0)} kg'),
      Indicador('Executados', '${tratos.where(_executado).length}'),
      Indicador('Lotes sem plano', '${semPlano.length}', sub: semPlano.map((l) => l.codigo).join(', '), tom: semPlano.isEmpty ? Tom.bom : Tom.atencao),
    ]),
    Secao('Planejamento de Tratos', total: tratos.length, acoes: [
      x.novo('Planejar o dia', () => x.formulario('Planejar o dia', camposPlano, {'data': x.c.hoje.toIso8601String().substring(0, 10), 'vezes': 2},
          (dados) => x.servico.agir('confinamento/tratos/planejar', corpo: dados))),
      OutlinedButton(onPressed: () => x.editar('tratos', 'Trato avulso', camposTrato), child: const Text('Trato avulso')),
    ]),
    Grade<Reg>(linhas: tratos, colunas: _colunasTrato(x), acoes: (t) => _acoesDoTrato(x, t)),
    const SizedBox(height: 8),
    Cartao('Ordem de preparo e distribuição',
        sub: 'Total de cada ingrediente para os tratos de hoje.',
        child: Grade<MapEntry<int, double>>(linhas: preparo.entries.toList()..sort((a, b) => b.value.compareTo(a.value)), colunas: [
          Coluna.texto('Ingrediente', (e) => _produto(x, e.key)),
          Coluna.texto('kg a carregar', (e) => nf(e.value, 1), numero: true),
          Coluna.texto('Estoque', (e) => nf(n(x.c.ingrediente(e.key)?['estoque']), 0), numero: true),
        ])),
  ];
}

// --------------------------------------------------------- 6. manejo diario
List<Widget> telaManejo(Ctx x) => [
      DefaultTabController(
        length: 4,
        child: Column(children: [
          const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Leitura de Cocho'), Tab(text: 'Ajuste da Oferta'),
            Tab(text: 'Execução de Trato'), Tab(text: 'Ocorrências Operacionais'),
          ]),
          Builder(builder: (context) {
            final controle = DefaultTabController.of(context);
            return AnimatedBuilder(
                animation: controle, builder: (_, __) => _abaManejo(x, controle.index));
          }),
        ]),
      ),
    ];

Widget _abaManejo(Ctx x, int aba) {
  final leituras = x.c.lista('leituras');
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: switch (aba) {
    0 => [
        Secao('Leituras de cocho', total: leituras.length, acoes: [
          x.novo('Leitura', () => x.editar('leituras', 'Leitura de cocho', camposLeitura, null, {'data': x.c.hoje.toIso8601String().substring(0, 10)})),
        ]),
        Grade<Reg>(linhas: leituras, acoes: (r) => x.linha('leituras', 'Leitura de cocho', camposLeitura, r), colunas: [
          Coluna.texto('Data', (r) => '${dataBr(data(r['data']))} ${r['hora'] ?? ''}'),
          Coluna.texto('Lote', (r) => x.codigoDoLote(r['loteId'])),
          Coluna.texto('Escore', (r) => '${r['escore']} — ${escalaCocho[id(r['escore'])]?.$1 ?? ''}'),
          Coluna.texto('Sobra kg', (r) => nf(n(r['sobraKg']), 0), numero: true),
          Coluna.texto('Responsável', (r) => '${r['responsavel'] ?? '-'}'),
          Coluna.texto('Observação', (r) => '${r['obs'] ?? ''}'),
        ]),
        const SizedBox(height: 8),
        Cartao('Escala de escore de cocho',
            child: Column(children: [
              for (final e in escalaCocho.entries)
                ListTile(
                    dense: true,
                    leading: CircleAvatar(child: Text('${e.key}')),
                    title: Text(e.value.$1),
                    subtitle: Text(e.value.$3),
                    trailing: Text('${e.value.$2 > 0 ? '+' : ''}${nf(e.value.$2, 0)}%')),
            ])),
      ],
    1 => [
        const Secao('Ajuste da oferta pelo último escore'),
        Grade<Lote>(linhas: x.lotes, colunas: [
          Coluna.texto('Lote', (l) => l.codigo),
          Coluna.texto('Último escore', (l) => '${l.ultimaLeitura?['escore'] ?? '-'}'),
          Coluna.texto('Lido em', (l) => dataBr(data(l.ultimaLeitura?['data']))),
          Coluna.texto('Ajuste sugerido', (l) {
            final e = escalaCocho[id(l.ultimaLeitura?['escore'])];
            return e == null ? '-' : '${e.$2 > 0 ? '+' : ''}${nf(e.$2, 0)}%';
          }, numero: true),
        ], acoes: (l) {
          final e = escalaCocho[id(l.ultimaLeitura?['escore'])];
          final pendentes = _tratosDoDia(x).where((t) => id(t['loteId']) == l.pk && !_executado(t)).toList();
          return [
            TextButton(
              onPressed: e == null || pendentes.isEmpty
                  ? null
                  : () async {
                      if (!await x.confirmar('Aplicar ${nf(e.$2, 0)}% em ${pendentes.length} trato(s) pendente(s) do ${l.codigo}?')) return;
                      for (final t in pendentes) {
                        final erro = await x.servico.salvar('confinamento/tratos', id(t['id']),
                            {...t, 'ajustePercentual': e.$2, 'notaCocho': id(l.ultimaLeitura?['escore'])});
                        if (erro != null) {
                          x.avisar(erro);
                          break;
                        }
                      }
                      await x.recarregar();
                    },
              child: const Text('Aplicar'),
            ),
          ];
        }),
      ],
    2 => [
        const Secao('Execução dos tratos de hoje'),
        Grade<Reg>(linhas: _tratosDoDia(x), colunas: _colunasTrato(x), acoes: (t) => _acoesDoTrato(x, t)),
      ],
    _ => [
        Secao('Ocorrências operacionais', total: x.c.lista('ocorrencias').length, acoes: [
          x.novo('Ocorrência', () => x.editar('ocorrencias', 'Ocorrência operacional', camposOcorrencia, null, {'data': x.c.hoje.toIso8601String().substring(0, 10), 'status': 'Aberta'})),
        ]),
        Grade<Reg>(linhas: x.c.lista('ocorrencias'), acoes: (r) => x.linha('ocorrencias', 'Ocorrência', camposOcorrencia, r), colunas: [
          Coluna.texto('Data', (r) => dataBr(data(r['data']))),
          Coluna.texto('Lote', (r) => x.codigoDoLote(r['loteId'])),
          Coluna.texto('Tipo', (r) => '${r['tipo']}'),
          Coluna.texto('Descrição', (r) => '${r['descricao'] ?? ''}'),
          Coluna.texto('Ação', (r) => '${r['acao'] ?? ''}'),
          Coluna('Situação', (r) => selo('${r['status'] ?? 'Aberta'}')),
        ]),
      ],
  });
}

// -------------------------------------------------------- 7. ronda sanitaria
List<Widget> telaSanidade(Ctx x) {
  final registros = x.c.lista('sanidade');
  final mortes = x.c.lista('movimentos').where((m) => m['tipo'] == 'MORTE').toList();
  final t = Totais(x.c.ativos);
  return [
    Faixa([
      Indicador('Em tratamento', '${x.c.emTratamento.length}', destaque: true, tom: x.c.emTratamento.isEmpty ? Tom.bom : Tom.atencao),
      Indicador('Em carência', '${x.c.emCarencia.length}', sub: 'bloqueiam o embarque', tom: x.c.emCarencia.isEmpty ? Tom.bom : Tom.ruim),
      Indicador('Custo sanitário', moeda(registros.fold<double>(0, (a, r) => a + n(r['custo'])))),
      Indicador('Mortes', '${t.mortos}', sub: '${nf(t.mortalidade)}% dos entrados', tom: t.mortalidade > 1.5 ? Tom.ruim : Tom.neutro),
    ]),
    Secao('Ocorrências sanitárias', total: registros.length, acoes: [
      x.novo('Ocorrência', () => x.editar('sanidade', 'Ocorrência sanitária', camposSanidade, null, {'data': x.c.hoje.toIso8601String().substring(0, 10), 'status': 'Em tratamento'})),
    ]),
    Grade<Reg>(
        linhas: registros,
        acoes: (r) => [
              if (r['status'] == 'Em tratamento')
                IconButton(
                    tooltip: 'Encerrar tratamento',
                    icon: const Icon(Icons.check_circle_outline),
                    onPressed: () async {
                      if (!await x.confirmar('Encerrar o tratamento?')) return;
                      x.avisar(await x.servico.salvar('confinamento/sanidade', id(r['id']), {...r, 'status': 'Encerrado'}));
                      await x.recarregar();
                    }),
              ...x.linha('sanidade', 'Ocorrência sanitária', camposSanidade, r),
            ],
        colunas: [
          Coluna.texto('Data', (r) => dataBr(data(r['data']))),
          Coluna.texto('Lote', (r) => x.codigoDoLote(r['loteId'])),
          Coluna.texto('Brinco', (r) => '${r['brinco'] ?? '-'}'),
          Coluna.texto('Diagnóstico', (r) => '${r['diagnostico'] ?? r['sintoma'] ?? '-'}'),
          Coluna.texto('Medicamento', (r) => '${r['medicamento'] ?? '-'} ${r['dose'] ?? ''}'),
          Coluna.texto('Liberação', (r) {
            final d = data(r['data']);
            return d == null || n(r['carenciaDias']) == 0 ? '-' : dataBr(d.add(Duration(days: n(r['carenciaDias']).toInt())));
          }),
          Coluna.texto('Retorno', (r) => dataBr(data(r['retorno']))),
          Coluna('Situação', (r) => selo('${r['status'] ?? 'Encerrado'}')),
        ]),
    Secao('Mortalidade', total: mortes.length),
    const Text('A morte é registrada em Rebanho > Movimentos > Morte, que gera a NF-e de baixa.'),
    Grade<Reg>(linhas: mortes, colunas: [
      Coluna.texto('Data', (m) => dataBr(data(m['data']))),
      Coluna.texto('Lote', (m) => x.codigoDoLote(m['loteId'])),
      Coluna.texto('Cabeças', (m) => '${-n(m['quantidade']).toInt()}', numero: true),
      Coluna.texto('Causa', (m) => '${m['observacao'] ?? '-'}'),
    ]),
  ];
}
