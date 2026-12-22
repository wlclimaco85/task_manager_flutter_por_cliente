import 'package:task_manager_flutter/models/auth_utility.dart';
import 'package:task_manager_flutter/models/login_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/utils/menu_config.dart';
import 'package:task_manager_flutter/utils/role_permission_catalog.dart';
import 'package:task_manager_flutter/utils/security_matrix.dart';

/// Bar e Restaurante e modulo licenciavel proprio: so libera se contratado.
void main() {
  setUp(() => ModuloAccess.reset());

  test('com o modulo contratado a tela e o item de menu liberam', () {
    ModuloAccess.setContratadosParaTeste(['Bar e Restaurante']);
    expect(ModuloAccess.isMenuItemAllowed('bar_mesas'), isTrue);
    expect(ModuloAccess.isScreenAllowed(AppScreen.barMesas), isTrue);
  });

  test('outros modulos sem Bar e Restaurante nao liberam', () {
    ModuloAccess.setContratadosParaTeste(['Notas Fiscais', 'Financeiro']);
    expect(ModuloAccess.isMenuItemAllowed('bar_mesas'), isFalse);
    expect(ModuloAccess.isScreenAllowed(AppScreen.barMesas), isFalse);
  });

  test('catalogo de permissoes contem a tela bar_mesas', () {
    final telas =
        RolePermissionCatalog.groups().expand((g) => g.entries).toList();
    final mesas = telas.firstWhere((t) => t.menuItemId == 'bar_mesas');
    expect(mesas.label, 'Mesas');
    expect(mesas.telaNome, 'bar_mesas');
  });

  test('menu aponta para o indice 225 (DynamicGrid bar_mesa)', () {
    final item = MenuConfig.groups
        .expand((g) => g.items)
        .firstWhere((i) => i.id == 'bar_mesas');
    expect(item.screenIndex, 225);
  });

  test('comandas segue o mesmo modulo e esta no catalogo e no menu (indice 226)', () {
    ModuloAccess.setContratadosParaTeste(['Bar e Restaurante']);
    expect(ModuloAccess.isMenuItemAllowed('bar_comandas'), isTrue);
    expect(ModuloAccess.isScreenAllowed(AppScreen.barComandas), isTrue);
    ModuloAccess.setContratadosParaTeste(['Financeiro']);
    expect(ModuloAccess.isMenuItemAllowed('bar_comandas'), isFalse);
    final telas =
        RolePermissionCatalog.groups().expand((g) => g.entries).toList();
    final c = telas.firstWhere((t) => t.menuItemId == 'bar_comandas');
    expect(c.telaNome, 'bar_comandas');
    final item = MenuConfig.groups
        .expand((g) => g.items)
        .firstWhere((i) => i.id == 'bar_comandas');
    expect(item.screenIndex, 226);
  });

  test('sem nenhum modulo configurado o menu do Bar continua oculto (deny)', () {
    ModuloAccess.setContratadosParaTeste([]);
    expect(ModuloAccess.isMenuItemAllowed('bar_mesas'), isFalse);
    expect(ModuloAccess.isMenuItemAllowed('bar_comandas'), isFalse);
  });

  test('MASTER ve as telas do Bar mesmo sem o modulo contratado (menu e tela)', () {
    ModuloAccess.setContratadosParaTeste(['Financeiro']);
    AuthUtility.userInfo =
        LoginModel(token: 't', login: Login(id: 1, tipoLogin: LoginEnum.MASTER));
    addTearDown(() => AuthUtility.userInfo = null);
    expect(ModuloAccess.isMenuItemAllowed('bar_mesas'), isTrue);
    expect(ModuloAccess.isScreenAllowed(AppScreen.barMesas), isTrue);
    expect(ModuloAccess.isScreenAllowed(AppScreen.barComandas), isTrue);
  });
}
