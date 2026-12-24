import 'package:flutter/material.dart';
import '../../models/auth_utility.dart';
import '../../services/bar_caller.dart';
import '../../utils/app_logger.dart';
import '../../services/bar_cupom_pdf.dart';
import '../../services/bar_ticket_pdf.dart';
import '../../utils/security_matrix.dart';
import '../../services/print_service_nfce.dart';
import '../../utils/dropdown_helpers.dart';
import '../../utils/grid_colors.dart';
import '../../utils/showSnackBar.dart';
import '../searchable_dropdown.dart';
import 'bar_comanda_extras.dart';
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

  /// Forca a permissao de caixa (testes); nulo = usa a SecurityMatrix da sessao.
  final bool? podeCaixa;

  const BarComandaPanel({
    super.key,
    required this.comandaId,
    required this.mesaNumero,
    required this.onChanged,
    required this.onFechada,
    this.podeCaixa,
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
  bool get _aguardando => _comanda?['status'] == 'AGUARDANDO_PAGAMENTO';

  List<Map<String, dynamic>> _pagamentos = [];
  int? _nfceId;

  num get _pago => _pagamentos.fold<num>(0, (s, p) => s + barNum(p['valor']));
  num get _gorjeta => barNum(_comanda?['gorjeta']);
  num get _totalAPagar => barNum(_comanda?['total']) + _gorjeta;
  num get _restante => _totalAPagar - _pago;

  // Acoes de caixa (pagar, cancelar, reabrir, fechar) seguem a permissao, nao o nome da role.
  bool get _podeCaixa => widget.podeCaixa ?? SecurityMatrix.current().canUpdate(AppScreen.barCaixa);

  List<Map<String, dynamic>> _parcelas = [];
  List<Map<String, dynamic>> _pedidosCliente = [];
  bool get _dividida => _parcelas.isNotEmpty;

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
    if (r.ok) await _carregarExtras();
  }

  /// Parcelas da conta dividida e pedidos do cliente (QR); falha aqui nao derruba a comanda.
  Future<void> _carregarExtras() async {
    final parcelas = _aguardando ? await BarCaller.parcelas(widget.comandaId) : null;
    final pedidos = _aberta ? await BarCaller.pedidosCliente() : null;
    if (!mounted) return;
    setState(() {
      _parcelas = parcelas != null && parcelas.ok ? parcelas.dados! : [];
      _pedidosCliente = pedidos != null && pedidos.ok
          ? pedidos.dados!.where((p) => (p['comandaId'] as num?)?.toInt() == widget.comandaId).toList()
          : [];
    });
  }

  void _aplicar(Map<String, dynamic> dto) {
    _avisos = (dto['avisos'] as List? ?? []).map((e) => '$e').toList();
    _comanda = dto['comanda'] is Map ? Map<String, dynamic>.from(dto['comanda']) : null;
    _pagamentos = (dto['pagamentos'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    _nfceId = (dto['nfceId'] as num?)?.toInt();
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
      await _carregarExtras();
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

  /// Pedir a conta: trava os lancamentos e imprime o cupom de conferencia (SEM valor fiscal).
  Future<void> _pedirConta() async {
    final cfg = await BarCaller.config();
    if (!mounted) return;
    if (!cfg.ok) AppLogger.i.warn('Bar: taxa padrao indisponivel, usando 10%: ${cfg.erro}');
    final padrao = cfg.ok ? barNum(cfg.dados?['taxaServicoPadrao']) : 10;
    final r = await showDialog<({num taxa, num gorjeta})>(
        context: context,
        builder: (_) => _PedirContaDialog(subtotal: barNum(_comanda?['total']), taxaInicial: padrao));
    if (r == null) return;
    final ok = await _executar(() => BarCaller.pedirConta(widget.comandaId, r.taxa, gorjeta: r.gorjeta),
        () => 'Conta pedida. Imprimindo conferencia...');
    if (ok && mounted) await _imprimirConferencia();
  }

  /// Imprime (ou reimprime) o cupom de conferencia; falha vira SnackBar, nunca trava a tela.
  Future<void> _imprimirConferencia() async {
    final r = await BarCaller.cupomConta(widget.comandaId);
    if (!mounted) return;
    if (!r.ok) {
      showSnackBar(message: 'Nao foi possivel montar a conferencia. ${r.erro}', isError: true, context: context);
      return;
    }
    final erro = await BarCupomPdf.imprimir(r.dados!);
    if (erro != null && mounted) showSnackBar(message: erro, isError: true, context: context);
  }

  Future<void> _reabrir() async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reabrir a conta?'),
        content: const Text('Os lancamentos voltam a ser liberados. So e possivel antes de qualquer pagamento.'),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reabrir')),
        ],
      ),
    );
    if (confirmou != true) return;
    await _executar(() => BarCaller.reabrir(widget.comandaId), () => 'Conta reaberta.');
  }

  /// Registra o pagamento; ao quitar, a comanda fecha, a NFC-e e emitida no backend e o cupom fiscal e impresso.
  Future<void> _pagar() async {
    final r = await showDialog<({String forma, num valor})>(
        context: context, builder: (_) => _PagamentoDialog(restante: _restante));
    if (r == null) return;
    final ok = await _executar(
        () => BarCaller.pagar(widget.comandaId, r.forma, valor: r.valor),
        () => _comanda?['status'] == 'FECHADA'
            ? (_avisos.isEmpty ? 'Conta quitada.' : 'Conta quitada. ${_avisos.join('; ')}')
            : 'Pagamento registrado. Falta ${barMoeda(_restante)}.');
    if (!ok || !mounted || _comanda?['status'] != 'FECHADA') return;
    final nfceId = _nfceId;
    if (nfceId != null) {
      await PrintServiceNfce().imprimirDanfe(context, nfceId);
    }
    widget.onFechada();
  }

  Future<void> _dividir() async {
    final d = await showDialog<BarDivisao>(
        context: context,
        builder: (_) => BarDividirDialog(itensAtivos: _itensAtivos, totalAPagar: _totalAPagar));
    if (d == null || _ocupado) return;
    setState(() => _ocupado = true);
    final r = d.partes != null
        ? await BarCaller.dividirPorPessoas(widget.comandaId, d.partes!)
        : await BarCaller.dividirPorItens(widget.comandaId, d.grupos!);
    if (!mounted) return;
    setState(() => _ocupado = false);
    showSnackBar(
        message: r.ok ? 'Conta dividida em ${r.dados!.length} parcelas.' : 'Nao foi possivel dividir. ${r.erro}',
        isError: !r.ok,
        context: context);
    if (r.ok) await _carregar();
  }

  Future<void> _pagarParcela(Map<String, dynamic> parcela) async {
    final forma = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(title: Text('Pagar ${parcela['rotulo']} (${barMoeda(parcela['valor'])})'), children: [
              for (final f in barFormasPagamento.entries)
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, f.key),
                    child: SizedBox(height: 44, child: Align(alignment: Alignment.centerLeft, child: Text(f.value)))),
            ]));
    if (forma == null) return;
    final ok = await _executar(
        () => BarCaller.pagarParcela(widget.comandaId, (parcela['id'] as num).toInt(), forma),
        () => 'Parcela paga.');
    if (!ok || !mounted || _comanda?['status'] != 'FECHADA') return;
    final nfceId = _nfceId;
    if (nfceId != null) await PrintServiceNfce().imprimirDanfe(context, nfceId);
    widget.onFechada();
  }

  Future<void> _transferir() async {
    final mesas = await BarCaller.mesas();
    if (!mounted) return;
    if (!mesas.ok) {
      showSnackBar(message: 'Nao foi possivel listar as mesas. ${mesas.erro}', isError: true, context: context);
      return;
    }
    final destino = await showDialog<int>(
        context: context,
        builder: (_) => BarTransferirDialog(mesasLivres: mesas.dados!.where((m) => m['status'] == 'LIVRE').toList()));
    if (destino == null) return;
    final ok = await _executar(() => BarCaller.transferir(widget.comandaId, destino), () => 'Comanda transferida.');
    if (ok) widget.onFechada();
  }

  /// Ticket de preparo por praca (sem valores): escolhe a praca entre as dos itens lancados.
  Future<void> _imprimirTicket() async {
    final pracas = await BarCaller.pracas();
    if (!mounted) return;
    if (!pracas.ok) {
      showSnackBar(message: 'Nao foi possivel listar as pracas. ${pracas.erro}', isError: true, context: context);
      return;
    }
    final usadas = _itensAtivos.map((i) => (i['pracaId'] as num?)?.toInt()).whereType<int>().toSet();
    final lista = pracas.dados!.where((p) => usadas.contains((p['id'] as num).toInt())).toList();
    if (lista.isEmpty) {
      showSnackBar(message: 'Nenhum item desta comanda tem praca de preparo.', isError: true, context: context);
      return;
    }
    final pracaId = await showDialog<int>(context: context, builder: (_) => BarEscolherPracaDialog(pracas: lista));
    if (pracaId == null) return;
    final t = await BarCaller.ticketPraca(widget.comandaId, pracaId);
    if (!mounted) return;
    if (!t.ok) {
      showSnackBar(message: 'Nao foi possivel montar o ticket. ${t.erro}', isError: true, context: context);
      return;
    }
    final erro = await BarTicketPdf.imprimir(t.dados!);
    if (erro != null && mounted) showSnackBar(message: erro, isError: true, context: context);
  }

  Future<void> _decidirPedido(Map<String, dynamic> p, bool aprovar) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final id = (p['id'] as num).toInt();
    final r = aprovar ? await BarCaller.aprovarPedido(id) : await BarCaller.recusarPedido(id);
    if (!mounted) return;
    setState(() => _ocupado = false);
    showSnackBar(
        message: r.ok ? (aprovar ? 'Pedido aprovado e lancado.' : 'Pedido recusado.') : 'Nao foi possivel concluir. ${r.erro}',
        isError: !r.ok,
        context: context);
    await _carregar();
    widget.onChanged();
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
        if (_gorjeta > 0)
          Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Gorjeta ${barMoeda(_gorjeta)}  |  A pagar ${barMoeda(_totalAPagar)}',
                  textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.bold))),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: GridColors.buttonBackground,
                foregroundColor: GridColors.buttonText),
            onPressed: _aberta && !_ocupado ? _adicionar : null,
            icon: const Icon(Icons.add),
            label: Text(_aberta
                ? 'Adicionar item'
                : _aguardando
                    ? 'Conta pedida: itens travados'
                    : 'Comanda fechada'),
          ),
        ),
        if (_pedidosCliente.isNotEmpty) ...[
          const SizedBox(height: 8),
          BarPedidosClienteSection(
              pedidos: _pedidosCliente,
              ocupado: _ocupado,
              onAprovar: (p) => _decidirPedido(p, true),
              onRecusar: (p) => _decidirPedido(p, false)),
        ],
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
        if (_aguardando) ..._acoesAguardando() else ..._acoesAberta(),
      ]),
    );
  }

  List<Widget> _acoesAberta() => [
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: GridColors.buttonBackground,
                foregroundColor: GridColors.buttonText),
            onPressed: _aberta && !_ocupado ? _pedirConta : null,
            icon: const Icon(Icons.receipt_long),
            label: const Text('Pedir a conta'),
          ),
        ),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 4, children: [
          if (_aberta)
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                onPressed: _ocupado ? null : _transferir,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Transferir mesa'),
              ),
            ),
          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _ocupado ? null : _imprimirTicket,
              icon: const Icon(Icons.print_outlined),
              label: const Text('Ticket de preparo'),
            ),
          ),
        ]),
        if (_aberta && _podeCaixa)
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: _ocupado ? null : _fechar,
            child: const Text('Fechar direto (sem conferencia)'),
          ),
      ];

  List<Widget> _acoesAguardando() => [
        Semantics(
          label: 'Pago ${barMoeda(_pago)}, falta ${barMoeda(_restante)}',
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Pago ${barMoeda(_pago)}  |  Falta ${barMoeda(_restante)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        if (_dividida)
          BarParcelasSection(parcelas: _parcelas, podePagar: _podeCaixa, ocupado: _ocupado, onPagar: _pagarParcela)
        else if (_podeCaixa)
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: GridColors.buttonBackground,
                  foregroundColor: GridColors.buttonText),
              onPressed: _ocupado || _restante <= 0 ? null : _pagar,
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Registrar pagamento'),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 4, children: [
          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _ocupado ? null : _imprimirConferencia,
              icon: const Icon(Icons.print_outlined),
              label: const Text('Imprimir conferencia'),
            ),
          ),
          if (_podeCaixa && _pagamentos.isEmpty)
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                onPressed: _ocupado ? null : _dividir,
                icon: const Icon(Icons.call_split),
                label: Text(_dividida ? 'Refazer divisao' : 'Dividir conta'),
              ),
            ),
          if (_podeCaixa && _pagamentos.isEmpty)
            SizedBox(
              height: 44,
              child: TextButton(onPressed: _ocupado ? null : _reabrir, child: const Text('Reabrir conta')),
            ),
        ]),
      ];

  Widget _linha(Map<String, dynamic> item) {
    final qtd = barNum(item['quantidade']);
    final preco = barNum(item['precoUnitario']);
    final subtotal = barMoeda(qtd * preco);
    final obs = (item['observacao'] ?? '').toString();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 8,
      title: Text((item['nomeProduto'] as String?)?.trim().isNotEmpty == true ? item['nomeProduto'] as String : 'Produto #${item['produtoId']}', maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$qtd x ${barMoeda(preco)}${obs.isEmpty ? '' : '\n$obs'}'),
        if (item['cancelado'] != true) barPreparoChip(item['statusPreparo']),
      ]),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(subtotal, style: const TextStyle(fontWeight: FontWeight.bold)),
        // Cancelar item exige a permissao de caixa (bar_caixa/editar): sem ela o botao nem aparece.
        if (_podeCaixa)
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

/// Pedir a conta: so a taxa de servico (a forma de pagamento vem depois, em "Registrar pagamento").
class _PedirContaDialog extends StatefulWidget {
  final num subtotal;
  final num taxaInicial;
  const _PedirContaDialog({required this.subtotal, this.taxaInicial = 10});

  @override
  State<_PedirContaDialog> createState() => _PedirContaDialogState();
}

class _PedirContaDialogState extends State<_PedirContaDialog> {
  late final _taxa = TextEditingController(text: '${widget.taxaInicial}'.replaceFirst(RegExp(r'\.0+$'), ''));
  final _gorjetaCtl = TextEditingController(text: '0');

  @override
  void dispose() {
    _taxa.dispose();
    _gorjetaCtl.dispose();
    super.dispose();
  }

  num? get _valor {
    final v = num.tryParse(_taxa.text.replaceAll(',', '.').trim());
    return (v == null || v < 0 || v > 30) ? null : v;
  }

  num? get _gorjeta {
    final v = num.tryParse(_gorjetaCtl.text.replaceAll(',', '.').trim());
    return (v == null || v < 0) ? null : v;
  }

  @override
  Widget build(BuildContext context) {
    final v = _valor;
    final g = _gorjeta;
    final taxaValor = v == null ? 0 : widget.subtotal * v / 100;
    return AlertDialog(
      title: const Text('Pedir a conta'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Subtotal: ${barMoeda(widget.subtotal)}'),
        const SizedBox(height: 8),
        TextField(
          controller: _taxa,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: 'Taxa de servico (%)', errorText: v == null ? 'Informe de 0 a 30%' : null),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final p in const [0, 5, 10, 15])
            ActionChip(label: Text('$p%'), onPressed: () => setState(() => _taxa.text = '$p')),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: _gorjetaCtl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: 'Gorjeta (R\$, opcional)', errorText: g == null ? 'Valor invalido' : null),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Text('Taxa: ${barMoeda(taxaValor)}'),
        Text('Gorjeta: ${barMoeda(g ?? 0)} (fora da nota fiscal)'),
        Text('TOTAL: ${barMoeda(widget.subtotal + taxaValor + (g ?? 0))}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 8),
        const Text('Os itens ficam travados e a conferencia (sem valor fiscal) e impressa.',
            style: TextStyle(color: GridColors.textMuted)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: GridColors.buttonBackground, foregroundColor: GridColors.buttonText),
          onPressed: v == null || g == null ? null : () => Navigator.pop(context, (taxa: v, gorjeta: g)),
          child: const Text('Pedir a conta'),
        ),
      ],
    );
  }
}

/// Registrar pagamento: forma + valor (padrao = o que falta; menor que isso e pagamento parcial).
class _PagamentoDialog extends StatefulWidget {
  final num restante;
  const _PagamentoDialog({required this.restante});

  @override
  State<_PagamentoDialog> createState() => _PagamentoDialogState();
}

class _PagamentoDialogState extends State<_PagamentoDialog> {
  late final TextEditingController _valor =
      TextEditingController(text: widget.restante.toStringAsFixed(2).replaceAll('.', ','));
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
    _valor.dispose();
    super.dispose();
  }

  num? get _v {
    final v = num.tryParse(_valor.text.replaceAll(',', '.').trim());
    if (v == null || v <= 0 || v > widget.restante + 0.001) return null;
    return num.parse(v.toStringAsFixed(2));
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    return AlertDialog(
      title: const Text('Registrar pagamento'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Falta pagar: ${barMoeda(widget.restante)}', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: _forma,
          decoration: const InputDecoration(labelText: 'Forma de pagamento'),
          items: [for (final e in _formas.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (x) => setState(() => _forma = x ?? _forma),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _valor,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: 'Valor',
              errorText: v == null ? 'Informe um valor de ate ${barMoeda(widget.restante)}' : null),
          onChanged: (_) => setState(() {}),
        ),
        if (v != null && v < widget.restante)
          Text('Pagamento parcial: ainda faltara ${barMoeda(widget.restante - v)}',
              style: const TextStyle(color: GridColors.textMuted)),
        if (v != null && v >= widget.restante)
          const Text('Ao confirmar, a conta fecha e o cupom fiscal e emitido.',
              style: TextStyle(color: GridColors.textMuted)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: GridColors.buttonBackground, foregroundColor: GridColors.buttonText),
          onPressed: v == null ? null : () => Navigator.pop(context, (forma: _forma, valor: v)),
          child: const Text('Confirmar pagamento'),
        ),
      ],
    );
  }
}

/// Situacao do preparo do item na comanda (o garcom ve quando esta pronto para levar a mesa).
Widget barPreparoChip(dynamic status) {
  final (texto, fundo, cor) = switch (status) {
    'PREPARANDO' => ('Em preparo', GridColors.warningLight, GridColors.warningDark),
    'PRONTO' => ('Pronto para servir', GridColors.successLight, GridColors.success),
    'ENTREGUE' => ('Entregue', GridColors.surfaceMuted, GridColors.textMuted),
    'PENDENTE' => ('Na fila', GridColors.surfaceMuted, GridColors.textMuted),
    _ => ('', GridColors.surfaceMuted, GridColors.textMuted),
  };
  if (texto.isEmpty) return const SizedBox.shrink();
  return Container(
    margin: const EdgeInsets.only(top: 4),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: fundo, borderRadius: BorderRadius.circular(10)),
    child: Text(texto, style: TextStyle(color: cor, fontSize: 12, fontWeight: FontWeight.w600)),
  );
}
