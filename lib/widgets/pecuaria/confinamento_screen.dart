import 'package:flutter/material.dart';

import '../../models/auth_utility.dart';
import '../../services/pecuaria_service.dart';
import '../../utils/app_logger.dart';
import '../searchable_dropdown.dart';
import 'confinamento_base.dart';
import 'confinamento_estrutura.dart';
import 'confinamento_manejo.dart';
import 'confinamento_modelo.dart';
import 'confinamento_resultado.dart';
import 'pecuaria_kit.dart';

/// As 10 telas do prototipo de confinamento.
const telasConfinamento = <(String, String, IconData, List<Widget> Function(Ctx))>[
  ('painel', 'Painel de Confinamento', Icons.bar_chart, telaPainel),
  ('currais', 'Currais e Baias', Icons.grid_view, telaCurrais),
  ('lotes', 'Lotes de Confinamento', Icons.list_alt, telaLotes),
  ('dietas', 'Dietas e Protocolos', Icons.restaurant_menu, telaDietas),
  ('tratos', 'Planejamento de Tratos', Icons.event, telaTratos),
  ('manejo', 'Manejo Diário', Icons.edit_note, telaManejo),
  ('sanidade', 'Ronda Sanitária', Icons.health_and_safety_outlined, telaSanidade),
  ('desempenho', 'Pesagens e Desempenho', Icons.speed, telaDesempenho),
  ('saida', 'Saída e Abate', Icons.local_shipping_outlined, telaSaida),
  ('custos', 'Custos e Resultados', Icons.payments_outlined, telaCustos),
];

class ConfinamentoScreen extends StatefulWidget {
  final PecuariaService? servico;
  const ConfinamentoScreen({super.key, this.servico});

  @override
  State<ConfinamentoScreen> createState() => _ConfinamentoScreenState();
}

class _ConfinamentoScreenState extends State<ConfinamentoScreen> {
  late final PecuariaService _servico = widget.servico ?? PecuariaService();
  String _tela = 'painel';
  int? _loteSel, _curral, _lote;
  String? _fazenda, _fase, _status, _erro;
  Confinamento? _c;
  bool _carregando = false;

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
      final entradas = recursosConfinamento.entries.toList();
      final listas = await Future.wait([for (final e in entradas) _servico.listar(e.value)]);
      _c = Confinamento({for (var i = 0; i < entradas.length; i++) entradas[i].key: listas[i]});
    } catch (e, pilha) {
      AppLogger.i.warn('Confinamento: falha ao carregar: $e\n$pilha');
      _erro = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _carregando = false);
  }

  List<Lote> get _filtrados => [
        for (final l in _c!.ativos)
          if ((_lote == null || l.pk == _lote) &&
              (_curral == null || id(_c!.porId('locais', l.reg['localId'])?['paiId']) == _curral) &&
              (_fase == null || _c!.faseDo(l).fase == _fase) &&
              (_status == null || l.status == _status))
            l
      ];

  Widget _filtro<T>(String rotulo, T? valor, Map<T, String> opcoes, void Function(T?) mudar) => SizedBox(
        width: 210,
        child: DropdownButtonFormField<T>(
          key: ValueKey('$rotulo-$valor'),
          initialValue: valor,
          isExpanded: true,
          decoration: InputDecoration(labelText: rotulo, isDense: true, border: const OutlineInputBorder()),
          items: [
            const DropdownMenuItem(child: Text('Todos')),
            for (final e in opcoes.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => mudar(v)),
        ),
      );

  Widget _conteudo(BuildContext context) {
    if (_precisaEscolher) return const Center(child: Text('Escolha o parceiro (fazenda).'));
    if (_carregando && _c == null) return const Center(child: CircularProgressIndicator());
    if (_erro != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_erro!),
          TextButton(onPressed: _carregar, child: const Text('Tentar novamente')),
        ]),
      );
    }
    final c = _c;
    if (c == null) return const SizedBox.shrink();
    final ctx = Ctx(context, c, _servico, _carregar, (tela, [loteId]) {
      setState(() {
        _tela = tela;
        if (loteId != null) _loteSel = loteId;
      });
    }, _filtrados, _loteSel);
    final montar = telasConfinamento.firstWhere((t) => t.$1 == _tela).$4;
    return ListView(
      key: PageStorageKey(_tela),
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          _filtro<int>('Curral', _curral, {for (final r in c.currais) id(r['id'])!: '${r['codigo']} — ${r['descricao']}'}, (v) => _curral = v),
          _filtro<int>('Lote', _lote, {for (final l in c.ativos) l.pk: '${l.codigo} — ${l.descricao}'}, (v) => _lote = v),
          _filtro<String>('Fase alimentar', _fase, {for (final f in ['Adaptação', 'Crescimento', 'Terminação']) f: f}, (v) => _fase = v),
          _filtro<String>('Status do lote', _status, {for (final s in ['Em adaptação', 'Em crescimento', 'Em terminação', 'Em tratamento']) s: s}, (v) => _status = v),
          OutlinedButton.icon(onPressed: _carregar, icon: const Icon(Icons.refresh), label: Text('Data ${dataBr(c.hoje)}')),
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
                  if (_servico.parceiroId != null) {'id': _servico.parceiroId, 'nome': _fazenda ?? ''},
                ],
                valueField: 'id',
                displayField: 'nome',
                isRequired: false,
                loadPage: ({String? busca, required int pagina}) =>
                    _servico.buscar('parceiro', 'busca', busca, pagina),
                onChanged: (v) {
                  _servico.parceiroId = int.tryParse(v ?? '');
                  _fazenda = null;
                  _c = null;
                  _curral = _lote = _loteSel = null;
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
                for (final t in telasConfinamento)
                  Padding(
                    padding: const EdgeInsets.only(right: 4, top: 4),
                    child: ChoiceChip(
                      key: Key('confinamento-${t.$1}'),
                      avatar: Icon(t.$3, size: 18),
                      label: Text(t.$2),
                      selected: _tela == t.$1,
                      onSelected: (_) => setState(() => _tela = t.$1),
                    ),
                  ),
              ],
            ),
          ),
          if (_carregando && _c != null) const LinearProgressIndicator(),
          Expanded(child: _conteudo(context)),
        ]),
      );
}
