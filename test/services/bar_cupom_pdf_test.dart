import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/bar_cupom_pdf.dart';

Map<String, dynamic> _dto({num pago = 0}) => {
      'cabecalho': 'CONFERENCIA DE CONTA - SEM VALOR FISCAL',
      'empresaNome': 'Bar do Ze',
      'empresaCnpj': '12345678000190',
      'mesa': '12',
      'comandaId': 7,
      'emitidoEm': '2026-12-21T17:30:00.123',
      'itens': [
        {'descricao': 'Chopp 300ml', 'quantidade': 2, 'valorUnitario': 10.0, 'valorTotal': 20.0},
      ],
      'subtotal': 20.0,
      'taxaServicoPercentual': 10,
      'taxaServicoValor': 2.0,
      'total': 22.0,
      'pago': pago,
      'restante': 22.0 - pago,
    };

void main() {
  test('cupom traz cabecalho sem valor fiscal, itens, taxa, total e aviso de nao fiscal', () {
    final l = BarCupomPdf.linhas(_dto());
    expect(l.first, 'CONFERENCIA DE CONTA - SEM VALOR FISCAL');
    expect(l.any((x) => x.contains('Chopp 300ml')), isTrue);
    expect(l.any((x) => x.startsWith('Servico (10%)')), isTrue);
    expect(l.any((x) => x.startsWith('TOTAL') && x.contains('22,00')), isTrue);
    expect(l.contains('NAO E DOCUMENTO FISCAL'), isTrue);
    expect(l.any((x) => x.startsWith('Pago')), isFalse);
  });

  test('sem taxa nao imprime linha de servico; com pagamento parcial mostra pago e falta', () {
    final sem = _dto()..['taxaServicoValor'] = 0;
    expect(BarCupomPdf.linhas(sem).any((x) => x.startsWith('Servico')), isFalse);
    final parcial = BarCupomPdf.linhas(_dto(pago: 5));
    expect(parcial.any((x) => x.startsWith('Pago') && x.contains('Falta')), isTrue);
  });

  test('gera PDF valido (assinatura %PDF)', () async {
    final bytes = await BarCupomPdf.gerar(_dto());
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
