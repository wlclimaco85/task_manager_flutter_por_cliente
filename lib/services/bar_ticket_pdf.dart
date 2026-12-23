import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../utils/app_logger.dart';
import '../widgets/bar/bar_formato.dart';

/// Ticket de preparo por praca (sem valores) em bobina de 80 mm; mesmo mecanismo do cupom de conferencia.
class BarTicketPdf {
  /// Linhas do ticket em texto puro (testavel); o PDF desenha exatamente estas linhas.
  @visibleForTesting
  static List<String> linhas(Map<String, dynamic> dto) {
    final itens = (dto['itens'] as List? ?? []).whereType<Map>();
    return [
      'PREPARO - ${dto['praca'] ?? ''}'.toUpperCase(),
      'Mesa ${dto['mesa'] ?? '-'}  Comanda ${dto['comandaId'] ?? ''}',
      '${dto['emitidoEm'] ?? ''}'.replaceFirst('T', ' ').split('.').first,
      '--------------------------------',
      for (final i in itens) ...[
        '${barNum(i['quantidade'])}x ${i['nome'] ?? ''}',
        if ('${i['observacao'] ?? ''}'.trim().isNotEmpty) '  OBS: ${i['observacao']}',
      ],
      '--------------------------------',
    ].where((l) => l.trim().isNotEmpty).toList();
  }

  static Future<Uint8List> gerar(Map<String, dynamic> dto) async {
    final doc = pw.Document();
    final linhas = BarTicketPdf.linhas(dto);
    doc.addPage(pw.Page(
      pageFormat: const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity, marginAll: 4 * PdfPageFormat.mm),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        for (var i = 0; i < linhas.length; i++)
          pw.Text(linhas[i],
              style: pw.TextStyle(
                  font: pw.Font.courier(),
                  fontSize: i == 0 ? 11 : 10,
                  fontWeight: i <= 1 ? pw.FontWeight.bold : pw.FontWeight.normal)),
      ]),
    ));
    return doc.save();
  }

  /// Abre a impressao; devolve mensagem de erro (ou null se enviou ao dialogo de impressao).
  static Future<String?> imprimir(Map<String, dynamic> dto) async {
    try {
      final bytes = await gerar(dto);
      await Printing.layoutPdf(
          name: 'Preparo_${dto['praca'] ?? 'praca'}_${dto['comandaId'] ?? ''}.pdf',
          format: const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity),
          onLayout: (_) async => bytes);
      return null;
    } catch (e, st) {
      AppLogger.i.error('Bar: falha ao imprimir ticket de preparo: $e', st);
      return 'Nao foi possivel imprimir o ticket de preparo. Tente novamente.';
    }
  }
}
