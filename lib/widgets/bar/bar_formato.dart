import 'package:intl/intl.dart';

final NumberFormat _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

/// Formata valor em reais (pt-BR). Aceita num ou texto numerico; nulo vira R$ 0,00.
String barMoeda(dynamic v) => _moeda.format(num.tryParse('${v ?? 0}') ?? 0);

num barNum(dynamic v) => num.tryParse('${v ?? 0}') ?? 0;

/// Valor a pagar da conta (total + gorjeta): fonte unica do cartao da mesa e do painel da comanda.
num barValorAPagar(Map? comanda) => barNum(comanda?['total']) + barNum(comanda?['gorjeta']);

/// Rotulo legivel da situacao de preparo (o KDS mostrava o enum cru PENDENTE/PREPARANDO).
String barPreparoRotulo(dynamic status) => switch (status) {
      'PENDENTE' => 'Na fila',
      'PREPARANDO' => 'Em preparo',
      'PRONTO' => 'Pronto',
      'ENTREGUE' => 'Entregue',
      _ => '${status ?? ''}',
    };
