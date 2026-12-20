import 'package:flutter/material.dart';
import '../../models/auth_utility.dart';
import '../../services/bar_caller.dart';
import '../../utils/dropdown_helpers.dart';
import '../../utils/grid_colors.dart';
import '../../utils/showSnackBar.dart';
import '../searchable_dropdown.dart';
import 'bar_formato.dart';

/// Comanda aberta de uma mesa: itens, adicionar, cancelar e fechar conta.
/// Mesma tela para Web, Windows e Mobile (o container decide se vira painel ou tela cheia).
class BarComandaPanel extends StatefulWidget {
  final int comandaId;
  final String mesaNumero;

  /// Chamado apos qualquer mudanca (item lancado/cancelado) para o mapa recarregar os totais.
  final VoidCallback onChanged;

  /// Chamado depois que a conta e fechada.
  final VoidCallback onFechada;

  const BarComandaPanel({
    super.key,
    required this.comandaId,
    required this.mesaNumero,
    required this.onChanged,
    required this.onFechada,
  });

  @override
  State<BarComandaPanel> createState() => _BarComandaPanelState();
}

class _BarComandaPanelState extends State<BarComandaPanel> {
  Map<String, dynamic>? _comanda;
  List<Map<String, dynamic>> _itens = [];
  bool _carregando = true;
  bool _ocupado = false;
  List<String> _avisos = [];
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(covariant BarComandaPanel old) {
    super.didUpdateWidget(old);
    if (old.comandaId != widget.comandaId) _carregar();
  }

  bool get _aberta => _comanda?['status'] == 'ABERTA';

  List<Map<String, dynamic>> get _itensAtivos =>
      _itens.where((i) => i['cancelado'] != true).toList();

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final r = await BarCaller.comanda(widget.comandaId);
    if (!mounted) return;
    setState(() {
      _carregando = false;
      if (r.ok) {
        _aplicar(r.dados!);
      } else {
        _erro = r.erro;
      }
    });
  }

  void _aplicar(Map<String, dynamic> dto) {
    _avisos = (dto['avisos'] as List? ?? []).map((e) => '$e').toList();
    _comanda = dto['comanda'] is Map ? Map<String, dynamic>.from(dto['comanda']) : null;
    _itens = (dto['itens'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Executa uma mutacao, bloqueando toques duplos, e mostra o erro em SnackBar.
  Future<bool> _executar(Future<BarResultado<Map<String, dynamic>>> Function() acao,
      String Function() sucesso) async {
    if (_ocupado) return false;
    setState(() => _ocupado = true);
    final r = await acao();
    if (!mounted) return false;
    setState(() {
      _ocupado = false;
      if (r.ok) _aplicar(r.dados!);
    });
    showSnackBar(
        message: r.ok ? sucesso() : 'Nao foi possivel concluir. ${r.erro}',
        isError: !r.ok,
        context: context);
    if (r.ok) {
      widget.onChanged();
    } else {
      _carregar();
    }
    return r.ok;
  }

  Future<void> _adicionar() async {
    final escolha = await showDialog<_NovoItem>(
        context: context, builder: (_) => const _AdicionarItemDialog());
    if (escolha == null) return;
    await _executar(
        () => BarCaller.adicionarItem(widget.comandaId, escolha.produtoId, escolha.quantidade,
            observacao: escolha.observacao),
        () => 'Item lancado.');
  }

  Future<void> _cancelar(Map<String, dynamic> item) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar item?'),
        content: Text('${item['quantidade']} x ${(item['nomeProduto'] as String?)?.trim().isNotEmpty == true ? item['nomeProduto'] : 'Produto #${item['produtoId']}'}'),
        actions: [
          TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Voltar')),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: GridColors.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancelar item')),
        ],
      ),
    );
    if (confirmou != true) return;
    await _executar(() => BarCaller.cancelarItem(widget.comandaId, (item['id'] as num).toInt()),
        () => 'Item cancelado.');
  }

  Future<void> _fechar() async {
    final subtotal = barNum(_comanda?['total']);
    final r = await showDialog<({num taxa, String forma})>(
        context: context, builder: (_) => _FecharContaDialog(subtotal: subtotal));
    if (r == null) return;
    final ok = await _executar(() => BarCaller.fechar(widget.comandaId, r.taxa, r.forma),
        () => _avisos.isEmpty ? 'Conta fechada.' : 'Conta fechada. Aviso: ${_avisos.join('; ')}');
    if (ok) {
      widget.onFechada();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: GridColors.primary),
        SizedBox(height: 12),
        Text('Carregando comanda...'),
      ]));
    }
    if (_erro != null) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, color: GridColors.error, size: 40),
                const SizedBox(height: 8),
                Text(_erro!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _carregar, child: const Text('Tentar novamente')),
              ])));
    }
    final total = barMoeda(_comanda?['total']);
    return Container(
      color: GridColors.pageBackground,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(
          color: GridColors.gridHeader,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                  child: Text('Mesa ${widget.mesaNumero}',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: GridColors.textPrimary))),
              Semantics(
                  label: 'Total $total',
                  child: Text(total,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: GridColors.textPrimary, fontWeight: FontWeight.bold))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: GridColors.buttonBackground,
                foregroundColor: GridColors.buttonText),
            onPressed: _aberta && !_ocupado ? _adicionar : null,
            icon: const Icon(Icons.add),
            label: Text(_aberta ? 'Adicionar item' : 'Comanda fechada'),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _itensAtivos.isEmpty
              ? const Center(child: Text('Nenhum item lancado'))
              : ListView.separated(
                  itemCount: _itensAtivos.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: GridColors.divider),
                  itemBuilder: (_, i) => _linha(_itensAtivos[i]),
                ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: GridColors.buttonBackground,
                foregroundColor: GridColors.buttonText),
            onPressed: _aberta && !_ocupado && _itensAtivos.isNotEmpty ? _fechar : null,
            child: const Text('Fechar conta'),
          ),
        ),
      ]),
    );
  }

  Widget _linha(Map<String, dynamic> item) {
    final qtd = barNum(item['quantidade']);
    final preco = barNum(item['precoUnitario']);
    final subtotal = barMoeda(qtd * preco);
    final obs = (item['observacao'] ?? '').toString();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 8,
      title: Text((item['nomeProduto'] as String?)?.trim().isNotEmpty == true ? item['nomeProduto'] as String : 'Produto #${item['produtoId']}', maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text('$qtd x ${barMoeda(preco)}${obs.isEmpty ? '' : '\n$obs'}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(subtotal, style: const TextStyle(fontWeight: FontWeight.bold)),
        IconButton(
          tooltip: 'Cancelar ${(item['nomeProduto'] as String?)?.trim().isNotEmpty == true ? item['nomeProduto'] : 'item ${item['produtoId']}'}',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(Icons.delete_outline, color: GridColors.error),
          onPressed: _aberta && !_ocupado ? () => _cancelar(item) : null,
        ),
      ]),
    );
  }
}

class _NovoItem {
  final int produtoId;
  final num quantidade;
  final String? observacao;
  const _NovoItem(this.produtoId, this.quantidade, this.observacao);
}

class _AdicionarItemDialog extends StatefulWidget {
  const _AdicionarItemDialog();

  @override
  State<_AdicionarItemDialog> createState() => _AdicionarItemDialogState();
}

class _AdicionarItemDialogState extends State<_AdicionarItemDialog> {
  String? _produtoId;
  Map<String, dynamic>? _produto;
  int _quantidade = 1;
  final _obs = TextEditingController();

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final login = AuthUtility.userInfo?.login;
    final empId = login?.empresa?.id?.toString();
    final parcId = login?.parceiro?.id?.toString();
    final preco = barNum(_produto?['preco']);
    return AlertDialog(
      title: const Text('Adicionar item'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SearchableDropdownField(
              label: 'Produto',
              value: _produtoId,
              items: const [],
              valueField: 'id',
              displayField: 'nome',
              loadPage: ({String? busca, required int pagina}) =>
                  DropdownHelpers.produtosContabeisBusca(
                      busca: busca,
                      pagina: pagina,
                      tamanho: 20,
                      empresaId: empId,
                      parceiroId: parcId),
              labelResolver: DropdownHelpers.produtoContabilLabelPorId,
              onChanged: (v) => setState(() => _produtoId = v),
              onItemSelected: (m) => setState(() => _produto = m),
            ),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                  tooltip: 'Diminuir quantidade',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: _quantidade > 1 ? () => setState(() => _quantidade--) : null,
                  icon: const Icon(Icons.remove)),
              SizedBox(
                  width: 56,
                  child: Text('$_quantidade',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                  tooltip: 'Aumentar quantidade',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => setState(() => _quantidade++),
                  icon: const Icon(Icons.add)),
            ]),
            TextField(
                controller: _obs,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Observacao (opcional)')),
            if (_produto != null && preco > 0)
              Text('Total do item: ${barMoeda(preco * _quantidade)}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: GridColors.buttonBackground,
              foregroundColor: GridColors.buttonText),
          onPressed: int.tryParse(_produtoId ?? '') == null
              ? null
              : () => Navigator.pop(
                  context,
                  _NovoItem(int.parse(_produtoId!), _quantidade,
                      _obs.text.trim().isEmpty ? null : _obs.text.trim())),
          child: const Text('Adicionar'),
        ),
      ],
    );
  }
}

class _FecharContaDialog extends StatefulWidget {
  final num subtotal;
  const _FecharContaDialog({required this.subtotal});

  @override
  State<_FecharContaDialog> createState() => _FecharContaDialogState();
}

class _FecharContaDialogState extends State<_FecharContaDialog> {
  final _taxa = TextEditingController(text: '0');
  String _forma = 'DINHEIRO';
  static const _formas = {
    'DINHEIRO': 'Dinheiro',
    'PIX': 'Pix',
    'CARTAO_DEBITO': 'Cartao de debito',
    'CARTAO_CREDITO': 'Cartao de credito',
    'OUTROS': 'Outros',
  };

  @override
  void dispose() {
    _taxa.dispose();
    super.dispose();
  }

  num? get _valor {
    final v = num.tryParse(_taxa.text.replaceAll(',', '.').trim());
    return (v == null || v < 0 || v > 30) ? null : v;
  }

  @override
  Widget build(BuildContext context) {
    final v = _valor;
    final taxaValor = v == null ? 0 : widget.subtotal * v / 100;
    return AlertDialog(
      title: const Text('Fechar conta'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Subtotal: ${barMoeda(widget.subtotal)}'),
        const SizedBox(height: 8),
        TextField(
          controller: _taxa,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: 'Taxa de servico (%)',
              errorText: v == null ? 'Informe de 0 a 30%' : null),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final p in const [0, 5, 10, 15])
            ActionChip(label: Text('$p%'), onPressed: () => setState(() => _taxa.text = '$p')),
        ]),
        const SizedBox(height: 12),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _forma,
          decoration: const InputDecoration(labelText: 'Forma de pagamento'),
          items: [
            for (final e in _formas.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (x) => setState(() => _forma = x ?? _forma),
        ),
        Text('Taxa: ${barMoeda(taxaValor)}'),
        Text('TOTAL: ${barMoeda(widget.subtotal + taxaValor)}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: GridColors.buttonBackground,
              foregroundColor: GridColors.buttonText),
          onPressed: v == null ? null : () => Navigator.pop(context, (taxa: v, forma: _forma)),
          child: const Text('Confirmar fechamento'),
        ),
      ],
    );
  }
}
