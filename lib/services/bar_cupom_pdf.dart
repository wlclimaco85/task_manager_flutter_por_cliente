import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../utils/app_logger.dart';
import '../widgets/bar/bar_formato.dart';

/// Cupom de conferencia de conta (SEM valor fiscal) em bobina de 80 mm.
/// Imprime pelo dialogo do sistema (Windows/Web) ou pelo servico de impressao/compartilhamento (mobile).
class BarCupomPdf {
  /// Linhas do cupom em texto puro (testavel); o PDF desenha exatamente estas linhas.
  @visibleForTesting
  static List<String> linhas(Map<String, dynamic> dto) {
    final itens = (dto['itens'] as List? ?? []).whereType<Map>();
    final out = <String>[
      '${dto['cabecalho'] ?? 'CONFERENCIA DE CONTA - SEM VALOR FISCAL'}',
      '${dto['empresaNome'] ?? ''}',
      if ('${dto['empresaCnpj'] ?? ''}'.isNotEmpty) 'CNPJ ${dto['empresaCnpj']}',
      'Mesa ${dto['mesa'] ?? '-'}  Comanda ${dto['comandaId'] ?? ''}',
      '${dto['emitidoEm'] ?? ''}'.replaceFirst('T', ' ').split('.').first,
      '--------------------------------',
      for (final i in itens) ...[
        '${i['descricao'] ?? ''}',
        '  ${barNum(i['quantidade'])} x ${barMoeda(i['valorUnitario'])}  ${barMoeda(i['valorTotal'])}',
      ],
      '--------------------------------',
      'Subtotal ${barMoeda(dto['subtotal'])}',
      if (barNum(dto['taxaServicoValor']) > 0)
        'Servico (${barNum(dto['taxaServicoPercentual'])}%) ${barMoeda(dto['taxaServicoValor'])}',
      'TOTAL ${barMoeda(dto['total'])}',
      if (barNum(dto['pago']) > 0) 'Pago ${barMoeda(dto['pago'])}  Falta ${barMoeda(dto['restante'])}',
      '--------------------------------',
      'NAO E DOCUMENTO FISCAL',
      'O cupom fiscal sai apos o pagamento',
    ];
    return out.where((l) => l.trim().isNotEmpty).toList();
  }

  static Future<Uint8List> gerar(Map<String, dynamic> dto) async {
    final doc = pw.Document();
    final linhas = BarCupomPdf.linhas(dto);
    doc.addPage(pw.Page(
      pageFormat: const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity, marginAll: 4 * PdfPageFormat.mm),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        for (var i = 0; i < linhas.length; i++)
          pw.Text(linhas[i],
              style: pw.TextStyle(
                  font: pw.Font.courier(),
                  fontSize: 9,
                  fontWeight: i == 0 || linhas[i].startsWith('TOTAL') ? pw.FontWeight.bold : pw.FontWeight.normal)),
      ]),
    ));
    return doc.save();
  }

  /// Abre a impressao do cupom; devolve mensagem de erro (ou null se enviou ao dialogo de impressao).
  static Future<String?> imprimir(Map<String, dynamic> dto) async {
    try {
      final bytes = await gerar(dto);
      await Printing.layoutPdf(
          name: 'Conferencia_conta_${dto['comandaId'] ?? ''}.pdf',
          format: const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity),
          onLayout: (_) async => bytes);
      return null;
    } catch (e, st) {
      AppLogger.i.error('Bar: falha ao imprimir cupom de conferencia: $e', st);
      return 'Nao foi possivel imprimir a conferencia da conta. Tente novamente.';
    }
  }
}
