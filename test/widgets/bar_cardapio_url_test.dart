import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/widgets/bar/bar_cardapio_view.dart';

void main() {
  test('QR do cardapio aponta para a pagina HTML publica, nao para o JSON', () {
    expect(barUrlCardapio('abc'), endsWith('/api/public/bar/cardapio/abc/pagina'));
  });
}
