import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../utils/api_links.dart';
import '../../utils/app_logger.dart';
import '../../utils/grid_colors.dart';
import '../../utils/tenant_context.dart';
import '../filtro_empresa_parceiro.dart';
import '../user_banners.dart';

typedef _Json = Map<String, dynamic>;

const _status = {
  'CRIADA': 'Criada',
  'ENVIADA': 'Enviada',
  'AUTORIZADA': 'Autorizada',
  'CANCELADA': 'Cancelada',
  'DENEGADA': 'Denegada',
  'REJEITADA': 'Rejeitada',
  'RASCUNHO_IMPORTACAO': 'Rascunho de importação',
  'SEM_STATUS': 'Sem status',
};

const _impostos = {'icms': 'ICMS', 'icmsSt': 'ICMS ST', 'ipi': 'IPI', 'pis': 'PIS', 'cofins': 'COFINS'};

/// Totais das NF-e gravadas no sistema, por período e parceiro.
class DashboardFiscalScreen extends StatefulWidget {
  /// true quando a tela é aberta pelo menu do celular.
  final bool cabecalhoMobile;

  /// Substituíveis em teste.
  final Future<http.Response> Function(String url)? buscar;
  final BuscaPaginada? buscarParceiros;

  const DashboardFiscalScreen({super.key, this.cabecalhoMobile = false, this.buscar, this.buscarParceiros});

  @override
  State<DashboardFiscalScreen> createState() => _DashboardFiscalScreenState();
}

class _DashboardFiscalScreenState extends State<DashboardFiscalScreen> {
  _Json? _dados;
  String? _erro;
  bool _carregando = false;
  int _pedido = 0;
  int _meses = 12; // 0 = todo o período
  int? _clienteId = TenantContext.parceiroId;
  String? _parceiroNome;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final pedido = ++_pedido;
    setState(() => _carregando = true);
    final hoje = DateTime.now();
    final iso = DateFormat('yyyy-MM-dd');
    final url = Uri.parse('${ApiLinks.baseUrl}/api/dashboard/fiscal/resumo').replace(queryParameters: {
      'skipTenantParceiro': 'true',
      if (TenantContext.empresaId != null) 'empresaId': '${TenantContext.empresaId}',
      if (_clienteId != null) 'clienteId': '$_clienteId',
      if (_meses > 0) 'inicio': iso.format(DateTime(hoje.year, hoje.month - _meses + 1, 1)),
    }).toString();
    try {
      final r = await (widget.buscar ?? TenantContext.get)(url);
      if (!mounted || pedido != _pedido) return;
      if (r.statusCode == 403) {
        setState(() {
          _dados = null;
          _erro = 'Você não tem acesso ao Dashboard Fiscal. Solicite ao administrador.';
          _carregando = false;
        });
        return;
      }
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final corpo = jsonDecode(utf8.decode(r.bodyBytes)) as _Json;
      setState(() {
        _dados = corpo;
        _erro = null;
        _carregando = false;
      });
    } catch (e, st) {
      AppLogger.i.error('Dashboard Fiscal: falha ao carregar ($e)', st);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _dados = null;
        _erro = 'Não foi possível carregar o Dashboard Fiscal.';
        _carregando = false;
      });
    }
  }

  static num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

  static String _reais(dynamic v) => NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$').format(_n(v));

  List<_Json> _lista(String chave) => ((_dados?[chave] as List?) ?? const []).cast<_Json>();

  @override
  Widget build(BuildContext context) {
    final atualizar = IconButton(
        tooltip: 'Atualizar', onPressed: _carregando ? null : _carregar, icon: const Icon(Icons.refresh));
    return Scaffold(
      backgroundColor: GridColors.pageBackground,
      appBar: widget.cabecalhoMobile
          ? UserBannerAppBar(
              screenTitle: 'Dashboard Fiscal',
              showBackButton: true,
              showFilterButton: false,
              actions: [atualizar],
            )
          : AppBar(
              title: const Text('Dashboard Fiscal'),
              backgroundColor: GridColors.primary,
              foregroundColor: GridColors.textPrimary,
              actions: [atualizar],
            ),
      body: LayoutBuilder(builder: (context, limites) {
        final largura = limites.maxWidth;
        final margem = largura < 700 ? 12.0 : 20.0;
        final util = largura - margem * 2;
        double colunas(int n) => largura < 700 ? util : (util - 12 * (n - 1)) / n;
        return ListView(padding: EdgeInsets.all(margem), children: [
          if (_carregando) const LinearProgressIndicator(minHeight: 3),
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            FiltroEmpresaParceiro(
              largura: largura < 700 ? util : 240,
              parceiroNome: _parceiroNome,
              buscar: widget.buscarParceiros,
              aoEscolherParceiro: (id, nome) {
                _clienteId = id;
                _parceiroNome = nome;
                _carregar();
              },
            ),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 3, label: Text('3 meses')),
                ButtonSegment(value: 6, label: Text('6 meses')),
                ButtonSegment(value: 12, label: Text('12 meses')),
                ButtonSegment(value: 0, label: Text('Tudo')),
              ],
              selected: {_meses},
              showSelectedIcon: false,
              onSelectionChanged: (v) {
                _meses = v.first;
                _carregar();
              },
            ),
          ]),
          const SizedBox(height: 12),
          if (_erro != null)
            _painel(util, 'Atenção', [
              Text(_erro!),
              TextButton(onPressed: _carregar, child: const Text('Tentar novamente')),
            ]),
          if (_dados != null) ...[
            Wrap(spacing: 12, runSpacing: 8, children: [
              _cartao(colunas(5), 'Notas', '${_n(_dados!['notas'])}', Icons.description, GridColors.info),
              _cartao(colunas(5), 'Valor autorizado', _reais(_dados!['valorAutorizadas']), Icons.attach_money,
                  GridColors.success),
              _cartao(colunas(5), 'Canceladas', '${_n(_dados!['canceladas'])}', Icons.block, GridColors.errorDark),
              _cartao(colunas(5), 'Rejeitadas', '${_n(_dados!['rejeitadas'])}', Icons.error, GridColors.errorDark),
              _cartao(colunas(5), 'Sem XML', '${_n(_dados!['semXml'])}', Icons.warning, GridColors.warningDark),
            ]),
            const SizedBox(height: 8),
            const Text('Valores, gráfico, maiores e impostos consideram só notas autorizadas.',
                style: TextStyle(color: GridColors.textMuted)),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _painel(colunas(2), 'Entradas e saídas por mês', _porMes()),
              _painel(colunas(2), 'Notas por status', _porStatus()),
              _painel(colunas(2), '10 maiores clientes', _maiores('maioresClientes')),
              _painel(colunas(2), '10 maiores fornecedores', _maiores('maioresFornecedores')),
              _painel(util, 'Impostos do período', _blocoImpostos()),
            ]),
          ],
        ]);
      }),
    );
  }

  Widget _cartao(double largura, String titulo, String valor, IconData icone, Color cor) => SizedBox(
        width: largura,
        child: Card(
          color: GridColors.card,
          child: ListTile(
            leading: Icon(icone, color: cor),
            title: Text(titulo, style: const TextStyle(color: GridColors.textMuted)),
            subtitle: Text(valor,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: GridColors.textSecondary)),
          ),
        ),
      );

  Widget _painel(double largura, String titulo, List<Widget> filhos) => SizedBox(
        width: largura,
        child: Card(
          color: GridColors.card,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: GridColors.textSecondary)),
              const SizedBox(height: 8),
              ...filhos,
            ]),
          ),
        ),
      );

  Widget _barra(String rotulo, String valor, double fracao, Color cor) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(rotulo, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Text(valor),
          ]),
          const SizedBox(height: 2),
          LinearProgressIndicator(
              value: fracao.clamp(0, 1).toDouble(), minHeight: 6, color: cor, backgroundColor: GridColors.pageBackground),
        ]),
      );

  static const _vazio = [Text('Sem dados no período.')];

  List<Widget> _porMes() {
    final meses = _lista('porMes');
    if (meses.isEmpty) return _vazio;
    final maior = meses.fold<num>(1, (m, e) => math.max(m, math.max(_n(e['entrada']), _n(e['saida']))));
    return [
      for (final m in meses) ...[
        _barra('${'${m['mes']}'.split('-').reversed.join('/')} · Entrada', _reais(m['entrada']),
            _n(m['entrada']) / maior, GridColors.success),
        _barra('${'${m['mes']}'.split('-').reversed.join('/')} · Saída', _reais(m['saida']), _n(m['saida']) / maior,
            GridColors.primary),
      ]
    ];
  }

  List<Widget> _porStatus() {
    final mapa = (_dados?['porStatus'] as _Json?) ?? const {};
    if (mapa.isEmpty) return _vazio;
    final total = mapa.values.fold<num>(0, (s, v) => s + _n(v));
    return [
      for (final e in mapa.entries)
        _barra(_status[e.key] ?? e.key, '${_n(e.value)}', total == 0 ? 0 : _n(e.value) / total, GridColors.info),
    ];
  }

  List<Widget> _maiores(String chave) {
    final itens = _lista(chave);
    if (itens.isEmpty) return _vazio;
    final maior = math.max<num>(1, _n(itens.first['valor']));
    return [
      for (final i in itens)
        _barra('${i['nome']}', _reais(i['valor']), _n(i['valor']) / maior, GridColors.primary),
    ];
  }

  List<Widget> _blocoImpostos() {
    final i = (_dados?['impostos'] as _Json?) ?? const {};
    return [
      if (_n(i['notasComItens']) == 0)
        const Text('Nenhuma nota autorizada com itens no período.')
      else ...[
        Wrap(spacing: 32, runSpacing: 12, children: [
          for (final e in _impostos.entries)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.value, style: const TextStyle(color: GridColors.textMuted)),
              Text(_reais(i[e.key]), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ]),
        ]),
        const SizedBox(height: 8),
        Text('Somados dos itens de ${_n(i['notasComItens'])} nota(s).',
            style: const TextStyle(color: GridColors.textMuted)),
      ],
    ];
  }
}
