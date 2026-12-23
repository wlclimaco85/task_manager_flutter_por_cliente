import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/services/bar_ticket_pdf.dart';

void main() {
  test('ticket de preparo traz praca, mesa, itens e observacao, sem valores', () {
    final l = BarTicketPdf.linhas({
      'praca': 'Cozinha',
      'mesa': '12',
      'comandaId': 7,
      'emitidoEm': '2026-12-23T19:30:00.123',
      'itens': [
        {'nome': 'Picanha', 'quantidade': 2, 'observacao': 'ao ponto'},
        {'nome': 'Fritas', 'quantidade': 1},
      ],
    });
    expect(l.first, 'PREPARO - COZINHA');
    expect(l.any((x) => x.contains('Mesa 12')), isTrue);
    expect(l.any((x) => x.contains('2x Picanha')), isTrue);
    expect(l.any((x) => x.contains('OBS: ao ponto')), isTrue);
    expect(l.any((x) => x.contains('R\$')), isFalse);
  });
}
