import 'package:intl/intl.dart';

final NumberFormat _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

/// Formata valor em reais (pt-BR). Aceita num ou texto numerico; nulo vira R$ 0,00.
String barMoeda(dynamic v) => _moeda.format(num.tryParse('${v ?? 0}') ?? 0);

num barNum(dynamic v) => num.tryParse('${v ?? 0}') ?? 0;
