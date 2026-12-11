import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/acao_java_service.dart';
import '../services/menu_publicado_service.dart';
import '../services/planilha_service.dart';
import '../utils/app_logger.dart';
import '../utils/file_saver_compat.dart';
import '../utils/grid_colors.dart';
import '../utils/planilha_acao.dart';
import '../utils/planilha_acrescentar.dart';
import '../utils/planilha_colaboracao.dart';
import '../utils/planilha_estilo.dart';
import '../utils/planilha_formula.dart';
import '../utils/planilha_gravar_tabela.dart';
import '../utils/planilha_mover_coluna.dart';
import '../utils/planilha_ordenar.dart';
import '../utils/planilha_tenant.dart';
import '../utils/planilha_tipos.dart';
import '../utils/tenant_context.dart';
import 'campo_select_dialog.dart';
import 'coluna_planilha_dialogs.dart';
import 'compartilhar_planilha_dialog.dart';
import 'importar_planilha_dialog.dart';
import 'planilha_botoes.dart';
import 'publicar_menu_dialog.dart';

/// Planilha tipo Excel: celulas com formulas, colar do Excel, importar/exportar .xlsx, salvar por empresa/parceiro e
/// (MASTER) trazer dados do sistema com SELECT. Cores somente pelos tokens GridColors do proprio app.
/// Copia do conteudo para desfazer/refazer.
class _Instantanea {
  final Map<String, String> celulas;
  final Map<String, EstiloCelula> estilos;
  final Map<String, ColunaPlanilha> colunas;
  final List<FonteModelo> fontes;
  const _Instantanea(this.celulas, this.estilos, this.colunas, this.fontes);
}

class PlanilhaView extends StatefulWidget {
  final PlanilhaService? servico;
  final AcaoJavaService? acoes;
  final SessaoTenant? sessao;
  final bool? podeConsultar;

  /// Modelo publicado no menu: abre com os dados atuais; o usuario so salva uma copia.
  final int? modeloId;

  /// Construtor de Planilhas: edita o modelo (layout + fontes de dados).
  final ModeloPlanilha? edicaoModelo;
  final MenuPublicadoService? menu;
  final VoidCallback? onVoltar;

  const PlanilhaView(
      {super.key, this.servico, this.podeConsultar, this.modeloId, this.edicaoModelo, this.menu, this.onVoltar, this.acoes, this.sessao});

  @override
  State<PlanilhaView> createState() => _PlanilhaViewState();
}

class _PlanilhaViewState extends State<PlanilhaView> {
  static const double _alturaLinha = 44;
  double _larguraColuna = 120;
  // largura individual ajustada arrastando a borda do cabecalho (zoom escala todas)
  final Map<int, double> _larguraPorColuna = {};
  final ScrollController _rolagemH = ScrollController();
  final ScrollController _rolagemV = ScrollController();
  static const double _larguraIndice = 52;

  double _largura(int c) => _oculta(c) ? _larguraOculta : _larguraPorColuna[c] ?? _larguraColuna;

  static const double _larguraOculta = 6;
  bool _oculta(int c) => _colunas[nomeColuna(c)]?.oculta == true;

  late final PlanilhaService _svc = widget.servico ?? PlanilhaService();
  late final AcaoJavaService _acoesSvc = widget.acoes ?? AcaoJavaService();
  late final bool _podeConsultar = widget.podeConsultar ?? TenantContext.isMaster;

  late final MenuPublicadoService _menu = widget.menu ?? MenuPublicadoService();
  late final bool _construindo = widget.edicaoModelo != null;
  List<FonteModelo> _fontes = [];
  Map<String, String> _previa = {};

  PlanilhaCalculo _calcular() => PlanilhaCalculo(_previa.isEmpty ? _celulas : {..._celulas, ..._previa});
  String? _descricao;

  final _nome = TextEditingController(text: 'Nova planilha');
  final _barra = TextEditingController();
  final _celula = TextEditingController();

  List<PlanilhaResumo> _salvas = const [];
  int? _id;
  Map<String, String> _celulas = {};
  late PlanilhaCalculo _calculo = PlanilhaCalculo(_celulas);
  int _linha = 0;
  int _coluna = 0;
  bool _alterada = false;
  bool _ocupado = false;

  Map<String, ColunaPlanilha> _colunas = {};
  Map<String, EstiloCelula> _estilos = {};

  // desfazer/refazer: um passo por celula editada (nao por tecla) e por formatacao aplicada
  final List<_Instantanea> _pilhaDesfazer = [];
  final List<_Instantanea> _pilhaRefazer = [];
  String? _editandoRef;
  int? _versao;
  bool _dono = true;
  bool _podeEditar = true;

  /// Botoes de Modulo Java desta planilha (so planilha salva).
  List<AcaoJava> _botoes = const [];

  /// Tipos e compartilhamento pertencem a planilha do usuario; modelos publicados nao os guardam.
  bool get _planilhaDoUsuario => !_construindo && widget.modeloId == null;

  String get _selecionada => endereco(_linha, _coluna);

  late final SessaoTenant _sessao = widget.sessao ?? SessaoTenant.doLogin();

  Map<String, String> _comTenant(Map<String, String> celulas) =>
      _planilhaDoUsuario ? fixarTenant(celulas, _sessao) : celulas;

  bool _ehColunaDeTenant(int coluna) => _planilhaDoUsuario && colunasDeTenant(_celulas).containsKey(coluna);

  /// empresa_id e parceiro_id sao bloqueados para todos menos o MASTER.
  bool _bloqueada(int coluna) => !_sessao.master && _sessao.empresa != null && _ehColunaDeTenant(coluna);

  /// Fontes de tabela do modelo publicado que este usuario pode gravar, e o conteudo de quando foram carregadas.
  List<FonteGravavel> _gravaveis = const [];
  Map<String, String> _baseTabela = {};

  /// id de linha de dados de fonte gravavel: gerado pelo banco, nunca digitado (linha nova recebe o id ao gravar).
  bool _idBloqueado(int linha, int coluna) => _gravaveis.any((f) => f.ehId(linha, coluna));

  @override
  void initState() {
    super.initState();
    _colabTimer = Timer.periodic(_colabIntervalo, (_) => _colaborar());
    final modelo = widget.edicaoModelo;
    if (modelo != null) {
      _celulas = Map.of(modelo.celulas);
      _estilos = Map.of(modelo.estilos);
      _colunas = Map.of(modelo.colunas);
      _id = modelo.id;
      _nome.text = modelo.titulo;
      _descricao = modelo.descricao;
      _fontes = List.of(modelo.fontes);
      _sincronizar();
      if (_fontes.isNotEmpty && _podeConsultar) _executar('carregar a prévia dos dados', _carregarPrevias);
      return;
    }
    if (_planilhaDoUsuario) {
      // planilha nova ja nasce com empresa (e parceiro) do login
      _celulas = cabecalhosDoTenant(_sessao);
      _calculo = PlanilhaCalculo(_celulas);
      _coluna = _celulas.length;
      _sincronizar();
    }
    _executar('abrir a planilha', () async {
      if (widget.modeloId != null) await _carregarModelo();
      _salvas = await _svc.listar();
    });
  }

  // ------------------------------------------------------------------ modelo publicado e construtor

  Future<void> _carregarModelo() async {
    final m = await _menu.abrirModelo(widget.modeloId!);
    _substituir(m.celulas, nome: m.titulo);
    setState(() {
      _estilos = Map.of(m.estilos);
      _colunas = Map.of(m.colunas);
    });
    await _carregarGravaveis();
    if (m.truncado) _avisar('Alguma consulta foi limitada às primeiras linhas.');
  }

  Future<void> _carregarGravaveis() async {
    try {
      final g = await _menu.gravaveis(widget.modeloId!);
      if (!mounted) return;
      setState(() {
        _gravaveis = g;
        _baseTabela = Map.of(_celulas);
      });
    } catch (e, s) {
      // sem a lista a planilha continua so de leitura da tabela
      AppLogger.i.warn('PlanilhaView: fontes gravaveis do modelo ${widget.modeloId} falharam: $e | $s');
      if (mounted) setState(() => _gravaveis = const []);
    }
  }

  /// Envia para a tabela de origem as linhas novas e as alteradas; o id gerado volta para a coluna id.
  Future<void> _gravarNaTabela() => _executar('gravar na tabela', () async {
        var gravadas = 0;
        final erros = <String>[];
        for (final f in _gravaveis) {
          final linhas = linhasParaGravar(f, _celulas, _baseTabela);
          if (linhas.isEmpty) continue;
          final r = await _menu.gravarNaTabela(widget.modeloId!, f.celula, linhas);
          final ini = f.inicio!;
          setState(() {
            for (var i = 0; i < linhas.length && i < r.length; i++) {
              final l = linhas[i].linha;
              if (!r[i].ok) {
                erros.add('Linha ${l + 1}: ${r[i].erro ?? 'recusada'}');
                continue;
              }
              gravadas++;
              if (f.indiceDoId >= 0 && (r[i].id ?? '').isNotEmpty) {
                _celulas[endereco(l, ini.$2 + f.indiceDoId)] = r[i].id!;
              }
              for (var c = 0; c < f.colunas.length; c++) {
                final ref = endereco(l, ini.$2 + c);
                final v = _celulas[ref];
                v == null ? _baseTabela.remove(ref) : _baseTabela[ref] = v;
              }
            }
            _calculo = _calcular();
          });
        }
        if (erros.isNotEmpty) {
          AppLogger.i.warn('PlanilhaView: gravar na tabela recusou ${erros.length} linha(s): ${erros.join(" | ")}');
        }
        if (gravadas == 0 && erros.isEmpty) {
          _avisar('Nada para gravar: inclua uma linha ou altere um valor da tabela.');
        } else if (erros.isEmpty) {
          _avisar('$gravadas linha(s) gravada(s) na tabela.');
        } else {
          _avisar('${gravadas > 0 ? "$gravadas gravada(s). " : ""}Não gravou: ${erros.take(4).join("; ")}${erros.length > 4 ? " (e mais ${erros.length - 4})" : ""}',
              erro: true);
        }
      });

  // ------------------------------------------------------------------ edicao simultanea

  static const Duration _colabIntervalo = Duration(seconds: 1);
  Timer? _colabTimer;

  /// Ultimo estado igual ao do servidor; o que difere dele e' alteracao local ainda nao enviada.
  EstadoPlanilha? _colabBase;
  String? _colabChave;
  int _colabSeq = -1;
  bool _colabOcupado = false;
  bool _colabAvisouFalha = false;
  List<PresentePlanilha> _presentes = const [];

  /// planilha = Minhas planilhas salvas; modelo = Construtor (MASTER). Planilha publicada (so leitura) nao sincroniza.
  String? get _colabAlvo =>
      _id == null ? null : (_construindo ? 'modelo' : (widget.modeloId == null ? 'planilha' : null));

  EstadoPlanilha _estadoAtual() => EstadoPlanilha(_celulas, _estilos, _colunas);

  /// A cada segundo: envia o que mudou (ou so pergunta) e aplica o que os outros mudaram, sem apagar o que o
  /// usuario ainda nao enviou. Mesma celula: vale a que chega por ultimo no servidor.
  Future<void> _colaborar() async {
    final alvo = _colabAlvo;
    final id = _id;
    if (alvo == null || id == null || _colabOcupado || !mounted) return;
    final chave = '$alvo:$id';
    _colabOcupado = true;
    try {
      if (_colabBase == null || _colabChave != chave) {
        final s = await _svc.colaboracao(alvo, id, -1, _selecionada);
        if (!mounted) return;
        _colabChave = chave;
        _colabSeq = s.seq;
        _colabBase = _estadoAtual();
        _mostrarPresentes(s.presentes);
        return;
      }
      final ops = _podeEditar ? diferencas(_colabBase!, _estadoAtual()) : const <OperacaoPlanilha>[];
      final s = ops.isEmpty
          ? await _svc.colaboracao(alvo, id, _colabSeq, _selecionada)
          : await _svc.enviarColaboracao(alvo, id, _colabSeq, _selecionada, ops);
      if (!mounted || _colabChave != '$_colabAlvo:$_id') return;
      if (s.recarregar) {
        _colabBase = null;
        _avisar('Muitas alterações de outras pessoas: abra a planilha de novo para ver tudo.', erro: true);
        return;
      }
      _colabSeq = s.seq;
      if (s.versao != null) _versao = s.versao;
      final atual = _estadoAtual();
      final r = aplicarRecebidas(_colabBase!, atual, s.ops, TenantContext.userId,
          enviadas: {
            for (final o in ops)
              if (o.mapa == OperacaoPlanilha.celula) o.chave: o.valor == null ? '' : '${o.valor}'
          });
      if (r.mudouTela) {
        final tocouSelecionada = s.ops.any((o) => o.chave == _selecionada);
        setState(() {
          _celulas = atual.celulas;
          _estilos = atual.estilos;
          _colunas = atual.colunas;
          _calculo = _calcular();
          if (tocouSelecionada && _editandoRef != _selecionada) _sincronizar();
        });
      }
      if (r.conflitos.isNotEmpty) {
        final (ref, autor) = r.conflitos.first;
        _avisar('$autor também alterou $ref agora. Ficou o seu texto.');
      }
      _mostrarPresentes(s.presentes);
      _colabAvisouFalha = false;
    } catch (e) {
      // falha de rede ou permissao: tenta de novo no proximo segundo; avisa uma vez so
      if (!_colabAvisouFalha) {
        _colabAvisouFalha = true;
        AppLogger.i.warn('Planilha $chave: falha ao sincronizar a edição simultânea: $e');
      }
    } finally {
      _colabOcupado = false;
    }
  }

  void _mostrarPresentes(List<PresentePlanilha> novos) {
    String assinatura(List<PresentePlanilha> l) => [for (final p in l) '${p.usuarioId}:${p.celula}'].join('|');
    if (assinatura(novos) == assinatura(_presentes)) return;
    setState(() => _presentes = novos);
  }

  Color _corDoPresente(int usuarioId) => _corHex(_paletaCores[1 + usuarioId % (_paletaCores.length - 1)].$2);

  Border? _bordaDoPresente(String ref) {
    for (final p in _presentes) {
      if (p.celula == ref) return Border.all(color: _corDoPresente(p.usuarioId), width: 2);
    }
    return null;
  }

  /// Quem mais esta com a planilha aberta, com a cor que marca a celula de cada um.
  Widget _barraPresentes() => Container(
        key: const Key('presentes-planilha'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: GridColors.divider))),
        child: Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Editando agora:', style: TextStyle(fontSize: 12, color: _tintaSuave)),
          for (final p in _presentes)
            Row(mainAxisSize: MainAxisSize.min, children: [
              CircleAvatar(radius: 5, backgroundColor: _corDoPresente(p.usuarioId)),
              const SizedBox(width: 4),
              Text(p.celula == null ? p.nome : '${p.nome} (${p.celula})',
                  style: TextStyle(fontSize: 12, color: _tinta, fontWeight: FontWeight.w600)),
            ]),
        ]),
      );

  Future<void> _atualizarDados() async {
    if (await _podeDescartar()) await _executar('atualizar os dados', _carregarModelo);
  }

  Future<void> _salvarModelo() => _executar('salvar o modelo', () async {
        final m = await _menu.salvarModelo(ModeloPlanilha(
            id: _id,
            titulo: _nome.text.trim(),
            descricao: _descricao,
            celulas: _celulas,
            fontes: _fontes,
            estilos: _estilos,
            colunas: _colunas));
        _id = m.id;
        _alterada = false;
        _avisar('Modelo salvo.');
      });

  /// Previa (so na tela, nunca salva no modelo) do que cada fonte traz quando a planilha publicada e' aberta.
  Future<void> _carregarPrevias() async {
    final previa = <String, String>{};
    final falhas = <String>[];
    for (final f in List.of(_fontes)) {
      final inicio = posicao(f.celula);
      if (inicio == null) continue;
      try {
        if (f.porLinha) {
          await _previaPorLinha(f, inicio, previa);
          continue;
        }
        final r = await _svc.consultar(f.sql);
        final linhas = <List<dynamic>>[
          if (f.cabecalho) [for (final c in r.colunas) f.rotulos[c] ?? c],
          ...r.linhas,
        ];
        for (var l = 0; l < linhas.length && inicio.$1 + l < kPlanilhaMaxLinhas; l++) {
          for (var c = 0; c < linhas[l].length && inicio.$2 + c < kPlanilhaMaxColunas; c++) {
            final v = celulaDeValor(linhas[l][c]);
            if (v.isNotEmpty) previa[endereco(inicio.$1 + l, inicio.$2 + c)] = v;
          }
        }
        // linha de total, igual a que o servidor monta ao abrir a planilha publicada
        final total = inicio.$1 + linhas.length;
        if (r.linhas.isNotEmpty && r.colunas.any(f.somas.contains) && total < kPlanilhaMaxLinhas) {
          final primeira = inicio.$1 + (f.cabecalho ? 1 : 0);
          for (var c = 0; c < r.colunas.length && inicio.$2 + c < kPlanilhaMaxColunas; c++) {
            final letra = nomeColuna(inicio.$2 + c);
            if (f.somas.contains(r.colunas[c])) {
              previa['$letra${total + 1}'] = '=SOMA($letra${primeira + 1}:$letra$total)';
            }
          }
        }
      } catch (e, s) {
        AppLogger.i.warn('PlanilhaView: previa da fonte em ${f.celula} falhou: $e | $s');
        falhas.add('${f.celula}: $e');
      }
    }
    if (!mounted) return;
    setState(() {
      _previa = previa;
      _calculo = _calcular();
    });
    if (falhas.isNotEmpty) _avisar('Não foi possível carregar a prévia. ${falhas.join(' ')}', erro: true);
  }

  static const int _maxConsultasDaPrevia = 50;

  /// Previa do campo por SELECT: uma consulta por combinacao diferente de valores das colunas ligadas.
  Future<void> _previaPorLinha(FonteModelo f, (int, int) alvo, Map<String, String> previa) async {
    final tudo = {..._celulas, ...previa};
    var ultima = -1;
    for (final ref in tudo.keys) {
      final p = posicao(ref);
      if (p != null && f.parametros.containsValue(nomeColuna(p.$2)) && p.$1 > ultima) ultima = p.$1;
    }
    final achados = <String, String>{};
    for (var l = alvo.$1; l <= ultima; l++) {
      final informados = <String, String>{};
      for (final p in f.parametros.entries) {
        final v = tudo['${p.value}${l + 1}'] ?? '';
        if (v.isNotEmpty && !v.startsWith('=')) informados[p.key] = v;
      }
      if (informados.length < f.parametros.length) continue;
      final chave = informados.toString();
      var achado = achados[chave];
      if (achado == null) {
        if (achados.length >= _maxConsultasDaPrevia) return;
        final r = await _svc.consultarCampo(f.sql, informados);
        achado = r.linhas.isEmpty ? '' : celulaDeValor(r.linhas.first.first);
        achados[chave] = achado;
      }
      if (achado.isNotEmpty) previa[endereco(l, alvo.$2)] = achado;
    }
  }

  void _mudarLargura(double passo) => setState(() {
        final nova = (_larguraColuna + passo).clamp(60.0, 320.0);
        final razao = nova / _larguraColuna;
        for (final c in _larguraPorColuna.keys.toList()) {
          _larguraPorColuna[c] = (_larguraPorColuna[c]! * razao).clamp(40.0, 480.0).toDouble();
        }
        _larguraColuna = nova;
      });

  void _redimensionarColuna(int c, double dx) => setState(() {
        _larguraPorColuna[c] = (_largura(c) + dx).clamp(40.0, 480.0).toDouble();
      });

  Future<void> _novaFonte() async {
    final r = await showDialog<ConsultaPlanilha>(
        context: context,
        builder: (_) => DadosSistemaDialog(servico: _svc, celulaInicial: _selecionada, sqlLivre: _podeConsultar));
    final sql = r?.sql;
    if (r == null || sql == null) return;
    await _gravarFonte(
        FonteModelo(celula: r.celula ?? _selecionada, sql: sql, rotulos: r.rotulos, somas: r.somas));
    _aplicarTiposDaFonte(r, r.celula ?? _selecionada);
  }

  Map<String, String> get _titulosDasColunas => {
        for (var c = 0; c < kPlanilhaMaxColunas; c++) nomeColuna(c): _calculo.exibir(endereco(0, c))
      };

  Future<void> _novoCampo() async {
    final f = await showDialog<FonteModelo>(
        context: context, builder: (_) => CampoSelectDialog(celula: _selecionada, titulos: _titulosDasColunas));
    if (f != null) await _gravarFonte(f);
  }

  Future<void> _editarFonte(FonteModelo antiga) async {
    if (antiga.porLinha) {
      final f = await showDialog<FonteModelo>(
          context: context,
          builder: (_) => CampoSelectDialog(celula: antiga.celula, editando: antiga, titulos: _titulosDasColunas));
      if (f != null) await _gravarFonte(f, antiga: antiga);
      return;
    }
    final r = await showDialog<ConsultaPlanilha>(
        context: context,
        builder: (_) => DadosSistemaDialog(
            servico: _svc, celulaInicial: antiga.celula, editando: antiga, sqlLivre: _podeConsultar));
    final sql = r?.sql;
    if (r == null || sql == null) return;
    await _gravarFonte(
        FonteModelo(
            celula: r.celula ?? antiga.celula,
            sql: sql,
            cabecalho: antiga.cabecalho,
            rotulos: {...antiga.rotulos, ...r.rotulos},
            somas: r.somas),
        antiga: antiga);
    _aplicarTiposDaFonte(r, r.celula ?? antiga.celula);
  }

  /// Uma fonte por celula. Ao editar, mantem a posicao na lista: um campo pode depender da fonte anterior.
  Future<void> _gravarFonte(FonteModelo nova, {FonteModelo? antiga}) async {
    _historico();
    setState(() {
      final posicaoAntiga = antiga == null ? -1 : _fontes.indexOf(antiga);
      _fontes.removeWhere((f) => f == antiga || f.celula == nova.celula);
      _fontes.insert(posicaoAntiga < 0 || posicaoAntiga > _fontes.length ? _fontes.length : posicaoAntiga, nova);
      _alterada = true;
    });
    final feito = antiga == null ? 'adicionada' : 'alterada';
    _avisar('Fonte $feito na célula ${nova.celula}. Os dados abaixo são uma prévia: não ficam salvos no modelo.');
    await _executar('carregar a prévia dos dados', _carregarPrevias);
  }

  /// Tipos do Dicionario (lista, pesquisa, data...) nas colunas da fonte; so quando os titulos estao na linha 1,
  /// porque o tipo vale para a coluna inteira.
  void _aplicarTiposDaFonte(ConsultaPlanilha r, String celula) {
    final ini = posicao(celula);
    if (ini == null || ini.$1 != 0 || r.tipos.isEmpty) return;
    setState(() {
      for (final t in r.tipos.entries) {
        _colunas[nomeColuna(ini.$2 + t.key)] = t.value;
      }
      _alterada = true;
    });
  }

  Future<void> _verFontes() => showDialog<void>(
        context: context,
        builder: (c) => StatefulBuilder(
          builder: (c, atualizar) => AlertDialog(
            title: const Text('Fontes de dados do modelo'),
            content: SizedBox(
              width: 620,
              child: _fontes.isEmpty
                  ? const Text('Nenhuma fonte. Selecione a célula inicial e use "Fonte de dados".')
                  : SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        for (final f in List.of(_fontes))
                          ListTile(
                            leading: Text(f.celula, style: const TextStyle(fontWeight: FontWeight.w700)),
                            title: Text(f.sql, maxLines: 4, overflow: TextOverflow.ellipsis),
                            subtitle: f.porLinha
                                ? Text('Campo por SELECT: '
                                    '${f.parametros.entries.map((p) => ':${p.key} = coluna ${p.value}').join(', ')}')
                                : f.somas.isEmpty
                                    ? null
                                    : Text('Soma: ${f.somas.map((s) => f.rotulos[s] ?? s).join(', ')}'),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                tooltip: 'Editar fonte',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () {
                                  Navigator.pop(c);
                                  _editarFonte(f);
                                },
                              ),
                              IconButton(
                                tooltip: 'Remover fonte',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () {
                                  _historico();
                                  setState(() {
                                    _fontes.remove(f);
                                    _alterada = true;
                                  });
                                  atualizar(() {});
                                  _carregarPrevias();
                                },
                              ),
                            ]),
                          )
                      ]),
                    ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar'))],
          ),
        ),
      );

  Future<void> _publicar() async {
    final id = _id;
    if (_alterada || id == null) {
      _avisar('Salve o modelo antes de publicar.', erro: true);
      return;
    }
    await publicarNoMenu(context, tipo: 'PLANILHA', refId: id, titulo: _nome.text.trim(), servico: _menu);
  }

  Future<void> _voltar() async {
    if (await _podeDescartar()) widget.onVoltar?.call();
  }

  @override
  void dispose() {
    _colabTimer?.cancel();
    _nome.dispose();
    _barra.dispose();
    _celula.dispose();
    _rolagemH.dispose();
    _rolagemV.dispose();
    super.dispose();
  }


  Future<void> _executar(String acao, Future<void> Function() tarefa) async {
    setState(() => _ocupado = true);
    try {
      await tarefa();
    } catch (e, s) {
      AppLogger.i.warn('PlanilhaView: erro ao $acao: $e | $s');
      _avisar(e is PlanilhaException ? e.mensagem : 'Não foi possível $acao.', erro: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _avisar(String texto, {bool erro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(texto), backgroundColor: erro ? GridColors.error : null));
  }

  Future<bool> _confirmar(String pergunta) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(content: Text(pergunta), actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continuar')),
        ]),
      ) ==
      true;

  Future<bool> _podeDescartar() async =>
      !_alterada || await _confirmar('Há alterações não salvas. Descartar?');

  // ------------------------------------------------------------------ celulas

  void _aposMudanca({bool fixar = true}) {
    _alterada = true;
    if (fixar) _celulas = _comTenant(_celulas);
    _calculo = _calcular();
  }

  void _editar(String valor) {
    if (_bloqueada(_coluna)) return;
    if (_idBloqueado(_linha, _coluna)) {
      _avisar('O id é gerado pelo banco: não é digitado. Ele aparece sozinho depois de gravar.', erro: true);
      return;
    }
    if (_planilhaDoUsuario &&
        !_sessao.master &&
        _sessao.empresa != null &&
        _linha == 0 &&
        ehColunaDeTenant(valor) &&
        _colunaTemDados(_coluna)) {
      // virar coluna de tenant trocaria todos os valores digitados pelos do login
      _avisar('A coluna ${nomeColuna(_coluna)} já tem dados: use uma coluna vazia para "${valor.trim()}".',
          erro: true);
      setState(_sincronizar);
      return;
    }
    // MASTER digitando na propria coluna de empresa/parceiro: nao repreencher no meio da digitacao
    final editandoTenant = _ehColunaDeTenant(_coluna);
    if (_editandoRef != _selecionada) _historico();
    _editandoRef = _selecionada;
    setState(() {
      if (valor.isEmpty) {
        _celulas.remove(_selecionada);
      } else {
        _celulas[_selecionada] = valor;
      }
      _aposMudanca(fixar: !editandoTenant);
    });
  }

  /// Outro canto da faixa selecionada (o primeiro e' a celula ativa _linha/_coluna); null = so a celula ativa.
  (int, int)? _fimFaixa;

  (int, int, int, int) get _faixa {
    final f = _fimFaixa ?? (_linha, _coluna);
    return (
      _linha < f.$1 ? _linha : f.$1,
      _linha < f.$1 ? f.$1 : _linha,
      _coluna < f.$2 ? _coluna : f.$2,
      _coluna < f.$2 ? f.$2 : _coluna,
    );
  }

  bool _naFaixa(int l, int c) {
    if (_fimFaixa == null) return false;
    final (l0, l1, c0, c1) = _faixa;
    return l >= l0 && l <= l1 && c >= c0 && c <= c1;
  }

  /// Clique: Shift (ou toque longo) estende a faixa a partir da celula ativa; clique simples seleciona so a celula.
  void _tocarCelula(int l, int c, {bool estender = false}) {
    if (estender || HardwareKeyboard.instance.isShiftPressed) {
      setState(() => _fimFaixa = (l, c));
    } else {
      _selecionar(l, c);
    }
  }

  /// Linha ou coluna inteira (clique no numero da linha ou na letra da coluna).
  void _selecionarFaixa(int l0, int c0, int l1, int c1) {
    _selecionar(l0, c0);
    setState(() => _fimFaixa = (l1, c1));
  }

  void _selecionar(int linha, int coluna) {
    _editandoRef = null;
    _fimFaixa = null;
    setState(() {
      _linha = linha.clamp(0, kPlanilhaMaxLinhas - 1);
      _coluna = _ancora(_linha, coluna.clamp(0, kPlanilhaMaxColunas - 1));
      _sincronizar();
    });
  }

  /// Celula coberta por uma mesclagem a esquerda vira a celula que mesclou (a ancora); as outras ficam como estao.
  int _ancora(int linha, int coluna) {
    for (var c = coluna - 1; c >= 0 && c > coluna - EstiloCelula.maxMesclar; c--) {
      final k = _estilos[endereco(linha, c)]?.mesclar;
      if (k != null && c + k > coluna) return c;
    }
    return coluna;
  }

  void _sincronizar() {
    final v = _celulas[_selecionada] ?? '';
    _celula.text = v;
    _barra.text = v;
  }

  // ------------------------------------------------------------------ desfazer / refazer e formatacao

  static const int _limiteHistorico = 50;

  /// Guarda o estado atual antes de uma mudanca. Mudanca nova apaga o que era "refazer".
  void _historico() {
    _pilhaDesfazer.add(_Instantanea(Map.of(_celulas), Map.of(_estilos), Map.of(_colunas), List.of(_fontes)));
    if (_pilhaDesfazer.length > _limiteHistorico) _pilhaDesfazer.removeAt(0);
    _pilhaRefazer.clear();
  }

  void _restaurar(_Instantanea s) {
    setState(() {
      _celulas = Map.of(s.celulas);
      _estilos = Map.of(s.estilos);
      _colunas = Map.of(s.colunas);
      final mudouFonte = _fontes.length != s.fontes.length || [for (var i = 0; i < _fontes.length; i++) !identical(_fontes[i], s.fontes[i])].contains(true);
      _fontes
        ..clear()
        ..addAll(s.fontes);
      if (mudouFonte) _previa = {};
      _calculo = _calcular();
      _editandoRef = null;
      _alterada = true;
      _sincronizar();
    });
    if (_fontes.isNotEmpty && _podeConsultar && _previa.isEmpty) _executar('carregar a prévia dos dados', _carregarPrevias);
  }

  void _desfazerAcao() {
    if (_pilhaDesfazer.isEmpty) return;
    _pilhaRefazer.add(_Instantanea(Map.of(_celulas), Map.of(_estilos), Map.of(_colunas), List.of(_fontes)));
    _restaurar(_pilhaDesfazer.removeLast());
  }

  void _refazerAcao() {
    if (_pilhaRefazer.isEmpty) return;
    _pilhaDesfazer.add(_Instantanea(Map.of(_celulas), Map.of(_estilos), Map.of(_colunas), List.of(_fontes)));
    _restaurar(_pilhaRefazer.removeLast());
  }

  /// Arrastar o cabecalho: move a coluna [de] para a posicao [para]. Colunas de tenant nao se movem (isolamento).
  void _moverColuna(int de, int para) {
    if (de == para || !_podeEditar || _ocupado) return;
    if (_ehColunaDeTenant(de) || _ehColunaDeTenant(para)) {
      _avisar('Colunas de empresa/parceiro não podem ser movidas.', erro: true);
      return;
    }
    // fonte de dados: a ordem das colunas vem do SELECT, entao mover dentro dela reordena o SELECT
    final fontes = List.of(_fontes);
    final celulaFixa = <int, String>{};
    for (var i = 0; i < fontes.length; i++) {
      final f = fontes[i];
      final ini = posicao(f.celula);
      if (f.porLinha || ini == null) continue;
      var n = colunasDoSelect(f.sql)?.length ?? 0;
      if (n == 0) {
        // SELECT complexo: a largura vem da linha de titulos da previa
        while (_previa.containsKey(endereco(ini.$1, ini.$2 + n))) {
          n++;
        }
      }
      bool dentro(int c) => c >= ini.$2 && c < ini.$2 + n;
      if (!dentro(de) && !dentro(para)) continue;
      final sql = dentro(de) && dentro(para) ? reordenarSelect(f.sql, de - ini.$2, para - ini.$2) : null;
      if (sql == null) {
        _avisar(
            dentro(de) && dentro(para)
                ? 'A fonte em ${f.celula} usa um SELECT que não dá para reordenar aqui: mude a ordem das colunas na fonte (Fontes > editar).'
                : 'Essa coluna faz parte da fonte de dados em ${f.celula}: mova só dentro dela.',
            erro: true);
        return;
      }
      fontes[i] = FonteModelo(
          celula: f.celula, sql: sql, cabecalho: f.cabecalho, rotulos: f.rotulos, somas: f.somas, parametros: f.parametros);
      celulaFixa[i] = f.celula;
    }
    _historico();
    final r = moverColuna(_celulas, _estilos, _colunas, fontes, de, para);
    setState(() {
      _celulas = r.celulas;
      _estilos = r.estilos;
      _colunas = r.colunas;
      _fontes
        ..clear()
        ..addAll([
          for (var i = 0; i < r.fontes.length; i++)
            celulaFixa.containsKey(i)
                ? FonteModelo(
                    celula: celulaFixa[i]!,
                    sql: r.fontes[i].sql,
                    cabecalho: r.fontes[i].cabecalho,
                    rotulos: r.fontes[i].rotulos,
                    somas: r.fontes[i].somas,
                    parametros: r.fontes[i].parametros)
                : r.fontes[i]
        ]);
      _previa = {};
      _calculo = _calcular();
      _coluna = novoIndiceDaColuna(_coluna, de, para);
      _editandoRef = null;
      _alterada = true;
      _sincronizar();
    });
    if (_fontes.isNotEmpty && _podeConsultar) _executar('carregar a prévia dos dados', _carregarPrevias);
  }

  /// Aplica uma mudanca de formatacao na celula selecionada (um passo de desfazer).
  void _aplicarEstilo(EstiloCelula Function(EstiloCelula atual) mudar) {
    if (!_podeEditar || _bloqueada(_coluna)) return;
    _historico();
    final (l0, l1, c0, c1) = _faixa;
    setState(() {
      // vale para toda a faixa selecionada; colunas de empresa/parceiro (tenant) ficam de fora
      for (var l = l0; l <= l1; l++) {
        for (var c = c0; c <= c1; c++) {
          if (_bloqueada(c)) continue;
          final ref = endereco(l, c);
          final novo = mudar(_estilos[ref] ?? const EstiloCelula());
          if (novo.vazio) {
            _estilos.remove(ref);
          } else {
            _estilos[ref] = novo;
          }
        }
      }
      _alterada = true;
    });
  }

  /// Mesclar com faixa: a primeira celula de cada linha ocupa as [n] colunas; null desfaz. Sem faixa, so a ativa.
  void _mesclar(int? n) {
    if (!_podeEditar || _bloqueada(_coluna)) return;
    _historico();
    final (l0, l1, c0, c1) = _faixa;
    setState(() {
      for (var l = l0; l <= l1; l++) {
        for (var c = c0; c <= c1; c++) {
          final ref = endereco(l, c);
          final atual = _estilos[ref] ?? const EstiloCelula();
          final novo = atual.copyWith(mesclar: c == c0 ? n : null);
          if (novo.vazio) {
            _estilos.remove(ref);
          } else {
            _estilos[ref] = novo;
          }
        }
      }
      _alterada = true;
    });
  }

  /// Troca a planilha aberta (conteudo, tipos de coluna, versao e permissoes).
  void _substituir(Map<String, String> celulas, {int? id, String? nome, PlanilhaDados? de}) {
    _pilhaDesfazer.clear();
    _colabBase = null; // outra planilha: a edicao simultanea recomeca do estado aberto
    _presentes = const [];
    _pilhaRefazer.clear();
    _editandoRef = null;
    setState(() {
      final nova = _planilhaDoUsuario && celulas.isEmpty;
      _celulas = nova ? cabecalhosDoTenant(_sessao) : _comTenant(Map.of(celulas));
      _calculo = PlanilhaCalculo(_celulas);
      _estilos = Map.of(de?.estilos ?? const {});
      _id = id;
      _colunas = Map.of(de?.colunas ?? const {});
      _versao = de?.versao;
      _dono = de?.dono ?? true;
      _podeEditar = de?.podeEditar ?? true;
      _botoes = const [];
      if (nome != null) _nome.text = nome;
      _linha = 0;
      _coluna = nova ? _celulas.length : 0;
      _alterada = false;
      _sincronizar();
    });
  }

  // ------------------------------------------------------------------ tipos de coluna e compartilhamento

  Future<void> _tipoDaColuna() async {
    final letra = nomeColuna(_coluna);
    final nova = await showDialog<ColunaPlanilha>(
        context: context, builder: (_) => TipoDeColunaDialog(letra: letra, atual: _colunas[letra]));
    if (nova == null) return;
    setState(() {
      if (nova.tipo == 'texto') {
        if (_colunas[letra]?.oculta == true) {
          _colunas[letra] = const ColunaPlanilha('texto', oculta: true);
        } else {
          _colunas.remove(letra);
        }
      } else {
        _colunas[letra] = nova;
      }
      _alterada = true;
    });
  }

  /// Filtro so de tela (coluna -> texto contido); nao altera nem salva dados. A linha 1 (titulos) nunca some.
  Map<int, String> _filtros = {};

  bool _linhaOculta(int l) => _filtros.isNotEmpty && l > 0 && !linhaPassaNosFiltros(l, _filtros, _calculo.exibir);

  /// Ordena as linhas de dados pela coluna selecionada (a linha 1 e' o titulo; linhas com formula nao se movem).
  void _ordenar(bool crescente) {
    if (!_podeEditar || _ocupado) return;
    if (_previa.isNotEmpty) {
      _avisar('Os dados vêm da fonte de dados: ordene pelo SELECT da fonte. A ordenação vale para dados digitados.', erro: true);
      return;
    }
    _historico();
    final r = ordenarLinhas(_celulas, _estilos, _coluna, crescente);
    setState(() {
      _celulas = r.celulas;
      _estilos = r.estilos;
      _calculo = _calcular();
      _editandoRef = null;
      _alterada = true;
      _sincronizar();
    });
  }

  Future<void> _filtrar() async {
    var digitado = _filtros[_coluna] ?? '';
    final letra = nomeColuna(_coluna);
    final acao = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text('Filtrar coluna $letra'),
              content: TextFormField(
                key: const Key('filtro-texto'),
                initialValue: digitado,
                onChanged: (v) => digitado = v,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Mostrar linhas que contêm'),
                onFieldSubmitted: (_) => Navigator.pop(c, 'aplicar'),
              ),
              actions: [
                if (_filtros.isNotEmpty) TextButton(onPressed: () => Navigator.pop(c, 'limpar'), child: const Text('Limpar filtros')),
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
                FilledButton(onPressed: () => Navigator.pop(c, 'aplicar'), child: const Text('Filtrar')),
              ],
            ));
    final valor = digitado.trim();
    if (acao == null || !mounted) return;
    setState(() {
      if (acao == 'limpar') {
        _filtros = {};
      } else {
        _filtros = {..._filtros};
        valor.isEmpty ? _filtros.remove(_coluna) : _filtros[_coluna] = valor;
      }
    });
  }

  /// Esconde (ou mostra) colunas: so a tela muda, os dados e as formulas continuam iguais.
  void _ocultarColunas(Set<int> colunas, bool ocultar) {
    if (!_podeEditar || colunas.isEmpty) return;
    _historico();
    setState(() {
      for (final c in colunas) {
        final letra = nomeColuna(c);
        final atual = _colunas[letra];
        if (ocultar) {
          _colunas[letra] = (atual ?? const ColunaPlanilha('texto')).comOculta(true);
        } else if (atual != null) {
          if (atual.tipo == 'texto') {
            _colunas.remove(letra);
          } else {
            _colunas[letra] = atual.comOculta(false);
          }
        }
      }
      _alterada = true;
      _sincronizar();
    });
  }

  /// Linha 1 e' o titulo; formula continua aparecendo como formula.
  ColunaPlanilha? _tipoDaCelula(int linha, int coluna) {
    if (linha == 0) return null;
    final tipo = _colunas[nomeColuna(coluna)];
    return (_celulas[endereco(linha, coluna)] ?? '').startsWith('=') || tipo?.tipo == 'texto' ? null : tipo;
  }

  void _definirCelula(int linha, int coluna, String valor) {
    _selecionar(linha, coluna);
    _editar(valor);
    setState(_sincronizar);
  }

  Future<void> _escolherValor(int linha, int coluna, ColunaPlanilha tipo) async {
    _selecionar(linha, coluna);
    final v = await showDialog<String>(
        context: context, builder: (_) => EscolherValorDialog(coluna: tipo, servico: _svc));
    if (v != null && mounted) _definirCelula(linha, coluna, v.isEmpty ? '' : celulaDeValor(v));
  }

  Future<void> _compartilhar() async {
    final id = _id;
    if (id == null) {
      _avisar('Salve a planilha antes de compartilhar.', erro: true);
      return;
    }
    final salvou = await showDialog<bool>(
        context: context, builder: (_) => CompartilharPlanilhaDialog(servico: _svc, planilhaId: id));
    if (salvou == true) _avisar('Compartilhamento salvo.');
  }

  // ------------------------------------------------------------------ botoes de Modulo Java

  /// Falha aqui nao atrapalha a planilha: so fica sem os botoes (e vai para o log).
  Future<void> _carregarBotoes() async {
    final id = _id;
    if (id == null || !_planilhaDoUsuario) return;
    try {
      final r = [
        ...await _acoesSvc.listarAtivas(kTabelaPlanilha),
        ...await _acoesSvc.listarAtivas('$kTabelaPlanilha:$id'),
      ];
      if (mounted && _id == id) setState(() => _botoes = r);
    } catch (e) {
      AppLogger.i.warn('PlanilhaView: erro ao carregar botoes: $e');
    }
  }

  // sem a barra de "ocupado" de _executar: o fluxo abre dialogos e ela ficaria girando atras deles
  Future<void> _executarBotao(AcaoJava acao) async {
    final id = _id;
    if (id == null || _botaoRodando) return; // segundo clique nao executa a rotina de novo
    _botaoRodando = true;
    try {
      final alteracoes = await executarBotaoDaPlanilha(context,
          acao: acao,
          planilhaId: id,
          celulas: Map.of(_celulas),
          linhaAtual: _linha + 1,
          servico: _svc,
          acoes: widget.acoes);
      if (alteracoes.isEmpty || !mounted || _id != id) return;
      // sobre o conteudo ATUAL: o que foi digitado durante a execucao permanece
      final novas = aplicarAlteracoes(_celulas, alteracoes);
      if (novas == null) {
        _avisar('A rotina criaria colunas além do limite da planilha.', erro: true);
        return;
      }
      _historico();
      setState(() {
        _celulas = novas;
        _aposMudanca();
        _sincronizar();
      });
    } catch (e, s) {
      AppLogger.i.warn('PlanilhaView: erro no botao ${acao.label}: $e | $s');
      _avisar('Não foi possível executar a ação.', erro: true);
    } finally {
      _botaoRodando = false;
    }
  }

  bool _botaoRodando = false;

  Future<void> _gerirBotoes() async {
    final id = _id;
    if (id == null) {
      _avisar('Salve a planilha antes de criar botões.', erro: true);
      return;
    }
    await showDialog<void>(
        context: context, builder: (_) => BotoesDaPlanilhaDialog(planilhaId: id, acoes: widget.acoes));
    await _carregarBotoes();
  }

  bool _colunaTemDados(int coluna) => _celulas.keys.any((ref) {
        final p = posicao(ref);
        return p != null && p.$1 > 0 && p.$2 == coluna;
      });

  Future<bool> _gravarBloco(List<List<String>> bloco) async {
    // colar sobre coluna bloqueada perderia o que foi colado: recusa avisando
    for (var l = 0; l < bloco.length; l++) {
      for (var c = 0; c < bloco[l].length; c++) {
        if (_linha + l > 0 &&
            _bloqueada(_coluna + c) &&
            bloco[l][c] != (_celulas[endereco(_linha + l, _coluna + c)] ?? '')) {
          _avisar('A coluna ${nomeColuna(_coluna + c)} é de empresa/parceiro e está bloqueada. '
              'Cole a partir de outra coluna.', erro: true);
          return false;
        }
      }
    }
    final ocupadas = [
      for (var l = 0; l < bloco.length; l++)
        for (var c = 0; c < bloco[l].length; c++)
          if (_celulas.containsKey(endereco(_linha + l, _coluna + c))) 1
    ].length;
    if (ocupadas > 1 && !await _confirmar('$ocupadas células preenchidas serão substituídas. Continuar?')) {
      return false;
    }
    _historico();
    if (!inserirBloco(_celulas, _linha, _coluna, bloco)) {
      _avisar('Os dados passam do limite de $kPlanilhaMaxLinhas linhas e $kPlanilhaMaxColunas colunas.', erro: true);
      return false;
    }
    setState(() {
      _aposMudanca();
      _sincronizar();
    });
    return true;
  }

  Future<void> _colar() => _executar('colar', () async {
        final texto = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
        if (texto.isEmpty) {
          _avisar('A área de transferência está vazia.');
          return;
        }
        await _gravarBloco(blocoDeTextoColado(texto));
      });

  // ------------------------------------------------------------------ arquivo

  Future<void> _nova() async {
    if (await _podeDescartar()) _substituir({}, nome: 'Nova planilha');
  }

  Future<void> _abrir(int? id) async {
    if (id == null || !await _podeDescartar()) return;
    await _executar('abrir a planilha', () async {
      final p = await _svc.abrir(id);
      _substituir(p.celulas, id: p.id, nome: p.nome, de: p);
      await _carregarBotoes();
    });
  }

  /// Compartilhada so para consulta: salvar cria uma copia do proprio usuario.
  PlanilhaDados get _atual => PlanilhaDados(
      id: _podeEditar ? _id : null,
      nome: _nome.text.trim(),
      celulas: _celulas,
      colunas: _colunas,
      estilos: _estilos,
      versao: _podeEditar ? _versao : null);

  Future<void> _salvar() => _executar('salvar a planilha', () async {
        final p = await _svc.salvar(_atual);
        _id = p.id;
        _versao = p.versao;
        _dono = p.dono;
        _podeEditar = p.podeEditar;
        _alterada = false;
        _salvas = await _svc.listar();
        await _carregarBotoes();
        _avisar('Planilha salva.');
      });

  Future<void> _excluir() async {
    final id = _id;
    final aviso = _construindo ? ' O item também sai do menu.' : '';
    if (id == null || !await _confirmar('Excluir "${_nome.text}"?$aviso Não é possível desfazer.')) return;
    await _executar('excluir', () async {
      if (_construindo) {
        await _menu.excluirModelo(id);
        widget.onVoltar?.call();
        return;
      }
      await _svc.excluir(id);
      _substituir({}, nome: 'Nova planilha');
      _salvas = await _svc.listar();
    });
  }

  Future<void> _importar() => _executar('importar o Excel', () async {
        final escolha = await FilePicker.pickFiles(
            type: FileType.custom, allowedExtensions: const ['xlsx', 'xls'], withData: true);
        final arquivo = escolha?.files.firstOrNull;
        if (arquivo?.bytes == null) return;
        await _aplicarImportacao(await _svc.importar(arquivo!.bytes!, arquivo.name));
      });

  /// Planilha vazia recebe o arquivo direto; com dados, o usuario escolhe acrescentar ou substituir.
  Future<void> _aplicarImportacao(Map<String, String> arquivo) async {
    if (!mounted) return;
    var celulas = arquivo;
    String? resumo;
    var trocouTudo = false;
    if (!soCabecalhosDoTenant(_celulas)) {
      final escolha = await showDialog<EscolhaImportacao>(
          context: context, builder: (_) => ImportarPlanilhaDialog(atual: _celulas, arquivo: arquivo));
      if (escolha == null) return;
      trocouTudo = escolha.substituir;
      if (!escolha.substituir) {
        try {
          final r = acrescentarLinhas(_celulas, arquivo,
              colunaChave: escolha.colunaChave, repetida: escolha.repetida);
          celulas = r.celulas;
          resumo = '${r.novas} linha(s) nova(s), ${r.atualizadas} atualizada(s), ${r.ignoradas} ignorada(s).';
        } on AcrescentarException catch (e) {
          _avisar(e.mensagem, erro: true);
          return;
        }
      }
    }
    // so o conteudo muda: tipos de coluna, versao e permissoes sao os da planilha aberta
    setState(() {
      // outro layout: os tipos antigos cairiam nas colunas erradas
      if (trocouTudo) _colunas = {};
      _celulas = Map.of(celulas);
      _linha = 0;
      _coluna = 0;
      _aposMudanca();
      _sincronizar();
    });
    if (resumo != null) _avisar(resumo);
  }

  Future<void> _exportar() => _executar('exportar para Excel', () async {
        final bytes = await _svc.exportar(_atual);
        final nome = _nome.text.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
        final destino = await FileSaver.instance.saveFile(
            name: nome.isEmpty ? 'planilha' : nome,
            bytes: Uint8List.fromList(bytes),
            fileExtension: 'xlsx',
            mimeType: MimeType.other);
        _avisar('Excel gerado: $destino');
      });

  Future<void> _dadosDoSistema() async {
    final r = await showDialog<ConsultaPlanilha>(
        context: context, builder: (_) => DadosSistemaDialog(servico: _svc, sqlLivre: _podeConsultar));
    if (r == null) return;
    final linhaInicial = _linha, colunaInicial = _coluna;
    final gravou = await _gravarBloco([
      [for (final c in r.colunas) celulaDeValor(c)],
      for (final l in r.linhas) [for (final v in l) celulaDeValor(v)],
    ]);
    // o tipo vale para a coluna inteira, entao so e' aplicado quando os titulos caem na linha 1
    if (gravou && linhaInicial == 0 && r.tipos.isNotEmpty) {
      setState(() {
        for (final t in r.tipos.entries) {
          _colunas[nomeColuna(colunaInicial + t.key)] = t.value;
        }
      });
    }
    if (r.truncado) _avisar('A consulta foi limitada às primeiras ${r.linhas.length} linhas.');
  }

  // ------------------------------------------------------------------ tela

  // o painel admin tem cartao escuro: a cor do texto segue o brilho do GridColors.card do app
  static bool get _escuro => ThemeData.estimateBrightnessForColor(GridColors.card) == Brightness.dark;
  static Color get _tinta => _escuro ? Colors.white : Colors.black87;
  static Color get _tintaSuave => _escuro ? Colors.white70 : Colors.black54;

  static OutlineInputBorder _borda(Color cor, [double largura = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: cor, width: largura));

  static BoxDecoration _cartao() => BoxDecoration(
        color: GridColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GridColors.divider),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
      );

  @override
  Widget build(BuildContext context) {
    var ultimaLinha = 0, ultimaColuna = 0;
    for (final ref in [..._celulas.keys, ..._previa.keys]) {
      final p = posicao(ref);
      if (p == null) continue;
      if (p.$1 > ultimaLinha) ultimaLinha = p.$1;
      if (p.$2 > ultimaColuna) ultimaColuna = p.$2;
    }
    final linhas = (ultimaLinha + 30).clamp(100, kPlanilhaMaxLinhas);
    final colunas = (ultimaColuna + 4).clamp(26, kPlanilhaMaxColunas);

    final base = Theme.of(context);
    // Tema local claro com os tokens do app: a grade fica legivel qualquer que seja o tema global.
    final tema = base.copyWith(
      colorScheme: (_escuro ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
        primary: GridColors.primary,
        secondary: GridColors.secondary,
        surface: GridColors.card,
        onSurface: _tinta,
        error: GridColors.error,
      ),
      textTheme: base.textTheme.apply(bodyColor: _tinta, displayColor: _tinta),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: GridColors.primary),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GridColors.card,
        isDense: true,
        labelStyle: TextStyle(color: _tintaSuave),
        hintStyle: TextStyle(color: _tintaSuave),
        enabledBorder: _borda(GridColors.divider),
        focusedBorder: _borda(GridColors.primary, 1.6),
      ),
    );

    return Theme(
      data: tema,
      child: Material(
        color: GridColors.background,
        child: Column(children: [
          SizedBox(height: 3, child: _ocupado ? const LinearProgressIndicator(color: GridColors.primary) : null),
          Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 8), child: _cabecalho()),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              clipBehavior: Clip.antiAlias,
              decoration: _cartao(),
              child: Column(children: [
                _barraFormatacao(),
                if (_presentes.isNotEmpty) _barraPresentes(),
                _barraFormula(),
                Expanded(child: _grade(linhas, colunas)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _cabecalho() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: _cartao(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (widget.onVoltar != null)
              IconButton(tooltip: 'Voltar', onPressed: _voltar, icon: const Icon(Icons.arrow_back)),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: GridColors.primarySoft, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.grid_on, color: GridColors.primary),
            ),
            SizedBox(
              width: 260,
              child: TextField(
                controller: _nome,
                maxLength: 150,
                onChanged: (_) {
                  if (!_alterada) setState(() => _alterada = true);
                },
                style: TextStyle(fontWeight: FontWeight.w600, color: _tinta),
                decoration: InputDecoration(
                    labelText: _construindo ? 'Título do modelo' : 'Nome da planilha', counterText: ''),
              ),
            ),
            if (_construindo)
              SizedBox(
                width: 300,
                child: TextFormField(
                  initialValue: _descricao,
                  maxLength: 500,
                  style: TextStyle(color: _tinta),
                  onChanged: (v) {
                    _descricao = v;
                    if (!_alterada) setState(() => _alterada = true);
                  },
                  decoration: const InputDecoration(labelText: 'Descrição', counterText: ''),
                ),
              ),
            if (!_construindo) SizedBox(
              width: 240,
              child: DropdownButtonFormField<int>(
                key: ValueKey('salvas-$_id-${_salvas.length}'),
                initialValue: _salvas.any((p) => p.id == _id) ? _id : null,
                isExpanded: true,
                dropdownColor: GridColors.card,
                decoration: const InputDecoration(labelText: 'Abrir planilha salva'),
                items: [
                  for (final p in _salvas)
                    DropdownMenuItem(value: p.id, child: Text(p.nome, overflow: TextOverflow.ellipsis))
                ],
                onChanged: _ocupado ? null : _abrir,
              ),
            ),
            _situacao(),
          ]),
          const SizedBox(height: 10),
          // rolagem horizontal: no celular as acoes nao empurram a grade para fora da tela
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              FilledButton.icon(
                onPressed: _ocupado ? null : (_construindo ? _salvarModelo : _salvar),
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(_construindo
                    ? 'Salvar modelo'
                    : widget.modeloId != null || !_podeEditar
                        ? 'Salvar cópia'
                        : 'Salvar'),
                style: FilledButton.styleFrom(
                    backgroundColor: GridColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(44, 44)),
              ),
              if (!_construindo && widget.modeloId == null) _botao(Icons.note_add_outlined, 'Nova', _nova),
              if (widget.modeloId != null) _botao(Icons.refresh, 'Atualizar dados', _atualizarDados),
              if (widget.modeloId != null && _gravaveis.isNotEmpty)
                _botao(Icons.save_as_outlined, 'Gravar na tabela', _gravarNaTabela),
              if (_construindo) ...[
                _botao(Icons.add_link, 'Fonte de dados', _novaFonte),
                _botao(Icons.manage_search, 'Campo por SELECT', _novoCampo),
                _botao(Icons.list_alt, 'Fontes (${_fontes.length})', _verFontes),
                _botao(Icons.menu_open, 'Publicar no menu', _publicar),
              ],
              _separador(),
              _botao(Icons.upload_file, 'Importar Excel', _importar),
              _botao(Icons.download, 'Exportar Excel', _exportar),
              _botao(Icons.content_paste, 'Colar', _colar),
              if (!_construindo && widget.modeloId == null) ...[
                _separador(),
                FilledButton.icon(
                  onPressed: _ocupado ? null : _dadosDoSistema,
                  icon: const Icon(Icons.storage, size: 18),
                  label: const Text('Dados do sistema'),
                  style: FilledButton.styleFrom(
                      backgroundColor: GridColors.secondarySoft,
                      foregroundColor: GridColors.secondary,
                      minimumSize: const Size(44, 44)),
                ),
              ],
              if (_planilhaDoUsuario) ...[
                _botao(Icons.view_column_outlined, 'Tipo da coluna', _tipoDaColuna),
                if (_dono) _botao(Icons.group_add_outlined, 'Compartilhar', _compartilhar),
                if (_podeConsultar) _botao(Icons.smart_button, 'Botões', _gerirBotoes),
                if (_botoes.isNotEmpty) _separador(),
                for (final a in _botoes) _botao(Icons.bolt, a.label, () => _executarBotao(a)),
              ],
              _separador(),
              IconButton(
                tooltip: 'Excluir planilha',
                onPressed: _id == null || _ocupado || !_dono ? null : _excluir,
                color: GridColors.error,
                icon: const Icon(Icons.delete_outline),
              ),
            ]),
          ),
        ]),
      );

  Widget _situacao() {
    final (texto, icone, cor) = _alterada
        ? ('Alterações não salvas', Icons.edit_outlined, GridColors.primary)
        : !_dono
            ? (
                _podeEditar ? 'Compartilhada com você: pode editar' : 'Compartilhada com você: só consulta',
                Icons.group_outlined,
                _tintaSuave
              )
        : _id != null
            ? ('Salva', Icons.check_circle_outline, GridColors.success)
            : ('Ainda não salva', Icons.fiber_new_outlined, _tintaSuave);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icone, size: 18, color: cor),
      const SizedBox(width: 4),
      Text(texto, style: TextStyle(color: cor, fontSize: 12, fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _separador() => Container(
      width: 1, height: 28, margin: const EdgeInsets.symmetric(horizontal: 8), color: GridColors.divider);

  Widget _botao(IconData icone, String texto, VoidCallback aoTocar) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: OutlinedButton.icon(
          onPressed: _ocupado ? null : aoTocar,
          icon: Icon(icone, size: 18),
          label: Text(texto),
          style: OutlinedButton.styleFrom(
              foregroundColor: GridColors.primary,
              side: const BorderSide(color: GridColors.divider),
              minimumSize: const Size(44, 44)),
        ),
      );

  /// Cores da paleta de texto e de fundo (rotulo, hex).
  static const List<(String, String)> _paletaCores = [
    ('Preto', '#000000'),
    ('Vermelho', '#D32F2F'),
    ('Laranja', '#F57C00'),
    ('Amarelo', '#FBC02D'),
    ('Verde', '#388E3C'),
    ('Azul', '#1976D2'),
    ('Roxo', '#7B1FA2'),
    ('Cinza', '#9E9E9E'),
  ];

  Color _corHex(String hex) => Color(int.parse('FF${hex.substring(1)}', radix: 16));

  /// Fontes de texto oferecidas (valor gravado, rotulo). Vazio = fonte padrao do app.
  static const List<(String, String)> _fontesDeTexto = [
    ('', 'Padrão'),
    ('serifa', 'Serifa'),
    ('mono', 'Monoespaçada'),
  ];

  /// Texto da celula com fonte, tamanho, negrito/italico e sublinhado/tachado do estilo.
  TextStyle _estiloTexto(EstiloCelula e, {Color? cor}) => TextStyle(
        fontSize: (e.tamanho ?? EstiloCelula.tamanhoPadrao).toDouble(),
        fontFamily: switch (e.fonte) { 'serifa' => 'Georgia', 'mono' => 'Courier New', _ => null },
        fontFamilyFallback: switch (e.fonte) {
          'serifa' => const ['serif'],
          'mono' => const ['monospace'],
          _ => null,
        },
        color: cor,
        fontWeight: e.negrito ? FontWeight.w700 : null,
        fontStyle: e.italico ? FontStyle.italic : null,
        decoration: TextDecoration.combine([
          if (e.sublinhado) TextDecoration.underline,
          if (e.tachado) TextDecoration.lineThrough,
        ]),
      );

  void _mudarTamanho(int novo) => _aplicarEstilo((a) => a.copyWith(
      tamanho: novo == EstiloCelula.tamanhoPadrao
          ? null
          : novo.clamp(EstiloCelula.minTamanho, EstiloCelula.maxTamanho)));

  /// Linha cresce para caber a maior fonte dela (titulo grande na linha 1, como no Canva).
  Map<int, double> _alturasDasLinhas() {
    final alturas = <int, double>{};
    _estilos.forEach((ref, e) {
      final t = e.tamanho;
      final l = posicao(ref)?.$1;
      if (t == null || l == null) return;
      final h = t * 1.5 + 14;
      if (h > (alturas[l] ?? _alturaLinha)) alturas[l] = h;
    });
    return alturas;
  }

  /// Borda escolhida na celula; null = grade normal.
  Border? _bordaDoEstilo(EstiloCelula e) {
    final forte = BorderSide(color: _tinta, width: 1.4);
    const grade = BorderSide(color: GridColors.divider, width: 0.8);
    return switch (e.borda) {
      'todas' => Border.all(color: _tinta, width: 1.4),
      'inferior' => Border(right: grade, bottom: forte),
      'superior' => Border(top: forte, right: grade, bottom: grade),
      _ => null,
    };
  }

  /// Barra de formatacao no estilo de planilhas: desfazer/refazer, negrito/italico/sublinhado/tachado, fonte e
  /// tamanho, cores, alinhamento, formato de numero/data, casas decimais, bordas e mesclagem. Age na celula selecionada.
  Widget _barraFormatacao() {
    final e = _estilos[_selecionada] ?? const EstiloCelula();
    final podeAcao = _podeEditar && !_ocupado && !_bloqueada(_coluna);
    final casas = e.casas ?? (e.formato == 'percentual' ? 0 : 2);
    final tamanho = e.tamanho ?? EstiloCelula.tamanhoPadrao;

    Widget ic(IconData icone, String dica, VoidCallback? aoTocar, {bool ativo = false}) => IconButton(
          tooltip: dica,
          onPressed: aoTocar,
          icon: Icon(icone, size: 20),
          color: ativo ? GridColors.primary : _tintaSuave,
          style: IconButton.styleFrom(backgroundColor: ativo ? GridColors.primarySoft : null),
        );

    Widget seletorCor(String dica, IconData icone, String? atual, void Function(String? cor) aplicar) =>
        PopupMenuButton<String>(
          tooltip: dica,
          icon: Icon(icone, size: 20, color: atual != null ? _corHex(atual) : _tintaSuave),
          enabled: podeAcao,
          onSelected: (v) => aplicar(v.isEmpty ? null : v),
          itemBuilder: (_) => [
            const PopupMenuItem<String>(value: '', child: Text('Sem cor')),
            for (final c in _paletaCores)
              PopupMenuItem<String>(
                value: c.$2,
                child: Row(children: [
                  CircleAvatar(radius: 8, backgroundColor: _corHex(c.$2)),
                  const SizedBox(width: 8),
                  Text(c.$1),
                ]),
              ),
          ],
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: GridColors.divider))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          ic(Icons.undo, 'Desfazer', _pilhaDesfazer.isEmpty || _ocupado ? null : _desfazerAcao),
          ic(Icons.redo, 'Refazer', _pilhaRefazer.isEmpty || _ocupado ? null : _refazerAcao),
          _separador(),
          ic(Icons.format_bold, 'Negrito', podeAcao ? () => _aplicarEstilo((a) => a.copyWith(negrito: !a.negrito)) : null,
              ativo: e.negrito),
          ic(Icons.format_italic, 'Itálico',
              podeAcao ? () => _aplicarEstilo((a) => a.copyWith(italico: !a.italico)) : null,
              ativo: e.italico),
          ic(Icons.format_underlined, 'Sublinhado',
              podeAcao ? () => _aplicarEstilo((a) => a.copyWith(sublinhado: !a.sublinhado)) : null,
              ativo: e.sublinhado),
          ic(Icons.format_strikethrough, 'Tachado',
              podeAcao ? () => _aplicarEstilo((a) => a.copyWith(tachado: !a.tachado)) : null,
              ativo: e.tachado),
          _separador(),
          PopupMenuButton<String>(
            key: const Key('fonte-celula'),
            tooltip: 'Fonte',
            enabled: podeAcao,
            onSelected: (v) => _aplicarEstilo((a) => a.copyWith(fonte: v.isEmpty ? null : v)),
            itemBuilder: (_) => [
              for (final f in _fontesDeTexto)
                PopupMenuItem<String>(
                    value: f.$1,
                    child: Text(f.$2, style: _estiloTexto(EstiloCelula(fonte: f.$1.isEmpty ? null : f.$1)))),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_fontesDeTexto.firstWhere((f) => f.$1 == (e.fonte ?? '')).$2,
                    style: TextStyle(fontSize: 13, color: podeAcao ? _tinta : _tintaSuave)),
                Icon(Icons.arrow_drop_down, size: 18, color: _tintaSuave),
              ]),
            ),
          ),
          ic(Icons.remove, 'Diminuir fonte',
              podeAcao && tamanho > EstiloCelula.minTamanho ? () => _mudarTamanho(tamanho - 1) : null),
          Text('$tamanho', key: const Key('tamanho-celula'), style: TextStyle(fontSize: 13, color: _tinta)),
          ic(Icons.add, 'Aumentar fonte',
              podeAcao && tamanho < EstiloCelula.maxTamanho ? () => _mudarTamanho(tamanho + 1) : null),
          _separador(),
          seletorCor('Cor do texto', Icons.format_color_text, e.corTexto,
              (cor) => _aplicarEstilo((a) => a.copyWith(corTexto: cor))),
          seletorCor('Cor de fundo', Icons.format_color_fill, e.corFundo,
              (cor) => _aplicarEstilo((a) => a.copyWith(corFundo: cor))),
          _separador(),
          ic(Icons.format_align_left, 'Alinhar à esquerda',
              podeAcao ? () => _aplicarEstilo((a) => a.copyWith(alinhamento: 'esquerda')) : null,
              ativo: e.alinhamento == 'esquerda'),
          ic(Icons.format_align_center, 'Centralizar',
              podeAcao ? () => _aplicarEstilo((a) => a.copyWith(alinhamento: 'centro')) : null,
              ativo: e.alinhamento == 'centro'),
          ic(Icons.format_align_right, 'Alinhar à direita',
              podeAcao ? () => _aplicarEstilo((a) => a.copyWith(alinhamento: 'direita')) : null,
              ativo: e.alinhamento == 'direita'),
          _separador(),
          PopupMenuButton<String>(
            tooltip: 'Formato do número',
            icon: Icon(Icons.numbers, size: 20, color: e.formato != null ? GridColors.primary : _tintaSuave),
            enabled: podeAcao,
            onSelected: (v) => _aplicarEstilo((a) => a.copyWith(formato: v == 'texto' ? null : v)),
            itemBuilder: (_) => const [
              PopupMenuItem<String>(value: 'texto', child: Text('Texto (padrão)')),
              PopupMenuItem<String>(value: 'numero', child: Text('Número')),
              PopupMenuItem<String>(value: 'moeda', child: Text('Moeda (R\$)')),
              PopupMenuItem<String>(value: 'percentual', child: Text('Porcentagem')),
              PopupMenuItem<String>(value: 'data', child: Text('Data (30/05/2030)')),
              PopupMenuItem<String>(value: 'data_extenso', child: Text('Data por extenso (30 de mai. de 2030)')),
            ],
          ),
          ic(Icons.exposure_neg_1, 'Menos casas decimais',
              podeAcao && casas > 0 ? () => _aplicarEstilo((a) => a.copyWith(casas: casas - 1)) : null),
          ic(Icons.exposure_plus_1, 'Mais casas decimais',
              podeAcao && casas < EstiloCelula.maxCasas ? () => _aplicarEstilo((a) => a.copyWith(casas: casas + 1)) : null),
          _separador(),
          PopupMenuButton<String>(
            key: const Key('borda-celula'),
            tooltip: 'Bordas',
            icon: Icon(Icons.border_all, size: 20, color: e.borda != null ? GridColors.primary : _tintaSuave),
            enabled: podeAcao,
            onSelected: (v) => _aplicarEstilo((a) => a.copyWith(borda: v.isEmpty ? null : v)),
            itemBuilder: (_) => const [
              PopupMenuItem<String>(value: '', child: Text('Sem borda')),
              PopupMenuItem<String>(value: 'todas', child: Text('Contorno')),
              PopupMenuItem<String>(value: 'inferior', child: Text('Linha embaixo')),
              PopupMenuItem<String>(value: 'superior', child: Text('Linha em cima')),
            ],
          ),
          IconButton(
            key: const Key('ordenar-az'),
            tooltip: 'Ordenar A-Z (coluna selecionada)',
            icon: Icon(Icons.arrow_upward, size: 20, color: _tintaSuave),
            onPressed: _podeEditar && !_ocupado ? () => _ordenar(true) : null,
          ),
          IconButton(
            key: const Key('ordenar-za'),
            tooltip: 'Ordenar Z-A (coluna selecionada)',
            icon: Icon(Icons.arrow_downward, size: 20, color: _tintaSuave),
            onPressed: _podeEditar && !_ocupado ? () => _ordenar(false) : null,
          ),
          IconButton(
            key: const Key('filtrar-coluna'),
            tooltip: _filtros.isEmpty ? 'Filtrar' : 'Filtrar (${_filtros.length} ativo(s))',
            icon: Icon(_filtros.isEmpty ? Icons.filter_alt_outlined : Icons.filter_alt,
                size: 20, color: _filtros.isEmpty ? _tintaSuave : GridColors.primary),
            onPressed: _filtrar,
          ),
          IconButton(
            key: const Key('ocultar-coluna'),
            tooltip: 'Ocultar coluna',
            icon: Icon(Icons.visibility_off_outlined, size: 20, color: _tintaSuave),
            onPressed: podeAcao ? () => _ocultarColunas({for (var c = _faixa.$3; c <= _faixa.$4; c++) c}, true) : null,
          ),
          if (_colunas.values.any((c) => c.oculta))
            IconButton(
              key: const Key('mostrar-colunas'),
              tooltip: 'Mostrar colunas ocultas',
              icon: Icon(Icons.visibility_outlined, size: 20, color: _tintaSuave),
              onPressed: _podeEditar && !_ocupado
                  ? () => _ocultarColunas({
                        for (var c = 0; c < kPlanilhaMaxColunas; c++)
                          if (_oculta(c)) c
                      }, false)
                  : null,
            ),
          PopupMenuButton<int>(
            key: const Key('mesclar-celula'),
            tooltip: 'Mesclar células',
            icon: Icon(Icons.merge_type, size: 20, color: e.mesclar != null ? GridColors.primary : _tintaSuave),
            enabled: podeAcao,
            onSelected: (v) => _mesclar(v < 2 ? null : v),
            itemBuilder: (_) => [
              if (_faixa.$4 > _faixa.$3)
                PopupMenuItem<int>(
                    value: _faixa.$4 - _faixa.$3 + 1,
                    child: Text('Mesclar seleção (${_faixa.$4 - _faixa.$3 + 1} colunas)')),
              const PopupMenuItem<int>(value: 1, child: Text('Desfazer mesclagem')),
              for (var n = 2; n <= 10; n++)
                PopupMenuItem<int>(value: n, child: Text('Mesclar $n colunas a partir daqui')),
            ],
          ),
        ]),
      ),
    );
  }

  Widget _barraFormula() => Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: GridColors.divider))),
        child: Row(children: [
          Container(
            width: 64,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: GridColors.primarySoft, borderRadius: BorderRadius.circular(8)),
            child: Text(_selecionada, style: const TextStyle(color: GridColors.primary, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const Key('barra-formula'),
              controller: _barra,
              readOnly: _bloqueada(_coluna) || _idBloqueado(_linha, _coluna),
              style: TextStyle(color: _tinta),
              onChanged: (v) {
                _celula.text = v;
                _editar(v);
              },
              onSubmitted: (_) => _selecionar(_linha + 1, _coluna),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.functions, size: 18, color: GridColors.primary),
                  hintText: 'Valor ou fórmula, ex.: =SOMA(A1:A10)'),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Diminuir largura das colunas',
            onPressed: _larguraColuna > 60 ? () => _mudarLargura(-20) : null,
            color: GridColors.primary,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          IconButton(
            tooltip: 'Aumentar largura das colunas',
            onPressed: _larguraColuna < 320 ? () => _mudarLargura(20) : null,
            color: GridColors.primary,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ]),
      );

  Widget _grade(int linhas, int colunas) {
    const borda = BorderSide(color: GridColors.divider, width: 0.8);
    final alturas = _alturasDasLinhas();
    double altura(int l) => alturas[l] ?? _alturaLinha;
    // mesclagem: a celula ancora ocupa as colunas seguintes, que nao sao desenhadas
    final mescladas = <String>{};
    _estilos.forEach((ref, e) {
      final k = e.mesclar;
      final p = posicao(ref);
      if (k == null || p == null) return;
      for (var c = p.$2 + 1; c < p.$2 + k && c < colunas; c++) {
        mescladas.add(endereco(p.$1, c));
      }
    });
    double larguraMesclada(int l, int c) {
      final k = _estilos[endereco(l, c)]?.mesclar ?? 1;
      var total = 0.0;
      for (var i = c; i < c + k && i < colunas; i++) {
        total += _largura(i);
      }
      return total;
    }

    Widget caixa(double largura, Widget filho,
            {Color? fundo, Border? contorno, Alignment alinhamento = Alignment.centerLeft, double? alto}) =>
        Container(
          width: largura,
          height: alto ?? _alturaLinha,
          alignment: alinhamento,
          padding: largura <= _larguraOculta ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: fundo, border: contorno ?? const Border(right: borda, bottom: borda)),
          child: largura <= _larguraOculta ? null : filho,
        );
    // cabecalho de linha/coluna da celula selecionada fica destacado, como no Excel
    Widget titulo(double largura, String texto, bool ativo, {double? alto}) => caixa(
          largura,
          Text(texto,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: ativo ? GridColors.primary : _tintaSuave)),
          fundo: ativo ? GridColors.primarySoft : GridColors.surfaceMuted,
          alinhamento: Alignment.center,
          alto: alto,
        );
    Widget valor(String ref) {
      final texto = _calculo.exibir(ref);
      final erro = texto.startsWith('#') && (_celulas[ref] ?? '').startsWith('=');
      final pos = posicao(ref);
      // zebra: linhas pares (2, 4, ...) em tom um pouco mais escuro
      final zebra = (pos?.$1 ?? 0).isOdd ? GridColors.surfaceMuted : null;
      final e = _estilos[ref] ?? const EstiloCelula();
      final numero = lerNumero(texto);
      final mostrado = erro ? texto : exibirComEstilo(texto, e, numero);
      final alinhamento = switch (e.alinhamento) {
        'centro' => Alignment.center,
        'direita' => Alignment.centerRight,
        'esquerda' => Alignment.centerLeft,
        _ => numero != null ? Alignment.centerRight : Alignment.centerLeft,
      };
      return caixa(
        larguraMesclada(pos?.$1 ?? 0, pos?.$2 ?? 0),
        Text(mostrado,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _estiloTexto(e,
                cor: erro ? GridColors.error : (e.corTexto != null ? _corHex(e.corTexto!) : _tinta))),
        fundo: _naFaixa(pos?.$1 ?? -1, pos?.$2 ?? -1)
            ? GridColors.primarySoft
            : (e.corFundo != null ? _corHex(e.corFundo!) : zebra),
        contorno: _bordaDoPresente(ref) ?? _bordaDoEstilo(e),
        alinhamento: alinhamento,
        alto: altura(pos?.$1 ?? 0),
      );
    }

    // cabecalho de coluna: arrastar o nome reordena; a alca na borda direita aumenta/diminui so essa coluna
    Widget cabecalhoColuna(int c) => _oculta(c)
        ? Tooltip(
            message: 'Coluna ${nomeColuna(c)} oculta: toque para mostrar',
            child: GestureDetector(
              key: ValueKey('mostrar-${nomeColuna(c)}'),
              onTap: _podeEditar ? () => _ocultarColunas({c}, false) : null,
              child: titulo(_larguraOculta, '', false),
            ),
          )
        : DragTarget<int>(
          onWillAcceptWithDetails: (d) => d.data != c && _podeEditar,
          onAcceptWithDetails: (d) => _moverColuna(d.data, c),
          builder: (context, candidatos, _) => Stack(children: [
            Draggable<int>(
              key: ValueKey('mover-${nomeColuna(c)}'),
              data: c,
              feedback: Material(
                color: Colors.transparent,
                child: Container(
                  width: _largura(c),
                  height: _alturaLinha,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: GridColors.primarySoft, border: Border.all(color: GridColors.primary, width: 1.5)),
                  child: Text(nomeColuna(c),
                      style: const TextStyle(fontWeight: FontWeight.w700, color: GridColors.primary)),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.4, child: titulo(_largura(c), nomeColuna(c), c == _coluna)),
              child: GestureDetector(
                key: ValueKey('selecionar-coluna-${nomeColuna(c)}'),
                onTap: () => _selecionarFaixa(0, c, linhas - 1, c),
                child: Container(
                  decoration: candidatos.isNotEmpty
                      ? BoxDecoration(border: Border.all(color: GridColors.primary, width: 2))
                      : null,
                  child: titulo(_largura(c), nomeColuna(c), c == _coluna),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 10,
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeColumn,
                child: GestureDetector(
                  key: ValueKey('redimensionar-${nomeColuna(c)}'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) => _redimensionarColuna(c, d.delta.dx),
                ),
              ),
            ),
          ]),
        );

    // caixa de marcar so aparece em linha com dados (ou na selecionada), para nao encher a grade vazia
    final linhasComDados = <int>{for (final ref in _celulas.keys) posicao(ref)?.$1 ?? -1};

    // celula de coluna com tipo; null = celula comum
    Widget? tipada(int l, int c) {
      final tipo = _tipoDaCelula(l, c);
      if (tipo == null) return null;
      final ref = endereco(l, c);
      final selecionada = l == _linha && c == _coluna;
      final texto = _calculo.exibir(ref);
      final contorno = selecionada ? Border.all(color: GridColors.primary, width: 2) : null;
      if (tipo.tipo == 'check') {
        if (!selecionada && !linhasComDados.contains(l)) return null;
        return caixa(
          _largura(c),
          Checkbox(
              key: ValueKey('check-$ref'),
              value: marcado(texto),
              activeColor: GridColors.primary,
              onChanged: (v) => _definirCelula(l, c, textoDaCaixa(v == true))),
          contorno: contorno,
          alinhamento: Alignment.center,
          alto: altura(l),
        );
      }
      if ((tipo.tipo == 'lista' || tipo.tipo == 'pesquisa') && selecionada) {
        return InkWell(
          key: ValueKey('escolher-$ref'),
          onTap: () => _escolherValor(l, c, tipo),
          child: caixa(
            _largura(c),
            Row(children: [
              Expanded(
                  child: Text(texto,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: _tinta))),
              Icon(tipo.tipo == 'lista' ? Icons.arrow_drop_down : Icons.search,
                  size: 18, color: GridColors.primary),
            ]),
            contorno: contorno,
            alto: altura(l),
          ),
        );
      }
      // lista: cada opcao vira etiqueta colorida, como no Canva; a cor segue a ordem da opcao na coluna
      if (tipo.tipo == 'lista' && texto.trim().isNotEmpty) {
        final i = tipo.opcoes.indexOf(texto);
        final cor = _corHex(_paletaCores[1 + (i < 0 ? texto.hashCode.abs() : i) % (_paletaCores.length - 1)].$2);
        return GestureDetector(
          key: ValueKey(ref),
          behavior: HitTestBehavior.opaque,
          onTap: () => _tocarCelula(l, c),
          onLongPress: () => _tocarCelula(l, c, estender: true),
          child: caixa(
            _largura(c),
            Container(
              key: ValueKey('etiqueta-$ref'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: cor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
              child: Text(texto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cor, fontWeight: FontWeight.w600)),
            ),
            fundo: l.isOdd ? GridColors.surfaceMuted : null,
            alto: altura(l),
          ),
        );
      }
      return null;
    }

    final temSoma = _colunas.values.any((t) => t.tipo == 'soma');

    final larguraTotal = _larguraIndice + List.generate(colunas, _largura).fold<double>(0, (a, b) => a + b);

    // barras sempre visiveis: vertical e horizontal, com controladores proprios
    return Scrollbar(
      controller: _rolagemH,
      thumbVisibility: true,
      notificationPredicate: (n) => n.depth == 0,
      child: SingleChildScrollView(
        controller: _rolagemH,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: larguraTotal,
          child: Column(children: [
            Row(children: [
              titulo(_larguraIndice, '', false),
              for (var c = 0; c < colunas; c++) cabecalhoColuna(c),
            ]),
            Expanded(
              child: Scrollbar(
                controller: _rolagemV,
                thumbVisibility: true,
                child: ListView.builder(
                controller: _rolagemV,
                itemCount: linhas,
                itemBuilder: (_, l) => _linhaOculta(l)
                    ? const SizedBox.shrink()
                    : SizedBox(
                  height: altura(l),
                  child: Row(children: [
                  GestureDetector(
                    key: ValueKey('selecionar-linha-${l + 1}'),
                    onTap: () => _selecionarFaixa(l, 0, l, colunas - 1),
                    child: titulo(_larguraIndice, '${l + 1}', l == _linha, alto: altura(l)),
                  ),
                  for (var c = 0; c < colunas; c++)
                    if (mescladas.contains(endereco(l, c)))
                      const SizedBox.shrink()
                    else if (tipada(l, c) case final Widget especial)
                      especial
                    else if (l == _linha && c == _coluna)
                      caixa(
                        larguraMesclada(l, c),
                        TextField(
                          key: ValueKey('editor-${endereco(l, c)}'),
                          controller: _celula,
                          readOnly: _bloqueada(c) || _idBloqueado(l, c),
                          autofocus: true,
                          style: _estiloTexto(_estilos[endereco(l, c)] ?? const EstiloCelula(), cor: _tinta),
                          onChanged: (v) {
                            _barra.text = v;
                            _editar(v);
                          },
                          onSubmitted: (_) => _selecionar(l + 1, c),
                          decoration: InputDecoration(
                            hintText: _previa[endereco(l, c)],
                            hintStyle: TextStyle(fontSize: 13, color: _tinta),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isCollapsed: true,
                          ),
                        ),
                        contorno: Border.all(color: GridColors.primary, width: 2),
                        alto: altura(l),
                      )
                    else
                      GestureDetector(
                        key: ValueKey(endereco(l, c)),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _tocarCelula(l, c),
                        onLongPress: () => _tocarCelula(l, c, estender: true),
                        child: valor(endereco(l, c)),
                      ),
                ]),
                ),
              ),
              ),
            ),
            if (temSoma)
              Row(children: [
                titulo(_larguraIndice, 'Σ', false),
                for (var c = 0; c < colunas; c++)
                  caixa(
                    _largura(c),
                    Text(
                        _colunas[nomeColuna(c)]?.tipo == 'soma'
                            ? formatarNumero(somaDaColuna(_celulas, _calculo, c))
                            : '',
                        key: ValueKey('soma-${nomeColuna(c)}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _tinta)),
                    fundo: GridColors.surfaceMuted,
                    alinhamento: Alignment.centerRight,
                  ),
              ]),
          ]),
        ),
      ),
    );
  }
}

/// Parte avancada: escolhe a tabela (nomes e rotulos do Dicionario de Dados) e as colunas, ou escreve a consulta,
/// ve a previa e insere na planilha.
class DadosSistemaDialog extends StatefulWidget {
  final PlanilhaService servico;

  /// Informada pelo Construtor: a consulta vira fonte do modelo (permite mudar a celula e escolher somas).
  final String? celulaInicial;
  final FonteModelo? editando;
  /// SQL livre (campo SELECT) so quando a tela permite consulta SQL (MASTER). Sem isso: so tabela + colunas.
  final bool sqlLivre;
  const DadosSistemaDialog({super.key, required this.servico, this.celulaInicial, this.editando, this.sqlLivre = true});

  @override
  State<DadosSistemaDialog> createState() => _DadosSistemaDialogState();
}

class _DadosSistemaDialogState extends State<DadosSistemaDialog> {
  final _sql = TextEditingController();
  List<FontePlanilha> _fontes = const [];
  String? _tabela;
  Map<String, String> _campos = const {};
  final Set<String> _marcados = {};
  ConsultaPlanilha? _resultado;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    final antiga = widget.editando;
    if (antiga != null) {
      _sql.text = antiga.sql;
      _somas.addAll(antiga.somas);
    }
    _executar(() async {
      _fontes = await widget.servico.fontes();
      if (antiga != null) _resultado = await widget.servico.consultar(antiga.sql);
    });
  }

  late final _celula = TextEditingController(text: widget.celulaInicial ?? '');
  final Set<String> _somas = {};

  @override
  void dispose() {
    _sql.dispose();
    _celula.dispose();
    super.dispose();
  }

  String _rotulo(String coluna) => _campos[coluna] ?? widget.editando?.rotulos[coluna] ?? coluna;

  /// Colunas que fazem sentido somar: as com numero no resultado, mais as ja marcadas.
  List<String> _somaveis(ConsultaPlanilha r) => [
        for (var i = 0; i < r.colunas.length; i++)
          if (_somas.contains(r.colunas[i]) || r.linhas.any((l) => l[i] is num)) r.colunas[i]
      ];

  void _inserir(ConsultaPlanilha r) {
    final celula = _celula.text.trim().toUpperCase();
    if (widget.celulaInicial != null && posicao(celula) == null) {
      setState(() => _erro = 'Informe a célula inicial, por exemplo A1.');
      return;
    }
    final c = _comRotulos(r);
    Navigator.pop(
        context,
        ConsultaPlanilha(c.colunas, c.linhas, c.truncado,
            sql: c.sql,
            rotulos: c.rotulos,
            tipos: c.tipos,
            celula: widget.celulaInicial == null ? null : celula,
            somas: [for (final s in r.colunas) if (_somas.contains(s)) s]));
  }

  Future<void> _executar(Future<void> Function() tarefa) async {
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      await tarefa();
    } catch (e, s) {
      AppLogger.i.warn('DadosSistemaDialog: $e | $s');
      _erro = '$e';
    }
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _escolherTabela(String tabela) => _executar(() async {
        _campos = await widget.servico.campos(tabela);
        _tabela = tabela;
        _marcados
          ..clear()
          ..addAll(_campos.keys);
        _montarSql();
      });

  void _montarSql() {
    final colunas = _campos.keys.where(_marcados.contains);
    // a lista de fontes so tem tabelas com empresa_id, entao o filtro de empresa sempre vale
    _sql.text =
        colunas.isEmpty ? '' : 'SELECT ${colunas.join(', ')}\nFROM $_tabela\nWHERE empresa_id = :empresaId';
    _resultado = null;
  }

  /// Cabecalhos com o rotulo do dicionario quando a coluna veio da tabela escolhida.
  ConsultaPlanilha _comRotulos(ConsultaPlanilha r) {
    final tabela = _tabela;
    final daFonte = tabela == null ? const <String, TipoDaFonte>{} : widget.servico.tiposDe(tabela);
    final tipos = [for (final c in r.colunas) daFonte[c]];
    return ConsultaPlanilha(
        [for (final c in r.colunas) ehColunaDeTenant(c) ? c : _campos[c] ?? c],
        [
          for (final l in r.linhas) [for (var i = 0; i < l.length; i++) valorDaFonte(l[i], tipos[i])]
        ],
        r.truncado,
        sql: _sql.text,
        rotulos: Map.of(_campos),
        tipos: {
          for (var i = 0; i < tipos.length; i++)
            if (tipos[i] != null) i: tipos[i]!.coluna
        });
  }

  Future<void> _consultar() => _executar(() async {
        _resultado = null;
        if (widget.sqlLivre) {
          _resultado = await widget.servico.consultar(_sql.text);
          return;
        }
        // nao-master: so tabela + colunas escolhidas; o servidor monta o SELECT e confere a tela de acesso
        final tabela = _tabela;
        if (tabela == null) return;
        final colunas = [for (final c in _campos.keys) if (_marcados.contains(c)) c];
        _resultado = await widget.servico.consultarTabela(tabela, colunas);
      });

  @override
  Widget build(BuildContext context) {
    final r = _resultado;
    return AlertDialog(
      title: const Row(children: [
        Icon(Icons.storage, color: GridColors.primary),
        SizedBox(width: 8),
        Flexible(child: Text('Dados do sistema')),
      ]),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.celulaInicial != null) ...[
              TextField(
                key: const Key('fonte-celula'),
                controller: _celula,
                decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Célula inicial'),
              ),
              const SizedBox(height: 12),
            ],
            DropdownMenu<String>(
              expandedInsets: EdgeInsets.zero,
              enableFilter: true,
              requestFocusOnTap: true,
              menuHeight: 300,
              label: const Text('Tabela (Dicionário de Dados)'),
              leadingIcon: const Icon(Icons.table_view),
              dropdownMenuEntries: [
                for (final f in _fontes)
                  DropdownMenuEntry(
                      value: f.tabela, label: f.titulo == f.tabela ? f.tabela : '${f.titulo} (${f.tabela})')
              ],
              onSelected: (t) {
                if (t != null) _escolherTabela(t);
              },
            ),
            if (_campos.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Colunas', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 140),
                child: SingleChildScrollView(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in _campos.entries)
                      FilterChip(
                        label: Text(c.value),
                        tooltip: c.key,
                        selected: _marcados.contains(c.key),
                        onSelected: (v) => setState(() {
                          v ? _marcados.add(c.key) : _marcados.remove(c.key);
                          _montarSql();
                        }),
                      )
                  ]),
                ),
              ),
            ],
            const SizedBox(height: 12),
            // SQL livre so para o MASTER; quem nao e master usa so tabela + colunas
            if (widget.sqlLivre)
            TextField(
              key: const Key('sql'),
              controller: _sql,
              minLines: 5,
              maxLines: 12,
              style: const TextStyle(fontFamily: 'monospace'),
              onChanged: (_) => setState(() => _resultado = null),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Consulta SELECT (avançado)',
                helperText: 'Somente leitura. O filtro de empresa (e parceiro) do seu login é aplicado automaticamente.',
                helperMaxLines: 2,
              ),
            ),
            if (_ocupado) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
            if (_erro != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_erro!, style: const TextStyle(color: GridColors.error)),
              ),
            if (r != null) ...[
              const SizedBox(height: 8),
              Text('${r.linhas.length} linha(s)${r.truncado ? ' (limite atingido)' : ''}. Prévia:'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: [for (final c in r.colunas) DataColumn(label: Text(_rotulo(c)))],
                  rows: [
                    for (final l in r.linhas.take(5))
                      DataRow(cells: [for (final v in l) DataCell(Text('${v ?? ''}'))])
                  ],
                ),
              ),
              if (widget.celulaInicial != null && _somaveis(r).isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Somar no final', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final c in _somaveis(r))
                    FilterChip(
                      key: ValueKey('somar-$c'),
                      label: Text(_rotulo(c)),
                      selected: _somas.contains(c),
                      onSelected: (v) => setState(() => v ? _somas.add(c) : _somas.remove(c)),
                    )
                ]),
              ],
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
        OutlinedButton(onPressed: _ocupado ? null : _consultar, child: const Text('Consultar')),
        FilledButton(
          onPressed: r == null || _ocupado ? null : () => _inserir(r),
          child: Text(widget.editando == null ? 'Inserir na célula' : 'Salvar fonte'),
        ),
      ],
    );
  }
}
