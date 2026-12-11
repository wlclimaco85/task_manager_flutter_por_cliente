import 'planilha_formula.dart';

/// Fonte de dados do modelo publicado que o usuario pode gravar na tabela de origem (o servidor decide).
class FonteGravavel {
  final String celula;
  final String tabela;
  final List<String> colunas;
  final bool cabecalho;
  final bool podeIncluir;
  final bool podeEditar;

  const FonteGravavel(this.celula, this.tabela, this.colunas,
      {this.cabecalho = true, this.podeIncluir = false, this.podeEditar = false});

  factory FonteGravavel.fromJson(Map<String, dynamic> j) => FonteGravavel(
        '${j['celula']}'.toUpperCase(),
        '${j['tabela']}',
        [for (final c in (j['colunas'] as List?) ?? const []) '$c'],
        cabecalho: j['cabecalho'] != false,
        podeIncluir: j['podeIncluir'] == true,
        podeEditar: j['podeEditar'] == true,
      );

  /// (linha, coluna) 0-based de onde a fonte comeca; null se a celula inicial for invalida.
  (int, int)? get inicio => posicao(celula);

  int get primeiraLinhaDeDados => (inicio?.$1 ?? 0) + (cabecalho ? 1 : 0);

  int get indiceDoId => colunas.indexOf('id');

  /// A celula e' o id (sequencial do banco) de uma linha de dados desta fonte: so leitura.
  bool ehId(int linha, int coluna) {
    final ini = inicio;
    final i = indiceDoId;
    return ini != null && i >= 0 && coluna == ini.$2 + i && linha >= primeiraLinhaDeDados;
  }
}

/// Uma linha da planilha para gravar: [id] vazio = incluir; [valores] por nome de coluna da tabela.
class LinhaParaGravar {
  /// Linha (0-based) na planilha, para devolver o id e mostrar erros.
  final int linha;
  final String id;
  final Map<String, String> valores;
  const LinhaParaGravar(this.linha, this.id, this.valores);

  Map<String, dynamic> toJson() => {'id': id, 'valores': valores};
}

class ResultadoGravar {
  final bool ok;
  final String? id;
  final String? erro;
  const ResultadoGravar(this.ok, this.id, this.erro);

  factory ResultadoGravar.fromJson(Map<String, dynamic> j) =>
      ResultadoGravar(j['ok'] == true, j['id']?.toString(), j['erro']?.toString());
}

String _valor(Map<String, String> m, int linha, int coluna) {
  final v = m[endereco(linha, coluna)] ?? '';
  return v.startsWith('=') ? '' : v.trim();
}

/// Linhas novas (sem id, com algum dado) e linhas existentes alteradas desde [base]. Formulas (totais) ficam de fora.
/// Sem coluna id no SELECT so da' para incluir: linha que ja existia e mudou nao tem como ser achada na tabela.
List<LinhaParaGravar> linhasParaGravar(FonteGravavel f, Map<String, String> celulas, Map<String, String> base) {
  final ini = f.inicio;
  if (ini == null) return const [];
  var ultima = f.primeiraLinhaDeDados - 1;
  for (final ref in [...celulas.keys, ...base.keys]) {
    final p = posicao(ref);
    if (p != null && p.$2 >= ini.$2 && p.$2 < ini.$2 + f.colunas.length && p.$1 > ultima) ultima = p.$1;
  }
  final iId = f.indiceDoId;
  final saida = <LinhaParaGravar>[];
  for (var l = f.primeiraLinhaDeDados; l <= ultima; l++) {
    final atuais = <String, String>{};
    final antigos = <String, String>{};
    for (var i = 0; i < f.colunas.length; i++) {
      if (i == iId) continue;
      atuais[f.colunas[i]] = _valor(celulas, l, ini.$2 + i);
      antigos[f.colunas[i]] = _valor(base, l, ini.$2 + i);
    }
    final id = iId >= 0 ? _valor(celulas, l, ini.$2 + iId) : '';
    if (id.isEmpty) {
      final jaExistia = antigos.values.any((v) => v.isNotEmpty);
      if (jaExistia || atuais.values.every((v) => v.isEmpty)) continue;
      if (f.podeIncluir) {
        saida.add(LinhaParaGravar(l, '', {for (final e in atuais.entries) if (e.value.isNotEmpty) e.key: e.value}));
      }
      continue;
    }
    final mudou = {for (final e in atuais.entries) if (e.value != antigos[e.key]) e.key: e.value};
    if (mudou.isNotEmpty && f.podeEditar) saida.add(LinhaParaGravar(l, id, mudou));
  }
  return saida;
}
