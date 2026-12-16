import 'package:flutter/material.dart';

import '../../models/auth_utility.dart';
import '../../services/pecuaria_service.dart';
import '../../utils/app_logger.dart';
import '../searchable_dropdown.dart';
import 'leite_modelo.dart';
import 'leite_telas.dart';

/// As 7 telas do prototipo de gestao leiteira.
const telasLeite = <(String, String, IconData, List<Widget> Function(CtxLeite))>[
  ('painel', 'Painel Gerencial Leiteiro', Icons.bar_chart, telaPainelLeite),
  ('portal', 'Portal de Produção Leiteira', Icons.edit_note, telaPortal),
  ('destinacao', 'Produção e Destinação do Leite', Icons.table_chart_outlined, telaDestinacao),
  ('lactacoes', 'Lactações e Grupos Produtivos', Icons.list_alt, telaLactacoes),
  ('laudos', 'Análises Laboratoriais do Leite', Icons.science_outlined, telaLaudos),
  ('custos', 'Apuração de Custos do Leite', Icons.payments_outlined, telaCustosLeite),
  ('rentabilidade', 'Análise de Rentabilidade e Desempenho', Icons.speed, telaRentabilidade),
];

class LeiteScreen extends StatefulWidget {
  final PecuariaService? servico;
  const LeiteScreen({super.key, this.servico});

  @override
  State<LeiteScreen> createState() => _LeiteScreenState();
}

class _LeiteScreenState extends State<LeiteScreen> {
  late final PecuariaService _servico = widget.servico ?? PecuariaService();
  String _tela = 'painel';
  late String _competencia = _mes(DateTime.now());
  String? _erro;
  Leite? _m;
  bool _carregando = false;

  static String _mes(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

  bool get _precisaEscolher =>
      AuthUtility.userInfo?.login?.parceiro?.id == null &&
      _servico.parceiroId == null;

  @override
  void initState() {
    super.initState();
    if (!_precisaEscolher) _carregar();
  }

  Future<void> _carregar() async {
    final competencia = _competencia;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final entradas = recursosLeite.entries.toList();
      final filtro = {'competencia': competencia};
      final listas = await Future.wait([
        for (final e in entradas) _servico.listar(e.value),
        _servico.listar('leite/apuracao', filtro),
        _servico.listar('leite/conciliacao', filtro),
        _servico.listar('leite/grupos', filtro),
        for (final c in _anteriores(competencia)) _servico.listar('leite/apuracao', {'competencia': c}),
      ]);
      if (competencia != _competencia) return;
      final apuracao = listas[entradas.length];
      final anteriores = _anteriores(competencia);
      final historico = <String, Map<String, dynamic>>{
        for (var i = 0; i < anteriores.length; i++)
          anteriores[i]: listas[entradas.length + 3 + i].isEmpty ? const {} : listas[entradas.length + 3 + i].first,
        competencia: apuracao.isEmpty ? const {} : apuracao.first,
      };
      _m = Leite(
        {for (var i = 0; i < entradas.length; i++) entradas[i].key: listas[i]},
        competencia: competencia,
        historico: historico,
        apuracao: apuracao.isEmpty ? const {} : apuracao.first,
        conciliacao: listas[entradas.length + 1],
        grupos: listas[entradas.length + 2],
      );
    } catch (e, pilha) {
      AppLogger.i.warn('Leite: falha ao carregar: $e\n$pilha');
      _erro = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _carregando = false);
  }

  static List<String> _anteriores(String competencia) {
    final a = int.parse(competencia.substring(0, 4)), m = int.parse(competencia.substring(5));
    return [for (var i = 5; i > 0; i--) _mes(DateTime(a, m - i))];
  }

  Widget _competencias() {
    final hoje = DateTime.now();
    return SizedBox(
      width: 200,
      child: DropdownButtonFormField<String>(
        initialValue: _competencia,
        decoration: const InputDecoration(labelText: 'Competência', isDense: true, border: OutlineInputBorder()),
        items: [
          for (var i = 0; i < 18; i++)
            () {
              final d = DateTime(hoje.year, hoje.month - i);
              return DropdownMenuItem(value: _mes(d), child: Text('${d.month.toString().padLeft(2, '0')}/${d.year}'));
            }(),
        ],
        onChanged: (v) {
          if (v == null) return;
          _competencia = v;
          _carregar();
        },
      ),
    );
  }

  Widget _conteudo(BuildContext context) {
    if (_precisaEscolher) return const Center(child: Text('Escolha o parceiro (fazenda).'));
    if (_carregando && _m == null) return const Center(child: CircularProgressIndicator());
    if (_erro != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_erro!),
          TextButton(onPressed: _carregar, child: const Text('Tentar novamente')),
        ]),
      );
    }
    final m = _m;
    if (m == null) return const SizedBox.shrink();
    final ctx = CtxLeite(context, m, _servico, _carregar, (tela) => setState(() => _tela = tela));
    final montar = telasLeite.firstWhere((t) => t.$1 == _tela).$4;
    return ListView(
      key: PageStorageKey('leite-$_tela'),
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          _competencias(),
          OutlinedButton.icon(onPressed: _carregar, icon: const Icon(Icons.refresh), label: const Text('Atualizar')),
        ]),
        const SizedBox(height: 12),
        ...montar(ctx),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Material(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (AuthUtility.userInfo?.login?.parceiro?.id == null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: SearchableDropdownField(
                key: const Key('pecuaria-fazenda'),
                label: 'Parceiro (fazenda)',
                value: _servico.parceiroId?.toString(),
                items: [
                  if (_servico.parceiroId != null) {'id': _servico.parceiroId, 'nome': ''},
                ],
                valueField: 'id',
                displayField: 'nome',
                isRequired: false,
                loadPage: ({String? busca, required int pagina}) =>
                    _servico.buscar('parceiro', 'busca', busca, pagina),
                onChanged: (v) {
                  _servico.parceiroId = int.tryParse(v ?? '');
                  _m = null;
                  if (_precisaEscolher) {
                    setState(() {});
                  } else {
                    _carregar();
                  }
                },
              ),
            ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final t in telasLeite)
                  Padding(
                    padding: const EdgeInsets.only(right: 4, top: 4),
                    child: ChoiceChip(
                      key: Key('leite-${t.$1}'),
                      avatar: Icon(t.$3, size: 18),
                      label: Text(t.$2),
                      selected: _tela == t.$1,
                      onSelected: (_) => setState(() => _tela = t.$1),
                    ),
                  ),
              ],
            ),
          ),
          if (_carregando && _m != null) const LinearProgressIndicator(),
          Expanded(child: _conteudo(context)),
        ]),
      );
}
