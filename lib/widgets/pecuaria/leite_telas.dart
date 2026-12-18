/// As 7 telas do prototipo de gestao leiteira.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/pecuaria_service.dart';
import '../../utils/app_logger.dart';
import '../pecuaria_telas.dart';
import 'confinamento_base.dart';
import 'confinamento_campos.dart' show camposSanidade;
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
const _obs = Campo('obs', 'Observações');
const _modalidade = Campo('modalidade', 'Modalidade', tipo: Tipo.opcoes, opcoes: ['INDIVIDUAL', 'GRUPO', 'TANQUE'], obrigatorio: true);

const camposControle = [
  _data,
  _animal,
  Campo('o1', '1ª ordenha (L)', tipo: Tipo.decimal),
  Campo('o2', '2ª ordenha (L)', tipo: Tipo.decimal),
  Campo('o3', '3ª ordenha (L)', tipo: Tipo.decimal),
  _obs,
];
const camposProducao = [_data, _periodo, _litros, _modalidade, _obs];
const camposGrupo = [_data, _grupo, _periodo, _litros, Campo('vacas', 'Vacas ordenhadas', tipo: Tipo.inteiro), _modalidade, _obs];
const camposTanque = [_data, _periodo, _litros, Campo('vacas', 'Vacas ordenhadas', tipo: Tipo.inteiro), _modalidade, _obs];
const camposPeriodo = [
  Campo('de', 'De (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true),
  Campo('ate', 'Até (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true),
  Campo('litros', 'Litros no período', tipo: Tipo.decimal, obrigatorio: true),
];
const camposDestinacaoDia = [
  _data,
  Campo('VENDA', 'Leite comercializado (L)', tipo: Tipo.decimal),
  Campo('BEZERRA', 'Leite para as bezerras (L)', tipo: Tipo.decimal),
  Campo('CONSUMO', 'Consumo interno (L)', tipo: Tipo.decimal),
  Campo('DESCARTE', 'Leite descartado (L)', tipo: Tipo.decimal),
  Campo('OUTRA', 'Outras destinações (L)', tipo: Tipo.decimal),
  Campo('motivo', 'Motivo do descarte'),
  _obs,
];
const camposLactacao = [
  _animal,
  Campo('numero', 'Número da lactação', tipo: Tipo.inteiro),
  Campo('parto', 'Data do parto (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true),
  Campo('secagemPrevista', 'Secagem prevista (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('secagem', 'Data de secagem (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('motivoSecagem', 'Motivo da secagem'),
  _obs,
];
const camposSecagem = [
  Campo('secagem', 'Data da secagem (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true),
  Campo('motivoSecagem', 'Motivo', obrigatorio: true),
];
const camposMovimentarGrupo = [
  Campo('paraLoteId', 'Grupo de destino', tipo: Tipo.referencia, recurso: 'rebanho/lotes', obrigatorio: true),
  _data,
  Campo('motivo', 'Motivo'),
];
const camposGrupoLeite = [
  Campo('codigo', 'Código', obrigatorio: true),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['LEITE'], obrigatorio: true),
  Campo('atividade', 'Atividade', tipo: Tipo.opcoes, opcoes: ['Lactação', 'Secas e pré-parto', 'Cria e recria']),
  Campo('ordenhas', 'Ordenhas por dia', tipo: Tipo.inteiro),
  Campo('metaLitros', 'Meta (L/vaca/dia)', tipo: Tipo.decimal),
];
const _analise = [
  Campo('tipo', 'Tipo de análise', tipo: Tipo.opcoes, opcoes: ['Composição e qualidade', 'CCS', 'CPP/CBT', 'Resíduos']),
  Campo('laboratorio', 'Laboratório'),
  Campo('identificador', 'Identificador do laudo'),
  Campo('dtResultado', 'Data do resultado (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('amostra', 'Identificação da amostra'),
  Campo('responsavel', 'Responsável'),
  Campo('ccs', 'CCS (mil/mL)', tipo: Tipo.inteiro),
  Campo('cbt', 'CPP/CBT (mil UFC/mL)', tipo: Tipo.inteiro),
  Campo('gordura', 'Gordura (%)', tipo: Tipo.decimal),
  Campo('proteina', 'Proteína (%)', tipo: Tipo.decimal),
  Campo('lactose', 'Lactose (%)', tipo: Tipo.decimal),
  Campo('solidos', 'Sólidos totais (%)', tipo: Tipo.decimal),
  Campo('esd', 'ESD (%)', tipo: Tipo.decimal),
  Campo('ureia', 'Ureia (mg/dL)', tipo: Tipo.decimal),
  Campo('residuos', 'Resíduos de medicamento', tipo: Tipo.opcoes, opcoes: ['Não detectado', 'Detectado']),
  _obs,
];
const camposLaudoTanque = [Campo('data', 'Data da coleta (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true), ..._analise];
const camposLaudoVaca = [Campo('data', 'Data da coleta (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true), _animal, ..._analise];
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
  Campo('percentualLeite', 'Entra no custo do leite (%)', tipo: Tipo.decimal, obrigatorio: true),
];

// ------------------------------------------------------------------- utilidades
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

/// Um registro por ordenha preenchida; ao editar, substitui as do mesmo dia e vaca.
Future<void> _controleDoDia(CtxLeite x, [Reg inicial = const {}, List<Reg> antigos = const []]) => x.formulario(
        'Controle leiteiro individual', camposControle, {'data': x.hojeIso, ...inicial}, (d) async {
      if (['o1', 'o2', 'o3'].any((o) => n(d[o]) < 0)) return 'Litros não podem ser negativos.';
      if (['o1', 'o2', 'o3'].every((o) => n(d[o]) <= 0)) return 'Informe ao menos uma ordenha.';
      for (var o = 1; o <= 3; o++) {
        final doTurno = antigos.where((p) => Leite.ordenha(p) == o).toList();
        final litros = n(d['o$o']);
        for (var i = litros > 0 ? 1 : 0; i < doTurno.length; i++) {
          final erro = await x.servico.excluir('leite/producoes', id(doTurno[i]['id'])!);
          if (erro != null) return erro;
        }
        if (litros <= 0) continue;
        final erro = await x.servico.salvar('leite/producoes', doTurno.isEmpty ? null : id(doTurno.first['id']), {
          if (doTurno.isNotEmpty) ...doTurno.first,
          'data': d['data'],
          'animalId': d['animalId'],
          'periodo': const ['MANHÃ', 'TARDE', 'NOITE'][o - 1],
          'litros': litros,
          'obs': d['obs'],
          'modalidade': 'INDIVIDUAL',
        });
        if (erro != null) return erro;
      }
      return null;
    });

/// Um lancamento unico grava um registro por destino preenchido.
Future<void> _destinarDia(CtxLeite x, [String? dia, List<Reg> atuais = const []]) {
  List<Reg> de(String destino) => atuais.where((r) => '${r['destino']}' == destino).toList();

  return x.formulario('Destinação do leite', camposDestinacaoDia, {
    'data': dia ?? x.hojeIso,
    // Soma o dia: pode haver mais de um lancamento por destino.
    for (final d in destinos.keys)
      if (de(d).isNotEmpty) d: de(d).fold<double>(0, (a, r) => a + n(r['litros'])),
    'motivo': de('DESCARTE').map((r) => r['motivo']).whereType<String>().join('; '),
    'obs': atuais.isEmpty ? null : atuais.first['obs'],
  }, (dados) async {
    if (destinos.keys.any((k) => n(dados[k]) < 0)) return 'Litros não podem ser negativos.';
    if (n(dados['DESCARTE']) > 0 && '${dados['motivo'] ?? ''}'.trim().isEmpty) {
      return 'Informe o motivo do descarte.';
    }
    for (final destino in destinos.keys) {
      // Grava o total no primeiro lancamento e apaga os demais do mesmo destino.
      final antigos = de(destino), litros = n(dados[destino]);
      // Total, data e motivo iguais: nao junta os lancamentos a toa.
      if (antigos.length > 1 &&
          dados['data'] == dia &&
          litros == antigos.fold<double>(0, (a, r) => a + n(r['litros'])) &&
          (destino != 'DESCARTE' || dados['motivo'] == antigos.map((r) => r['motivo']).whereType<String>().join('; '))) {
        continue;
      }
      String? erro;
      if (litros > 0) {
        erro = await x.servico.salvar('leite/destinacoes', antigos.isEmpty ? null : id(antigos.first['id']), {
          'data': dados['data'],
          'destino': destino,
          'litros': litros,
          if (destino == 'DESCARTE') 'motivo': dados['motivo'],
          'obs': dados['obs'],
        });
      }
      for (final r in antigos.skip(litros > 0 ? 1 : 0)) {
        erro ??= await x.servico.excluir('leite/destinacoes', id(r['id'])!);
      }
      if (erro != null) return erro;
    }
    return null;
  });
}

Future<void> _volumePorPeriodo(CtxLeite x) => x.formulario('Lançamento de volume por período', camposPeriodo, const {}, (d) async {
      final de = data(d['de']), ate = data(d['ate']);
      final dias = de == null || ate == null ? 0 : ate.difference(de).inDays + 1;
      if (dias < 1 || dias > 62) return 'Período de 1 a 62 dias.';
      final porDia = double.parse((n(d['litros']) / dias).toStringAsFixed(2));
      for (var i = 0; i < dias; i++) {
        final dia = DateTime(de!.year, de.month, de.day + i).toIso8601String().substring(0, 10);
        final erro = await x.servico.salvar('leite/producoes', null, {'data': dia, 'litros': porDia, 'periodo': 'DIA', 'modalidade': 'TANQUE', 'obs': 'Lançamento por período'});
        if (erro != null) return erro;
      }
      return null;
    });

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
String _mes(String c) => '${c.substring(5)}/${c.substring(0, 4)}';
String _opc(dynamic v, [int casas = 2]) => v == null ? '-' : nf(n(v), casas);

/// Barras horizontais de participacao.
Widget _participacao(String titulo, Map<String, double> valores, String Function(double) formato) {
  final total = valores.values.fold(0.0, (a, v) => a + v);
  return Cartao(titulo,
      child: valores.isEmpty
          ? const Text('Sem dados na competência.')
          : Column(children: [
              for (final e in valores.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${e.key} · ${formato(e.value)}'),
                    Barra(total > 0 ? (e.value * 100 / total).round() : 0, tom: Tom.bom),
                  ]),
                ),
            ]));
}

Widget _linhas(String titulo, List<String> rotulos, List<Serie> series) =>
    Cartao(titulo, child: GraficoLinhas(rotulos: rotulos, series: series));

// ---------------------------------------------------------------- 1. painel
List<Widget> telaPainelLeite(CtxLeite x) {
  final m = x.m;
  final dias = m.diasDoMes;
  final meses = m.meses;
  final tanque = m.laudosDoTanque;
  return [
    Faixa([
      Indicador('Produção do dia', _l(m.producaoHoje), destaque: true, sub: dataBr(m.hoje)),
      Indicador('Produção da competência', _l(m.producaoMes), sub: '${dias.length} dias apontados'),
      Indicador('Volume comercializado', _l(m.litrosVendidos)),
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
      _linhas('Evolução diária da produção', [for (final d in dias) dataBr(data(d.key))], [Serie('Litros', [for (final d in dias) d.value])]),
      _linhas('Produção mensal e custo por litro', [for (final h in meses) _mes(h.competencia)], [
        Serie('Litros', [for (final h in meses) h.producaoMes]),
        Serie('COT/L', [for (final h in meses) h.porLitro(h.cot)], fator: 1000),
      ]),
      _participacao('Produção por grupo produtivo', {for (final g in m.grupos) '${g['grupo']}': n(g['litros'])}, _l),
      _participacao('Composição do custo operacional efetivo', m.custoPorNatureza..removeWhere((k, _) => k == 'Depreciação' || k == 'Pró-labore'), moeda),
      _linhas('Evolução de CCS e CBT do tanque', [for (final l in tanque) dataBr(data(l['data']))], [
        Serie('CCS', [for (final l in tanque) n(l['ccs'])]),
        Serie('CBT', [for (final l in tanque) n(l['cbt'])]),
      ]),
    ]),
    Secao('Alertas Gerenciais', total: m.alertas.length),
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
    const Secao('Competências Apuradas'),
    Grade<Leite>(linhas: meses.reversed.toList(), colunas: [
      Coluna.texto('Competência', (h) => _mes(h.competencia)),
      Coluna('Situação', (h) => selo(h.apuracao['status'] == 'FECHADA' ? 'Fechada' : 'Aberta')),
      Coluna.texto('Litros produzidos', (h) => nf(h.producaoMes, 0), numero: true),
      Coluna.texto('Litros vendidos', (h) => nf(h.litrosVendidos, 0), numero: true),
      Coluna.texto('L/vaca/dia', (h) => nf(h.litrosVacaDia, 1), numero: true),
      Coluna.texto('COE/L', (h) => _rs(h.porLitro(h.coe)), numero: true),
      Coluna.texto('COT/L', (h) => _rs(h.porLitro(h.cot)), numero: true),
      Coluna.texto('Preço líquido', (h) => _rs(h.precoLiquido), numero: true),
      Coluna.texto('Margem/L (COT)', (h) => _rs(h.porLitro(h.margemCot)), numero: true),
      Coluna.texto('Resultado do mês', (h) => moeda(h.margemCot), numero: true),
    ]),
    const Text('L/vaca/dia das competências anteriores considera as vacas em lactação hoje.'),
  ];
}

// ---------------------------------------------------------------- 2. portal
List<Widget> telaPortal(CtxLeite x) => [_Portal(x)];

class _Portal extends StatefulWidget {
  final CtxLeite x;
  const _Portal(this.x);
  @override
  State<_Portal> createState() => _PortalState();
}

class _PortalState extends State<_Portal> {
  int? _filtro;

  @override
  Widget build(BuildContext context) {
    final x = widget.x, m = x.m;
    final animais = {for (final a in x.lista('animais')) id(a['id']): a};
    Vaca? vaca(int a) {
      for (final v in m.vacas) {
        if (id(v.animal['id']) == a) return v;
      }
      return null;
    }

    final controles = m.controles.where((c) => _filtro == null || id(animais[c.animal]?['loteId']) == _filtro).toList();
    final doGrupo = m.nivel('GRUPO').where((p) => '${p['data']}'.startsWith(m.competencia) && (_filtro == null || id(p['loteId']) == _filtro)).toList()
      ..sort((a, b) => '${b['data']}'.compareTo('${a['data']}'));
    // producao por grupo calculada pelo controle individual
    final calculada = <String, ({String dia, int grupo, double litros, int vacas})>{};
    for (final c in controles) {
      final g = id(animais[c.animal]?['loteId']);
      if (g == null) continue;
      final atual = calculada['${c.dia}|$g'];
      calculada['${c.dia}|$g'] = (dia: c.dia, grupo: g, litros: (atual?.litros ?? 0) + c.total, vacas: (atual?.vacas ?? 0) + 1);
    }
    final porDia = <String, List<Reg>>{};
    for (final p in m.nivel('TANQUE')) {
      if ('${p['data']}'.startsWith(m.competencia)) porDia.putIfAbsent('${p['data']}', () => []).add(p);
    }
    double turno(List<Reg> r, int o) => r.where((p) => Leite.ordenha(p) == o).fold(0.0, (a, p) => a + n(p['litros']));
    double total(List<Reg> r) => r.fold(0.0, (a, p) => a + n(p['litros']));
    double destinado(String dia) => (m.destinacaoPorDia[dia] ?? const []).fold(0.0, (a, d) => a + n(d['litros']));
    final dias = porDia.keys.toList()..sort((a, b) => b.compareTo(a));
    final avisos = m.validacoes;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: DropdownButton<int?>(
          isExpanded: true,
          value: _filtro,
          onChanged: (v) => setState(() => _filtro = v),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Todos os grupos de lactação')),
            for (final l in x.lista('lotes').where((l) => l['tipo'] == 'LEITE'))
              DropdownMenuItem<int?>(value: id(l['id']), child: Text('${l['codigo']} — ${l['descricao']}')),
          ],
        ),
      ),
      for (final a in avisos.take(6))
        Card(child: ListTile(leading: Icon(Icons.warning_amber, color: corDoTom(context, Tom.atencao)), title: Text(a.titulo), subtitle: Text(a.detalhe))),
      _Abas({
        'Controle leiteiro individual': () => [
              Secao('Controle leiteiro individual', total: controles.length, acoes: [x.novo('Lançar', () => _controleDoDia(x))]),
              Grade<({String dia, int animal, List<double> ordenhas, double total, List<Reg> registros})>(
                  linhas: controles,
                  acoes: (c) => [
                        IconButton(
                            tooltip: 'Editar',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _controleDoDia(x, {
                                  'data': c.dia,
                                  'animalId': c.animal,
                                  for (var o = 0; o < 3; o++)
                                    if (c.ordenhas[o] > 0) 'o${o + 1}': c.ordenhas[o],
                                  'obs': c.registros.first['obs'],
                                }, c.registros)),
                        IconButton(
                            tooltip: 'Excluir',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              if (!await x.confirmar('Excluir o controle deste dia?')) return;
                              for (final r in c.registros) {
                                x.avisar(await x.servico.excluir('leite/producoes', id(r['id'])!));
                              }
                              await x.recarregar();
                            }),
                      ],
                  colunas: [
                    Coluna.texto('Data', (c) => dataBr(data(c.dia))),
                    Coluna.texto('Brinco', (c) => m.brinco(c.animal)),
                    Coluna.texto('Raça', (c) => '${animais[c.animal]?['raca'] ?? '-'}'),
                    Coluna.texto('Grupo', (c) => x.grupo(animais[c.animal]?['loteId'])),
                    Coluna.texto('Lact.', (c) => '${vaca(c.animal)?.lactacao['numero'] ?? '-'}', numero: true),
                    Coluna.texto('DEL', (c) => '${vaca(c.animal)?.del ?? '-'}', numero: true),
                    Coluna.texto('1ª ordenha', (c) => nf(c.ordenhas[0], 1), numero: true),
                    Coluna.texto('2ª ordenha', (c) => nf(c.ordenhas[1], 1), numero: true),
                    Coluna.texto('3ª ordenha', (c) => nf(c.ordenhas[2], 1), numero: true),
                    Coluna.texto('Total do dia', (c) => nf(c.total, 1), numero: true),
                  ]),
            ],
        'Produção por grupo': () => [
              Secao('Apontamento de produção por grupo', total: doGrupo.length, acoes: [
                x.novo('Apontar', () => x.editar('producoes', 'Produção por grupo', camposGrupo, null, {'data': x.hojeIso, 'modalidade': 'GRUPO'})),
              ]),
              Grade<Reg>(linhas: doGrupo, acoes: (p) => x.linha('producoes', 'Produção', camposGrupo, p), colunas: [
                Coluna.texto('Data', (p) => dataBr(data(p['data']))),
                Coluna.texto('Grupo', (p) => x.grupo(p['loteId'])),
                Coluna.texto('Ordenha', (p) => '${p['periodo'] ?? '-'}'),
                Coluna.texto('Ordenhadas', (p) => '${p['vacas'] ?? '-'}', numero: true),
                Coluna.texto('Litros', (p) => nf(n(p['litros']), 1), numero: true),
                Coluna.texto('L/vaca', (p) => n(p['vacas']) > 0 ? nf(n(p['litros']) / n(p['vacas']), 1) : '-', numero: true),
              ]),
              const Secao('Produção por grupo calculada pelo controle individual'),
              Grade<({String dia, int grupo, double litros, int vacas})>(
                  linhas: calculada.values.toList(),
                  acoes: (c) => [
                        TextButton(
                            onPressed: () => x.formulario('Gravar como medição de grupo', camposGrupo, {'data': c.dia, 'loteId': c.grupo, 'litros': c.litros, 'vacas': c.vacas, 'modalidade': 'GRUPO'},
                                (d) => x.servico.salvar('leite/producoes', null, d)),
                            child: const Text('Gravar como medição')),
                      ],
                  colunas: [
                    Coluna.texto('Data', (c) => dataBr(data(c.dia))),
                    Coluna.texto('Grupo', (c) => x.grupo(c.grupo)),
                    Coluna.texto('Vacas medidas', (c) => '${c.vacas}', numero: true),
                    Coluna.texto('Litros', (c) => nf(c.litros, 1), numero: true),
                  ]),
            ],
        'Produção total do tanque': () => [
              Secao('Apontamento de produção do tanque', total: dias.length, acoes: [
                x.novo('Apontar', () => x.editar('producoes', 'Produção do tanque', camposTanque, null, {'data': x.hojeIso, 'modalidade': 'TANQUE'})),
                OutlinedButton(onPressed: () => _volumePorPeriodo(x), child: const Text('Registrar período')),
              ]),
              Grade<String>(linhas: dias, colunas: [
                Coluna.texto('Data', (d) => dataBr(data(d))),
                Coluna.texto('1ª ordenha', (d) => nf(turno(porDia[d]!, 1), 0), numero: true),
                Coluna.texto('2ª ordenha', (d) => nf(turno(porDia[d]!, 2), 0), numero: true),
                Coluna.texto('3ª ordenha', (d) => nf(turno(porDia[d]!, 3), 0), numero: true),
                Coluna.texto('Total', (d) => nf(total(porDia[d]!), 0), numero: true),
                Coluna.texto('Destinado', (d) => nf(destinado(d), 0), numero: true),
                Coluna.texto('Diferença', (d) => nf(total(porDia[d]!) - destinado(d), 0), numero: true),
              ]),
              const Secao('Lançamentos'),
              Grade<Reg>(linhas: [for (final d in dias) ...porDia[d]!], acoes: (p) => x.linha('producoes', 'Produção', camposTanque, p), colunas: [
                Coluna.texto('Data', (p) => dataBr(data(p['data']))),
                Coluna.texto('Ordenha', (p) => '${p['periodo'] ?? '-'}'),
                Coluna.texto('Litros', (p) => nf(n(p['litros']), 1), numero: true),
                Coluna.texto('Observações', (p) => '${p['obs'] ?? '-'}'),
              ]),
            ],
        'Importação e integração': () => [
              const Secao('Importação de volumes'),
              Cartao('Modelo CSV',
                  sub: 'Primeira linha com os nomes das colunas. Individual: inclua animalId e modalidade=INDIVIDUAL.',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const SelectableText('data;litros;periodo;modalidade\n2026-12-01;1250,5;MANHÃ;TANQUE'),
                    const SizedBox(height: 8),
                    FilledButton.icon(onPressed: () => _importarCsv(x, 'producoes'), icon: const Icon(Icons.upload_file), label: const Text('Importar CSV')),
                    const SizedBox(height: 8),
                    const Text('Arquivos Excel, DeLaval, GEA e BouMatic devem ser exportados em CSV neste formato.'),
                  ])),
            ],
      }),
    ]);
  }
}

// ------------------------------------------------------------ 3. destinacao
List<Widget> telaDestinacao(CtxLeite x) {
  final m = x.m;
  final porDia = m.destinacaoPorDia;
  final dias = {...porDia.keys, for (final d in m.diasDoMes) d.key}.toList()..sort((a, b) => b.compareTo(a));
  double doDia(String dia, String destino) => (porDia[dia] ?? const [])
      .where((d) => '${d['destino']}' == destino)
      .fold(0.0, (a, d) => a + n(d['litros']));
  double destinadoNoDia(String dia) => (porDia[dia] ?? const []).fold(0.0, (a, d) => a + n(d['litros']));
  double diferenca(String dia) => (m.porDia[dia] ?? 0) - destinadoNoDia(dia);
  final meses = m.meses;
  return [
    Faixa([
      Indicador('Produção total', _l(m.producaoMes), destaque: true),
      for (final d in destinos.entries) Indicador(d.value, _l(m.destinado(d.key))),
      Indicador('Diferença a conciliar', _l(m.diferenca), tom: m.diferenca.abs() < 1 ? Tom.bom : Tom.atencao),
    ]),
    _Abas({
      'Conciliação diária': () => [
            Secao('Conciliação do período', total: dias.length, acoes: [x.novo('Destinar', () => _destinarDia(x))]),
            Grade<String>(
                linhas: dias,
                acoes: (dia) => [
                      IconButton(tooltip: 'Destinação do dia', icon: const Icon(Icons.edit_outlined), onPressed: () => _destinarDia(x, dia, porDia[dia] ?? const [])),
                    ],
                colunas: [
                  Coluna.texto('Data', (d) => dataBr(data(d))),
                  Coluna.texto('Produzido', (d) => nf(m.porDia[d] ?? 0, 0), numero: true),
                  Coluna.texto('Vendido', (d) => nf(doDia(d, 'VENDA'), 0), numero: true),
                  Coluna.texto('Bezerras', (d) => nf(doDia(d, 'BEZERRA'), 0), numero: true),
                  Coluna.texto('Consumo', (d) => nf(doDia(d, 'CONSUMO'), 0), numero: true),
                  Coluna.texto('Descarte', (d) => nf(doDia(d, 'DESCARTE'), 0), numero: true),
                  Coluna.texto('Outras', (d) => nf(doDia(d, 'OUTRA'), 0), numero: true),
                  Coluna.texto('Destinado', (d) => nf(destinadoNoDia(d), 0), numero: true),
                  Coluna.texto('Diferença', (d) => nf(diferenca(d), 0), numero: true),
                  Coluna.texto('% vendido', (d) => (m.porDia[d] ?? 0) > 0 ? '${nf(doDia(d, 'VENDA') * 100 / m.porDia[d]!, 1)}%' : '-', numero: true),
                  Coluna('Situação', (d) => selo(diferenca(d).abs() < 1 ? 'Resolvida' : 'Aberta')),
                ]),
          ],
      'Visão mensal': () => [
            const SizedBox(height: 8),
            Lado([
              _linhas('Evolução mensal da produção e da venda', [for (final h in meses) _mes(h.competencia)], [
                Serie('Produzido', [for (final h in meses) h.producaoMes]),
                Serie('Vendido', [for (final h in meses) h.litrosVendidos]),
              ]),
              _participacao('Destinação não comercial', {
                for (final d in destinos.entries)
                  if (d.key != 'VENDA' && m.destinado(d.key) > 0) d.value: m.destinado(d.key)
              }, _l),
            ]),
            Grade<Leite>(linhas: meses.reversed.toList(), colunas: [
              Coluna.texto('Competência', (h) => _mes(h.competencia)),
              Coluna.texto('Dias', (h) => '${h.diasDoMes.length}', numero: true),
              Coluna.texto('Produzido', (h) => nf(h.producaoMes, 0), numero: true),
              Coluna.texto('Vendido', (h) => nf(h.litrosVendidos, 0), numero: true),
              Coluna.texto('% comercializado', (h) => '${nf(h.pct('VENDA'), 1)}%', numero: true),
              Coluna.texto('% descarte', (h) => '${nf(h.pct('DESCARTE'), 1)}%', numero: true),
              Coluna.texto('% diferença', (h) => '${nf(h.producaoMes > 0 ? h.diferenca * 100 / h.producaoMes : 0, 1)}%', numero: true),
            ]),
          ],
      'Política de estoque': () => [
            const Secao('Política de estoque'),
            const Cartao('Somente controle produtivo',
                child: Text('O estoque do leite muda pelas NF-e de saída. "Gerar movimentação mediante confirmação" e "Gerar automaticamente após validação" ainda não estão disponíveis.')),
          ],
    }),
  ];
}

// ------------------------------------------------------------- 4. lactacoes
List<Widget> telaLactacoes(CtxLeite x) {
  final m = x.m;
  final gruposLeite = x.lista('lotes').where((l) => l['tipo'] == 'LEITE').toList();
  final controles = m.controles;
  double producaoDoGrupo(Reg g) {
    for (final s in m.grupos) {
      if ('${s['grupo']}' == '${g['codigo']}' || '${s['grupo']}' == '${g['descricao']}') {
        return m.diasDoMes.isEmpty ? 0 : n(s['litros']) / m.diasDoMes.length;
      }
    }
    return 0;
  }

  int emLactacao(Reg g) => m.lactantes.where((v) => id(v.animal['loteId']) == id(g['id'])).length;
  final movimentos = x.lista('movimentacoes')..sort((a, b) => '${b['data']}'.compareTo('${a['data']}'));
  final sanidade = x.lista('sanidade')..sort((a, b) => '${b['data']}'.compareTo('${a['data']}'));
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
            Secao('Lactações', total: m.vacas.length, acoes: [x.novo('Lactação', () => x.editar('lactacoes', 'Lactação', camposLactacao))]),
            Grade<Vaca>(
                linhas: m.vacas,
                acoes: (v) => [
                      if (!v.seca)
                        TextButton(
                            onPressed: () => x.formulario('Secagem de vaca', camposSecagem, {'secagem': x.hojeIso},
                                (d) => x.servico.salvar('leite/lactacoes', id(v.lactacao['id']), {...v.lactacao, ...d})),
                            child: const Text('Secar')),
                      TextButton(
                          onPressed: () => x.formulario('Movimentação entre grupos produtivos', camposMovimentarGrupo, {'data': x.hojeIso}, (d) async {
                                final erro = await x.servico.salvar('rebanho/animais', id(v.animal['id']), {...v.animal, 'loteId': d['paraLoteId']});
                                return erro ?? await x.servico.salvar('leite/movimentacoes-grupo', null, {...d, 'animalId': v.animal['id'], 'deLoteId': v.animal['loteId']});
                              }),
                          child: const Text('Mudar grupo')),
                      ...x.linha('lactacoes', 'Lactação', camposLactacao, v.lactacao),
                    ],
                colunas: [
                  Coluna.texto('Brinco', (v) => v.brinco),
                  Coluna.texto('Raça', (v) => '${v.animal['raca'] ?? '-'}'),
                  Coluna.texto('Grupo', (v) => x.grupo(v.animal['loteId'])),
                  Coluna('Estado', (v) => Selo(v.seca ? 'Seca' : 'Em lactação', tom: v.seca ? Tom.neutro : Tom.bom)),
                  Coluna.texto('Lactação', (v) => '${v.lactacao['numero'] ?? '-'}', numero: true),
                  Coluna.texto('Data do parto', (v) => dataBr(data(v.lactacao['parto']))),
                  Coluna.texto('DEL', (v) => '${v.del}', numero: true),
                  Coluna.texto('Controles', (v) => '${controles.where((c) => c.animal == id(v.animal['id'])).length}', numero: true),
                  Coluna.texto('Última medição', (v) {
                    for (final c in controles) {
                      if (c.animal == id(v.animal['id'])) return '${nf(c.total, 1)} L em ${dataBr(data(c.dia))}';
                    }
                    return '-';
                  }),
                  Coluna.texto('Produção medida', (v) => nf(controles.where((c) => c.animal == id(v.animal['id'])).fold<double>(0, (a, c) => a + c.total), 0), numero: true),
                  Coluna.texto('Produção estimada', (v) {
                    final seus = controles.where((c) => c.animal == id(v.animal['id'])).toList();
                    return seus.isEmpty ? '-' : nf(seus.fold(0.0, (a, c) => a + c.total) / seus.length * v.del, 0);
                  }, numero: true),
                  Coluna.texto('CCS individual', (v) => '${m.ultimoLaudoDaVaca(v.animal['id'])?['ccs'] ?? '-'}', numero: true),
                  Coluna.texto('Secagem prevista', (v) => dataBr(data(v.lactacao['secagemPrevista']))),
                  Coluna.texto('Data de secagem', (v) => dataBr(data(v.lactacao['secagem']))),
                  Coluna.texto('Motivo da secagem', (v) => '${v.lactacao['motivoSecagem'] ?? '-'}'),
                ]),
          ],
      'Grupos produtivos': () => [
            Secao('Grupos produtivos', total: gruposLeite.length, acoes: [
              x.novo('Grupo', () => x.formulario('Novo grupo', camposGrupoLeite, {'tipo': 'LEITE'}, (d) => x.servico.salvar('rebanho/lotes', null, d))),
            ]),
            Grade<Reg>(
                linhas: gruposLeite,
                acoes: (g) => [
                      IconButton(
                          tooltip: 'Editar',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => x.formulario('Grupo', camposGrupoLeite, g, (d) => x.servico.salvar('rebanho/lotes', id(g['id']), {...g, ...d}))),
                    ],
                colunas: [
                  Coluna.texto('Grupo', (g) => '${g['codigo']} — ${g['descricao']}'),
                  Coluna.texto('Atividade', (g) => '${g['atividade'] ?? '-'}'),
                  Coluna.texto('Animais', (g) => '${x.lista('animais').where((a) => id(a['loteId']) == id(g['id'])).length}', numero: true),
                  Coluna.texto('Em lactação', (g) => '${emLactacao(g)}', numero: true),
                  Coluna.texto('Ordenhas', (g) => '${g['ordenhas'] ?? '-'}', numero: true),
                  Coluna.texto('Produção/dia', (g) => nf(producaoDoGrupo(g), 0), numero: true),
                  Coluna.texto('L/vaca/dia', (g) => emLactacao(g) > 0 ? nf(producaoDoGrupo(g) / emLactacao(g), 1) : '-', numero: true),
                  Coluna.texto('Meta', (g) => _opc(g['metaLitros'], 1), numero: true),
                  Coluna.texto('DEL médio', (g) {
                    final v = m.lactantes.where((v) => id(v.animal['loteId']) == id(g['id'])).toList();
                    return v.isEmpty ? '-' : nf(v.fold<int>(0, (a, c) => a + c.del) / v.length, 0);
                  }, numero: true),
                ]),
            Secao('Movimentação entre grupos produtivos', total: movimentos.length),
            Grade<Reg>(linhas: movimentos, colunas: [
              Coluna.texto('Data', (r) => dataBr(data(r['data']))),
              Coluna.texto('Animal', (r) => m.brinco(r['animalId'])),
              Coluna.texto('Grupo anterior', (r) => x.grupo(r['deLoteId'])),
              Coluna.texto('Grupo atual', (r) => x.grupo(r['paraLoteId'])),
              Coluna.texto('Motivo', (r) => '${r['motivo'] ?? '-'}'),
            ]),
          ],
      'Curva de lactação': () => [_Curva(x)],
      'Sanidade do rebanho': () => [
            Secao('Ocorrências sanitárias', total: sanidade.length, acoes: [
              x.novo('Ocorrência', () => x.editar('sanidade', 'Ocorrência sanitária', camposSanidade, null, {'data': x.hojeIso})),
            ]),
            Grade<Reg>(linhas: sanidade, acoes: (s) => x.linha('sanidade', 'Ocorrência sanitária', camposSanidade, s), colunas: [
              Coluna.texto('Data', (s) => dataBr(data(s['data']))),
              Coluna.texto('Brinco', (s) => '${s['brinco'] ?? '-'}'),
              Coluna.texto('Ocorrência', (s) => '${s['diagnostico'] ?? s['sintoma'] ?? '-'}'),
              Coluna.texto('Medicamento', (s) => '${s['medicamento'] ?? '-'}'),
              Coluna.texto('Carência', (s) => s['carenciaDias'] == null ? '-' : '${s['carenciaDias']} dias', numero: true),
              Coluna.texto('Situação', (s) => '${s['status'] ?? '-'}'),
            ]),
          ],
    }),
  ];
}

class _Curva extends StatefulWidget {
  final CtxLeite x;
  const _Curva(this.x);
  @override
  State<_Curva> createState() => _CurvaState();
}

class _CurvaState extends State<_Curva> {
  int? _vaca;

  @override
  Widget build(BuildContext context) {
    final m = widget.x.m;
    final curva = m.curva(_vaca);
    final pico = curva.isEmpty ? null : curva.reduce((a, b) => b.litros > a.litros ? b : a);
    final media = curva.isEmpty ? 0.0 : curva.fold(0.0, (a, c) => a + c.litros) / curva.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: DropdownButton<int?>(
          isExpanded: true,
          value: _vaca,
          onChanged: (v) => setState(() => _vaca = v),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Rebanho inteiro')),
            for (final v in m.vacas) DropdownMenuItem<int?>(value: id(v.animal['id']), child: Text('Vaca ${v.brinco}')),
          ],
        ),
      ),
      Faixa([
        Indicador('Pico medido', pico == null ? '—' : '${nf(pico.litros, 1)} L'),
        Indicador('DEL do pico', pico == null ? '—' : '${(pico.mes - 1) * 30}–${pico.mes * 30}'),
        Indicador('Média geral', '${nf(media, 1)} L'),
        Indicador('Persistência', pico == null || pico.litros == 0 ? '—' : '${nf(curva.last.litros * 100 / pico.litros, 0)}%', sub: 'último mês sobre o pico'),
      ]),
      const SizedBox(height: 8),
      Cartao('Curva de lactação',
          sub: 'Calculada pelo controle leiteiro individual.',
          child: GraficoLinhas(rotulos: [for (final c in curva) '${c.mes}º mês'], series: [Serie('L/vaca/dia', [for (final c in curva) c.litros])])),
    ]);
  }
}

// ---------------------------------------------------------------- 5. laudos
List<Widget> telaLaudos(CtxLeite x) {
  final m = x.m;
  final ccs = m.media('ccs'), cbt = m.media('cbt'), gordura = m.media('gordura'), proteina = m.media('proteina');
  final tanque = m.laudosDoTanque;
  final individuais = x.lista('laudos').where((l) => l['animalId'] != null).toList()..sort((a, b) => '${a['data']}'.compareTo('${b['data']}'));
  bool acima(Reg l) => n(l['ccs']) > m.metaCcs || n(l['cbt']) > m.metaCbt;
  List<Widget> grade(String titulo, List<Reg> linhas, List<Campo> campos, List<Coluna<Reg>> extras) => [
        Secao(titulo, total: linhas.length, acoes: [
          x.novo('Novo laudo', () => x.editar('laudos', 'Novo laudo laboratorial', campos, null, {'data': x.hojeIso})),
          OutlinedButton(onPressed: () => _importarCsv(x, 'laudos'), child: const Text('Importar laudos por CSV')),
        ]),
        Grade<Reg>(linhas: linhas.reversed.toList(), acoes: (l) => x.linha('laudos', 'Laudo', campos, l), colunas: [
          Coluna.texto('Coleta', (l) => dataBr(data(l['data']))),
          Coluna.texto('Resultado', (l) => dataBr(data(l['dtResultado']))),
          ...extras,
          Coluna.texto('Laboratório', (l) => '${l['laboratorio'] ?? '-'}'),
          Coluna.texto('Amostra', (l) => '${l['amostra'] ?? '-'}'),
          Coluna.texto('CCS', (l) => '${l['ccs'] ?? '-'}', numero: true),
          Coluna.texto('CPP/CBT', (l) => '${l['cbt'] ?? '-'}', numero: true),
          Coluna.texto('Gordura %', (l) => _opc(l['gordura']), numero: true),
          Coluna.texto('Proteína %', (l) => _opc(l['proteina']), numero: true),
          Coluna.texto('Lactose %', (l) => _opc(l['lactose']), numero: true),
          Coluna.texto('Sólidos %', (l) => _opc(l['solidos']), numero: true),
          Coluna.texto('ESD %', (l) => _opc(l['esd']), numero: true),
          Coluna.texto('Ureia', (l) => _opc(l['ureia'], 1), numero: true),
          Coluna.texto('Resíduos', (l) => '${l['residuos'] ?? '-'}'),
          Coluna('Situação', (l) => Selo(l['residuos'] == 'Detectado' ? 'Resíduo detectado' : acima(l) ? 'Acima da meta' : 'Na meta', tom: acima(l) || l['residuos'] == 'Detectado' ? Tom.ruim : Tom.bom)),
        ]),
      ];
  final meses = m.meses;
  return [
    Faixa([
      Indicador('CCS do tanque', ccs == null ? '—' : nf(ccs, 0), sub: 'meta ${nf(m.metaCcs, 0)} mil/mL', destaque: true, tom: (ccs ?? 0) > m.metaCcs ? Tom.ruim : Tom.bom),
      Indicador('CPP / CBT', cbt == null ? '—' : nf(cbt, 0), sub: 'meta ${nf(m.metaCbt, 0)} mil UFC/mL', tom: (cbt ?? 0) > m.metaCbt ? Tom.ruim : Tom.bom),
      Indicador('Gordura', gordura == null ? '—' : '${nf(gordura)}%'),
      Indicador('Proteína', proteina == null ? '—' : '${nf(proteina)}%'),
      Indicador('Bônus / desconto', _rs(m.ajusteQualidade), sub: 'por litro', tom: m.ajusteQualidade < 0 ? Tom.ruim : Tom.neutro),
    ]),
    _Abas({
      'Análises de tanque': () => grade('Laudos de tanque', tanque, camposLaudoTanque, const []),
      'Análises individuais': () => grade('Laudos individuais', individuais, camposLaudoVaca, [
            Coluna.texto('Animal', (l) => x.animal(l['animalId'])),
          ]),
      'Histórico e indicadores': () => [
            const SizedBox(height: 8),
            Lado([
              _linhas('Evolução da CCS do tanque', [for (final l in tanque) dataBr(data(l['data']))], [Serie('CCS', [for (final l in tanque) n(l['ccs'])])]),
              _linhas('Evolução da CPP / CBT', [for (final l in tanque) dataBr(data(l['data']))], [Serie('CBT', [for (final l in tanque) n(l['cbt'])])]),
              _linhas('Gordura e proteína', [for (final l in tanque) dataBr(data(l['data']))], [
                Serie('Gordura %', [for (final l in tanque) n(l['gordura'])]),
                Serie('Proteína %', [for (final l in tanque) n(l['proteina'])]),
              ]),
              _linhas('Extrato seco desengordurado', [for (final l in tanque) dataBr(data(l['data']))], [Serie('ESD %', [for (final l in tanque) n(l['esd'])])]),
            ]),
            Grade<Leite>(linhas: meses.reversed.toList(), colunas: [
              Coluna.texto('Competência', (h) => _mes(h.competencia)),
              Coluna.texto('Laudos', (h) => '${h.laudosDoTanque.where((l) => '${l['data']}'.startsWith(h.competencia)).length}', numero: true),
              Coluna.texto('CCS média', (h) => _opc(h.media('ccs'), 0), numero: true),
              Coluna.texto('CBT média', (h) => _opc(h.media('cbt'), 0), numero: true),
              Coluna.texto('Gordura', (h) => _opc(h.media('gordura')), numero: true),
              Coluna.texto('Proteína', (h) => _opc(h.media('proteina')), numero: true),
              Coluna.texto('Bonificação', (h) => _rs(h.ajusteQualidade), numero: true),
              Coluna.texto('Efeito no mês', (h) => moeda(h.ajusteQualidade * h.litrosVendidos), numero: true),
            ]),
          ],
      'Qualidade e remuneração': () => [
            Secao('Faixas de remuneração', total: x.lista('faixas').length, acoes: [
              x.novo('Faixa', () => x.editar('faixas', 'Faixa de remuneração', camposFaixa)),
              OutlinedButton(onPressed: () => _editarPolitica(x), child: const Text('Metas e preço')),
            ]),
            Grade<Reg>(linhas: x.lista('faixas'), acoes: (f) => x.linha('faixas', 'Faixa', camposFaixa, f), colunas: [
              Coluna.texto('Indicador', (f) => '${f['indicador']}'),
              Coluna.texto('De', (f) => _opc(f['de']), numero: true),
              Coluna.texto('Até', (f) => _opc(f['ate']), numero: true),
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
  final noLeite = m.custoPorNatureza;
  final meses = m.meses;
  final anterior = meses.length > 1 ? meses[meses.length - 2] : null;
  final pendencias = <(String, bool)>[
    ('Produção medida na competência', m.producaoMes > 0),
    ('Conciliação de volume dentro da tolerância', m.producaoMes > 0 && m.diferenca.abs() <= m.producaoMes * 0.01),
    ('Nenhum custo pendente de classificação', custos.every((c) => c['natureza'] != null)),
    ('Laudo de qualidade na competência', m.media('ccs') != null || m.media('cbt') != null),
  ];
  Future<void> apuracao(String acao, String pergunta) async {
    if (!await x.confirmar(pergunta)) return;
    x.avisar(await x.servico.agir('leite/apuracao/$acao', parametros: {'competencia': m.competencia}));
    await x.recarregar();
  }

  return [
    Faixa([
      Indicador('Volume produzido', _l(m.litros), destaque: true),
      Indicador('Volume comercializado', _l(m.litrosVendidos)),
      Indicador('Vacas lactantes', '${m.lactantes.length}', sub: '${m.vacas.length} no total'),
      Indicador('COE', moeda(m.coe), sub: '${_rs(m.porLitro(m.coe))} por litro'),
      Indicador('COT', moeda(m.cot), destaque: true, sub: '${_rs(m.porLitro(m.cot))} por litro'),
      Indicador('Situação', fechada ? 'Fechada' : 'Aberta', tom: fechada ? Tom.bom : Tom.atencao),
    ]),
    _Abas({
      'Custos de origem': () => [
            Secao('Custos lançados em ${_mes(m.competencia)}', total: custos.length, acoes: [
              x.novo('Lançar', () => x.editar('custos', 'Lançamento de custo', camposCustoLeite, null, {'competencia': m.competencia, 'classe': 'Desembolso'})),
            ]),
            Grade<Reg>(linhas: custos, acoes: (c) => x.linha('custos', 'Custo', camposCustoLeite, c), colunas: [
              Coluna.texto('ID', (c) => '${c['id']}'),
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
              Coluna.texto('Participação', (e) => '${nf(m.percentualDoLeite(e.key) * 100, 0)}%', numero: true),
              Coluna.texto('Valor apropriado', (e) => moeda(e.value * m.percentualDoLeite(e.key)), numero: true),
              Coluna.texto('Saldo a apropriar', (e) => moeda(e.value * (1 - m.percentualDoLeite(e.key))), numero: true),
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
              Coluna.texto('Entra no custo', (r) => '${nf(n(r['percentualLeite']), 1)}%', numero: true),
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
            const SizedBox(height: 8),
            Lado([
              _participacao('Composição do custo por litro', noLeite, (v) => _rs(m.porLitro(v))),
              _linhas('Evolução do custo por litro', [for (final h in meses) _mes(h.competencia)], [
                Serie('COE/L', [for (final h in meses) h.porLitro(h.coe)]),
                Serie('COT/L', [for (final h in meses) h.porLitro(h.cot)]),
              ]),
            ]),
            Grade<MapEntry<String, double>>(linhas: noLeite.entries.toList(), colunas: [
              Coluna.texto('Categoria', (e) => e.key),
              Coluna.texto('Valor na competência', (e) => moeda(e.value), numero: true),
              Coluna.texto('Por litro produzido', (e) => _rs(m.porLitro(e.value)), numero: true),
              Coluna.texto('Por litro vendido', (e) => _rs(m.litrosVendidos > 0 ? e.value / m.litrosVendidos : 0), numero: true),
              Coluna.texto('Participação no COE', (e) => m.coe > 0 && e.key != 'Depreciação' && e.key != 'Pró-labore' ? '${nf(e.value * 100 / m.coe, 1)}%' : '-', numero: true),
              Coluna.texto('Mês anterior (R\$/L)', (e) => anterior == null ? '-' : _rs(anterior.porLitro(anterior.custoPorNatureza[e.key] ?? 0)), numero: true),
              Coluna.texto('Variação', (e) {
                final antes = anterior == null ? 0.0 : anterior.porLitro(anterior.custoPorNatureza[e.key] ?? 0);
                return antes > 0 ? '${nf((m.porLitro(e.value) / antes - 1) * 100, 1)}%' : '-';
              }, numero: true),
            ]),
          ],
      'Memória de cálculo': () => [
            const Secao('Memória de cálculo'),
            Cartao('Competência ${_mes(m.competencia)}',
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
            for (final p in pendencias)
              ListTile(
                dense: true,
                leading: Icon(p.$2 ? Icons.check_circle_outline : Icons.warning_amber, color: corDoTom(x.context, p.$2 ? Tom.bom : Tom.atencao)),
                title: Text(p.$1),
              ),
            Cartao(fechada ? 'Competência ${_mes(m.competencia)} fechada' : 'Competência ${_mes(m.competencia)} aberta',
                sub: 'O fechamento grava litros, custo e receita apurados no servidor. Reabrir só com administrador ou contabilidade.',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: fechada
                      ? OutlinedButton(onPressed: () => apuracao('reabrir', 'Reabrir a apuração de ${_mes(m.competencia)}?'), child: const Text('Reabrir apuração'))
                      : FilledButton(
                          onPressed: () => apuracao('fechar', pendencias.every((p) => p.$2) ? 'Confirmar o fechamento de ${_mes(m.competencia)}?' : 'Há pendências. Fechar ${_mes(m.competencia)} mesmo assim?'),
                          child: const Text('Confirmar fechamento')),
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
  double _preco = 0, _alimentacao = 0, _litrosVaca = 0, _descarte = 0;

  static const _cenarios = <String, List<double>>{
    // preco %, alimentacao %, litros por vaca/dia, reducao do descarte %
    'Efetivo': [0, 0, 0, 0],
    'Queda de preço de 10%': [-10, 0, 0, 0],
    'Milho e farelo 15% mais caros': [0, 15, 0, 0],
    'Ganho de 2 L por vaca/dia': [0, 0, 2, 0],
    'Reduzir descarte à metade': [0, 0, 0, 50],
    'Pior caso': [-10, 15, 0, 0],
    'Melhor caso': [5, 0, 2, 50],
  };

  @override
  Widget build(BuildContext context) {
    final x = widget.x, m = x.m;
    final meses = m.meses;
    final vacas = m.lactantes.length;
    final dias = m.diasDoMes.length;
    double porGrupo(Reg g, double total) => m.litros > 0 ? total * n(g['litros']) / m.litros : 0;
    int vacasDoGrupo(Reg g) => n(g['vacas']).round();
    double iofcDia(Reg g) => dias > 0 ? (porGrupo(g, m.receita) - porGrupo(g, m.alimentacao)) / dias : 0;

    final ganho = _litrosVaca * vacas * dias;
    final litros = m.litros + ganho;
    final vendidos = m.litrosVendidos + ganho + m.destinado('DESCARTE') * _descarte / 100;
    final receita = vendidos * m.precoLiquido * (1 + _preco / 100);
    final custo = m.cot + m.alimentacao * _alimentacao / 100;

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
                Coluna.texto('Componente', (l) => l.$1),
                Coluna.texto('R\$ por litro', (l) => _rs(m.porLitro(l.$2)), numero: true),
                Coluna.texto('Efeito no mês', (l) => moeda(l.$2), numero: true),
              ]),
              const SizedBox(height: 8),
              Lado([
                _linhas('Preço líquido, custo e margem por litro', [for (final h in meses) _mes(h.competencia)], [
                  Serie('Preço líquido', [for (final h in meses) h.precoLiquido]),
                  Serie('COT/L', [for (final h in meses) h.porLitro(h.cot)]),
                  Serie('Margem/L', [for (final h in meses) h.porLitro(h.margemCot)]),
                ]),
                _linhas('Resultado econômico mensal', [for (final h in meses) _mes(h.competencia)], [Serie('Resultado (R\$)', [for (final h in meses) h.margemCot])]),
              ]),
            ],
        'Margem sobre alimentação': () => [
              const Secao('Margem sobre alimentação (IOFC)'),
              Faixa([
                Indicador('Margem sobre alimentação', moeda(m.iofc), destaque: true),
                Indicador('Por litro', _rs(m.porLitro(m.iofc))),
                Indicador('Por vaca lactante/dia', moeda(vacas > 0 && dias > 0 ? m.iofc / vacas / dias : 0)),
              ]),
              const SizedBox(height: 8),
              _linhas('Produtividade contra custo alimentar', [for (final h in meses) _mes(h.competencia)], [
                Serie('L/vaca/dia', [for (final h in meses) h.litrosVacaDia]),
                Serie('Alimentação R\$/L', [for (final h in meses) h.porLitro(h.alimentacao)], fator: 10),
              ]),
            ],
        'Comparação entre grupos': () => [
              const Secao('Comparação entre grupos'),
              const Text('Receita e custo alimentar rateados pelos litros de cada grupo.'),
              Grade<Reg>(linhas: m.grupos, colunas: [
                Coluna.texto('Grupo', (g) => '${g['grupo']}'),
                Coluna.texto('Vacas', (g) => g['vacas'] == null ? '-' : '${n(g['vacas']).round()}', numero: true),
                Coluna.texto('Litros/dia', (g) => nf(dias > 0 ? n(g['litros']) / dias : 0, 0), numero: true),
                Coluna.texto('L/vaca/dia', (g) => dias > 0 && vacasDoGrupo(g) > 0 ? nf(n(g['litros']) / dias / vacasDoGrupo(g), 1) : '-', numero: true),
                Coluna.texto('Receita/dia', (g) => moeda(dias > 0 ? porGrupo(g, m.receita) / dias : 0), numero: true),
                Coluna.texto('Custo alimentar/dia', (g) => moeda(dias > 0 ? porGrupo(g, m.alimentacao) / dias : 0), numero: true),
                Coluna.texto('IOFC/dia', (g) => moeda(iofcDia(g)), numero: true),
                Coluna.texto('IOFC/vaca/dia', (g) => vacasDoGrupo(g) > 0 ? moeda(iofcDia(g) / vacasDoGrupo(g)) : '-', numero: true),
              ]),
            ],
        'Simulações gerenciais': () => [
              const Secao('Simulações gerenciais'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in _cenarios.entries)
                  ActionChip(
                      label: Text(c.key),
                      onPressed: () => setState(() {
                            _preco = c.value[0];
                            _alimentacao = c.value[1];
                            _litrosVaca = c.value[2];
                            _descarte = c.value[3];
                          })),
              ]),
              _controle('Preço do litro', '%', _preco, -30, 30, (v) => _preco = v),
              _controle('Custo de alimentação', '%', _alimentacao, -30, 30, (v) => _alimentacao = v),
              _controle('Litros por vaca/dia', ' L', _litrosVaca, -5, 5, (v) => _litrosVaca = v),
              _controle('Redução do descarte', '%', _descarte, 0, 100, (v) => _descarte = v),
              Grade<(String, double, double, String Function(double))>(linhas: [
                ('Litros produzidos', m.litros, litros, _l),
                ('Receita', m.receita, receita, moeda),
                ('Custo operacional total', m.cot, custo, moeda),
                ('Margem', m.margemCot, receita - custo, moeda),
                ('Custo por litro', m.porLitro(m.cot), litros > 0 ? custo / litros : 0, _rs),
              ], colunas: [
                Coluna.texto('Indicador', (l) => l.$1),
                Coluna.texto('Efetivo', (l) => l.$4(l.$2), numero: true),
                Coluna.texto('Simulado', (l) => l.$4(l.$3), numero: true),
                Coluna.texto('Diferença', (l) => l.$4(l.$3 - l.$2), numero: true),
              ]),
            ],
      }),
    ]);
  }

  Widget _controle(String rotulo, String unidade, double valor, double min, double max, void Function(double) aplicar) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('$rotulo: ${valor > 0 ? '+' : ''}${nf(valor, 0)}$unidade'),
        Slider(value: valor, min: min, max: max, divisions: (max - min).round(), label: '${valor.round()}$unidade', onChanged: (v) => setState(() => aplicar(v))),
      ]);
}
