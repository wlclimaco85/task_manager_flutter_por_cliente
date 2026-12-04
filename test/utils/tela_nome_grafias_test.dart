import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/models/login_model.dart';
import 'package:task_manager_flutter/services/permission_service.dart';
import 'package:task_manager_flutter/utils/security_matrix.dart';

/// Permissão gravada com outra grafia da mesma tela (NfseSerie x nfse_serie) tem que valer.
void main() {
  final permissoes = [
    RolePermissaoItem(
        telaNome: 'NfseSerie', podeVer: true, podeInserir: false, podeEditar: false, podeDeletar: false),
    RolePermissaoItem(
        telaNome: 'EscrituracaoFiscal', podeVer: true, podeInserir: false, podeEditar: false, podeDeletar: false),
  ];

  test('menu lateral reconhece a grafia antiga', () {
    PermissionService().setPermissoes(permissoes);
    expect(PermissionService().canViewScreen('nfse_serie'), isTrue);
  });

  test('celular reconhece a grafia antiga e libera as ações', () {
    ModuloAccess.reset();
    final matriz = SecurityMatrix.of(LoginModel(
        token: 't', login: Login(id: 1, tipoLogin: LoginEnum.APP_ABRACO, roles: []), permissoes: permissoes));
    expect(matriz.canInsert(AppScreen.nfseSerie), isTrue);
    expect(matriz.allowedTelaIds({'escrituracaoFiscal'}), {'escrituracaoFiscal'});
  });
}
