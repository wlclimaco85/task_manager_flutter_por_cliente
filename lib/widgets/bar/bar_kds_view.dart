import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/bar_caller.dart';
import '../../utils/grid_colors.dart';
import '../../utils/showSnackBar.dart';
import 'bar_formato.dart';

/// Proximo status do preparo e rotulo do botao; ENTREGUE encerra o fluxo.
const Map<String, ({String proximo, String rotulo})> barKdsProximo = {
  'PENDENTE': (proximo: 'PREPARANDO', rotulo: 'Iniciar preparo'),
  'PREPARANDO': (proximo: 'PRONTO', rotulo: 'Marcar pronto'),
  'PRONTO': (proximo: 'ENTREGUE', rotulo: 'Marcar entregue'),
};

/// Fila de preparo (KDS): itens por praca com atualizacao a cada 5 s e avanco de status em um toque.
class BarKdsView extends StatefulWidget {
  const BarKdsView({super.key, this.hasPermission, this.intervalo = const Duration(seconds: 5)});

  final bool Function(String)? hasPermission;
  final Duration intervalo;

  @override
  State<BarKdsView> createState() => _BarKdsViewState();
}

class _BarKdsViewState extends State<BarKdsView> {
  List<Map<String, dynamic>> _fila = [];
  List<Map<String, dynamic>> _pracas = [];
  int? _praca;
  bool _carregando = true;
  bool _ocupado = false;
  String? _erro;
  Timer? _timer;
  int _token = 0; // descarta resposta de um poll antigo quando o filtro mudou
  bool _pracasTentou = false;

  bool get _negado => widget.hasPermission != null && !widget.hasPermission!('view');
  bool get _podeAvancar => widget.hasPermission == null || widget.hasPermission!('edit');

  @override
  void initState() {
    super.initState();
    if (_negado) return;
    _carregar();
    _timer = Timer.periodic(widget.intervalo, (_) => _carregar(silencioso: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _carregar({bool silencioso = false}) async {
    if (!silencioso) setState(() => _carregando = true);
    final token = ++_token;
    final fila = await BarCaller.kdsFila(pracaId: _praca);
    final pracas = _pracas.isEmpty && !_pracasTentou ? await BarCaller.pracas() : null;
    _pracasTentou = true;
    if (!mounted) return;
    if (pracas != null && pracas.ok) _pracas = pracas.dados!;
    if (token != _token) return;
    setState(() {
      _carregando = false;
      if (fila.ok) {
        _fila = fila.dados!;
        _erro = null;
      } else if (!silencioso) {
        _erro = fila.erro;
      }
      if (pracas != null && pracas.ok) _pracas = pracas.dados!;
    });
  }

  Future<void> _avancar(Map<String, dynamic> item) async {
    final prox = barKdsProximo[item['statusPreparo']];
    if (prox == null || _ocupado) return;
    setState(() => _ocupado = true);
    final r = await BarCaller.kdsAvancar((item['id'] as num).toInt(), prox.proximo);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!r.ok) {
      showSnackBar(message: 'Nao foi possivel atualizar o item. ${r.erro}', isError: true, context: context);
    }
    await _carregar(silencioso: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_negado) return const Center(child: Text('Sem permissao para acessar a Cozinha'));
    if (_carregando) return const Center(child: CircularProgressIndicator(color: GridColors.primary));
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
    return Container(
      color: GridColors.pageBackground,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Cozinha / Bar', style: Theme.of(context).textTheme.titleLarge)),
          IconButton(
              tooltip: 'Atualizar', constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: const Icon(Icons.refresh), onPressed: _carregar),
        ]),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
              label: const Text('Todas'),
              selected: _praca == null,
              onSelected: (_) {
                setState(() => _praca = null);
                _carregar(silencioso: true);
              }),
          for (final p in _pracas)
            ChoiceChip(
                label: Text('${p['nome']}'),
                selected: _praca == (p['id'] as num).toInt(),
                onSelected: (_) {
                  setState(() => _praca = (p['id'] as num).toInt());
                  _carregar(silencioso: true);
                }),
        ]),
        const SizedBox(height: 12),
        Expanded(
          child: _fila.isEmpty
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.soup_kitchen_outlined, size: 40, color: GridColors.textMuted),
                  SizedBox(height: 8),
                  Text('Nenhum item na fila'),
                ]))
              : ListView.separated(
                  itemCount: _fila.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _cartao(_fila[i]),
                ),
        ),
      ]),
    );
  }

  Widget _cartao(Map<String, dynamic> item) {
    final status = '${item['statusPreparo']}';
    final prox = barKdsProximo[status];
    final cor = switch (status) {
      'PRONTO' => GridColors.success,
      'PREPARANDO' => GridColors.warningDark,
      _ => GridColors.textMuted,
    };
    final obs = '${item['observacao'] ?? ''}'.trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(width: 4, height: 56, color: cor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${barNum(item['quantidade'])}x ${item['nomeProduto'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text('Mesa ${item['mesaNumero'] ?? '-'}  |  ${item['pracaNome'] ?? 'Sem praca'}  |  ${barPreparoRotulo(status)}'),
              if (obs.isNotEmpty) Text('OBS: $obs', style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
          if (prox != null && _podeAvancar)
            SizedBox(
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: GridColors.buttonBackground, foregroundColor: GridColors.buttonText),
                onPressed: _ocupado ? null : () => _avancar(item),
                child: Text(prox.rotulo),
              ),
            ),
        ]),
      ),
    );
  }
}
