import '../models/network_response.dart';
import '../utils/api_links.dart';
import '../widgets/searchable_dropdown.dart' show PaginaDropdown;
import 'network_caller.dart';

/// Pecuaria (`/api/pecuaria`). [parceiroId] so e informado quando o login nao
/// tem parceiro proprio (escritorio/master escolhem a fazenda).
class PecuariaService {
  final NetworkCaller _rede;
  int? parceiroId;

  PecuariaService({NetworkCaller? rede}) : _rede = rede ?? NetworkCaller();

  String _url(String caminho, [Map<String, dynamic> parametros = const {}]) {
    final consulta = <String, String>{
      if (parceiroId != null) 'parceiroId': '$parceiroId',
      for (final p in parametros.entries)
        if (p.value != null && '${p.value}'.isNotEmpty) p.key: '${p.value}',
    };
    final base = '${ApiLinks.baseUrl}/api/pecuaria/$caminho';
    return consulta.isEmpty
        ? base
        : '$base?${Uri(queryParameters: consulta).query}';
  }

  static List<Map<String, dynamic>> _lista(NetworkResponse resposta) {
    final body = resposta.body;
    final dados = body?['data'] ?? body?['content'];
    final lista = dados is Map ? dados['dados'] : dados;
    return lista is List
        ? lista.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : [];
  }

  static String _falha(NetworkResponse resposta) {
    final mensagem = resposta.errorMessage ??
        resposta.body?['message'] ??
        resposta.body?['mensagem'];
    if (mensagem != null) return '$mensagem';
    return switch (resposta.statusCode) {
      400 => 'Confira os campos: codigo ou brinco repetido, saldo '
          'insuficiente ou registro em uso.',
      403 => 'Acesso nao liberado.',
      _ => 'Nao foi possivel concluir. Tente novamente.',
    };
  }

  Future<List<Map<String, dynamic>>> listar(String caminho,
      [Map<String, dynamic> parametros = const {}]) async {
    final resposta = await _rede.getRequest(_url(caminho, parametros));
    if (!resposta.isSuccess) throw Exception(_falha(resposta));
    return _lista(resposta);
  }

  /// Devolve a mensagem de erro, ou `null` quando deu certo.
  Future<String?> salvar(
      String caminho, int? id, Map<String, dynamic> dados) async {
    final resposta = id == null
        ? await _rede.postRequest(_url(caminho), dados)
        : await _rede.putRequest(_url('$caminho/$id'), dados);
    return resposta.isSuccess ? null : _falha(resposta);
  }

  Future<String?> excluir(String caminho, int id) async {
    final resposta = await _rede.deleteRequest(_url('$caminho/$id'));
    return resposta.isSuccess ? null : _falha(resposta);
  }

  /// Acao (executar, estornar, fechar...). [metodo] e `post` ou `put`.
  Future<String?> agir(String caminho,
      {Map<String, dynamic> corpo = const {},
      Map<String, dynamic> parametros = const {},
      bool put = false}) async {
    final url = _url(caminho, parametros);
    final dados = Map<String, dynamic>.from(corpo);
    final resposta = put
        ? await _rede.putRequest(url, dados)
        : await _rede.postRequest(url, dados);
    return resposta.isSuccess ? null : _falha(resposta);
  }

  /// Busca remota de 20 em 20, para os campos de produto e parceiro.
  Future<PaginaDropdown> buscar(
      String recurso, String filtro, String? busca, int pagina) async {
    final termo = Uri.encodeQueryComponent(busca ?? '');
    final dono = recurso == 'produto' && parceiroId != null
        ? '&parceiroId=$parceiroId'
        : '';
    final resposta = await _rede.getRequest('${ApiLinks.baseUrl}/api/$recurso'
        '?$filtro=$termo&page=$pagina&pagina=$pagina&size=20&tamanho=20$dono');
    final itens = _lista(resposta)
        .map((e) => {'id': e['id'], 'nome': e['nome'] ?? e['razaoSocial'] ?? ''})
        .toList();
    final temMais = itens.length == 20;
    return PaginaDropdown(
      itens,
      pagina * 20 + itens.length + (temMais ? 1 : 0),
      erro: resposta.isSuccess ? null : _falha(resposta),
    );
  }
}
