import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/models/parceiro_acesso_model.dart';
import 'package:task_manager_flutter/widgets/login_empresas_acesso_detail.dart';

void main() {
  testWidgets('botao Liberar filiais chama o backend e recarrega a lista',
      (tester) async {
    int? loginLiberado;
    var cargas = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LoginEmpresasAcessoDetail(
            loginId: 7,
            loginTemParceiro: false,
            carregarAcessos: (loginId) async {
              cargas++;
              return [];
            },
            carregarEmpresas: (loginId) async => [],
            liberarFiliais: (loginId) async {
              loginLiberado = loginId;
              return 2;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login-empresa-acesso-liberar-filiais')));
    await tester.pumpAndSettle();

    expect(loginLiberado, 7);
    expect(cargas, 2);
    expect(find.text('2 empresa(s) de filiais liberada(s).'), findsOneWidget);
  });

  testWidgets('falha ao liberar filiais mostra erro', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LoginEmpresasAcessoDetail(
            loginId: 7,
            loginTemParceiro: false,
            carregarAcessos: (loginId) async => [],
            carregarEmpresas: (loginId) async => [],
            liberarFiliais: (loginId) async => null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login-empresa-acesso-liberar-filiais')));
    await tester.pumpAndSettle();

    expect(find.text('Nao foi possivel liberar as filiais deste login.'), findsOneWidget);
  });

  testWidgets('aba mostra matriz e filiais com acesso quando ha mais de um parceiro',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LoginEmpresasAcessoDetail(
            loginId: 7,
            loginTemParceiro: true,
            carregarAcessos: (loginId) async => [],
            carregarEmpresas: (loginId) async => [],
            carregarParceiros: (loginId) async => const [
              ParceiroAcesso(
                  parceiroId: 1, nome: 'MATRIZ TESTE', tipoEstabelecimento: 'MATRIZ', ativo: true),
              ParceiroAcesso(
                  parceiroId: 2, nome: 'FILIAL TESTE', tipoEstabelecimento: 'FILIAL'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Parceiros com acesso (matriz e filiais)'), findsOneWidget);
    expect(find.byKey(const Key('login-parceiro-acesso-1')), findsOneWidget);
    expect(find.byKey(const Key('login-parceiro-acesso-2')), findsOneWidget);
    expect(find.text('Filial'), findsOneWidget);
  });
}
