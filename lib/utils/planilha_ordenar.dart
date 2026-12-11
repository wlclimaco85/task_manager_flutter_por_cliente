import 'planilha_estilo.dart';
import 'planilha_formula.dart';

/// Conteudo da planilha depois de ordenar as linhas.
class ResultadoOrdenar {
  final Map<String, String> celulas;
  final Map<String, EstiloCelula> estilos;
  const ResultadoOrdenar(this.celulas, this.estilos);
}

int _comparar(String a, String b) {
  if (a.isEmpty || b.isEmpty) return a.isEmpty == b.isEmpty ? 0 : (a.isEmpty ? 1 : -1); // vazio sempre por ultimo
  final na = lerNumero(a), nb = lerNumero(b);
  if (na != null && nb != null) return na.compareTo(nb);
  if (na != null) return -1; // numero antes de texto
  if (nb != null) return 1;
  return a.toLowerCase().compareTo(b.toLowerCase());
}

/// Ordena as linhas de dados (a partir de [primeiraLinha], 0-based; a linha 1 e' o titulo) pela [coluna].
/// Linhas com formula (totais) nao se movem: as demais trocam de lugar entre as posicoes livres.
/// Vazios ficam no fim nos dois sentidos.
ResultadoOrdenar ordenarLinhas(
  Map<String, String> celulas,
  Map<String, EstiloCelula> estilos,
  int coluna,
  bool crescente, {
  int primeiraLinha = 1,
}) {
  final porLinha = <int, Map<int, String>>{};
  var ultima = -1;
  for (final e in celulas.entries) {
    final p = posicao(e.key);
    if (p == null || p.$1 < primeiraLinha) continue;
    porLinha.putIfAbsent(p.$1, () => {})[p.$2] = e.value;
    if (p.$1 > ultima) ultima = p.$1;
  }
  final livres = [
    for (var l = primeiraLinha; l <= ultima; l++)
      if (!(porLinha[l]?.values.any((v) => v.startsWith('=')) ?? false)) l
  ];
  final ordem = [...livres]..sort((a, b) {
      final c = _comparar((porLinha[a]?[coluna] ?? '').trim(), (porLinha[b]?[coluna] ?? '').trim());
      final vazio = (porLinha[a]?[coluna] ?? '').trim().isEmpty || (porLinha[b]?[coluna] ?? '').trim().isEmpty;
      return crescente || vazio ? c : -c;
    });
  // linha que estava em ordem[i] vai para livres[i]
  final destino = {for (var i = 0; i < livres.length; i++) ordem[i]: livres[i]};
  String refNova(String ref) {
    final p = posicao(ref);
    final d = p == null ? null : destino[p.$1];
    return d == null ? ref : endereco(d, p!.$2);
  }

  return ResultadoOrdenar(
    {for (final e in celulas.entries) refNova(e.key): e.value},
    {for (final e in estilos.entries) refNova(e.key): e.value},
  );
}

/// A linha passa nos filtros? [filtros]: coluna (0-based) -> texto que o valor mostrado precisa conter (sem caixa).
bool linhaPassaNosFiltros(int linha, Map<int, String> filtros, String Function(String ref) exibir) {
  for (final f in filtros.entries) {
    if (!exibir(endereco(linha, f.key)).toLowerCase().contains(f.value.toLowerCase())) return false;
  }
  return true;
}
