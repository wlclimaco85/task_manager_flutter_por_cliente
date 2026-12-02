import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/models/telas_model.dart';
import 'package:task_manager_flutter/utils/campo_tela_tenant.dart';

void main() {
  test('flag terminada em _email nao vira campo de e-mail', () {
    expect(nomeIndicaEmail(TelaFieldType.boolean, 'notifica_ged_email'), isFalse);
  });

  test('campos de e-mail continuam sendo e-mail', () {
    expect(nomeIndicaEmail(TelaFieldType.text, 'email'), isTrue);
    expect(nomeIndicaEmail(TelaFieldType.email, 'contato_email'), isTrue);
  });
}
