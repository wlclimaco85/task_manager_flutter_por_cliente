import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/utils/planilha_estilo.dart';

void main() {
  group('exibirComEstilo', () {
    test('moeda com 2 casas e separador pt-BR', () {
      const e = EstiloCelula(formato: 'moeda', casas: 2);
      expect(exibirComEstilo('1234.5', e, 1234.5), 'R\$ 1.234,50');
    });

    test('porcentagem multiplica por 100', () {
      const e = EstiloCelula(formato: 'percentual', casas: 1);
      expect(exibirComEstilo('0.256', e, 0.256), '25,6%');
    });

    test('numero negativo sem casas', () {
      const e = EstiloCelula(formato: 'numero', casas: 0);
      expect(exibirComEstilo('-1500', e, -1500), '-1.500');
    });

    test('texto que nao e numero sai como esta', () {
      const e = EstiloCelula(formato: 'moeda');
      expect(exibirComEstilo('abc', e, null), 'abc');
    });

    test('formato texto nao altera o valor', () {
      const e = EstiloCelula(formato: 'texto');
      expect(exibirComEstilo('10', e, 10), '10');
    });
  });

  group('EstiloCelula', () {
    test('ida e volta pelo JSON preserva os campos', () {
      const e = EstiloCelula(negrito: true, corFundo: '#FBC02D', formato: 'moeda', casas: 2, alinhamento: 'direita');
      final volta = EstiloCelula.fromJson(e.toJson());
      expect(volta.negrito, isTrue);
      expect(volta.corFundo, '#FBC02D');
      expect(volta.formato, 'moeda');
      expect(volta.casas, 2);
      expect(volta.alinhamento, 'direita');
    });

    test('copyWith com null limpa o campo, sem tocar nos outros', () {
      const e = EstiloCelula(negrito: true, corFundo: '#FBC02D');
      final limpo = e.copyWith(corFundo: null);
      expect(limpo.corFundo, isNull);
      expect(limpo.negrito, isTrue);
    });

    test('estilo sem nada marcado e vazio', () {
      expect(const EstiloCelula().vazio, isTrue);
      expect(const EstiloCelula(negrito: true).vazio, isFalse);
    });
  });

  group('fonte, borda, mesclagem e data', () {
    test('ida e volta pelo JSON preserva os campos novos', () {
      const e = EstiloCelula(sublinhado: true, fonte: 'serifa', tamanho: 32, borda: 'inferior', mesclar: 7);
      final volta = EstiloCelula.fromJson(e.toJson());
      expect(volta.sublinhado, isTrue);
      expect(volta.fonte, 'serifa');
      expect(volta.tamanho, 32);
      expect(volta.borda, 'inferior');
      expect(volta.mesclar, 7);
      expect(volta.vazio, isFalse);
    });

    test('numero de serie do Excel vira data', () {
      expect(dataDoExcel(47609), '06/05/2030');
      expect(dataDoExcel(47609, extenso: true), '6 de mai. de 2030');
      expect(dataDoExcel(0), isNull);
    });

    test('formato data na celula; texto que nao e numero fica como esta', () {
      const e = EstiloCelula(formato: 'data_extenso');
      expect(exibirComEstilo('47633', e, 47633), '30 de mai. de 2030');
      expect(exibirComEstilo('abc', e, null), 'abc');
    });
  });
}
