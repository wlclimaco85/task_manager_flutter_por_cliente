import 'package:flutter/material.dart';

import '../../services/pecuaria_service.dart';
import '../pecuaria_screen.dart';
import '../pecuaria_telas.dart';
import 'confinamento_campos.dart';
import 'confinamento_modelo.dart';
import '../generic_grid_windows_screen.dart' show CustomAction;
import 'grade_sistema.dart';
import 'pecuaria_kit.dart';

/// Acoes comuns das telas de pecuaria: cadastro, confirmacao e avisos.
class CtxBase {
  final BuildContext context;
  final PecuariaService servico;
  final Future<void> Function() recarregar;

  /// chave do recurso -> caminho na API.
  final Map<String, String> recursos;
  final Map<String, List<Reg>> dados;
  const CtxBase(this.context, this.servico, this.recarregar, this.recursos, this.dados);

  List<Reg> lista(String chave) => dados[chave] ?? const [];
  Map<String, List<Reg>> get referencias => {
        for (final e in recursos.entries) e.value: lista(e.key),
      };

  void avisar(String? mensagem) {
    if (mensagem == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem)));
  }

  Future<void> formulario(String titulo, List<Campo> campos, Reg? atual,
      Future<String?> Function(Reg) enviar) async {
    final salvou = await showDialog<bool>(
      context: context,
      builder: (_) => FormularioPecuaria(
          titulo: titulo,
          campos: campos,
          atual: atual,
          referencias: referencias,
          servico: servico,
          enviar: enviar),
    );
    if (salvou == true) await recarregar();
  }

  /// Cadastro ou edicao no recurso (chave de [recursos]).
  Future<void> editar(String chave, String titulo, List<Campo> campos,
      [Reg? atual, Reg iniciais = const {}]) {
    final caminho = recursos[chave]!;
    final pk = id(atual?['id']);
    return formulario(
        titulo,
        campos,
        atual ?? iniciais,
        // Mantem os dados que o formulario nao mostra.
        (dados) => servico.salvar(caminho, pk, {...?atual, ...dados}));
  }

  Future<bool> confirmar(String pergunta) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          content: Text(pergunta),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Confirmar')),
          ],
        ),
      ) ??
      false;

  Future<void> excluir(String chave, Reg r) async {
    if (!await confirmar('Excluir este registro?')) return;
    avisar(await servico.excluir(recursos[chave]!, id(r['id'])!));
    await recarregar();
  }

  /// Lista de cadastro na grade e no popup padrao do sistema.
  Widget grade(String titulo, String chave, List<Campo> campos,
          {Map<String, dynamic> filtros = const {},
          Map<String, dynamic> iniciais = const {},
          Set<String> soNoFormulario = const {},
          Map<String, String Function(Reg)> extras = const {},
          Map<String, String Function(Reg)> rotulos = const {},
          Object? chaveDados,
          List<CustomAction<Reg>> Function()? acoes,
          void Function(Reg linha)? aoAbrir,
          bool somenteLeitura = false}) =>
      GradeSistema(
        titulo: titulo,
        caminho: recursos[chave]!,
        servico: servico,
        campos: campos,
        referencias: referencias,
        aoMudar: recarregar,
        filtros: filtros,
        iniciais: iniciais,
        soNoFormulario: soNoFormulario,
        extras: extras,
        rotulos: rotulos,
        chaveDados: chaveDados,
        acoes: acoes,
        aoAbrir: aoAbrir,
        somenteLeitura: somenteLeitura,
      );

  Widget novo(String rotulo, VoidCallback acao) => FilledButton.icon(
      onPressed: acao, icon: const Icon(Icons.add), label: Text(rotulo));

  /// Botoes de editar e excluir de uma linha.
  List<Widget> linha(String chave, String titulo, List<Campo> campos, Reg r) => [
        IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => editar(chave, titulo, campos, r)),
        IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => excluir(chave, r)),
      ];
}

/// O que toda tela do confinamento recebe: dados calculados e as acoes.
class Ctx extends CtxBase {
  final Confinamento c;
  final void Function(String tela, [int? loteId]) irPara;
  final int? loteSel;

  /// Lotes ativos apos os filtros.
  final List<Lote> lotes;
  Ctx(BuildContext context, this.c, PecuariaService servico,
      Future<void> Function() recarregar, this.irPara, this.lotes, this.loteSel)
      : super(context, servico, recarregar, recursosConfinamento, c.dados);

  String codigoDoLote(dynamic pk) => c.lote(pk)?.codigo ?? '-';

  Future<void> transferir(Lote l) => formulario(
      'Transferir lote de baia',
      camposTransferir,
      {'localId': l.reg['localId']},
      (d) => servico.salvar('rebanho/lotes', l.pk, {...l.reg, ...d}));
}

Widget selo(String texto) => Selo(texto,
    tom: texto.startsWith('Pronto') ||
            texto == 'Ocupada' ||
            texto == 'Vigente' ||
            texto == 'EXECUTADO' ||
            texto == 'Resolvida' ||
            texto == 'Encerrado'
        ? Tom.bom
        : texto == 'Superlotada' || texto == 'Em tratamento'
            ? Tom.ruim
            : texto == 'No limite' || texto == 'Manutenção' || texto == 'Aberta'
                ? Tom.atencao
                : Tom.neutro);
