import 'package:flutter/material.dart';
import '../../services/bar_caller.dart';
import '../../utils/grid_colors.dart';
import '../../utils/showSnackBar.dart';
import 'bar_comanda_panel.dart';
import 'bar_formato.dart';

/// Mapa de mesas + comanda. Largura >= 900: duas colunas (mapa | comanda). Abaixo: comanda em tela cheia.
class BarMesasView extends StatefulWidget {
  const BarMesasView({super.key, this.hasPermission, this.modoCaixa = false, this.podeCaixa});

  /// Forca a permissao de caixa nos paineis (testes); nulo = SecurityMatrix da sessao.
  final bool? podeCaixa;

  /// Caixa: mostra so as mesas com conta pedida (aguardando pagamento).
  final bool modoCaixa;

  /// Permissao da tela Comandas (null = sem checagem extra). Sem 'view' mostra aviso e nao consulta o backend.
  final bool Function(String)? hasPermission;

  @override
  State<BarMesasView> createState() => _BarMesasViewState();
}

class _StatusVisual {
  final IconData icone;
  final String texto;
  final Color fundo;
  final Color cor;
  const _StatusVisual(this.icone, this.texto, this.fundo, this.cor);
}

_StatusVisual _visual(String? status) => switch (status) {
      'LIVRE' => const _StatusVisual(
          Icons.check_circle_outline, 'Livre', GridColors.successLight, GridColors.success),
      'OCUPADA' => const _StatusVisual(
          Icons.restaurant, 'Ocupada', GridColors.warningLight, GridColors.warningDark),
      'CONTA_PEDIDA' => const _StatusVisual(
          Icons.receipt_long, 'Conta pedida', GridColors.errorLight, GridColors.error),
      _ => const _StatusVisual(
          Icons.help_outline, 'Indefinido', GridColors.surfaceMuted, GridColors.textMuted),
    };

class _BarMesasViewState extends State<BarMesasView> {
  List<Map<String, dynamic>> _mesas = [];
  // mesaId -> comanda aberta
  Map<int, Map<String, dynamic>> _comandaPorMesa = {};
  bool _carregando = true;
  String? _erro;
  String? _filtro; // null = todas
  int? _mesaSelecionada;
  bool _abrindo = false;

  @override
  void initState() {
    super.initState();
    if (!_negado) _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final mesas = await BarCaller.mesas();
    final comandas = await BarCaller.comandasAbertas();
    if (!mounted) return;
    setState(() {
      _carregando = false;
      if (!mesas.ok) {
        _erro = mesas.erro;
      } else if (!comandas.ok) {
        _erro = comandas.erro;
      } else {
        _mesas = mesas.dados!;
        _comandaPorMesa = {
          for (final c in comandas.dados!)
            if (c['mesaId'] != null) (c['mesaId'] as num).toInt(): c
        };
      }
    });
  }

  Future<void> _tocar(Map<String, dynamic> mesa, bool largo) async {
    if (_abrindo) return;
    final mesaId = (mesa['id'] as num).toInt();
    if (mesa['status'] == 'LIVRE') {
      setState(() => _abrindo = true);
      final r = await BarCaller.abrir(mesaId);
      if (mounted) setState(() => _abrindo = false);
      if (!mounted) return;
      if (!r.ok) {
        showSnackBar(message: 'Nao foi possivel abrir a mesa. ${r.erro}', isError: true, context: context);
        return;
      }
      await _carregar();
    }
    if (!mounted) return;
    if (largo) {
      setState(() => _mesaSelecionada = mesaId);
    } else {
      final comanda = _comandaPorMesa[mesaId];
      if (comanda == null) {
        showSnackBar(message: 'Esta mesa tem uma comanda de outro garcom ou ja foi encerrada. Atualizando mesas.', isError: true, context: context);
        _carregar();
        return;
      }
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => Scaffold(
                    appBar: AppBar(title: Text('Mesa ${mesa['numero']}')),
                    body: SafeArea(child: _painel(mesa, comanda, () => Navigator.pop(context))),
                  )));
      if (mounted) _carregar();
    }
  }

  Widget _painel(Map<String, dynamic> mesa, Map<String, dynamic> comanda, VoidCallback aoFechar) =>
      BarComandaPanel(
        key: ValueKey(comanda['id']),
        comandaId: (comanda['id'] as num).toInt(),
        podeCaixa: widget.podeCaixa,
        mesaNumero: '${mesa['numero']}',
        onChanged: _carregar,
        onFechada: aoFechar,
      );

  bool get _negado => widget.hasPermission != null && !widget.hasPermission!('view');

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        if (_negado) return const Center(child: Text('Sem permissao para acessar Comandas'));
        final largo = c.maxWidth >= 900;
        final mapa = _mapa(largo);
        if (!largo) return mapa;
        final mesa = _mesas.where((m) => (m['id'] as num).toInt() == _mesaSelecionada).firstOrNull;
        final comanda = _mesaSelecionada == null ? null : _comandaPorMesa[_mesaSelecionada];
        return Row(children: [
          Expanded(flex: 5, child: mapa),
          const VerticalDivider(width: 1, color: GridColors.divider),
          Expanded(
              flex: 4,
              child: (mesa == null || comanda == null)
                  ? const Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.touch_app, size: 40, color: GridColors.textMuted),
                      SizedBox(height: 8),
                      Text('Selecione uma mesa'),
                    ]))
                  : _painel(mesa, comanda, () => setState(() => _mesaSelecionada = null))),
        ]);
      });

  Widget _mapa(bool largo) {
    if (_carregando) {
      return const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: GridColors.primary),
        SizedBox(height: 12),
        Text('Carregando mesas...'),
      ]));
    }
    if (_erro != null) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, color: GridColors.error, size: 40),
        const SizedBox(height: 8),
        Text(_erro!, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _carregar, child: const Text('Tentar novamente')),
      ]));
    }
    final base = widget.modoCaixa ? _mesas.where((m) => m['status'] == 'CONTA_PEDIDA').toList() : _mesas;
    final visiveis = _filtro == null ? base : base.where((m) => m['status'] == _filtro).toList();
    return Container(
      color: GridColors.pageBackground,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(widget.modoCaixa ? 'Caixa - contas pedidas' : 'Mesas', style: Theme.of(context).textTheme.titleLarge)),
          IconButton(tooltip: 'Atualizar', icon: const Icon(Icons.refresh), onPressed: _carregar),
        ]),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _chip(null, 'Todas', _mesas.length),
          for (final s in const ['LIVRE', 'OCUPADA', 'CONTA_PEDIDA'])
            _chip(s, _visual(s).texto, _mesas.where((m) => m['status'] == s).length),
        ]),
        const SizedBox(height: 12),
        Expanded(
          child: _mesas.isEmpty
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.table_restaurant, size: 40, color: GridColors.textMuted),
                  SizedBox(height: 8),
                  Text('Nenhuma mesa neste estabelecimento.'),
                  Text('Troque a filial ou cadastre as mesas.'),
                ]))
              : visiveis.isEmpty
                  ? Center(
                      child: TextButton(
                          onPressed: () => setState(() => _filtro = null),
                          child: const Text('Nenhuma mesa com este status. Ver todas')))
                  : RefreshIndicator(
                      onRefresh: _carregar,
                      child: GridView.builder(
                        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: largo ? 180 : 200,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            mainAxisExtent: 152),
                        itemCount: visiveis.length,
                        itemBuilder: (_, i) => _cartao(visiveis[i], largo),
                      ),
                    ),
        ),
      ]),
    );
  }

  Widget _chip(String? status, String texto, int n) => FilterChip(
        selected: _filtro == status,
        avatar: status == null ? null : Icon(_visual(status).icone, size: 18, color: _visual(status).cor),
        label: Text('$texto ($n)'),
        onSelected: (_) => setState(() => _filtro = status),
      );

  Widget _cartao(Map<String, dynamic> mesa, bool largo) {
    final v = _visual(mesa['status'] as String?);
    final comanda = _comandaPorMesa[(mesa['id'] as num).toInt()];
    final total = comanda == null ? null : barMoeda(barValorAPagar(comanda));
    final selecionada = largo && _mesaSelecionada == (mesa['id'] as num).toInt();
    return Semantics(
      button: true,
      label: 'Mesa ${mesa['numero']}, ${v.texto}${total == null ? '' : ', total $total'}',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _tocar(mesa, largo),
        child: Container(
          decoration: BoxDecoration(
            color: selecionada ? GridColors.selectedRow : GridColors.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: selecionada ? GridColors.primary : GridColors.divider,
                width: selecionada ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Faixa lateral na cor do status (o status tambem aparece em icone + texto).
            Container(width: 4, color: v.cor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${mesa['numero']}',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: GridColors.textPrimary)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration:
                        BoxDecoration(color: v.fundo, borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(v.icone, size: 16, color: v.cor),
                      const SizedBox(width: 4),
                      Flexible(
                          child: Text(v.texto,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: GridColors.textPrimary))),
                    ]),
                  ),
                  if (total != null) ...[
                    const Spacer(),
                    Text(total,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, color: GridColors.textPrimary)),
                  ],
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Chip legivel (icone + texto + cor semantica) para o status de mesa nas grids
/// genericas (Cadastro de Mesas). Retorna null quando o campo/valor nao e status de mesa.
Widget? barMesaStatusChip(String fieldName, dynamic valor) {
  if (fieldName != 'status' || valor is! String) return null;
  if (valor != 'LIVRE' && valor != 'OCUPADA' && valor != 'CONTA_PEDIDA') return null;
  final v = _visual(valor);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: v.fundo, borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(v.icone, size: 14, color: v.cor),
      const SizedBox(width: 4),
      Text(v.texto, style: TextStyle(color: v.cor, fontSize: 12, fontWeight: FontWeight.w600)),
    ]),
  );
}
