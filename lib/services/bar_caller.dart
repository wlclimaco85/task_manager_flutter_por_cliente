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
    final r = await _chamar('GET', '$_base/comandas?status=ABERTA');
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

  static Future<BarResultado<dynamic>> _chamar(String metodo, String url,
      [Map<String, dynamic>? corpo]) async {
    try {
      final caller = fabricaCaller();
      final resp = switch (metodo) {
        'POST' => await caller.postRequest(url, corpo),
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
