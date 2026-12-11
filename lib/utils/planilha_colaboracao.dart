import '../services/planilha_service.dart';
import 'planilha_estilo.dart';

/// Edicao simultanea: o app manda so o que mudou desde a ultima sincronizacao e aplica o que os outros mudaram.
/// Espelha PlanilhaColaboracaoService no backend: mapa celula | estilo | coluna; valor null = removido.
class OperacaoPlanilha {
  static const celula = 'celula';
  static const estilo = 'estilo';
  static const coluna = 'coluna';

  final String mapa;
  final String chave;
  final Object? valor;
  const OperacaoPlanilha(this.mapa, this.chave, this.valor);

  Map<String, dynamic> toJson() => {'mapa': mapa, 'chave': chave, 'valor': valor};
}

class RecebidaPlanilha extends OperacaoPlanilha {
  final int seq;
  final int? autorId;
  final String? autorNome;
  const RecebidaPlanilha(this.seq, this.autorId, this.autorNome, super.mapa, super.chave, super.valor);

  factory RecebidaPlanilha.fromJson(Map<String, dynamic> j) => RecebidaPlanilha(
      (j['seq'] as num).toInt(),
      (j['autorId'] as num?)?.toInt(),
      j['autorNome']?.toString(),
      '${j['mapa']}',
      '${j['chave']}',
      j['valor']);
}

class PresentePlanilha {
  final int usuarioId;
  final String nome;
  final String? celula;
  const PresentePlanilha(this.usuarioId, this.nome, this.celula);

  factory PresentePlanilha.fromJson(Map<String, dynamic> j) => PresentePlanilha(
      (j['usuarioId'] as num).toInt(), j['nome']?.toString() ?? 'Usuário', j['celula']?.toString());
}

class SyncPlanilha {
  final int seq;
  final int? versao;
  final List<RecebidaPlanilha> ops;
  final List<PresentePlanilha> presentes;

  /// Ficou muito para tras: abrir a planilha de novo.
  final bool recarregar;
  const SyncPlanilha(this.seq, this.versao, this.ops, this.presentes, this.recarregar);

  factory SyncPlanilha.fromJson(Map<String, dynamic> j) => SyncPlanilha(
        (j['seq'] as num?)?.toInt() ?? 0,
        (j['versao'] as num?)?.toInt(),
        [for (final o in (j['ops'] as List?) ?? const []) RecebidaPlanilha.fromJson(o as Map<String, dynamic>)],
        [for (final p in (j['presentes'] as List?) ?? const []) PresentePlanilha.fromJson(p as Map<String, dynamic>)],
        j['recarregar'] == true,
      );
}

/// Celulas, estilos e tipos de coluna da planilha (copias: quem recebe pode alterar sem afetar a tela).
class EstadoPlanilha {
  final Map<String, String> celulas;
  final Map<String, EstiloCelula> estilos;
  final Map<String, ColunaPlanilha> colunas;

  EstadoPlanilha(Map<String, String> celulas, Map<String, EstiloCelula> estilos, Map<String, ColunaPlanilha> colunas)
      : celulas = Map.of(celulas),
        estilos = Map.of(estilos),
        colunas = Map.of(colunas);
}

String _jsonEstilo(EstiloCelula? e) => e == null || e.vazio ? '' : e.toJson().toString();
String _jsonColuna(ColunaPlanilha? c) => c == null ? '' : c.toJson().toString();

/// O que mudou de [base] (ultimo estado sincronizado) para [atual].
List<OperacaoPlanilha> diferencas(EstadoPlanilha base, EstadoPlanilha atual) {
  final ops = <OperacaoPlanilha>[];
  for (final k in {...base.celulas.keys, ...atual.celulas.keys}) {
    final v = atual.celulas[k] ?? '';
    if ((base.celulas[k] ?? '') != v) ops.add(OperacaoPlanilha(OperacaoPlanilha.celula, k, v.isEmpty ? null : v));
  }
  for (final k in {...base.estilos.keys, ...atual.estilos.keys}) {
    final e = atual.estilos[k];
    if (_jsonEstilo(base.estilos[k]) != _jsonEstilo(e)) {
      ops.add(OperacaoPlanilha(OperacaoPlanilha.estilo, k, e == null || e.vazio ? null : e.toJson()));
    }
  }
  for (final k in {...base.colunas.keys, ...atual.colunas.keys}) {
    final c = atual.colunas[k];
    if (_jsonColuna(base.colunas[k]) != _jsonColuna(c)) {
      ops.add(OperacaoPlanilha(OperacaoPlanilha.coluna, k, c?.toJson()));
    }
  }
  return ops;
}

/// Resultado de aplicar o que veio do servidor: o que foi escrito por cima de uma alteracao local ainda nao enviada
/// nao entra na tela (a local vai depois e vale por ultimo); [conflitos] lista essas posicoes com o autor.
class Aplicacao {
  final List<(String chave, String autor)> conflitos;
  final bool mudouTela;
  const Aplicacao(this.conflitos, this.mudouTela);
}

/// Aplica [ops] (em ordem) em [base] sempre e em [atual] so onde o usuario nao tem alteracao pendente.
/// [eu] = id do usuario logado. [enviadas] = celulas mandadas neste envio (chave -> texto, vazio = apagada): se o
/// servidor devolveu outro valor (coluna de empresa/parceiro) e o usuario nao mexeu de novo, a tela fica com o do
/// servidor; sem isso a diferenca seria reenviada para sempre.
Aplicacao aplicarRecebidas(EstadoPlanilha base, EstadoPlanilha atual, List<RecebidaPlanilha> ops, int? eu,
    {Map<String, String> enviadas = const {}}) {
  final conflitos = <(String, String)>[];
  var mudou = false;
  for (final o in ops) {
    switch (o.mapa) {
      case OperacaoPlanilha.celula:
        final pendente = (atual.celulas[o.chave] ?? '') != (base.celulas[o.chave] ?? '') &&
            !(o.autorId == eu && enviadas[o.chave] == (atual.celulas[o.chave] ?? ''));
        final novo = o.valor == null ? '' : '${o.valor}';
        _por(base.celulas, o.chave, novo.isEmpty ? null : novo);
        if (!pendente) {
          mudou |= (atual.celulas[o.chave] ?? '') != novo;
          _por(atual.celulas, o.chave, novo.isEmpty ? null : novo);
        } else if (o.autorId != eu && novo != atual.celulas[o.chave]) {
          conflitos.add((o.chave, o.autorNome ?? 'Outra pessoa'));
        }
      case OperacaoPlanilha.estilo:
        final pendente = _jsonEstilo(atual.estilos[o.chave]) != _jsonEstilo(base.estilos[o.chave]);
        final novo = o.valor is Map ? EstiloCelula.fromJson(Map<String, dynamic>.from(o.valor as Map)) : null;
        _por(base.estilos, o.chave, novo);
        if (!pendente) {
          mudou |= _jsonEstilo(atual.estilos[o.chave]) != _jsonEstilo(novo);
          _por(atual.estilos, o.chave, novo);
        }
      case OperacaoPlanilha.coluna:
        final pendente = _jsonColuna(atual.colunas[o.chave]) != _jsonColuna(base.colunas[o.chave]);
        final novo = o.valor is Map ? ColunaPlanilha.fromJson(Map<String, dynamic>.from(o.valor as Map)) : null;
        _por(base.colunas, o.chave, novo);
        if (!pendente) {
          mudou |= _jsonColuna(atual.colunas[o.chave]) != _jsonColuna(novo);
          _por(atual.colunas, o.chave, novo);
        }
    }
  }
  return Aplicacao(conflitos, mudou);
}

void _por<T>(Map<String, T> mapa, String chave, T? valor) {
  if (valor == null) {
    mapa.remove(chave);
  } else {
    mapa[chave] = valor;
  }
}
