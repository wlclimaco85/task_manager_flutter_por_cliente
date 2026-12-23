import 'package:flutter/material.dart';
import '../../utils/grid_colors.dart';
import 'bar_formato.dart';

/// Formas de pagamento aceitas pelo backend (chave -> rotulo).
const Map<String, String> barFormasPagamento = {
  'DINHEIRO': 'Dinheiro',
  'PIX': 'Pix',
  'CARTAO_DEBITO': 'Cartao de debito',
  'CARTAO_CREDITO': 'Cartao de credito',
  'OUTROS': 'Outros',
};

/// Escolha da divisao: por pessoa (partes iguais) ou por itens (grupos).
typedef BarDivisao = ({int? partes, List<Map<String, dynamic>>? grupos});

class BarDividirDialog extends StatefulWidget {
  final List<Map<String, dynamic>> itensAtivos;
  final num totalAPagar;
  const BarDividirDialog({super.key, required this.itensAtivos, required this.totalAPagar});

  @override
  State<BarDividirDialog> createState() => _BarDividirDialogState();
}

class _BarDividirDialogState extends State<BarDividirDialog> {
  bool _porItens = false;
  int _partes = 2;
  int _grupos = 2;
  // itemId -> indice do grupo (0-based)
  late final Map<int, int> _grupoDoItem = {
    for (final i in widget.itensAtivos) (i['id'] as num).toInt(): 0,
  };

  bool get _valido => !_porItens || _grupoDoItem.values.toSet().length == _grupos;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Dividir a conta'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total a pagar: ${barMoeda(widget.totalAPagar)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Por pessoa')),
                  ButtonSegment(value: true, label: Text('Por itens')),
                ],
                selected: {_porItens},
                onSelectionChanged: (s) => setState(() => _porItens = s.first),
              ),
              const SizedBox(height: 12),
              if (!_porItens)
                _contador('Pessoas', _partes, (v) => setState(() => _partes = v))
              else ...[
                _contador('Grupos', _grupos, (v) => setState(() {
                      _grupos = v;
                      _grupoDoItem.updateAll((_, g) => g >= v ? v - 1 : g);
                    })),
                const SizedBox(height: 8),
                for (final i in widget.itensAtivos)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minVerticalPadding: 4,
                    title: Text('${barNum(i['quantidade'])} x ${i['nomeProduto'] ?? 'Produto #${i['produtoId']}'}',
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: DropdownButton<int>(
                      value: _grupoDoItem[(i['id'] as num).toInt()],
                      items: [for (var g = 0; g < _grupos; g++) DropdownMenuItem(value: g, child: Text('Grupo ${g + 1}'))],
                      onChanged: (g) => setState(() => _grupoDoItem[(i['id'] as num).toInt()] = g ?? 0),
                    ),
                  ),
                if (!_valido)
                  const Text('Cada grupo precisa de ao menos um item.', style: TextStyle(color: GridColors.error)),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: GridColors.buttonBackground, foregroundColor: GridColors.buttonText),
            onPressed: !_valido
                ? null
                : () => Navigator.pop<BarDivisao>(
                    context,
                    _porItens
                        ? (partes: null, grupos: [
                            for (var g = 0; g < _grupos; g++)
                              {
                                'rotulo': 'Grupo ${g + 1}',
                                'itemIds': [for (final e in _grupoDoItem.entries) if (e.value == g) e.key],
                              }
                          ])
                        : (partes: _partes, grupos: null)),
            child: const Text('Dividir'),
          ),
        ],
      );

  Widget _contador(String rotulo, int valor, ValueChanged<int> onChanged) => Row(children: [
        Text(rotulo),
        const Spacer(),
        IconButton(
            tooltip: 'Diminuir',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: valor > 2 ? () => onChanged(valor - 1) : null,
            icon: const Icon(Icons.remove)),
        SizedBox(width: 40, child: Text('$valor', textAlign: TextAlign.center)),
        IconButton(
            tooltip: 'Aumentar',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: valor < 20 ? () => onChanged(valor + 1) : null,
            icon: const Icon(Icons.add)),
      ]);
}

/// Parcelas da conta dividida; "Pagar" so aparece para quem opera o caixa.
class BarParcelasSection extends StatelessWidget {
  final List<Map<String, dynamic>> parcelas;
  final bool podePagar;
  final bool ocupado;
  final void Function(Map<String, dynamic> parcela) onPagar;
  const BarParcelasSection(
      {super.key, required this.parcelas, required this.podePagar, required this.ocupado, required this.onPagar});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text('Conta dividida', style: TextStyle(fontWeight: FontWeight.bold))),
        for (final p in parcelas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            minVerticalPadding: 4,
            leading: Icon(p['pago'] == true ? Icons.check_circle : Icons.radio_button_unchecked,
                color: p['pago'] == true ? GridColors.success : GridColors.textMuted),
            title: Text('${p['rotulo']}'),
            subtitle: Text(barMoeda(p['valor'])),
            trailing: p['pago'] == true || !podePagar
                ? Text(p['pago'] == true ? 'Paga' : 'Aguardando')
                : SizedBox(
                    height: 44,
                    child: FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: GridColors.buttonBackground, foregroundColor: GridColors.buttonText),
                        onPressed: ocupado ? null : () => onPagar(p),
                        child: const Text('Pagar'))),
          ),
      ]);
}

/// Pedidos feitos pelo cliente no cardapio QR, aguardando o garcom.
class BarPedidosClienteSection extends StatelessWidget {
  final List<Map<String, dynamic>> pedidos;
  final bool ocupado;
  final void Function(Map<String, dynamic>) onAprovar;
  final void Function(Map<String, dynamic>) onRecusar;
  const BarPedidosClienteSection(
      {super.key, required this.pedidos, required this.ocupado, required this.onAprovar, required this.onRecusar});

  @override
  Widget build(BuildContext context) => Card(
        color: GridColors.warningLight,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Pedidos do cliente (QR) aguardando voce', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final p in pedidos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${barNum(p['quantidade'])} x ${p['nomeProduto'] ?? 'Produto #${p['produtoId']}'}'),
                subtitle: (p['observacao'] ?? '').toString().isEmpty ? null : Text('${p['observacao']}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: 'Recusar pedido',
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      onPressed: ocupado ? null : () => onRecusar(p),
                      icon: const Icon(Icons.close, color: GridColors.error)),
                  IconButton(
                      tooltip: 'Aprovar pedido',
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      onPressed: ocupado ? null : () => onAprovar(p),
                      icon: const Icon(Icons.check, color: GridColors.success)),
                ]),
              ),
          ]),
        ),
      );
}

/// Escolhe a mesa livre de destino para transferir a comanda.
class BarTransferirDialog extends StatelessWidget {
  final List<Map<String, dynamic>> mesasLivres;
  const BarTransferirDialog({super.key, required this.mesasLivres});

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Transferir para a mesa'),
        content: SizedBox(
          width: 360,
          child: mesasLivres.isEmpty
              ? const Text('Nenhuma mesa livre.')
              : Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in mesasLivres)
                    SizedBox(
                      height: 44,
                      child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, (m['id'] as num).toInt()),
                          child: Text('${m['numero']}')),
                    ),
                ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar'))],
      );
}

/// Escolhe uma praca (lista de {id, nome}) para imprimir o ticket de preparo.
class BarEscolherPracaDialog extends StatelessWidget {
  final List<Map<String, dynamic>> pracas;
  const BarEscolherPracaDialog({super.key, required this.pracas});

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Imprimir ticket de preparo'),
        content: SizedBox(
          width: 360,
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in pracas)
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, (p['id'] as num).toInt()),
                    icon: const Icon(Icons.print_outlined),
                    label: Text('${p['nome']}')),
              ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar'))],
      );
}
