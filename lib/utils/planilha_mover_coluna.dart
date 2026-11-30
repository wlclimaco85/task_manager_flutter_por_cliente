import '../services/menu_publicado_service.dart';
import '../services/planilha_service.dart';
import 'planilha_estilo.dart';
import 'planilha_formula.dart';

/// Conteudo da planilha depois de mover uma coluna.
class ResultadoMoverColuna {
  final Map<String, String> celulas;
  final Map<String, EstiloCelula> estilos;
  final Map<String, ColunaPlanilha> colunas;
  final List<FonteModelo> fontes;
  const ResultadoMoverColuna(this.celulas, this.estilos, this.colunas, this.fontes);
}

/// Nova posicao (0-based) da coluna [c] quando a coluna [de] vai para [para]; as outras deslizam.
int novoIndiceDaColuna(int c, int de, int para) {
  if (c == de) return para;
  if (de < para && c > de && c <= para) return c - 1;
  if (de > para && c >= para && c < de) return c + 1;
  return c;
}

final _refNaFormula = RegExp(r'(?<![A-Za-z0-9])([A-Z]{1,2})([1-9]\d*)(?![A-Z0-9(])');

/// Reescreve as referencias de coluna de uma formula (texto entre aspas fica intacto).
String reescreverFormula(String formula, int Function(int) mapa) {
  final partes = formula.split('"');
  for (var i = 0; i < partes.length; i += 2) {
    partes[i] = partes[i].replaceAllMapped(_refNaFormula, (m) {
      final coluna = mapa(indiceColuna(m[1]!));
      return '${nomeColuna(coluna)}${m[2]}';
    });
  }
  return partes.join('"');
}

String _refMovida(String ref, int Function(int) mapa) {
  final p = posicao(ref);
  if (p == null) return ref;
  return endereco(p.$1, mapa(p.$2));
}

/// Move a coluna [de] para a posicao [para]. Formulas, formatacao, tipos, fontes e parametros acompanham.
ResultadoMoverColuna moverColuna(
  Map<String, String> celulas,
  Map<String, EstiloCelula> estilos,
  Map<String, ColunaPlanilha> colunas,
  List<FonteModelo> fontes,
  int de,
  int para,
) {
  int mapa(int c) => novoIndiceDaColuna(c, de, para);

  final novasCelulas = <String, String>{};
  for (final e in celulas.entries) {
    final ref = _refMovida(e.key, mapa);
    final v = e.value;
    novasCelulas[ref] = v.startsWith('=') ? reescreverFormula(v, mapa) : v;
  }

  final novosEstilos = <String, EstiloCelula>{
    for (final e in estilos.entries) _refMovida(e.key, mapa): e.value,
  };

  final novasColunas = <String, ColunaPlanilha>{
    for (final e in colunas.entries)
      if (indiceColuna(e.key) >= 0) nomeColuna(mapa(indiceColuna(e.key))): e.value,
  };

  final novasFontes = [
    for (final f in fontes)
      FonteModelo(
        celula: _refMovida(f.celula, mapa),
        sql: f.sql,
        cabecalho: f.cabecalho,
        rotulos: f.rotulos,
        somas: f.somas,
        parametros: {
          for (final p in f.parametros.entries)
            p.key: nomeColuna(mapa(indiceColuna(p.value))),
        },
      ),
  ];

  return ResultadoMoverColuna(novasCelulas, novosEstilos, novasColunas, novasFontes);
}
