import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/auth_utility.dart';
import '../services/pecuaria_service.dart';
import '../utils/app_logger.dart';
import '../utils/grid_colors.dart';
import 'generic_grid_windows_screen.dart';
import 'pecuaria/grade_sistema.dart';
import 'pecuaria_telas.dart';
import 'searchable_dropdown.dart';

const _rotulos = {
  'lote': 'Lote',
  'cabecas': 'Cabeças',
  'compra': 'Compra',
  'alimentacao': 'Alimentação',
  'sanidade': 'Sanidade',
  'outrosCustos': 'Outros custos',
  'custoTotal': 'Custo total',
  'ganhoDiarioKg': 'Ganho diário (kg)',
  'arrobas': 'Arrobas',
  'custoPorArroba': 'Custo por arroba',
  'receita': 'Receita',
  'resultado': 'Resultado',
  'data': 'Data',
  'produzido': 'Produzido (L)',
  'destinado': 'Destinado (L)',
  'diferenca': 'Diferença (L)',
  'competencia': 'Competência',
  'status': 'Situação',
  'litros': 'Litros',
  'custoAlimentacao': 'Custo de alimentação',
  'custoLitro': 'Custo por litro',
  'margemSobreAlimentacao': 'Margem sobre alimentação',
  'margem': 'Margem',
  'grupo': 'Grupo',
  'vacas': 'Vacas (média)',
};

/// Tela de pecuaria (rebanho), igual em Web, Windows e
/// Mobile. So usa cores do tema do app.
class PecuariaScreen extends StatefulWidget {
  final List<Aba> abas;
  final PecuariaService? servico;
  const PecuariaScreen({super.key, required this.abas, this.servico});

  const PecuariaScreen.rebanho({super.key, this.servico}) : abas = abasRebanho;

  @override
  State<PecuariaScreen> createState() => _PecuariaScreenState();
}

class _PecuariaScreenState extends State<PecuariaScreen> {
  late final PecuariaService _servico = widget.servico ?? PecuariaService();
  String? _fazenda;
  int _versao = 0;

  bool get _semParceiroNoLogin =>
      AuthUtility.userInfo?.login?.parceiro?.id == null;

  Widget _escolherFazenda() => Padding(
        padding: const EdgeInsets.all(12),
        child: SearchableDropdownField(
          label: 'Parceiro (fazenda)',
          value: _servico.parceiroId?.toString(),
          items: [
            if (_servico.parceiroId != null)
              {'id': _servico.parceiroId, 'nome': _fazenda ?? ''},
          ],
          valueField: 'id',
          displayField: 'nome',
          loadPage: ({String? busca, required int pagina}) =>
              _servico.buscar('parceiro', 'busca', busca, pagina),
          onChanged: (id) => setState(() {
            _servico.parceiroId = int.tryParse(id ?? '');
            _fazenda = null;
            _versao++;
          }),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final precisaEscolher = _semParceiroNoLogin && _servico.parceiroId == null;
    return DefaultTabController(
      length: widget.abas.length,
      child: Material(
        child: Column(
          children: [
            if (_semParceiroNoLogin) _escolherFazenda(),
            TabBar(
              isScrollable: true,
              tabs: [for (final a in widget.abas) Tab(text: a.titulo)],
            ),
            Expanded(
              child: precisaEscolher
                  ? const Center(child: Text('Escolha o parceiro (fazenda).'))
                  : TabBarView(children: [
                      for (final a in widget.abas)
                        _Conteudo(
                            key: ValueKey('${a.caminho}#$_versao'),
                            aba: a,
                            servico: _servico),
                    ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Conteudo extends StatefulWidget {
  final Aba aba;
  final PecuariaService servico;
  const _Conteudo({super.key, required this.aba, required this.servico});

  @override
  State<_Conteudo> createState() => _ConteudoState();
}

class _ConteudoState extends State<_Conteudo> {
  final Map<String, List<Map<String, dynamic>>> _referencias = {};
  final Map<String, dynamic> _filtros = {};
  List<Map<String, dynamic>> _registros = [];
  List<Map<String, dynamic>> _saldo = [];
  bool _carregando = false;
  int _versaoGrade = 0;
  String? _erro;

  Aba get _aba => widget.aba;

  bool get _faltaFiltro => _aba.filtros
      .any((f) => f.obrigatorio && '${_filtros[f.chave] ?? ''}'.isEmpty);

  @override
  void initState() {
    super.initState();
    final hoje = DateTime.now();
    if (_aba.filtros.any((f) => f.chave == 'competencia')) {
      _filtros['competencia'] =
          '${hoje.year}-${hoje.month.toString().padLeft(2, '0')}';
    }
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final campos = [
        ..._aba.campos,
        for (final a in [..._aba.topo, ..._aba.linha]) ...a.campos,
      ];
      for (final recurso in campos.map((c) => c.recurso).nonNulls.toSet()) {
        _referencias[recurso] = await widget.servico.listar(recurso);
      }
      // a lista de cadastro vem paginada da propria grade; so a consulta carrega aqui
      _registros = !_aba.consulta || _faltaFiltro
          ? []
          : await widget.servico.listar(_aba.caminho, _filtros);
      if (_aba.caminho == 'rebanho/movimentos') {
        _saldo = await widget.servico.listar('rebanho/saldo');
      }
    } catch (e, pilha) {
      AppLogger.i.warn('Pecuaria: falha ao carregar ${_aba.caminho}: $e\n$pilha');
      _erro = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() {
      _carregando = false;
      _versaoGrade++;
    });
  }

  void _avisar(String? mensagem) {
    if (mensagem == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem)));
  }

  String _nomeDe(String recurso, dynamic id) {
    for (final r in _referencias[recurso] ?? const []) {
      if (r['id'] == id) return _rotuloDe(r);
    }
    return '$id';
  }

  String _texto(Campo c, dynamic v) =>
      c.tipo == Tipo.referencia ? _nomeDe(c.recurso!, v) : '$v';

  String _resumo(Map<String, dynamic> r) => [
        for (final c in _aba.campos)
          if (r[c.chave] != null && c.tipo != Tipo.produto)
            '${c.rotulo.split(' (').first}: ${_texto(c, r[c.chave])}',
        if (r['kgExecutado'] != null) 'Executado: ${r['kgExecutado']} kg',
        if (r['origem'] == 'NFE') 'Origem: NF-e',
        if (r['estornoDeId'] != null) 'Estorno',
        if (r['alerta'] != null) r['alerta'],
      ].join(' · ');

  Future<bool> _confirmar(String pergunta) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(pergunta),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Confirmar')),
          ],
        ),
      ) ??
      false;

  Future<void> _formulario(String titulo, List<Campo> campos,
      Map<String, dynamic>? atual, Future<String?> Function(Map<String, dynamic>) enviar) async {
    final salvou = await showDialog<bool>(
      context: context,
      builder: (_) => FormularioPecuaria(
        titulo: titulo,
        campos: campos,
        atual: atual,
        referencias: _referencias,
        servico: widget.servico,
        enviar: enviar,
      ),
    );
    if (salvou == true) await _carregar();
  }

  Future<void> _editar([Map<String, dynamic>? atual]) => _formulario(
        '${atual == null ? 'Novo' : 'Editar'} - ${_aba.titulo}',
        _aba.campos,
        atual,
        (dados) =>
            widget.servico
            .salvar(_aba.caminho, atual?['id'] as int?, {...?atual, ...dados}),
      );

  Future<void> _executarAcao(Acao acao, Map<String, dynamic> registro) async {
    final caminho = acao.caminho(registro);
    if (acao.csv) {
      try {
        final arquivo = await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['csv', 'txt'],
            withData: true);
        final bytes = arquivo?.files.single.bytes;
        if (bytes == null) return;
        final erro = await widget.servico.agir(caminho,
            corpo: {'csv': utf8.decode(bytes, allowMalformed: true)});
        _avisar(erro ?? 'Arquivo importado.');
      } catch (e, pilha) {
        AppLogger.i.error('Pecuaria: falha ao importar CSV: $e', pilha);
        _avisar('Nao foi possivel ler o arquivo.');
      }
      await _carregar();
      return;
    }
    if (acao.campos.isNotEmpty) {
      await _formulario(
        acao.rotulo,
        acao.campos,
        null,
        (dados) => widget.servico.agir(caminho,
            corpo: {...acao.fixos, ...dados}, put: acao.put),
      );
      return;
    }
    if (acao.usaFiltros && _faltaFiltro) return _avisar('Preencha o filtro.');
    if (!await _confirmar('${acao.rotulo}?')) return;
    _avisar(await widget.servico.agir(caminho,
        parametros: acao.usaFiltros ? _filtros : const {}));
    await _carregar();
  }

  Widget _cartao(Map<String, dynamic> r) {
    if (_aba.consulta) {
      return Card(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in r.entries)
                if (_rotulos.containsKey(e.key) && e.value != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      Expanded(child: Text(_rotulos[e.key]!)),
                      Text('${e.value}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  ),
            ],
          ),
        ),
      );
    }
    final acoes = [
      for (final a in _aba.linha)
        if (a.visivel?.call(r) ?? true) a,
    ];
    return ListTile(
      title: Text(_titulo(r)),
      subtitle: Text(_resumo(r)),
      onTap: _aba.podeAlterar ? () => _editar(r) : null,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (acoes.isNotEmpty)
          PopupMenuButton<Acao>(
            tooltip: 'Ações',
            onSelected: (a) => _executarAcao(a, r),
            itemBuilder: (_) => [
              for (final a in acoes)
                PopupMenuItem(value: a, child: Text(a.rotulo)),
            ],
          ),
        if (_aba.podeAlterar)
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await _confirmar('Excluir este registro?')) return;
              _avisar(await widget.servico
                  .excluir(_aba.caminho, r['id'] as int));
              await _carregar();
            },
          ),
      ]),
    );
  }

  String _titulo(Map<String, dynamic> r) {
    if (_aba.caminho == 'rebanho/movimentos') {
      return '${r['tipo']}: ${r['quantidade']} cab.';
    }
    final primeiro = _aba.campos.first;
    return r['codigo'] != null || r['nome'] != null || r['brinco'] != null
        ? _rotuloDe(r)
        : _texto(primeiro, r[primeiro.chave]);
  }

  @override
  Widget build(BuildContext context) {
    final topo = <Widget>[
      if (_aba.filtros.isNotEmpty)
        OutlinedButton.icon(
          onPressed: () => _formulario(
              'Filtros', _aba.filtros, _filtros, (dados) async {
            _filtros
              ..clear()
              ..addAll(dados);
            return null;
          }),
          icon: const Icon(Icons.filter_alt_outlined),
          label: Text('${_filtros['competencia'] ?? 'Filtros'}'),
        ),
      for (final a in _aba.topo)
        OutlinedButton(
            onPressed: () => _executarAcao(a, const {}), child: Text(a.rotulo)),
    ];
    return Column(
      children: [
        if (topo.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, runSpacing: 8, children: topo),
            ),
          ),
        if (_saldo.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(spacing: 8, children: [
              for (final s in _saldo)
                Chip(label: Text('${s['nome']}: ${s['cabecas']} cab.')),
            ]),
          ),
        Expanded(
          child: _carregando
              ? const Center(child: CircularProgressIndicator())
              : _erro != null
                  ? Center(
                      child:
                          Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_erro!),
                        TextButton(
                            onPressed: _carregar,
                            child: const Text('Tentar novamente')),
                      ]),
                    )
                  : !_aba.consulta
                      ? LayoutBuilder(
                          builder: (_, c) => GradeSistema(
                              titulo: _aba.titulo,
                              caminho: _aba.caminho,
                              servico: widget.servico,
                              campos: _aba.campos,
                              referencias: _referencias,
                              aoMudar: _carregar,
                              somenteLeitura: !_aba.podeAlterar,
                              chaveDados: _versaoGrade,
                              altura: c.maxHeight,
                              acoes: () => [
                                    for (final a in _aba.linha)
                                      CustomAction<Map<String, dynamic>>(
                                          icon: Icons.more_horiz,
                                          label: a.rotulo,
                                          isVisible: (r) => a.visivel?.call(r) ?? true,
                                          onPressed: (_, r) => _executarAcao(a, r)),
                                  ]))
                      : _registros.isEmpty
                      ? const Center(child: Text('Nenhum registro.'))
                      : ListView.builder(
                          itemCount: _registros.length,
                          itemBuilder: (_, i) => _cartao(_registros[i]),
                        ),
        ),
      ],
    );
  }
}

String _rotuloDe(Map<String, dynamic> r) {
  if (r['nome'] != null) return '${r['nome']}';
  if (r['brinco'] != null) return '${r['brinco']}';
  if (r['versao'] != null) return '${r['codigo']} v${r['versao']}';
  if (r['fase'] != null) return '${r['codigo']} - ${r['fase']}';
  return '${r['codigo']} - ${r['descricao']}';
}

class FormularioPecuaria extends StatefulWidget {
  final String titulo;
  final List<Campo> campos;
  final Map<String, dynamic>? atual;
  final Map<String, List<Map<String, dynamic>>> referencias;
  final PecuariaService servico;
  final Future<String?> Function(Map<String, dynamic>) enviar;
  const FormularioPecuaria({
    super.key,
    required this.titulo,
    required this.campos,
    required this.referencias,
    required this.servico,
    required this.enviar,
    this.atual,
  });

  @override
  State<FormularioPecuaria> createState() => _FormularioPecuariaState();
}

class _FormularioPecuariaState extends State<FormularioPecuaria> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _valores = {
    for (final c in widget.campos) c.chave: widget.atual?[c.chave],
  };
  bool _salvando = false;

  String? _validar(Campo c, String? texto) {
    final v = texto?.trim() ?? '';
    if (v.isEmpty) return c.obrigatorio ? 'Obrigatório' : null;
    if (c.tipo == Tipo.inteiro && int.tryParse(v) == null) {
      return 'Número inteiro';
    }
    if (c.tipo == Tipo.decimal &&
        double.tryParse(v.replaceAll(',', '.')) == null) {
      return 'Número';
    }
    if (c.tipo == Tipo.data && DateTime.tryParse(v) == null) {
      return 'Data inválida';
    }
    return null;
  }

  Widget _campo(Campo c) {
    final chave = Key('pecuaria-campo-${c.chave}');
    String? exigido(String? v) =>
        c.obrigatorio && (v == null || v.isEmpty) ? 'Obrigatório' : null;
    switch (c.tipo) {
      case Tipo.opcoes:
      case Tipo.referencia:
        return SearchableDropdownField(
          key: chave,
          label: c.rotulo,
          value: _valores[c.chave]?.toString(),
          items: c.tipo == Tipo.opcoes
              ? [
                  for (final o in c.opcoes) {'id': o, 'nome': o}
                ]
              : [
                  for (final r in widget.referencias[c.recurso] ?? const [])
                    {'id': r['id'], 'nome': _rotuloDe(r)}
                ],
          valueField: 'id',
          displayField: 'nome',
          isRequired: c.obrigatorio,
          nullable: !c.obrigatorio,
          validator: exigido,
          onChanged: (v) => setState(() => _valores[c.chave] =
              v == null || c.tipo == Tipo.opcoes ? v : int.tryParse(v)),
        );
      case Tipo.produto:
      case Tipo.parceiro:
        final produto = c.tipo == Tipo.produto;
        return SearchableDropdownField(
          key: chave,
          label: c.rotulo,
          value: _valores[c.chave]?.toString(),
          items: [
            if (_valores[c.chave] != null)
              {
                'id': _valores[c.chave],
                'nome': '${produto ? 'Produto' : 'Parceiro'} ${_valores[c.chave]}'
              },
          ],
          valueField: 'id',
          displayField: 'nome',
          isRequired: c.obrigatorio,
          nullable: !c.obrigatorio,
          validator: exigido,
          loadPage: ({String? busca, required int pagina}) => widget.servico
              .buscar(produto ? 'produto' : 'parceiro',
                  produto ? 'nome' : 'busca', busca, pagina),
          onChanged: (v) =>
              setState(() => _valores[c.chave] = int.tryParse(v ?? '')),
        );
      default:
        return TextFormField(
          key: chave,
          initialValue: _valores[c.chave]?.toString(),
          // Mesma decoracao dos campos de texto da grade do sistema.
          decoration: InputDecoration(
            labelText: c.rotulo + (c.obrigatorio ? ' *' : ''),
            labelStyle:
                const TextStyle(color: GridColors.textSecondary, fontSize: 13),
            isDense: true,
            filled: true,
            fillColor: GridColors.inputBackground,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
            focusedBorder: OutlineInputBorder(
              borderSide: const BorderSide(color: GridColors.primary, width: 1.5),
              borderRadius: BorderRadius.circular(4),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide:
                  const BorderSide(color: GridColors.inputBorder, width: 1.0),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          keyboardType: c.tipo == Tipo.inteiro || c.tipo == Tipo.decimal
              ? const TextInputType.numberWithOptions(
                  decimal: true, signed: true)
              : TextInputType.text,
          validator: (v) => _validar(c, v),
          onChanged: (v) {
            final texto = v.trim();
            _valores[c.chave] = texto.isEmpty
                ? null
                : c.tipo == Tipo.inteiro
                    ? int.tryParse(texto)
                    : c.tipo == Tipo.decimal
                        ? double.tryParse(texto.replaceAll(',', '.'))
                        : texto;
          },
        );
    }
  }

  Future<void> _salvar() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _salvando = true);
    final erro = await widget.enviar(Map<String, dynamic>.from(_valores));
    if (!mounted) return;
    if (erro == null) {
      Navigator.pop(context, true);
    } else {
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(erro)));
    }
  }

  @override
  // Mesmo molde do popup de cadastro da grade do sistema (_buildForm).
  Widget build(BuildContext context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6.0)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 760),
          decoration: BoxDecoration(
            color: GridColors.dialogBackground,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: GridColors.divider),
            boxShadow: const [
              BoxShadow(
                  color: GridColors.shadow,
                  blurRadius: 10.0,
                  offset: Offset(0.0, 10.0)),
            ],
          ),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: GridColors.primary,
                    borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(6),
                        topRight: Radius.circular(6)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.edit_note,
                        color: GridColors.textPrimary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(widget.titulo,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: GridColors.textPrimary)),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close,
                          color: GridColors.textPrimary, size: 18),
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints.tightFor(width: 32, height: 32),
                      tooltip: 'Fechar',
                    ),
                  ]),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                    child: Column(children: [
                      for (final c in widget.campos)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _campo(c)),
                    ]),
                  ),
                ),
                const SizedBox(height: 10),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: Divider(height: 1, color: GridColors.divider),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                            foregroundColor: GridColors.textSecondary,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 10)),
                        child: const Text('CANCELAR'),
                      ),
                      ElevatedButton(
                        onPressed: _salvando ? null : _salvar,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: GridColors.secondary,
                          foregroundColor: GridColors.card,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4)),
                        ),
                        child: _salvando
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor:
                                        AlwaysStoppedAnimation(Colors.white)))
                            : const Text('SALVAR'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
