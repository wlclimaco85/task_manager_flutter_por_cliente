/// Formatacao de uma celula da planilha (negrito, cores, alinhamento, formato de numero).
/// Espelha PlanilhaEstilos no backend: cor '#RRGGBB', alinhamento esquerda|centro|direita,
/// formato texto|numero|moeda|percentual, casas de 0 a 6.
class EstiloCelula {
  static const Object _manter = Object();
  static const int maxCasas = 6;

  final bool negrito;
  final bool italico;
  final bool tachado;
  final String? corTexto;
  final String? corFundo;
  final String? alinhamento;
  final String? formato;
  final int? casas;

  const EstiloCelula({
    this.negrito = false,
    this.italico = false,
    this.tachado = false,
    this.corTexto,
    this.corFundo,
    this.alinhamento,
    this.formato,
    this.casas,
  });

  bool get vazio =>
      !negrito &&
      !italico &&
      !tachado &&
      corTexto == null &&
      corFundo == null &&
      alinhamento == null &&
      formato == null &&
      casas == null;

  /// Passe [_manter] (padrao) para nao mudar um campo; null limpa o campo.
  EstiloCelula copyWith({
    bool? negrito,
    bool? italico,
    bool? tachado,
    Object? corTexto = _manter,
    Object? corFundo = _manter,
    Object? alinhamento = _manter,
    Object? formato = _manter,
    Object? casas = _manter,
  }) =>
      EstiloCelula(
        negrito: negrito ?? this.negrito,
        italico: italico ?? this.italico,
        tachado: tachado ?? this.tachado,
        corTexto: identical(corTexto, _manter) ? this.corTexto : corTexto as String?,
        corFundo: identical(corFundo, _manter) ? this.corFundo : corFundo as String?,
        alinhamento: identical(alinhamento, _manter) ? this.alinhamento : alinhamento as String?,
        formato: identical(formato, _manter) ? this.formato : formato as String?,
        casas: identical(casas, _manter) ? this.casas : casas as int?,
      );

  Map<String, dynamic> toJson() => {
        if (negrito) 'negrito': true,
        if (italico) 'italico': true,
        if (tachado) 'tachado': true,
        if (corTexto != null) 'corTexto': corTexto,
        if (corFundo != null) 'corFundo': corFundo,
        if (alinhamento != null) 'alinhamento': alinhamento,
        if (formato != null) 'formato': formato,
        if (casas != null) 'casas': casas,
      };

  factory EstiloCelula.fromJson(Map<String, dynamic> j) => EstiloCelula(
        negrito: j['negrito'] == true,
        italico: j['italico'] == true,
        tachado: j['tachado'] == true,
        corTexto: j['corTexto'] as String?,
        corFundo: j['corFundo'] as String?,
        alinhamento: j['alinhamento'] as String?,
        formato: j['formato'] as String?,
        casas: (j['casas'] as num?)?.toInt(),
      );
}

/// Texto exibido na celula conforme o formato. Valor que nao e numero (ou erro de formula) sai como esta.
String exibirComEstilo(String texto, EstiloCelula e, double? numero) {
  final f = e.formato;
  if (numero == null || f == null || f == 'texto') return texto;
  final casas = (e.casas ?? (f == 'percentual' ? 0 : 2)).clamp(0, EstiloCelula.maxCasas);
  if (f == 'percentual') return '${_pt((numero * 100).toStringAsFixed(casas))}%';
  final miolo = _milhar(numero.abs().toStringAsFixed(casas));
  final sinal = numero < 0 ? '-' : '';
  return f == 'moeda' ? '${sinal}R\$ $miolo' : '$sinal$miolo';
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
