import 'package:flutter/material.dart';

import '../../services/pecuaria_service.dart';
import '../pecuaria_screen.dart';
import '../pecuaria_telas.dart';
import 'confinamento_modelo.dart';
import 'pecuaria_kit.dart';

/// O que toda tela do confinamento recebe: dados calculados e as acoes.
class Ctx {
  final BuildContext context;
  final Confinamento c;
  final PecuariaService servico;
  final Future<void> Function() recarregar;
  final void Function(String tela, [int? loteId]) irPara;
  final int? loteSel;

  /// Lotes ativos apos os filtros.
  final List<Lote> lotes;
  const Ctx(this.context, this.c, this.servico, this.recarregar, this.irPara,
      this.lotes, this.loteSel);

  Map<String, List<Reg>> get referencias => {
        for (final e in recursosConfinamento.entries) e.value: c.lista(e.key),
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

  /// Cadastro ou edicao no recurso (chave de [recursosConfinamento]).
  Future<void> editar(String chave, String titulo, List<Campo> campos,
      [Reg? atual, Reg iniciais = const {}]) {
    final caminho = recursosConfinamento[chave]!;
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
    avisar(await servico.excluir(recursosConfinamento[chave]!, id(r['id'])!));
    await recarregar();
  }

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

  String codigoDoLote(dynamic pk) => c.lote(pk)?.codigo ?? '-';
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
