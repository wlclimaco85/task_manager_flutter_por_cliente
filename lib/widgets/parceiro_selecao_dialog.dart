import 'package:flutter/material.dart';

import '../models/parceiro_acesso_model.dart';
import '../services/login_empresa_acesso_service.dart';
import '../utils/app_logger.dart';
import '../utils/grid_colors.dart';

typedef ParceirosAcessoLoader = Future<List<ParceiroAcesso>> Function();
typedef ParceiroAtivoTrocador = Future<bool> Function(int parceiroId);

/// Abre a escolha do parceiro (matriz/filiais) que o usuario quer ver agora.
/// So aparece quando o login tem mais de um parceiro no grupo. Retorna true
/// quando o parceiro ativo foi trocado (quem chamou deve recarregar as telas).
Future<bool> mostrarSelecaoParceiro(
  BuildContext context, {
  bool obrigatorio = false,
  ParceirosAcessoLoader? carregar,
  ParceiroAtivoTrocador? trocar,
}) async {
  final lista = await (carregar?.call() ??
      LoginEmpresaAcessoService().listarMeusParceiros());
  if (lista.length < 2 || !context.mounted) return false;
  final trocou = await showDialog<bool>(
    context: context,
    barrierDismissible: !obrigatorio,
    builder: (_) => _ParceiroSelecaoDialog(
      parceiros: lista,
      obrigatorio: obrigatorio,
      trocar: trocar ??
          (id) => LoginEmpresaAcessoService().trocarParceiroAtivo(id),
    ),
  );
  return trocou ?? false;
}

class _ParceiroSelecaoDialog extends StatefulWidget {
  final List<ParceiroAcesso> parceiros;
  final bool obrigatorio;
  final ParceiroAtivoTrocador trocar;

  const _ParceiroSelecaoDialog({
    required this.parceiros,
    required this.obrigatorio,
    required this.trocar,
  });

  @override
  State<_ParceiroSelecaoDialog> createState() => _ParceiroSelecaoDialogState();
}

class _ParceiroSelecaoDialogState extends State<_ParceiroSelecaoDialog> {
  int? _processando;
  String? _erro;

  Future<void> _escolher(ParceiroAcesso parceiro) async {
    if (_processando != null) return;
    if (parceiro.ativo) {
      Navigator.pop(context, false);
      return;
    }
    setState(() {
      _processando = parceiro.parceiroId;
      _erro = null;
    });
    bool ok;
    try {
      ok = await widget.trocar(parceiro.parceiroId);
    } catch (e, st) {
      AppLogger.i.error('Falha ao trocar parceiro ${parceiro.parceiroId}: $e', st);
      ok = false;
    }
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _processando = null;
      _erro = 'Nao foi possivel trocar o parceiro.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Qual parceiro voce quer acessar?'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in widget.parceiros)
              ListTile(
                key: Key('parceiro-selecao-${p.parceiroId}'),
                leading: Icon(
                  p.ehFilial ? Icons.store_outlined : Icons.business,
                  color: p.ativo ? GridColors.primary : GridColors.textMuted,
                ),
                title: Text(p.nome, overflow: TextOverflow.ellipsis),
                subtitle: Text([
                  if ((p.tipoEstabelecimento ?? '').isNotEmpty)
                    p.ehFilial ? 'Filial' : 'Matriz',
                  if ((p.cpfCnpj ?? '').isNotEmpty) p.cpfCnpj!,
                ].join(' - ')),
                trailing: _processando == p.parceiroId
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : p.ativo
                        ? const Icon(Icons.check_circle, color: GridColors.primary)
                        : null,
                onTap: () => _escolher(p),
              ),
            if (_erro != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_erro!, style: const TextStyle(color: Colors.red)),
              ),
          ],
        ),
      ),
    );
  }
}
