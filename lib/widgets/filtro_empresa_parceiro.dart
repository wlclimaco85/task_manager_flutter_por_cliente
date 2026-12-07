import 'dart:async';

import 'package:flutter/material.dart';

import '../models/auth_utility.dart';
import '../utils/app_logger.dart';
import '../utils/dropdown_helpers.dart';
import '../utils/tenant_context.dart';
import 'generic_grid_windows_screen.dart' show PaginaDropdown;

typedef BuscaPaginada = Future<PaginaDropdown> Function({String? busca, required int pagina});

/// Filtros de empresa e parceiro. A empresa e o parceiro que vêm do login ficam travados;
/// o parceiro livre é escolhido num popup com pesquisa.
class FiltroEmpresaParceiro extends StatelessWidget {
  final String? parceiroNome;
  final void Function(int? id, String? nome) aoEscolherParceiro;
  final double largura;

  /// Substituível em teste.
  final BuscaPaginada? buscar;

  /// Telas que só mostram o recorte, sem deixar escolher o parceiro.
  final bool bloqueado;

  const FiltroEmpresaParceiro({
    super.key,
    required this.parceiroNome,
    required this.aoEscolherParceiro,
    this.largura = 320,
    this.buscar,
    this.bloqueado = false,
  });

  @override
  Widget build(BuildContext context) {
    final login = AuthUtility.userInfo?.login ?? AuthUtility.userInfo?.data?.login;
    final fixo = bloqueado || TenantContext.parceiroId != null;
    return Wrap(spacing: 12, runSpacing: 8, children: [
      _campo('Empresa', login?.empresa?.nome ?? 'Empresa do login', null),
      _campo(
        'Parceiro',
        TenantContext.parceiroId != null
            ? (login?.parceiro?.nome ?? 'Parceiro do login')
            : (parceiroNome ?? 'Todos os parceiros'),
        fixo ? null : () => _escolher(context),
        limpar: !fixo && parceiroNome != null ? () => aoEscolherParceiro(null, null) : null,
      ),
    ]);
  }

  Widget _campo(String rotulo, String valor, VoidCallback? toque, {VoidCallback? limpar}) => SizedBox(
        width: largura,
        child: InkWell(
          onTap: toque,
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: rotulo,
              border: const OutlineInputBorder(),
              enabled: toque != null,
              suffixIcon: limpar != null
                  ? IconButton(tooltip: 'Limpar parceiro', icon: const Icon(Icons.close), onPressed: limpar)
                  : Icon(toque != null ? Icons.search : Icons.lock_outline),
            ),
            child: Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      );

  Future<void> _escolher(BuildContext context) async {
    final escolhido = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _PopupParceiro(
          buscar: buscar ?? ({busca, required pagina}) => DropdownHelpers.parceirosBusca(busca: busca, pagina: pagina)),
    );
    if (escolhido == null) return;
    final id = int.tryParse('${escolhido['id']}');
    if (id != null) aoEscolherParceiro(id, '${escolhido['nome']}');
  }
}

class _PopupParceiro extends StatefulWidget {
  final BuscaPaginada buscar;

  const _PopupParceiro({required this.buscar});

  @override
  State<_PopupParceiro> createState() => _PopupParceiroState();
}

class _PopupParceiroState extends State<_PopupParceiro> {
  final _itens = <Map<String, dynamic>>[];
  Timer? _espera;
  String _busca = '';
  String? _erro;
  int _pagina = 0;
  int _total = 0;
  int _pedido = 0;
  bool _carregando = false;

  @override
  void initState() {
    super.initState();
    _carregar(reiniciar: true);
  }

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  Future<void> _carregar({bool reiniciar = false}) async {
    final pedido = ++_pedido;
    if (reiniciar) _pagina = 0;
    setState(() {
      _carregando = true;
      _erro = null;
      if (reiniciar) _itens.clear();
    });
    final r = await widget.buscar(busca: _busca, pagina: _pagina);
    // Resposta de uma pesquisa antiga é descartada.
    if (!mounted || pedido != _pedido) return;
    if (r.erro != null) AppLogger.i.warn('Filtro de parceiro: ${r.erro}');
    setState(() {
      _itens.addAll(r.items);
      _total = r.total;
      _erro = r.erro;
      _carregando = false;
      if (r.erro == null) _pagina++;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Selecionar parceiro'),
        content: SizedBox(
          width: 480,
          height: 420,
          child: Column(children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Pesquisar', prefixIcon: Icon(Icons.search)),
              onChanged: (v) {
                _espera?.cancel();
                _espera = Timer(const Duration(milliseconds: 350), () {
                  _busca = v;
                  _carregar(reiniciar: true);
                });
              },
            ),
            if (_carregando) const LinearProgressIndicator(minHeight: 3),
            if (_erro != null)
              TextButton(onPressed: _carregar, child: Text('$_erro Tentar novamente.')),
            Expanded(
              child: !_carregando && _erro == null && _itens.isEmpty
                  ? const Center(child: Text('Nenhum parceiro encontrado.'))
                  : NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (n.metrics.extentAfter < 80 && !_carregando && _erro == null && _itens.length < _total) {
                          _carregar();
                        }
                        return false;
                      },
                      child: ListView.builder(
                        itemCount: _itens.length + (_itens.length < _total && !_carregando ? 1 : 0),
                        itemBuilder: (context, i) => i == _itens.length
                            ? TextButton(onPressed: _carregar, child: const Text('Carregar mais'))
                            : ListTile(
                                title: Text('${_itens[i]['nome']}'),
                                onTap: () => Navigator.pop(context, _itens[i]),
                              ),
                      ),
                    ),
            ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar'))],
      );
}
