/// As 7 telas do prototipo de gestao leiteira.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/pecuaria_service.dart';
import '../../utils/app_logger.dart';
import '../pecuaria_telas.dart';
import 'confinamento_base.dart';
import 'confinamento_modelo.dart' show Reg, n, id, data;
import 'leite_modelo.dart';
import 'pecuaria_kit.dart';

class CtxLeite extends CtxBase {
  final Leite m;
  final void Function(String tela) irPara;
  CtxLeite(BuildContext context, this.m, PecuariaService servico,
      Future<void> Function() recarregar, this.irPara)
      : super(context, servico, recarregar, recursosLeite, m.dados);

  String animal(dynamic pk) {
    for (final a in lista('animais')) {
      if (id(a['id']) == id(pk)) return '${a['brinco']}';
    }
    return '-';
  }

  String grupo(dynamic pk) {
    for (final l in lista('lotes')) {
      if (id(l['id']) == id(pk)) return '${l['codigo']}';
    }
    return '-';
  }

  String get hojeIso => m.hoje.toIso8601String().substring(0, 10);
}

// ----------------------------------------------------------------- formularios
const _data = Campo('data', 'Data (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true);
const _litros = Campo('litros', 'Litros', tipo: Tipo.decimal, obrigatorio: true);
const _periodo = Campo('periodo', 'Ordenha', tipo: Tipo.opcoes, opcoes: ['MANHÃ', 'TARDE', 'NOITE', 'DIA']);
const _grupo = Campo('loteId', 'Grupo', tipo: Tipo.referencia, recurso: 'rebanho/lotes', obrigatorio: true);
const _animal = Campo('animalId', 'Vaca', tipo: Tipo.referencia, recurso: 'rebanho/animais', obrigatorio: true);
const _modalidade = Campo('modalidade', 'Modalidade', tipo: Tipo.opcoes, opcoes: ['INDIVIDUAL', 'GRUPO', 'TANQUE'], obrigatorio: true);

const camposIndividual = [_data, _animal, _periodo, _litros, _modalidade];
const camposGrupo = [_data, _grupo, _periodo, _litros, Campo('vacas', 'Vacas ordenhadas', tipo: Tipo.inteiro), _modalidade];
const camposTanque = [_data, _periodo, _litros, Campo('vacas', 'Vacas ordenhadas', tipo: Tipo.inteiro), _modalidade];
const camposDestinacao = [
  _data,
  Campo('destino', 'Destino', tipo: Tipo.opcoes, opcoes: ['VENDA', 'BEZERRA', 'DESCARTE', 'CONSUMO'], obrigatorio: true),
  _litros,
];
const camposLactacao = [
  _animal,
  Campo('numero', 'Número da lactação', tipo: Tipo.inteiro),
  Campo('parto', 'Parto (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true),
  Campo('secagemPrevista', 'Secagem prevista (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('secagem', 'Secagem (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('obs', 'Observação'),
];
const camposMovimentarGrupo = [
  Campo('loteId', 'Novo grupo', tipo: Tipo.referencia, recurso: 'rebanho/lotes', obrigatorio: true),
];
const camposGrupoLeite = [
  Campo('codigo', 'Código', obrigatorio: true),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['LEITE'], obrigatorio: true),
];
const _analise = [
  Campo('gordura', 'Gordura (%)', tipo: Tipo.decimal),
  Campo('proteina', 'Proteína (%)', tipo: Tipo.decimal),
  Campo('lactose', 'Lactose (%)', tipo: Tipo.decimal),
  Campo('ccs', 'CCS (mil/mL)', tipo: Tipo.inteiro),
  Campo('cbt', 'CBT (mil UFC/mL)', tipo: Tipo.inteiro),
  Campo('laboratorio', 'Laboratório'),
];
const camposLaudoTanque = [_data, ..._analise];
const camposLaudoVaca = [_data, _animal, ..._analise];
const camposFaixa = [
  Campo('indicador', 'Indicador', tipo: Tipo.opcoes, opcoes: ['CCS', 'CBT', 'GORDURA', 'PROTEINA'], obrigatorio: true),
  Campo('de', 'De', tipo: Tipo.decimal),
  Campo('ate', 'Até', tipo: Tipo.decimal),
  Campo('ajusteLitro', 'Bônus (+) ou desconto (−) por litro', tipo: Tipo.decimal, obrigatorio: true),
];
const camposMetas = [
  Campo('precoLitro', 'Preço base do litro (R\$)', tipo: Tipo.decimal),
  Campo('metaCcs', 'Meta de CCS (mil/mL)', tipo: Tipo.inteiro),
  Campo('metaCbt', 'Meta de CBT (mil UFC/mL)', tipo: Tipo.inteiro),
  Campo('metaDescarte', 'Descarte máximo (%)', tipo: Tipo.decimal),
];
const _naturezas = ['Alimentação', 'Mão de obra', 'Energia e água', 'Sanidade', 'Reprodução', 'Máquinas e combustível', 'Depreciação', 'Pró-labore', 'Outros'];
const camposCustoLeite = [
  Campo('competencia', 'Competência (AAAA-MM)', obrigatorio: true),
  Campo('natureza', 'Natureza', tipo: Tipo.opcoes, opcoes: _naturezas, obrigatorio: true),
  Campo('classe', 'Classe', tipo: Tipo.opcoes, opcoes: ['Desembolso', 'Depreciação', 'Pró-labore'], obrigatorio: true),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('valor', 'Valor (R\$)', tipo: Tipo.decimal, obrigatorio: true),
];
const camposRateio = [
  Campo('natureza', 'Natureza', tipo: Tipo.opcoes, opcoes: _naturezas, obrigatorio: true),
  Campo('criterio', 'Critério', tipo: Tipo.opcoes, opcoes: ['Percentual fixo', 'Horas trabalhadas', 'Área ocupada', 'Unidade animal', 'Consumo medido']),
  Campo('percentualLeite', 'Parte do leite (%)', tipo: Tipo.decimal, obrigatorio: true),
];

Future<void> _editarPolitica(CtxLeite x) => x.editar(
    'politicas',
    'Metas e preço do leite',
    camposMetas,
    x.m.politica.isEmpty ? null : x.m.politica,
    {'modo': 'PRODUTIVO', 'metaCcs': x.m.metaCcs.round(), 'metaCbt': x.m.metaCbt.round(), 'metaDescarte': x.m.metaDescarte});

Future<void> _importarCsv(CtxLeite x, String recurso) async {
  try {
    final arquivo = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt'], withData: true);
    final bytes = arquivo?.files.single.bytes;
    if (bytes == null) return;
    final erro = await x.servico.agir('leite/$recurso/importar', corpo: {'csv': utf8.decode(bytes, allowMalformed: true)});
    x.avisar(erro ?? 'Arquivo importado.');
    await x.recarregar();
  } catch (e, pilha) {
    AppLogger.i.error('Leite: falha ao importar CSV: $e', pilha);
    x.avisar('Nao foi possivel ler o arquivo.');
  }
}

/// Abas internas de uma tela.
class _Abas extends StatelessWidget {
  final Map<String, List<Widget> Function()> abas;
  const _Abas(this.abas);

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: abas.length,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TabBar(isScrollable: true, tabs: [for (final t in abas.keys) Tab(text: t)]),
          Builder(builder: (context) {
            final controle = DefaultTabController.of(context);
            return AnimatedBuilder(
                animation: controle,
                builder: (_, __) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: abas.values.elementAt(controle.index)()));
          }),
        ]),
      );
}

String _l(num v) => '${nf(v, 0)} L';
String _rs(double v) => 'R\$ ${nf(v, 4)}';

// ---------------------------------------------------------------- 1. painel
List<Widget> telaPainelLeite(CtxLeite x) {
  final m = x.m;
  final dias = m.diasDoMes;
  return [
    Faixa([
      Indicador('Produção do dia', _l(m.producaoHoje), destaque: true, sub: dataBr(m.hoje)),
      Indicador('Produção da competência', _l(m.producaoMes), sub: '${dias.length} dias apontados'),
      Indicador('Volume comercializado', _l(m.destinado('VENDA'))),
      Indicador('Vacas em lactação', '${m.lactantes.length}', sub: '${m.secas.length} secas'),
      Indicador('Litros por vaca lactante', '${nf(m.litrosVacaDia, 1)} L/dia'),
      Indicador('DEL médio do rebanho', '${nf(m.delMedio, 0)} dias', sub: 'dias em lactação'),
    ]),
    const SizedBox(height: 8),
    Faixa([
      Indicador('Custo alimentar por litro', _rs(m.porLitro(m.alimentacao)), destaque: true),
      Indicador('COE por litro', _rs(m.porLitro(m.coe)), sub: 'custo operacional efetivo'),
      Indicador('COT por litro', _rs(m.porLitro(m.cot)), destaque: true, sub: 'com depreciação e pró-labore'),
      Indicador('Margem por litro', _rs(m.porLitro(m.margemCot)), tom: m.margemCot >= 0 ? Tom.bom : Tom.ruim),
    ]),
    const SizedBox(height: 8),
    Lado([
      Cartao('Produção diária',
          child: GraficoLinhas(
              rotulos: [for (final d in dias) dataBr(data(d.key))],
              series: [Serie('Litros', [for (final d in dias) d.value])])),
      Cartao('Curva de lactação do rebanho',
          sub: 'Média por vaca em cada mês de lactação.',
          child: GraficoLinhas(
              rotulos: [for (final c in m.curva()) '${c.mes}º mês'],
              series: [Serie('L/vaca/dia', [for (final c in m.curva()) c.litros])])),
    ]),
    Secao('Alertas', total: m.alertas.length),
    if (m.alertas.isEmpty) const Text('Nenhum alerta na competência.'),
    for (final a in m.alertas)
      Card(
        child: ListTile(
          leading: Icon(Icons.warning_amber, color: corDoTom(x.context, a.grau == 'alto' ? Tom.ruim : Tom.atencao)),
          title: Text(a.titulo),
          subtitle: Text(a.detalhe),
          trailing: TextButton(onPressed: () => x.irPara(a.tela), child: const Text('Abrir rotina')),
        ),
      ),
  ];
}

// ---------------------------------------------------------------- 2. portal
List<Widget> telaPortal(CtxLeite x) {
  List<Reg> doNivel(String nivel) => x.lista('producoes').where((p) => '${p['modalidade'] ?? 'TANQUE'}' == nivel).toList()
    ..sort((a, b) => '${b['data']}'.compareTo('${a['data']}'));
  List<Widget> apontamento(String nivel, String titulo, List<Campo> campos, List<Coluna<Reg>> extras) => [
        Secao(titulo, total: doNivel(nivel).length, acoes: [
          x.novo('Apontar', () => x.editar('producoes', titulo, campos, null, {'data': x.hojeIso, 'modalidade': nivel})),
        ]),
        Grade<Reg>(linhas: doNivel(nivel), acoes: (p) => x.linha('producoes', 'Produção', campos, p), colunas: [
          Coluna.texto('Data', (p) => dataBr(data(p['data']))),
          ...extras,
          Coluna.texto('Ordenha', (p) => '${p['periodo'] ?? '-'}'),
          Coluna.texto('Litros', (p) => nf(n(p['litros']), 1), numero: true),
        ]),
      ];
  return [
    _Abas({
      'Controle leiteiro individual': () => apontamento('INDIVIDUAL', 'Controle leiteiro individual', camposIndividual, [Coluna.texto('Vaca', (p) => x.animal(p['animalId']))]),
      'Produção por grupo': () => apontamento('GRUPO', 'Apontamento de produção por grupo', camposGrupo, [
            Coluna.texto('Grupo', (p) => x.grupo(p['loteId'])),
            Coluna.texto('Vacas', (p) => '${p['vacas'] ?? '-'}', numero: true),
          ]),
      'Produção total do tanque': () => apontamento('TANQUE', 'Apontamento de produção do tanque', camposTanque, [Coluna.texto('Vacas', (p) => '${p['vacas'] ?? '-'}', numero: true)]),
      'Importação e integração': () => [
            const Secao('Importação de volumes'),
            Cartao('Modelo CSV',
                sub: 'Primeira linha com os nomes das colunas.',
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SelectableText('data;litros;periodo\n${'2026-12-01'};1250,5;MANHÃ'),
                  const SizedBox(height: 8),
                  FilledButton.icon(onPressed: () => _importarCsv(x, 'producoes'), icon: const Icon(Icons.upload_file), label: const Text('Importar CSV')),
                  const SizedBox(height: 8),
                  const Text('Arquivos de DeLaval, GEA e BouMatic devem ser exportados em CSV neste formato.'),
                ])),
          ],
    }),
  ];
}

// ------------------------------------------------------------ 3. destinacao
List<Widget> telaDestinacao(CtxLeite x) {
  final m = x.m;
  final registros = x.lista('destinacoes').where((d) => '${d['data']}'.startsWith(m.competencia)).toList()
    ..sort((a, b) => '${b['data']}'.compareTo('${a['data']}'));
  final dias = m.conciliacao.where((d) => d['data'] != 'TOTAL DO MES').toList();
  return [
    Faixa([
      Indicador('Produção total', _l(m.producaoMes), destaque: true),
      for (final d in destinos.entries) Indicador(d.value, _l(m.destinado(d.key))),
      Indicador('Diferença a conciliar', _l(m.diferenca), tom: m.diferenca.abs() < 1 ? Tom.bom : Tom.atencao),
    ]),
    _Abas({
      'Conciliação diária': () => [
            Secao('Destinação do leite', total: registros.length, acoes: [
              x.novo('Destinar', () => x.editar('destinacoes', 'Destinação do leite', camposDestinacao, null, {'data': x.hojeIso, 'destino': 'VENDA'})),
            ]),
            Grade<Reg>(linhas: registros, acoes: (d) => x.linha('destinacoes', 'Destinação', camposDestinacao, d), colunas: [
              Coluna.texto('Data', (d) => dataBr(data(d['data']))),
              Coluna.texto('Destino', (d) => destinos['${d['destino']}'] ?? '${d['destino']}'),
              Coluna.texto('Litros', (d) => nf(n(d['litros']), 1), numero: true),
            ]),
            const Secao('Conciliação do período'),
            Grade<Reg>(linhas: dias, colunas: [
              Coluna.texto('Data', (d) => dataBr(data(d['data']))),
              Coluna.texto('Produzido', (d) => nf(n(d['produzido']), 0), numero: true),
              Coluna.texto('Destinado', (d) => nf(n(d['destinado']), 0), numero: true),
              Coluna.texto('Diferença', (d) => nf(n(d['diferenca']), 0), numero: true),
              Coluna('Situação', (d) => selo(n(d['diferenca']).abs() < 1 ? 'Resolvida' : 'Aberta')),
            ]),
          ],
      'Visão mensal': () => [
            const SizedBox(height: 8),
            Cartao('Destino do volume da competência',
                child: Column(children: [
                  for (final d in destinos.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('${d.value} · ${_l(m.destinado(d.key))}'),
                        Barra(m.producaoMes > 0 ? (m.destinado(d.key) * 100 / m.producaoMes).round() : 0, tom: Tom.bom),
                      ]),
                    ),
                ])),
          ],
      'Política de estoque': () => [
            const Secao('Política de estoque'),
            const Cartao('Somente controle produtivo',
                child: Text('O estoque do leite muda pelas NF-e de saída. A geração automática de movimentação a partir da produção ainda não está disponível.')),
          ],
    }),
  ];
}

// ------------------------------------------------------------- 4. lactacoes
List<Widget> telaLactacoes(CtxLeite x) {
  final m = x.m;
  final gruposLeite = x.lista('lotes').where((l) => l['tipo'] == 'LEITE').toList();
  return [
    Faixa([
      Indicador('Vacas em lactação', '${m.lactantes.length}', destaque: true),
      Indicador('Vacas secas', '${m.secas.length}'),
      Indicador('Pré-parto', '${m.preParto}', sub: 'entram em lactação em breve'),
      Indicador('Cria e recria', '${m.recria}', sub: 'bezerras e novilhas'),
      Indicador('DEL médio', '${nf(m.delMedio, 0)} dias'),
      Indicador('Litros por vaca/dia', nf(m.litrosVacaDia, 1)),
    ]),
    _Abas({
      'Controle de lactação': () => [
            Secao('Lactações', total: m.vacas.length, acoes: [
              x.novo('Lactação', () => x.editar('lactacoes', 'Lactação', camposLactacao)),
            ]),
            Grade<Vaca>(
                linhas: m.vacas,
                acoes: (v) => [
                      if (!v.seca)
                        TextButton(onPressed: () => x.editar('lactacoes', 'Secagem de vaca', camposLactacao, {...v.lactacao, 'secagem': x.hojeIso}), child: const Text('Secar')),
                      TextButton(
                          onPressed: () => x.formulario('Movimentação entre grupos produtivos', camposMovimentarGrupo, {'loteId': v.animal['loteId']},
                              (dados) => x.servico.salvar('rebanho/animais', id(v.animal['id']), {...v.animal, ...dados})),
                          child: const Text('Mudar grupo')),
                      ...x.linha('lactacoes', 'Lactação', camposLactacao, v.lactacao),
                    ],
                colunas: [
                  Coluna.texto('Vaca', (v) => v.brinco),
                  Coluna.texto('Lactação', (v) => '${v.lactacao['numero'] ?? '-'}', numero: true),
                  Coluna.texto('Parto', (v) => dataBr(data(v.lactacao['parto']))),
                  Coluna.texto('DEL', (v) => '${v.del}', numero: true),
                  Coluna.texto('Grupo', (v) => x.grupo(v.animal['loteId'])),
                  Coluna.texto('Secagem prevista', (v) => dataBr(data(v.lactacao['secagemPrevista']))),
                  Coluna('Situação', (v) => Selo(v.seca ? 'Seca' : 'Em lactação', tom: v.seca ? Tom.neutro : Tom.bom)),
                ]),
          ],
      'Grupos produtivos': () => [
            Secao('Grupos produtivos', total: gruposLeite.length, acoes: [
              x.novo('Grupo', () => x.formulario('Novo grupo', camposGrupoLeite, {'tipo': 'LEITE'}, (d) => x.servico.salvar('rebanho/lotes', null, d))),
            ]),
            Grade<Reg>(linhas: gruposLeite, colunas: [
              Coluna.texto('Grupo', (g) => '${g['codigo']} — ${g['descricao']}'),
              Coluna.texto('Vacas em lactação', (g) => '${m.lactantes.where((v) => id(v.animal['loteId']) == id(g['id'])).length}', numero: true),
              Coluna.texto('Animais', (g) => '${x.lista('animais').where((a) => id(a['loteId']) == id(g['id'])).length}', numero: true),
            ]),
          ],
      'Curva de lactação': () => [
            const SizedBox(height: 8),
            Cartao('Curva de lactação',
                sub: 'Calculada pelo controle leiteiro individual.',
                child: GraficoLinhas(
                    rotulos: [for (final c in m.curva()) '${c.mes}º mês'],
                    series: [Serie('L/vaca/dia', [for (final c in m.curva()) c.litros])])),
          ],
    }),
  ];
}

// ---------------------------------------------------------------- 5. laudos
List<Widget> telaLaudos(CtxLeite x) {
  final m = x.m;
  final ccs = m.media('ccs'), cbt = m.media('cbt'), gordura = m.media('gordura'), proteina = m.media('proteina');
  final tanque = m.laudosDoTanque;
  List<Widget> grade(String titulo, List<Reg> linhas, List<Campo> campos, List<Coluna<Reg>> extras) => [
        Secao(titulo, total: linhas.length, acoes: [
          x.novo('Novo laudo', () => x.editar('laudos', 'Novo laudo laboratorial', campos, null, {'data': x.hojeIso})),
          OutlinedButton(onPressed: () => _importarCsv(x, 'laudos'), child: const Text('Importar laudos por CSV')),
        ]),
        Grade<Reg>(linhas: linhas.reversed.toList(), acoes: (l) => x.linha('laudos', 'Laudo', campos, l), colunas: [
          Coluna.texto('Data', (l) => dataBr(data(l['data']))),
          ...extras,
          Coluna.texto('Gordura %', (l) => l['gordura'] == null ? '-' : nf(n(l['gordura'])), numero: true),
          Coluna.texto('Proteína %', (l) => l['proteina'] == null ? '-' : nf(n(l['proteina'])), numero: true),
          Coluna.texto('CCS', (l) => '${l['ccs'] ?? '-'}', numero: true),
          Coluna.texto('CBT', (l) => '${l['cbt'] ?? '-'}', numero: true),
          Coluna('Situação', (l) => Selo(n(l['ccs']) > m.metaCcs || n(l['cbt']) > m.metaCbt ? 'Acima da meta' : 'Na meta',
              tom: n(l['ccs']) > m.metaCcs || n(l['cbt']) > m.metaCbt ? Tom.ruim : Tom.bom)),
        ]),
      ];
  return [
    Faixa([
      Indicador('CCS do tanque', ccs == null ? '—' : nf(ccs, 0), sub: 'meta ${nf(m.metaCcs, 0)} mil/mL', destaque: true, tom: (ccs ?? 0) > m.metaCcs ? Tom.ruim : Tom.bom),
      Indicador('CPP / CBT', cbt == null ? '—' : nf(cbt, 0), sub: 'meta ${nf(m.metaCbt, 0)} mil UFC/mL', tom: (cbt ?? 0) > m.metaCbt ? Tom.ruim : Tom.bom),
      Indicador('Gordura', gordura == null ? '—' : '${nf(gordura)}%'),
      Indicador('Proteína', proteina == null ? '—' : '${nf(proteina)}%'),
      Indicador('Bônus / desconto', _rs(m.ajusteQualidade), sub: 'por litro', tom: m.ajusteQualidade < 0 ? Tom.ruim : Tom.neutro),
    ]),
    _Abas({
      'Análises de tanque': () => grade('Laudos de tanque', tanque, camposLaudoTanque, [Coluna.texto('Laboratório', (l) => '${l['laboratorio'] ?? '-'}')]),
      'Análises individuais': () => grade('Laudos individuais', x.lista('laudos').where((l) => l['animalId'] != null).toList()..sort((a, b) => '${a['data']}'.compareTo('${b['data']}')), camposLaudoVaca, [Coluna.texto('Vaca', (l) => x.animal(l['animalId']))]),
      'Histórico e indicadores': () => [
            const SizedBox(height: 8),
            Lado([
              Cartao('CCS e CBT do tanque',
                  child: GraficoLinhas(rotulos: [for (final l in tanque) dataBr(data(l['data']))], series: [
                    Serie('CCS', [for (final l in tanque) n(l['ccs'])]),
                    Serie('CBT', [for (final l in tanque) n(l['cbt'])]),
                  ])),
              Cartao('Gordura e proteína',
                  child: GraficoLinhas(rotulos: [for (final l in tanque) dataBr(data(l['data']))], series: [
                    Serie('Gordura %', [for (final l in tanque) n(l['gordura'])]),
                    Serie('Proteína %', [for (final l in tanque) n(l['proteina'])]),
                  ])),
            ]),
          ],
      'Qualidade e remuneração': () => [
            Secao('Faixas de remuneração', total: x.lista('faixas').length, acoes: [
              x.novo('Faixa', () => x.editar('faixas', 'Faixa de remuneração', camposFaixa)),
              OutlinedButton(onPressed: () => _editarPolitica(x), child: const Text('Metas e preço')),
            ]),
            Grade<Reg>(linhas: x.lista('faixas'), acoes: (f) => x.linha('faixas', 'Faixa', camposFaixa, f), colunas: [
              Coluna.texto('Indicador', (f) => '${f['indicador']}'),
              Coluna.texto('De', (f) => f['de'] == null ? '-' : nf(n(f['de'])), numero: true),
              Coluna.texto('Até', (f) => f['ate'] == null ? '-' : nf(n(f['ate'])), numero: true),
              Coluna.texto('Por litro', (f) => _rs(n(f['ajusteLitro'])), numero: true),
              Coluna('Na competência', (f) => m.remuneracao.any((r) => r.faixa['id'] == f['id']) ? const Selo('Aplicada', tom: Tom.bom) : const Text('-')),
            ]),
          ],
    }),
  ];
}

// ---------------------------------------------------------------- 6. custos
List<Widget> telaCustosLeite(CtxLeite x) {
  final m = x.m;
  final custos = m.custosDoMes;
  final fechada = m.apuracao['status'] == 'FECHADA';
  final porNatureza = <String, double>{};
  for (final c in custos) {
    porNatureza['${c['natureza'] ?? 'Outros'}'] = (porNatureza['${c['natureza'] ?? 'Outros'}'] ?? 0) + n(c['valor']);
  }
  Future<void> apuracao(String acao, String pergunta) async {
    if (!await x.confirmar(pergunta)) return;
    x.avisar(await x.servico.agir('leite/apuracao/$acao', parametros: {'competencia': m.competencia}));
    await x.recarregar();
  }

  return [
    Faixa([
      Indicador('Litros produzidos', _l(m.litros), destaque: true),
      Indicador('Alimentação', moeda(m.alimentacao)),
      Indicador('COE', moeda(m.coe), sub: '${_rs(m.porLitro(m.coe))} por litro'),
      Indicador('COT', moeda(m.cot), destaque: true, sub: '${_rs(m.porLitro(m.cot))} por litro'),
      Indicador('Situação', fechada ? 'Fechada' : 'Aberta', tom: fechada ? Tom.bom : Tom.atencao),
    ]),
    _Abas({
      'Custos de origem': () => [
            Secao('Custos lançados em ${m.competencia}', total: custos.length, acoes: [
              x.novo('Lançar', () => x.editar('custos', 'Lançamento de custo', camposCustoLeite, null, {'competencia': m.competencia, 'classe': 'Desembolso'})),
            ]),
            Grade<Reg>(linhas: custos, acoes: (c) => x.linha('custos', 'Custo', camposCustoLeite, c), colunas: [
              Coluna.texto('Natureza', (c) => '${c['natureza'] ?? '-'}'),
              Coluna.texto('Classe', (c) => '${c['classe'] ?? 'Desembolso'}'),
              Coluna.texto('Descrição', (c) => '${c['descricao']}'),
              Coluna.texto('Valor', (c) => moeda(n(c['valor'])), numero: true),
            ]),
          ],
      'Conciliação': () => [
            const Secao('Conciliação dos custos'),
            Grade<MapEntry<String, double>>(linhas: porNatureza.entries.toList(), colunas: [
              Coluna.texto('Natureza', (e) => e.key),
              Coluna.texto('Lançado', (e) => moeda(e.value), numero: true),
              Coluna.texto('Parte do leite', (e) => '${nf(m.percentualDoLeite(e.key) * 100, 0)}%', numero: true),
              Coluna.texto('No leite', (e) => moeda(e.value * m.percentualDoLeite(e.key)), numero: true),
              Coluna.texto('Outras atividades', (e) => moeda(e.value * (1 - m.percentualDoLeite(e.key))), numero: true),
            ]),
          ],
      'Critérios de rateio': () => [
            Secao('Critérios de rateio', total: x.lista('rateios').length, acoes: [
              x.novo('Critério', () => x.editar('rateios', 'Critério de rateio', camposRateio)),
            ]),
            const Text('Sem critério cadastrado, a natureza vai 100% para o leite. A alimentação não é rateada.'),
            Grade<Reg>(linhas: x.lista('rateios'), acoes: (r) => x.linha('rateios', 'Critério de rateio', camposRateio, r), colunas: [
              Coluna.texto('Natureza', (r) => '${r['natureza']}'),
              Coluna.texto('Critério', (r) => '${r['criterio'] ?? '-'}'),
              Coluna.texto('Parte do leite', (r) => '${nf(n(r['percentualLeite']), 1)}%', numero: true),
            ]),
          ],
      'Atividades produtivas': () => [
            const Secao('Atividades produtivas'),
            Grade<({String nome, double valor})>(linhas: [
              (nome: 'Leite', valor: m.cot),
              (nome: 'Outras atividades', valor: porNatureza.entries.fold(0.0, (a, e) => a + e.value * (1 - m.percentualDoLeite(e.key)))),
            ], colunas: [
              Coluna.texto('Atividade', (a) => a.nome),
              Coluna.texto('Custo', (a) => moeda(a.valor), numero: true),
            ]),
          ],
      'Custo por litro': () => [
            const Secao('Custo por litro'),
            Faixa([
              Indicador('Alimentar', _rs(m.porLitro(m.alimentacao))),
              Indicador('COE', _rs(m.porLitro(m.coe))),
              Indicador('COT', _rs(m.porLitro(m.cot)), destaque: true),
              Indicador('Custo apurado no servidor', _rs(n(m.apuracao['custoLitro'])), sub: 'sem rateio'),
            ]),
          ],
      'Memória de cálculo': () => [
            const Secao('Memória de cálculo'),
            Cartao('Competência ${m.competencia}',
                child: Text('Alimentação (tratos e lançamentos): ${moeda(m.alimentacao)}\n'
                    '+ Sanidade do mês: ${moeda(m.sanidadeDoMes)}\n'
                    '+ Demais desembolsos rateados: ${moeda(m.coe - m.alimentacao - m.sanidadeDoMes)}\n'
                    '= COE: ${moeda(m.coe)}\n'
                    '+ Depreciação e pró-labore rateados: ${moeda(m.cot - m.coe)}\n'
                    '= COT: ${moeda(m.cot)}\n'
                    '÷ ${_l(m.litros)} = ${_rs(m.porLitro(m.cot))} por litro')),
          ],
      'Fechamento': () => [
            const Secao('Fechamento'),
            Cartao(fechada ? 'Competência ${m.competencia} fechada' : 'Competência ${m.competencia} aberta',
                sub: 'O fechamento grava litros, custo e receita apurados no servidor. Reabrir só com administrador ou contabilidade.',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: fechada
                      ? OutlinedButton(onPressed: () => apuracao('reabrir', 'Reabrir a apuração de ${m.competencia}?'), child: const Text('Reabrir'))
                      : FilledButton(onPressed: () => apuracao('fechar', 'Confirmar o fechamento de ${m.competencia}?'), child: const Text('Fechar competência')),
                )),
          ],
    }),
  ];
}

// --------------------------------------------------------- 7. rentabilidade
List<Widget> telaRentabilidade(CtxLeite x) => [_Rentabilidade(x)];

class _Rentabilidade extends StatefulWidget {
  final CtxLeite x;
  const _Rentabilidade(this.x);
  @override
  State<_Rentabilidade> createState() => _RentabilidadeState();
}

class _RentabilidadeState extends State<_Rentabilidade> {
  double _preco = 0, _alimentacao = 0, _producao = 0;

  @override
  Widget build(BuildContext context) {
    final x = widget.x, m = x.m;
    final vacas = m.lactantes.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Faixa([
        Indicador('Receita do leite', moeda(m.receita), destaque: true, sub: m.receitaEstimada ? 'estimada pelo preço base' : 'NF-e autorizadas'),
        Indicador('Custo operacional efetivo', moeda(m.coe)),
        Indicador('Custo operacional total', moeda(m.cot)),
        Indicador('Margem sobre o COT', moeda(m.margemCot), tom: m.margemCot >= 0 ? Tom.bom : Tom.ruim),
        Indicador('Margem por litro', _rs(m.porLitro(m.margemCot)), tom: m.margemCot >= 0 ? Tom.bom : Tom.ruim),
      ]),
      _Abas({
        'Resultado da atividade': () => [
              const Secao('Demonstrativo'),
              Grade<(String, double)>(linhas: [
                ('Receita do leite', m.receita),
                ('(−) Alimentação', -m.alimentacao),
                ('(−) Sanidade', -m.sanidadeDoMes),
                ('(−) Demais desembolsos', -(m.coe - m.alimentacao - m.sanidadeDoMes)),
                ('= Margem bruta (receita − COE)', m.receita - m.coe),
                ('(−) Depreciação e pró-labore', -(m.cot - m.coe)),
                ('= Margem sobre o COT', m.margemCot),
              ], colunas: [
                Coluna.texto('Conta', (l) => l.$1),
                Coluna.texto('Valor', (l) => moeda(l.$2), numero: true),
                Coluna.texto('Por litro', (l) => _rs(m.porLitro(l.$2)), numero: true),
              ]),
            ],
        'Margem sobre alimentação': () => [
              const Secao('Margem sobre alimentação (IOFC)'),
              Faixa([
                Indicador('Margem sobre alimentação', moeda(m.iofc), destaque: true),
                Indicador('Por litro', _rs(m.porLitro(m.iofc))),
                Indicador('Por vaca lactante', moeda(vacas > 0 ? m.iofc / vacas : 0)),
              ]),
            ],
        'Comparação entre grupos': () => [
              const Secao('Produção por grupo'),
              Grade<Reg>(linhas: m.grupos, colunas: [
                Coluna.texto('Grupo', (g) => '${g['grupo']}'),
                Coluna.texto('Litros', (g) => nf(n(g['litros']), 0), numero: true),
                Coluna.texto('Vacas (média)', (g) => '${g['vacas'] ?? '-'}', numero: true),
                Coluna.texto('Receita proporcional', (g) => moeda(m.litros > 0 ? m.receita * n(g['litros']) / m.litros : 0), numero: true),
              ]),
            ],
        'Simulações gerenciais': () => [
              const Secao('Simulação da apuração'),
              Cartao('E se...',
                  child: StatefulBuilder(builder: (context, mudar) {
                    final litros = m.litros * (1 + _producao / 100);
                    final precoAtual = m.litros > 0 ? m.receita / m.litros : m.precoLitro;
                    final receita = litros * precoAtual * (1 + _preco / 100);
                    final custo = m.cot + m.alimentacao * _alimentacao / 100;
                    Widget controle(String rotulo, double valor, void Function(double) aplicar) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('$rotulo: ${valor > 0 ? '+' : ''}${nf(valor, 0)}%'),
                          Slider(value: valor, min: -30, max: 30, divisions: 60, label: '${valor.round()}%', onChanged: (v) => mudar(() => aplicar(v))),
                        ]);
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      controle('Preço do litro', _preco, (v) => _preco = v),
                      controle('Custo de alimentação', _alimentacao, (v) => _alimentacao = v),
                      controle('Produção', _producao, (v) => _producao = v),
                      Faixa([
                        Indicador('Receita simulada', moeda(receita)),
                        Indicador('Custo simulado', moeda(custo)),
                        Indicador('Margem simulada', moeda(receita - custo), destaque: true, tom: receita >= custo ? Tom.bom : Tom.ruim),
                        Indicador('Custo por litro', _rs(litros > 0 ? custo / litros : 0)),
                      ]),
                    ]);
                  })),
            ],
      }),
    ]);
  }
}
