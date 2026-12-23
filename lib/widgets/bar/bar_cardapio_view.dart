import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../services/bar_caller.dart';
import '../../utils/api_links.dart';
import '../../utils/grid_colors.dart';
import '../../utils/showSnackBar.dart';
import 'bar_formato.dart';

/// URL publica do cardapio QR; o token e opaco e por estabelecimento.
String barUrlCardapio(String token) => '${ApiLinks.baseUrl}/api/public/bar/cardapio/$token/pagina';

/// Configuracao do Bar: taxa de servico padrao e QR do cardapio digital (gerar, rotacionar, desativar).
class BarCardapioView extends StatefulWidget {
  const BarCardapioView({super.key, this.hasPermission});

  final bool Function(String)? hasPermission;

  @override
  State<BarCardapioView> createState() => _BarCardapioViewState();
}

class _BarCardapioViewState extends State<BarCardapioView> {
  Map<String, dynamic>? _cfg;
  final _taxa = TextEditingController();
  bool _carregando = true;
  bool _ocupado = false;
  String? _erro;

  bool get _negado => widget.hasPermission != null && !widget.hasPermission!('view');
  bool get _podeEditar => widget.hasPermission == null || widget.hasPermission!('edit');
  String? get _token => (_cfg?['cardapioToken'] as String?)?.trim().isEmpty ?? true ? null : _cfg!['cardapioToken'] as String;
  bool get _ativo => _cfg?['cardapioAtivo'] == true && _token != null;

  @override
  void initState() {
    super.initState();
    if (!_negado) _carregar();
  }

  @override
  void dispose() {
    _taxa.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final r = await BarCaller.config();
    if (!mounted) return;
    setState(() {
      _carregando = false;
      if (r.ok) {
        _cfg = r.dados;
        _taxa.text = '${barNum(r.dados?['taxaServicoPadrao'])}'.replaceFirst(RegExp(r'\.0+$'), '');
      } else {
        _erro = r.erro;
      }
    });
  }

  Future<void> _executar(Future<BarResultado<Map<String, dynamic>>> Function() acao, String sucesso) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final r = await acao();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      if (r.ok) _cfg = r.dados;
    });
    showSnackBar(
        message: r.ok ? sucesso : 'Nao foi possivel concluir. ${r.erro}', isError: !r.ok, context: context);
  }

  Future<void> _salvarTaxa() async {
    final v = num.tryParse(_taxa.text.replaceAll(',', '.').trim());
    if (v == null || v < 0 || v > 30) {
      showSnackBar(message: 'Informe a taxa de 0 a 30%.', isError: true, context: context);
      return;
    }
    await _executar(() => BarCaller.salvarTaxaPadrao(v), 'Taxa padrao salva.');
  }

  Future<void> _rotacionar() async {
    if (_ativo) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                title: const Text('Gerar novo QR?'),
                content: const Text('O QR impresso atual deixa de funcionar.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
                  TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Gerar novo')),
                ],
              ));
      if (ok != true) return;
    }
    await _executar(BarCaller.gerarTokenCardapio, 'QR gerado.');
  }

  @override
  Widget build(BuildContext context) {
    if (_negado) return const Center(child: Text('Sem permissao para acessar o Cardapio QR'));
    if (_carregando) return const Center(child: CircularProgressIndicator(color: GridColors.primary));
    if (_erro != null) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_erro!, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _carregar, child: const Text('Tentar novamente')),
      ]));
    }
    final url = _ativo ? barUrlCardapio(_token!) : null;
    return Container(
      color: GridColors.pageBackground,
      padding: const EdgeInsets.all(16),
      child: ListView(children: [
        Text('Cardapio QR e taxa de servico', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _taxa,
              enabled: _podeEditar,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Taxa de servico padrao (%)'),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: GridColors.buttonBackground, foregroundColor: GridColors.buttonText),
              onPressed: _podeEditar && !_ocupado ? _salvarTaxa : null,
              child: const Text('Salvar'),
            ),
          ),
        ]),
        const SizedBox(height: 24),
        Text(_ativo ? 'Cardapio digital ativo' : 'Cardapio digital desativado',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (url != null)
          Center(
            child: Semantics(
              label: 'QR do cardapio digital',
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(12),
                child: QrImageView(data: url, size: 220, backgroundColor: Colors.white),
              ),
            ),
          ),
        if (url != null) ...[
          const SizedBox(height: 8),
          SelectableText(url, textAlign: TextAlign.center),
        ],
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: GridColors.buttonBackground, foregroundColor: GridColors.buttonText),
              onPressed: _podeEditar && !_ocupado ? _rotacionar : null,
              icon: const Icon(Icons.qr_code_2),
              label: Text(_ativo ? 'Gerar novo QR' : 'Ativar cardapio QR'),
            ),
          ),
          if (url != null)
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (mounted) showSnackBar(message: 'Link copiado.', isError: false, context: context);
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copiar link'),
              ),
            ),
          if (url != null)
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: _podeEditar && !_ocupado
                    ? () => _executar(BarCaller.desativarCardapio, 'Cardapio desativado.')
                    : null,
                child: const Text('Desativar'),
              ),
            ),
        ]),
      ]),
    );
  }
}
