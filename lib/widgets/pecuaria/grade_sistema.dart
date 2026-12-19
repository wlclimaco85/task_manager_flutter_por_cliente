/// Grade e popup de cadastro padrao do sistema (GenericGridScreen) para as
/// listas de cadastro da pecuaria. Os campos vem dos mesmos [Campo] que o
/// formulario proprio usava; a lista e paginada no servidor.
library;

import 'package:flutter/material.dart';

import '../../services/pecuaria_service.dart';
import '../../utils/api_links.dart';
import '../generic_grid_windows_screen.dart';
import '../pecuaria_telas.dart';
import 'confinamento_modelo.dart' show Reg, id;

/// Texto exibido no lugar do id de uma referencia (lote, local, animal...).
String rotuloDaReferencia(Map<String, dynamic> r) {
  if (r['brinco'] != null) return '${r['brinco']}';
  if (r['versao'] != null) return '${r['codigo']} v${r['versao']}';
  if (r['fase'] != null) return '${r['codigo']} - ${r['fase']}';
  if (r['codigo'] != null && r['descricao'] != null) {
    return '${r['codigo']} - ${r['descricao']}';
  }
  return '${r['codigo'] ?? r['descricao'] ?? r['nome'] ?? r['id']}';
}

class GradeSistema extends StatefulWidget {
  final String titulo;

  /// Caminho do recurso depois de /api/pecuaria/ (ex.: confinamento/custos).
  final String caminho;
  final PecuariaService servico;
  final List<Campo> campos;

  /// Chaves de [campos] que so aparecem no popup, nao na grade.
  final Set<String> soNoFormulario;

  /// Recursos ja carregados (caminho -> registros), para os campos de referencia.
  final Map<String, List<Reg>> referencias;

  /// Filtros fixos da lista (ex.: loteId) e valores iniciais do cadastro novo.
  final Map<String, dynamic> filtros;
  final Map<String, dynamic> iniciais;

  /// Colunas calculadas (rotulo -> valor da linha), so leitura na grade.
  final Map<String, String Function(Reg)> extras;

  /// Texto da grade para um campo (ex.: nome do produto no lugar do id).
  final Map<String, String Function(Reg)> rotulos;

  /// Muda quando os dados de que as colunas calculadas dependem mudam.
  final Object? chaveDados;

  /// Botoes por linha (executar, encerrar, confirmar...) e toque na linha.
  final List<CustomAction<Reg>> Function()? acoes;
  final void Function(Reg linha)? aoAbrir;

  /// Lista so de consulta (sem novo, editar, excluir) e botoes extras no cabecalho.
  final bool somenteLeitura;
  final List<Widget> topo;

  /// Chamado depois de gravar, para recalcular os indicadores da tela.
  final Future<void> Function() aoMudar;
  final double altura;

  const GradeSistema({
    super.key,
    required this.titulo,
    required this.caminho,
    required this.servico,
    required this.campos,
    required this.referencias,
    required this.aoMudar,
    this.soNoFormulario = const {},
    this.extras = const {},
    this.rotulos = const {},
    this.chaveDados,
    this.acoes,
    this.aoAbrir,
    this.somenteLeitura = false,
    this.topo = const [],
    this.filtros = const {},
    this.iniciais = const {},
    this.altura = 560,
  });

  @override
  State<GradeSistema> createState() => _GradeSistemaState();
}

class _GradeSistemaState extends State<GradeSistema> {
  // Bucket proprio: o PaginatedDataTable2 le do PageStorage um int, e a rolagem
  // de outra aba grava double na mesma chave quando compartilham o bucket.
  final _bucket = PageStorageBucket();

  String get titulo => widget.titulo;
  String get caminho => widget.caminho;
  PecuariaService get servico => widget.servico;
  List<Campo> get campos => widget.campos;
  Set<String> get soNoFormulario => widget.soNoFormulario;
  Map<String, String Function(Reg)> get extras => widget.extras;
  Map<String, String Function(Reg)> get rotulos => widget.rotulos;
  Map<String, List<Reg>> get referencias => widget.referencias;
  Map<String, dynamic> get filtros => widget.filtros;
  Map<String, dynamic> get iniciais => widget.iniciais;
  Future<void> Function() get aoMudar => widget.aoMudar;
  double get altura => widget.altura;

  static const _rotulo = '__rotulo_';
  static const _extra = '__extra_';

  String get _base => '${ApiLinks.baseUrl}/api/pecuaria/$caminho';

  String get _consulta {
    final p = <String, String>{
      if (servico.parceiroId != null) 'parceiroId': '${servico.parceiroId}',
      for (final f in filtros.entries)
        if (f.value != null) f.key: '${f.value}',
    };
    return p.isEmpty ? '' : '?${Uri(queryParameters: p).query}';
  }

  List<Map<String, dynamic>> _opcoes(Campo c) => c.tipo == Tipo.opcoes
      ? [
          for (final o in c.opcoes) {'value': o, 'label': o}
        ]
      : [
          for (final r in referencias[c.recurso] ?? const <Reg>[])
            {'value': '${id(r['id'])}', 'label': rotuloDaReferencia(r)}
        ];

  FieldConfigWindows _config(Campo c) {
    final naGrade = !soNoFormulario.contains(c.chave);
    switch (c.tipo) {
      case Tipo.opcoes:
      case Tipo.referencia:
        return FieldConfigWindows(
          label: c.rotulo,
          fieldName: c.chave,
          displayFieldName: c.tipo == Tipo.referencia || rotulos.containsKey(c.chave)
              ? '$_rotulo${c.chave}'
              : null,
          fieldType: FieldType.dropdown,
          dropdownOptions: _opcoes(c),
          isRequired: c.obrigatorio,
          isInGrid: naGrade,
        );
      case Tipo.produto:
      case Tipo.parceiro:
        final produto = c.tipo == Tipo.produto;
        return FieldConfigWindows(
          label: c.rotulo,
          fieldName: c.chave,
          displayFieldName: rotulos.containsKey(c.chave) ? '$_rotulo${c.chave}' : null,
          fieldType: FieldType.dropdown,
          isRequired: c.obrigatorio,
          isInGrid: naGrade,
          dropdownValueField: 'id',
          dropdownDisplayField: 'nome',
          dropdownRemoteSearch: ({String? busca, required int pagina}) =>
              servico.buscar(produto ? 'produto' : 'parceiro',
                  produto ? 'nome' : 'busca', busca, pagina),
        );
      case Tipo.inteiro:
      case Tipo.decimal:
        final dinheiro = c.tipo == Tipo.decimal && c.rotulo.contains('R\$');
        return FieldConfigWindows(
            label: c.rotulo,
            fieldName: c.chave,
            fieldType: dinheiro ? FieldType.currency : FieldType.number,
            isRequired: c.obrigatorio,
            isInGrid: naGrade);
      case Tipo.data:
        return FieldConfigWindows(
            label: c.rotulo,
            fieldName: c.chave,
            fieldType: FieldType.date,
            isRequired: c.obrigatorio,
            isInGrid: naGrade);
      case Tipo.texto:
        return FieldConfigWindows(
            label: c.rotulo,
            fieldName: c.chave,
            isRequired: c.obrigatorio,
            isInGrid: naGrade);
    }
  }

  /// Poe, em cada linha, o texto das referencias para a grade mostrar.
  Reg _enriquecer(Map<String, dynamic> linha) {
    final r = Map<String, dynamic>.from(linha);
    for (final c in campos.where((c) => c.tipo == Tipo.referencia)) {
      final alvo = (referencias[c.recurso] ?? const <Reg>[])
          .where((x) => '${x['id']}' == '${linha[c.chave]}')
          .firstOrNull;
      r['$_rotulo${c.chave}'] = alvo == null ? '' : rotuloDaReferencia(alvo);
    }
    for (final e in rotulos.entries) {
      r['$_rotulo${e.key}'] = e.value(r);
    }
    for (final e in extras.entries) {
      r['$_extra${e.key}'] = e.value(r);
    }
    return r;
  }

  /// Tira o texto auxiliar das referencias antes de enviar ao servidor.
  Map<String, dynamic> _limpar(Map<String, dynamic> r) => {
        for (final e in r.entries)
          if (!e.key.startsWith(_rotulo) && !e.key.startsWith(_extra)) e.key: e.value
      };

  @override
  Widget build(BuildContext context) {
    return PageStorage(
      bucket: _bucket,
      child: SizedBox(
      height: altura,
      child: GenericGridScreen<Reg>(
        key: ValueKey('grade-$caminho-${servico.parceiroId}-$filtros-${widget.chaveDados}'),
        title: titulo,
        showAppBar: false,
        fetchEndpoint: '$_base$_consulta',
        createEndpoint: '$_base$_consulta',
        updateEndpoint: '$_base/:id$_consulta',
        deleteEndpoint: '$_base/:id$_consulta',
        fromJson: _enriquecer,
        toJson: (r) => r,
        transformFormData: _limpar,
        hasPermission: (acao) => !widget.somenteLeitura || acao == 'export' || acao == 'view',
        headerActions: widget.topo.isEmpty ? null : widget.topo,
        FieldConfigWindowss: [
          for (final c in campos) _config(c),
          for (final e in extras.keys)
            FieldConfigWindows(
                label: e,
                fieldName: '$_extra$e',
                isInForm: false,
                isFilterable: false,
                isSortable: false),
        ],
        customActions: widget.acoes,
        onItemTap: widget.aoAbrir == null ? null : (r, _) => widget.aoAbrir!(r),
        storageKey: 'pecuaria_$caminho',
        additionalFormData: iniciais.isEmpty ? null : iniciais,
        exportConfig: ExportConfig(
            enableCsvExport: true, filenamePrefix: caminho.replaceAll('/', '_')),
        paginationConfig: const PaginationConfig(
            defaultRowsPerPage: 10, availableRowsPerPage: [10, 25, 50]),
        onAfterSave: (_, __) => aoMudar(),
      ),
    ));
  }
}
