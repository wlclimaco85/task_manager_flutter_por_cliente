import 'package:flutter/foundation.dart';
import '../utils/api_links.dart';
import '../utils/app_logger.dart';
import 'network_caller.dart';

/// Resultado de uma chamada ao modulo Bar: dados ou mensagem de erro pronta para SnackBar.
class BarResultado<T> {
  final T? dados;
  final String? erro;
  const BarResultado.ok(this.dados) : erro = null;
  const BarResultado.falha(this.erro) : dados = null;
  bool get ok => erro == null;
}

/// Cliente da API /api/bar (mesas e comandas). O isolamento de tenant e responsabilidade do backend.
class BarCaller {
  /// Permite trocar o cliente HTTP em testes.
  @visibleForTesting
  static NetworkCaller Function() fabricaCaller = NetworkCaller.new;

  static String get _base => '${ApiLinks.baseUrl}/api/bar';

  static Future<BarResultado<List<Map<String, dynamic>>>> mesas() async {
    final r = await _chamar('GET', '$_base/mesas');
    if (!r.ok) return BarResultado.falha(r.erro);
    return BarResultado.ok(_lista(r.dados));
  }

  static Future<BarResultado<List<Map<String, dynamic>>>> comandasAbertas() async {
    final r = await _chamar('GET', '$_base/comandas?status=EM_ABERTO');
    if (!r.ok) return BarResultado.falha(r.erro);
    return BarResultado.ok(_lista(r.dados));
  }

  /// Retorna {comanda: {...}, itens: [...]}.
  static Future<BarResultado<Map<String, dynamic>>> comanda(int id) async =>
      _mapa(await _chamar('GET', '$_base/comandas/$id'));

  static Future<BarResultado<Map<String, dynamic>>> abrir(int mesaId) async =>
      _mapa(await _chamar('POST', '$_base/comandas', {'mesaId': mesaId}));

  static Future<BarResultado<Map<String, dynamic>>> adicionarItem(
          int comandaId, int produtoId, num quantidade, {String? observacao}) async =>
      _mapa(await _chamar('POST', '$_base/comandas/$comandaId/itens',
          {'produtoId': produtoId, 'quantidade': quantidade, 'observacao': observacao}));

  static Future<BarResultado<Map<String, dynamic>>> cancelarItem(int comandaId, int itemId) async =>
      _mapa(await _chamar('DELETE', '$_base/comandas/$comandaId/itens/$itemId'));

  static Future<BarResultado<Map<String, dynamic>>> fechar(int comandaId, num taxaPercentual, String forma) async =>
      _mapa(await _chamar('POST', '$_base/comandas/$comandaId/fechar',
          {'taxaServicoPercentual': taxaPercentual, 'pagamentos': [{'forma': forma}]}));

  /// "Pedir a conta": trava lancamentos e deixa a comanda aguardando pagamento (nao emite NFC-e).
  static Future<BarResultado<Map<String, dynamic>>> pedirConta(int comandaId, num taxaPercentual,
          {num gorjeta = 0}) async =>
      _mapa(await _chamar('POST', '$_base/comandas/$comandaId/conta',
          {'taxaServicoPercentual': taxaPercentual, if (gorjeta > 0) 'gorjeta': gorjeta}));

  /// Dados do cupom de conferencia (SEM valor fiscal) da conta pedida.
  static Future<BarResultado<Map<String, dynamic>>> cupomConta(int comandaId) async =>
      _mapa(await _chamar('GET', '$_base/comandas/$comandaId/conta'));

  /// Desfaz o pedido da conta (so antes de qualquer pagamento).
  static Future<BarResultado<Map<String, dynamic>>> reabrir(int comandaId) async =>
      _mapa(await _chamar('POST', '$_base/comandas/$comandaId/reabrir', {}));

  /// Registra um pagamento; sem [valor] paga o que falta. Ao quitar, a comanda fecha e a NFC-e e emitida.
  static Future<BarResultado<Map<String, dynamic>>> pagar(int comandaId, String forma, {num? valor}) async =>
      _mapa(await _chamar('POST', '$_base/comandas/$comandaId/pagamentos', {
        'pagamentos': [
          {'forma': forma, if (valor != null) 'valor': valor}
        ]
      }));

  // ---- Fase 1: transferir mesa ----
  static Future<BarResultado<Map<String, dynamic>>> transferir(int comandaId, int mesaId) async =>
      _mapa(await _chamar('POST', '$_base/comandas/$comandaId/transferir', {'mesaId': mesaId}));

  // ---- Fase 3: pracas e KDS ----
  static Future<BarResultado<List<Map<String, dynamic>>>> pracas() async {
    final r = await _chamar('GET', '$_base/pracas');
    if (!r.ok) return BarResultado.falha(r.erro);
    return BarResultado.ok(_lista(r.dados));
  }

  /// Fila do KDS; [pracaId] nulo traz todas as pracas.
  static Future<BarResultado<List<Map<String, dynamic>>>> kdsFila({int? pracaId}) async {
    final r = await _chamar('GET', '$_base/kds${pracaId == null ? '' : '?pracaId=$pracaId'}');
    if (!r.ok) return BarResultado.falha(r.erro);
    return BarResultado.ok(_lista(r.dados));
  }

  static Future<BarResultado<Map<String, dynamic>>> kdsAvancar(int itemId, String status) async =>
      _mapa(await _chamar('POST', '$_base/kds/itens/$itemId/status', {'status': status}));

  /// Ticket de preparo (sem valores) de uma praca na comanda.
  static Future<BarResultado<Map<String, dynamic>>> ticketPraca(int comandaId, int pracaId) async =>
      _mapa(await _chamar('GET', '$_base/comandas/$comandaId/pracas/$pracaId/ticket'));

  /// Define (ou limpa, com [pracaId] nulo) a praca padrao do produto.
  static Future<BarResultado<dynamic>> pracaDoProduto(int produtoId, int? pracaId) async =>
      _chamar('PUT', '$_base/pracas/produto/$produtoId', {'pracaId': pracaId});

  // ---- Fase 5: divisao de conta, pedidos do cliente e configuracao ----
  static Future<BarResultado<List<Map<String, dynamic>>>> dividirPorPessoas(int comandaId, int partes) async {
    final r = await _chamar('POST', '$_base/comandas/$comandaId/dividir', {'tipo': 'PESSOAS', 'partes': partes});
    return r.ok ? BarResultado.ok(_lista(r.dados)) : BarResultado.falha(r.erro);
  }

  /// [grupos]: [{rotulo, itemIds:[...]}]; todo item ativo precisa estar em exatamente um grupo.
  static Future<BarResultado<List<Map<String, dynamic>>>> dividirPorItens(
      int comandaId, List<Map<String, dynamic>> grupos) async {
    final r = await _chamar('POST', '$_base/comandas/$comandaId/dividir', {'tipo': 'ITENS', 'grupos': grupos});
    return r.ok ? BarResultado.ok(_lista(r.dados)) : BarResultado.falha(r.erro);
  }

  static Future<BarResultado<List<Map<String, dynamic>>>> parcelas(int comandaId) async {
    final r = await _chamar('GET', '$_base/comandas/$comandaId/parcelas');
    return r.ok ? BarResultado.ok(_lista(r.dados)) : BarResultado.falha(r.erro);
  }

  static Future<BarResultado<Map<String, dynamic>>> pagarParcela(int comandaId, int parcelaId, String forma) async =>
      _mapa(await _chamar('POST', '$_base/comandas/$comandaId/parcelas/$parcelaId/pagar', {'forma': forma}));

  static Future<BarResultado<List<Map<String, dynamic>>>> pedidosCliente() async {
    final r = await _chamar('GET', '$_base/comandas/pedidos-cliente');
    return r.ok ? BarResultado.ok(_lista(r.dados)) : BarResultado.falha(r.erro);
  }

  static Future<BarResultado<dynamic>> aprovarPedido(int pedidoId) async =>
      _chamar('POST', '$_base/comandas/pedidos-cliente/$pedidoId/aprovar', {});

  static Future<BarResultado<dynamic>> recusarPedido(int pedidoId) async =>
      _chamar('POST', '$_base/comandas/pedidos-cliente/$pedidoId/recusar', {});

  /// {taxaServicoPadrao, cardapioAtivo, cardapioToken (so para quem gerencia o cardapio)}.
  static Future<BarResultado<Map<String, dynamic>>> config() async =>
      _mapa(await _chamar('GET', '$_base/config'));

  static Future<BarResultado<Map<String, dynamic>>> salvarTaxaPadrao(num taxa) async =>
      _mapa(await _chamar('PUT', '$_base/config', {'taxaServicoPadrao': taxa}));

  static Future<BarResultado<Map<String, dynamic>>> gerarTokenCardapio() async =>
      _mapa(await _chamar('POST', '$_base/config/cardapio-token', {}));

  static Future<BarResultado<Map<String, dynamic>>> desativarCardapio() async =>
      _mapa(await _chamar('DELETE', '$_base/config/cardapio-token'));

  static Future<BarResultado<dynamic>> _chamar(String metodo, String url,
      [Map<String, dynamic>? corpo]) async {
    try {
      final caller = fabricaCaller();
      final resp = switch (metodo) {
        'POST' => await caller.postRequest(url, corpo),
        'PUT' => await caller.putRequest(url, corpo),
        'DELETE' => await caller.deleteRequest(url),
        _ => await caller.getRequest(url),
      };
      if (!resp.isSuccess) {
        final msg = resp.errorMessage ?? 'Erro ao falar com o servidor (status ${resp.statusCode}).';
        AppLogger.i.warn('Bar: $metodo $url falhou: $msg');
        return BarResultado.falha(msg);
      }
      return BarResultado.ok(resp.body?['data']);
    } catch (e, st) {
      AppLogger.i.error('Bar: erro em $metodo $url: $e', st);
      return BarResultado.falha('Nao foi possivel concluir a operacao. Tente novamente.');
    }
  }

  static List<Map<String, dynamic>> _lista(dynamic dados) => dados is List
      ? dados.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];

  static BarResultado<Map<String, dynamic>> _mapa(BarResultado<dynamic> r) {
    if (!r.ok) return BarResultado.falha(r.erro);
    final d = r.dados;
    return d is Map
        ? BarResultado.ok(Map<String, dynamic>.from(d))
        : const BarResultado.falha('Resposta inesperada do servidor.');
  }
}
