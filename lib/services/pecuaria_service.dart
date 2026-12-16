import '../models/network_response.dart';
import '../utils/api_links.dart';
import '../widgets/searchable_dropdown.dart' show PaginaDropdown;
import 'network_caller.dart';

/// Rebanho (`/api/pecuaria/rebanho`). [parceiroId] so e informado quando o
/// login nao tem parceiro proprio (escritorio/master escolhem a fazenda).
class PecuariaService {
  final NetworkCaller _rede;
  int? parceiroId;

  PecuariaService({NetworkCaller? rede}) : _rede = rede ?? NetworkCaller();

  String _url(String caminho) =>
      '${ApiLinks.baseUrl}/api/pecuaria/rebanho/$caminho'
      '${parceiroId == null ? '' : '?parceiroId=$parceiroId'}';

  static List<Map<String, dynamic>> _lista(NetworkResponse resposta) {
    final body = resposta.body;
    final dados = body?['data'] ?? body?['content'];
    final lista = dados is Map ? dados['dados'] : dados;
    return lista is List
        ? lista.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : [];
  }

  static String _falha(int status) => switch (status) {
        400 => 'Confira os campos: codigo ou brinco repetido, saldo '
            'insuficiente ou registro em uso.',
        403 => 'Acesso nao liberado para este parceiro.',
        _ => 'Nao foi possivel concluir. Tente novamente.',
      };

  Future<List<Map<String, dynamic>>> listar(String recurso) async {
    final resposta = await _rede.getRequest(_url(recurso));
    if (!resposta.isSuccess) throw Exception(_falha(resposta.statusCode));
    return _lista(resposta);
  }

  /// Devolve a mensagem de erro, ou `null` quando deu certo.
  Future<String?> salvar(String recurso, int? id, Map<String, dynamic> dados) async {
    final resposta = id == null
        ? await _rede.postRequest(_url(recurso), dados)
        : await _rede.putRequest(_url('$recurso/$id'), dados);
    return resposta.isSuccess ? null : _falha(resposta.statusCode);
  }

  Future<String?> excluir(String recurso, int id) async {
    final resposta = await _rede.deleteRequest(_url('$recurso/$id'));
    return resposta.isSuccess ? null : _falha(resposta.statusCode);
  }

  Future<String?> estornar(int id) async {
    final resposta =
        await _rede.postRequest(_url('movimentos/$id/estorno'), <String, dynamic>{});
    return resposta.isSuccess ? null : _falha(resposta.statusCode);
  }

  /// Busca remota de 20 em 20, para os campos de produto e parceiro.
  Future<PaginaDropdown> buscar(String caminho, String filtro, String? busca,
      int pagina) async {
    final termo = Uri.encodeQueryComponent(busca ?? '');
    final dono = parceiroId == null ? '' : '&parceiroId=$parceiroId';
    final resposta = await _rede.getRequest('${ApiLinks.baseUrl}/api/$caminho'
        '?$filtro=$termo&page=$pagina&pagina=$pagina&size=20&tamanho=20'
        '${caminho == 'produto' ? dono : ''}');
    final itens = _lista(resposta)
        .map((e) => {'id': e['id'], 'nome': e['nome'] ?? e['razaoSocial'] ?? ''})
        .toList();
    final temMais = itens.length == 20;
    return PaginaDropdown(
      itens,
      pagina * 20 + itens.length + (temMais ? 1 : 0),
      erro: resposta.isSuccess ? null : _falha(resposta.statusCode),
    );
  }
}
