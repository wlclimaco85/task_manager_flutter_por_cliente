/// Formatacao de uma celula da planilha (negrito, cores, alinhamento, formato de numero, fonte, borda, mesclagem).
/// Espelha PlanilhaEstilos no backend: cor '#RRGGBB', alinhamento esquerda|centro|direita,
/// formato texto|numero|moeda|percentual|data|data_extenso, casas de 0 a 6, fonte serifa|mono, tamanho 8 a 48,
/// borda todas|inferior|superior e mesclar (quantas colunas a celula ocupa, 2 a 26).
class EstiloCelula {
  static const Object _manter = Object();
  static const int maxCasas = 6;
  static const int minTamanho = 8;
  static const int maxTamanho = 48;
  static const int tamanhoPadrao = 13;
  static const int maxMesclar = 26;

  final bool negrito;
  final bool italico;
  final bool tachado;
  final bool sublinhado;
  final String? corTexto;
  final String? corFundo;
  final String? alinhamento;
  final String? formato;
  final int? casas;
  final String? fonte;
  final int? tamanho;
  final String? borda;
  final int? mesclar;

  const EstiloCelula({
    this.negrito = false,
    this.italico = false,
    this.tachado = false,
    this.sublinhado = false,
    this.corTexto,
    this.corFundo,
    this.alinhamento,
    this.formato,
    this.casas,
    this.fonte,
    this.tamanho,
    this.borda,
    this.mesclar,
  });

  bool get vazio =>
      !negrito &&
      !italico &&
      !tachado &&
      !sublinhado &&
      corTexto == null &&
      corFundo == null &&
      alinhamento == null &&
      formato == null &&
      casas == null &&
      fonte == null &&
      tamanho == null &&
      borda == null &&
      mesclar == null;

  /// Passe [_manter] (padrao) para nao mudar um campo; null limpa o campo.
  EstiloCelula copyWith({
    bool? negrito,
    bool? italico,
    bool? tachado,
    bool? sublinhado,
    Object? corTexto = _manter,
    Object? corFundo = _manter,
    Object? alinhamento = _manter,
    Object? formato = _manter,
    Object? casas = _manter,
    Object? fonte = _manter,
    Object? tamanho = _manter,
    Object? borda = _manter,
    Object? mesclar = _manter,
  }) =>
      EstiloCelula(
        negrito: negrito ?? this.negrito,
        italico: italico ?? this.italico,
        tachado: tachado ?? this.tachado,
        sublinhado: sublinhado ?? this.sublinhado,
        corTexto: identical(corTexto, _manter) ? this.corTexto : corTexto as String?,
        corFundo: identical(corFundo, _manter) ? this.corFundo : corFundo as String?,
        alinhamento: identical(alinhamento, _manter) ? this.alinhamento : alinhamento as String?,
        formato: identical(formato, _manter) ? this.formato : formato as String?,
        casas: identical(casas, _manter) ? this.casas : casas as int?,
        fonte: identical(fonte, _manter) ? this.fonte : fonte as String?,
        tamanho: identical(tamanho, _manter) ? this.tamanho : tamanho as int?,
        borda: identical(borda, _manter) ? this.borda : borda as String?,
        mesclar: identical(mesclar, _manter) ? this.mesclar : mesclar as int?,
      );

  Map<String, dynamic> toJson() => {
        if (negrito) 'negrito': true,
        if (italico) 'italico': true,
        if (tachado) 'tachado': true,
        if (sublinhado) 'sublinhado': true,
        if (corTexto != null) 'corTexto': corTexto,
        if (corFundo != null) 'corFundo': corFundo,
        if (alinhamento != null) 'alinhamento': alinhamento,
        if (formato != null) 'formato': formato,
        if (casas != null) 'casas': casas,
        if (fonte != null) 'fonte': fonte,
        if (tamanho != null) 'tamanho': tamanho,
        if (borda != null) 'borda': borda,
        if (mesclar != null) 'mesclar': mesclar,
      };

  factory EstiloCelula.fromJson(Map<String, dynamic> j) => EstiloCelula(
        negrito: j['negrito'] == true,
        italico: j['italico'] == true,
        tachado: j['tachado'] == true,
        sublinhado: j['sublinhado'] == true,
        corTexto: j['corTexto'] as String?,
        corFundo: j['corFundo'] as String?,
        alinhamento: j['alinhamento'] as String?,
        formato: j['formato'] as String?,
        casas: (j['casas'] as num?)?.toInt(),
        fonte: j['fonte'] as String?,
        tamanho: (j['tamanho'] as num?)?.toInt(),
        borda: j['borda'] as String?,
        mesclar: (j['mesclar'] as num?)?.toInt(),
      );
}

/// Texto exibido na celula conforme o formato. Valor que nao e numero (ou erro de formula) sai como esta.
String exibirComEstilo(String texto, EstiloCelula e, double? numero) {
  final f = e.formato;
  if (numero == null || f == null || f == 'texto') return texto;
  if (f == 'data' || f == 'data_extenso') return dataDoExcel(numero, extenso: f == 'data_extenso') ?? texto;
  final casas = (e.casas ?? (f == 'percentual' ? 0 : 2)).clamp(0, EstiloCelula.maxCasas);
  if (f == 'percentual') return '${_pt((numero * 100).toStringAsFixed(casas))}%';
  final miolo = _milhar(numero.abs().toStringAsFixed(casas));
  final sinal = numero < 0 ? '-' : '';
  return f == 'moeda' ? '${sinal}R\$ $miolo' : '$sinal$miolo';
}

const List<String> _meses = [
  'jan.',
  'fev.',
  'mar.',
  'abr.',
  'mai.',
  'jun.',
  'jul.',
  'ago.',
  'set.',
  'out.',
  'nov.',
  'dez.'
];

/// Numero de serie do Excel (dias desde 30/12/1899) em data: 47633 -> "30/05/2030" ou "30 de mai. de 2030".
/// Fora de 1900..9999 devolve null (nao e data).
String? dataDoExcel(double serie, {bool extenso = false}) {
  if (serie < 1 || serie > 2958465) return null;
  final d = DateTime.utc(1899, 12, 30).add(Duration(days: serie.floor()));
  if (extenso) return '${d.day} de ${_meses[d.month - 1]} de ${d.year}';
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(d.day)}/${dois(d.month)}/${d.year}';
}

String _pt(String s) => s.replaceAll('.', ',');

/// 1234567.89 -> "1.234.567,89" (separador de milhar e decimal em pt-BR).
String _milhar(String fixo) {
  final partes = fixo.split('.');
  final inteiro = partes[0];
  final buf = StringBuffer();
  for (var i = 0; i < inteiro.length; i++) {
    if (i > 0 && (inteiro.length - i) % 3 == 0) buf.write('.');
    buf.write(inteiro[i]);
  }
  return partes.length > 1 ? '$buf,${partes[1]}' : buf.toString();
}
