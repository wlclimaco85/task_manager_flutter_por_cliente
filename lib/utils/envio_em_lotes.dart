/// Regras do envio em massa para `/api/automacao-fiscal/upload-lote`.
library;

/// O servidor recusa arquivo acima de 10 MB e envio acima de 12 MB.
const maxBytesPorArquivo = 10 * 1024 * 1024;

/// O servidor devolve só os 50 registros mais recentes: com mais arquivos por lote, parte do resultado se perderia.
const maxArquivosPorLote = 40;

/// Divide em lotes que cabem em um envio, mantendo a ordem. Os itens já devem respeitar [maxBytesPorArquivo].
List<List<T>> dividirEmLotes<T>(List<T> itens, int Function(T) tamanho,
    {int maxBytes = maxBytesPorArquivo, int maxArquivos = maxArquivosPorLote}) {
  final lotes = <List<T>>[];
  var bytes = 0;
  for (final item in itens) {
    final t = tamanho(item);
    if (lotes.isEmpty || lotes.last.length >= maxArquivos || bytes + t > maxBytes) {
      lotes.add(<T>[]);
      bytes = 0;
    }
    lotes.last.add(item);
    bytes += t;
  }
  return lotes;
}

/// Nome com que o servidor grava o arquivo e o cita no resultado.
String nomeNoServidor(String nome) => nome.replaceAll(RegExp(r'[^a-zA-Z0-9._-]', unicode: true), '_');
