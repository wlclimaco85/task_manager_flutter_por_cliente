import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/utils/envio_em_lotes.dart';

void main() {
  test('respeita o limite de bytes e mantém a ordem', () {
    final lotes = dividirEmLotes<int>([4, 4, 4, 10, 1], (t) => t, maxBytes: 10);
    expect(lotes, [
      [4, 4],
      [4],
      [10],
      [1],
    ]);
  });

  test('respeita o limite de arquivos', () {
    final lotes = dividirEmLotes<int>(List.filled(95, 1), (t) => t);
    expect(lotes.map((l) => l.length), [40, 40, 15]);
    expect(dividirEmLotes<int>([], (t) => t), isEmpty);
  });

  test('nome igual ao que o servidor grava', () {
    expect(nomeNoServidor('Nota fiscal (março).xml'), 'Nota_fiscal__mar_o_.xml');
    expect(nomeNoServidor('35261-ok_1.XML'), '35261-ok_1.XML');
  });
}
