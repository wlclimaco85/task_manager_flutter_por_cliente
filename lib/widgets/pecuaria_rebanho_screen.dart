import 'package:flutter/material.dart';

import '../models/auth_utility.dart';
import '../services/pecuaria_service.dart';
import 'searchable_dropdown.dart';

enum _Tipo { texto, inteiro, decimal, data, opcoes, referencia, produto }

class _Campo {
  final String chave, rotulo;
  final _Tipo tipo;
  final bool obrigatorio;
  final List<String> opcoes;
  final String? recurso;
  const _Campo(this.chave, this.rotulo,
      {this.tipo = _Tipo.texto,
      this.obrigatorio = false,
      this.opcoes = const [],
      this.recurso});
}

class _Cadastro {
  final String recurso, aba;
  final List<_Campo> campos;
  const _Cadastro(this.recurso, this.aba, this.campos);
}

const _cadastros = [
  _Cadastro('animais', 'Animais', [
    _Campo('brinco', 'Brinco', obrigatorio: true),
    _Campo('sexo', 'Sexo', tipo: _Tipo.opcoes, opcoes: ['M', 'F']),
    _Campo('raca', 'Raça'),
    _Campo('nascimento', 'Nascimento (AAAA-MM-DD)', tipo: _Tipo.data),
    _Campo('categoriaId', 'Categoria', tipo: _Tipo.referencia, recurso: 'categorias'),
    _Campo('loteId', 'Lote', tipo: _Tipo.referencia, recurso: 'lotes'),
  ]),
  _Cadastro('lotes', 'Lotes', [
    _Campo('codigo', 'Código', obrigatorio: true),
    _Campo('descricao', 'Descrição', obrigatorio: true),
    _Campo('tipo', 'Tipo', tipo: _Tipo.opcoes, opcoes: ['CONFINAMENTO', 'LEITE']),
    _Campo('localId', 'Local', tipo: _Tipo.referencia, recurso: 'locais'),
  ]),
  _Cadastro('locais', 'Locais', [
    _Campo('codigo', 'Código', obrigatorio: true),
    _Campo('descricao', 'Descrição', obrigatorio: true),
    _Campo('tipo', 'Tipo', tipo: _Tipo.opcoes, opcoes: ['CURRAL', 'BAIA', 'PIQUETE', 'TANQUE']),
    _Campo('capacidade', 'Capacidade (cabeças)', tipo: _Tipo.inteiro),
  ]),
  _Cadastro('categorias', 'Categorias', [
    _Campo('nome', 'Nome da categoria', obrigatorio: true),
    _Campo('produtoId', 'Produto (usado na NF-e)', tipo: _Tipo.produto, obrigatorio: true),
  ]),
  _Cadastro('movimentos', 'Movimentos', [
    _Campo('tipo', 'Tipo', tipo: _Tipo.opcoes, obrigatorio: true,
        opcoes: ['SALDO_INICIAL', 'AJUSTE_ENTRADA', 'AJUSTE_SAIDA']),
    _Campo('categoriaId', 'Categoria', tipo: _Tipo.referencia, recurso: 'categorias', obrigatorio: true),
    _Campo('quantidade', 'Cabeças', tipo: _Tipo.inteiro, obrigatorio: true),
    _Campo('data', 'Data (AAAA-MM-DD)', tipo: _Tipo.data),
    _Campo('loteId', 'Lote', tipo: _Tipo.referencia, recurso: 'lotes'),
    _Campo('pesoTotal', 'Peso total (kg)', tipo: _Tipo.decimal),
    _Campo('gta', 'Número da GTA'),
    _Campo('observacao', 'Observação'),
  ]),
];

/// Rebanho: mesma tela em Web, Windows e Mobile. So usa cores do tema do app.
class PecuariaRebanhoScreen extends StatefulWidget {
  final PecuariaService? servico;
  const PecuariaRebanhoScreen({super.key, this.servico});

  @override
  State<PecuariaRebanhoScreen> createState() => _PecuariaRebanhoScreenState();
}

class _PecuariaRebanhoScreenState extends State<PecuariaRebanhoScreen> {
  late final PecuariaService _servico = widget.servico ?? PecuariaService();
  final Map<String, List<Map<String, dynamic>>> _dados = {};
  List<Map<String, dynamic>> _saldo = [];
  bool _carregando = false;
  String? _erro;
  String? _fazenda;

  bool get _precisaEscolher =>
      AuthUtility.userInfo?.login?.parceiro?.id == null &&
      _servico.parceiroId == null;

  @override
  void initState() {
    super.initState();
    if (!_precisaEscolher) _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      for (final c in _cadastros) {
        _dados[c.recurso] = await _servico.listar(c.recurso);
      }
      _saldo = await _servico.listar('saldo');
    } catch (e) {
      _erro = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _carregando = false);
  }

  void _avisar(String? mensagem) {
    if (mensagem == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem)));
  }

  String _nomeDe(String recurso, dynamic id) {
    for (final r in _dados[recurso] ?? const []) {
      if (r['id'] == id) return '${r['nome'] ?? r['codigo'] ?? r['brinco']}';
    }
    return '';
  }

  String _titulo(String recurso, Map<String, dynamic> r) => switch (recurso) {
        'animais' => '${r['brinco']}',
        'categorias' => '${r['nome']}',
        'movimentos' =>
          '${r['tipo']}: ${r['quantidade']} (${_nomeDe('categorias', r['categoriaId'])})',
        _ => '${r['codigo']} - ${r['descricao']}',
      };

  String _subtitulo(String recurso, Map<String, dynamic> r) => [
        if (recurso == 'animais') ...[
          r['raca'],
          _nomeDe('categorias', r['categoriaId']),
          _nomeDe('lotes', r['loteId']),
        ],
        if (recurso == 'lotes') ...[r['tipo'], _nomeDe('locais', r['localId'])],
        if (recurso == 'locais') ...[r['tipo'], r['capacidade']],
        if (recurso == 'movimentos') ...[
          r['data'],
          if (r['estornoDeId'] != null) 'estorno',
          r['gta'],
        ],
      ].where((v) => v != null && '$v'.isNotEmpty).join(' · ');

  Future<bool> _confirmar(String pergunta) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(pergunta),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirmar')),
          ],
        ),
      ) ??
      false;

  Future<void> _editar(_Cadastro cadastro, [Map<String, dynamic>? atual]) async {
    final salvou = await showDialog<bool>(
      context: context,
      builder: (_) => _Formulario(
        cadastro: cadastro,
        atual: atual,
        referencias: _dados,
        servico: _servico,
      ),
    );
    if (salvou == true) await _carregar();
  }

  Widget _lista(_Cadastro cadastro) {
    final registros = _dados[cadastro.recurso] ?? const [];
    final movimento = cadastro.recurso == 'movimentos';
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: Key('pecuaria-novo-${cadastro.recurso}'),
        heroTag: cadastro.recurso,
        onPressed: () => _editar(cadastro),
        icon: const Icon(Icons.add),
        label: const Text('Novo'),
      ),
      body: registros.isEmpty
          ? const Center(child: Text('Nenhum registro.'))
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: registros.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final r = registros[i];
                return ListTile(
                  title: Text(_titulo(cadastro.recurso, r)),
                  subtitle: Text(_subtitulo(cadastro.recurso, r)),
                  onTap: movimento ? null : () => _editar(cadastro, r),
                  trailing: movimento && r['estornoDeId'] != null
                      ? null
                      : IconButton(
                          tooltip: movimento ? 'Estornar' : 'Excluir',
                          icon: Icon(movimento ? Icons.undo : Icons.delete_outline),
                          onPressed: () async {
                            final ok = await _confirmar(movimento
                                ? 'Estornar este movimento?'
                                : 'Excluir este registro?');
                            if (!ok) return;
                            _avisar(movimento
                                ? await _servico.estornar(r['id'] as int)
                                : await _servico.excluir(cadastro.recurso, r['id'] as int));
                            await _carregar();
                          },
                        ),
                );
              },
            ),
    );
  }

  Widget _escolherFazenda() => Padding(
        padding: const EdgeInsets.all(12),
        child: SearchableDropdownField(
          label: 'Parceiro (fazenda)',
          value: _servico.parceiroId?.toString(),
          items: [
            if (_servico.parceiroId != null)
              {'id': _servico.parceiroId, 'nome': _fazenda},
          ],
          valueField: 'id',
          displayField: 'nome',
          loadPage: ({String? busca, required int pagina}) =>
              _servico.buscar('parceiro', 'busca', busca, pagina),
          onChanged: (id) {
            _servico.parceiroId = int.tryParse(id ?? '');
            _fazenda = null;
            if (_servico.parceiroId != null) _carregar();
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final semParceiroNoLogin =
        AuthUtility.userInfo?.login?.parceiro?.id == null;
    return DefaultTabController(
      length: _cadastros.length,
      child: Material(
        child: Column(
          children: [
            if (semParceiroNoLogin) _escolherFazenda(),
            if (_saldo.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  for (final s in _saldo)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Chip(label: Text('${s['nome']}: ${s['cabecas']} cab.')),
                    ),
                ]),
              ),
            TabBar(
              isScrollable: true,
              tabs: [for (final c in _cadastros) Tab(text: c.aba)],
            ),
            Expanded(
              child: _precisaEscolher
                  ? const Center(child: Text('Escolha o parceiro para ver o rebanho.'))
                  : _carregando
                      ? const Center(child: CircularProgressIndicator())
                      : _erro != null
                          ? Center(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Text(_erro!),
                                TextButton(onPressed: _carregar, child: const Text('Tentar novamente')),
                              ]),
                            )
                          : TabBarView(children: [for (final c in _cadastros) _lista(c)]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Formulario extends StatefulWidget {
  final _Cadastro cadastro;
  final Map<String, dynamic>? atual;
  final Map<String, List<Map<String, dynamic>>> referencias;
  final PecuariaService servico;
  const _Formulario(
      {required this.cadastro, this.atual, required this.referencias, required this.servico});

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _valores = {
    for (final c in widget.cadastro.campos) c.chave: widget.atual?[c.chave],
  };
  bool _salvando = false;

  String? _validar(_Campo c, String? texto) {
    final v = texto?.trim() ?? '';
    if (v.isEmpty) return c.obrigatorio ? 'Obrigatório' : null;
    if (c.tipo == _Tipo.inteiro && int.tryParse(v) == null) return 'Número inteiro';
    if (c.tipo == _Tipo.decimal && double.tryParse(v.replaceAll(',', '.')) == null) {
      return 'Número';
    }
    if (c.tipo == _Tipo.data && DateTime.tryParse(v) == null) return 'Data inválida';
    return null;
  }

  Widget _campo(_Campo c) {
    switch (c.tipo) {
      case _Tipo.opcoes:
      case _Tipo.referencia:
        final itens = c.tipo == _Tipo.opcoes
            ? [for (final o in c.opcoes) {'id': o, 'nome': o}]
            : [
                for (final r in widget.referencias[c.recurso] ?? const [])
                  {'id': r['id'], 'nome': r['nome'] ?? '${r['codigo']} - ${r['descricao']}'}
              ];
        return SearchableDropdownField(
          key: Key('pecuaria-campo-${c.chave}'),
          label: c.rotulo,
          value: _valores[c.chave]?.toString(),
          items: itens,
          valueField: 'id',
          displayField: 'nome',
          isRequired: c.obrigatorio,
          nullable: !c.obrigatorio,
          validator: (v) => c.obrigatorio && (v == null || v.isEmpty) ? 'Obrigatório' : null,
          onChanged: (v) => setState(() => _valores[c.chave] =
              v == null || c.tipo == _Tipo.opcoes ? v : int.tryParse(v)),
        );
      case _Tipo.produto:
        return SearchableDropdownField(
          key: Key('pecuaria-campo-${c.chave}'),
          label: c.rotulo,
          value: _valores[c.chave]?.toString(),
          items: [
            if (_valores[c.chave] != null)
              {'id': _valores[c.chave], 'nome': widget.atual?['nome'] ?? 'Produto ${_valores[c.chave]}'},
          ],
          valueField: 'id',
          displayField: 'nome',
          isRequired: true,
          validator: (v) => v == null || v.isEmpty ? 'Obrigatório' : null,
          loadPage: ({String? busca, required int pagina}) =>
              widget.servico.buscar('produto', 'nome', busca, pagina),
          onChanged: (v) => setState(() => _valores[c.chave] = int.tryParse(v ?? '')),
        );
      default:
        return TextFormField(
          key: Key('pecuaria-campo-${c.chave}'),
          initialValue: _valores[c.chave]?.toString(),
          decoration: InputDecoration(labelText: c.rotulo),
          keyboardType: c.tipo == _Tipo.inteiro || c.tipo == _Tipo.decimal
              ? TextInputType.number
              : TextInputType.text,
          validator: (v) => _validar(c, v),
          onChanged: (v) {
            final texto = v.trim();
            _valores[c.chave] = texto.isEmpty
                ? null
                : c.tipo == _Tipo.inteiro
                    ? int.tryParse(texto)
                    : c.tipo == _Tipo.decimal
                        ? double.tryParse(texto.replaceAll(',', '.'))
                        : texto;
          },
        );
    }
  }

  Future<void> _salvar() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _salvando = true);
    final erro = await widget.servico.salvar(
      widget.cadastro.recurso,
      widget.atual?['id'] as int?,
      Map<String, dynamic>.from(_valores),
    );
    if (!mounted) return;
    if (erro == null) {
      Navigator.pop(context, true);
    } else {
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erro)));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('${widget.atual == null ? 'Novo' : 'Editar'} - ${widget.cadastro.aba}'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              child: Column(children: [
                for (final c in widget.cadastro.campos)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: _campo(c)),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _salvando ? null : _salvar, child: const Text('Salvar')),
        ],
      );
}
