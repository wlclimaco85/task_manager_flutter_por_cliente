/// Modelo de calculo do confinamento, com as formulas do prototipo. Nenhuma tela
/// calcula numero por conta propria.
///
/// GMD = (peso atual - peso de entrada) / dias; CA = kg de MS / kg ganho (por
/// lote); arroba = 15 kg de carcaca; custo por arroba = engorda / @ produzidas.
library;

typedef Reg = Map<String, dynamic>;

const escalaCocho = <int, (String, double, String)>{
  0: ('Cocho limpo, sem sobra', 8, 'Consumo total antes do próximo trato: pode haver restrição.'),
  1: ('Traços de sobra fina', 4, 'Referência para ganho máximo com segurança.'),
  2: ('Sobra fina de 2 a 5%', 0, 'Pequena camada uniforme. Manter a oferta.'),
  3: ('Sobra de 5 a 10%', -5, 'Sobra visível. Reduzir a oferta no próximo trato.'),
  4: ('Sobra acima de 10%', -12, 'Risco de perda: reduzir e investigar calor, água, acidose ou preparo.'),
};

double n(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int? id(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
DateTime? data(dynamic v) => v == null ? null : DateTime.tryParse('$v');
int diasEntre(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;

/// Recursos carregados pelas telas, na chave usada em [Confinamento].
const recursosConfinamento = {
  'locais': 'rebanho/locais',
  'lotes': 'rebanho/lotes',
  'animais': 'rebanho/animais',
  'categorias': 'rebanho/categorias',
  'movimentos': 'rebanho/movimentos',
  'dietas': 'confinamento/dietas',
  'itens': 'confinamento/dieta-itens',
  'ingredientes': 'confinamento/ingredientes',
  'protocolos': 'confinamento/protocolos',
  'tratos': 'confinamento/tratos',
  'leituras': 'confinamento/leituras',
  'ocorrencias': 'confinamento/ocorrencias',
  'sanidade': 'confinamento/sanidade',
  'pesagens': 'confinamento/pesagens',
  'embarques': 'confinamento/embarques',
  'custos': 'confinamento/custos',
  'premissas': 'confinamento/premissas',
};

class Premissas {
  final double precoArroba, custoFinanceiroAM, rcNelore, rcCruzado, quebra;
  const Premissas(
      {this.precoArroba = 318,
      this.custoFinanceiroAM = 0.95,
      this.rcNelore = 54,
      this.rcCruzado = 56,
      this.quebra = 1.5});
}

class Alerta {
  /// `alto`, `medio` ou `baixo`.
  final String grau;
  final String titulo, detalhe, acao, tela;
  const Alerta(this.grau, this.titulo, this.detalhe, this.acao, this.tela);
}

class Ocupacao {
  final Reg local;
  final int cap, qtd;
  final List<Lote> lotes;
  const Ocupacao(this.local, this.cap, this.qtd, this.lotes);
  int get pct => cap > 0 ? (qtd * 100 / cap).round() : 0;
  int get livre => cap - qtd;
  String get situacao {
    final status = '${local['status'] ?? 'Ativa'}';
    if (status.toUpperCase().startsWith('MANUT')) return 'Manutenção';
    if (qtd == 0) return 'Vazia';
    if (cap > 0 && qtd > cap) return 'Superlotada';
    if (cap > 0 && qtd >= cap * 0.95) return 'No limite';
    return 'Ocupada';
  }
}

/// Um lote com desempenho, consumo e custos calculados na data de referencia.
class Lote {
  final Reg reg;
  int qtd = 0, qtdEnt = 0, mortos = 0, dias = 0, pesagens = 0;
  DateTime? entrada;
  double pesoEnt = 0, pesoHoje = 0, gmd = 0, rc = 0, rcEntrada = 50;
  double msTotal = 0, ims = 0, imsPV = 0, ca = 0, custoAlimCabDia = 0;
  double aquisicao = 0, alimentar = 0, sanitario = 0, operacional = 0, financeiro = 0;
  double arrobasEnt = 0, arrobasHoje = 0, receitaProj = 0;
  DateTime? previsaoSaida;
  Reg? ultimaLeitura;
  Lote(this.reg);

  int get pk => id(reg['id']) ?? 0;
  String get codigo => '${reg['codigo'] ?? ''}';
  String get descricao => '${reg['descricao'] ?? ''}';
  String get status => '${reg['status'] ?? 'Em engorda'}';
  double get pesoAlvo => n(reg['pesoAlvo']);
  double get faltaKg => pesoAlvo > pesoHoje ? pesoAlvo - pesoHoje : 0;
  bool get prontoAbate => pesoAlvo > 0 && pesoHoje >= pesoAlvo * 0.96;
  double get ganhoLote => (pesoHoje - pesoEnt) * qtd;
  double get engorda => alimentar + sanitario + operacional + financeiro;
  double get total => aquisicao + engorda;
  double get arrobasProduzidas => (arrobasHoje - arrobasEnt) * qtd;
  double get custoCabDia => qtd > 0 && dias > 0 ? engorda / qtd / dias : 0;
  double get custoKgGanho => ganhoLote > 0 ? engorda / ganhoLote : 0;
  double get custoArroba =>
      arrobasProduzidas > 0 ? engorda / arrobasProduzidas : 0;
  double get margem => receitaProj - total;
}

class Confinamento {
  final Map<String, List<Reg>> dados;
  final DateTime hoje;
  late final Premissas premissas = _premissas();
  late final List<Lote> lotes = _lotes();

  Confinamento(this.dados, {DateTime? hoje}) : hoje = hoje ?? DateTime.now();

  List<Reg> lista(String chave) => dados[chave] ?? const [];
  Reg? porId(String chave, dynamic pk) {
    for (final r in lista(chave)) {
      if (id(r['id']) == id(pk)) return r;
    }
    return null;
  }

  Premissas _premissas() {
    if (lista('premissas').isEmpty) return const Premissas();
    final r = lista('premissas').first;
    double ou(String k, double padrao) => r[k] == null ? padrao : n(r[k]);
    return Premissas(
        precoArroba: ou('precoArroba', 318),
        custoFinanceiroAM: ou('custoFinanceiroAm', 0.95),
        rcNelore: ou('rcNelore', 54),
        rcCruzado: ou('rcCruzado', 56),
        quebra: ou('quebraTransporte', 1.5));
  }

  // ---------------------------------------------------------- estrutura fisica
  List<Reg> get currais => lista('locais')
      .where((l) => l['tipo'] == 'CURRAL')
      .toList();
  List<Reg> get baias => lista('locais').where((l) => l['tipo'] == 'BAIA').toList();

  /// Baias do curral; um curral sem baias e' ele mesmo o espaco ocupado.
  List<Reg> baiasDe(Reg curral) {
    final filhas = baias.where((b) => id(b['paiId']) == id(curral['id'])).toList();
    return filhas.isEmpty ? [curral] : filhas;
  }

  Ocupacao ocupacao(Reg local) {
    final ls = ativos.where((l) => id(l.reg['localId']) == id(local['id'])).toList();
    return Ocupacao(local, id(local['capacidade']) ?? 0,
        ls.fold(0, (a, l) => a + l.qtd), ls);
  }

  Ocupacao ocupacaoCurral(Reg curral) {
    final bs = baiasDe(curral).map(ocupacao).toList();
    final direto = bs.length == 1 && id(bs.first.local['id']) == id(curral['id'])
        ? <Ocupacao>[]
        : [ocupacao(curral)];
    final todas = [...bs, ...direto];
    final capBaias = bs.fold(0, (a, b) => a + b.cap);
    return Ocupacao(
        curral,
        capBaias > 0 ? capBaias : id(curral['capacidade']) ?? 0,
        todas.fold(0, (a, b) => a + b.qtd),
        [for (final b in todas) ...b.lotes]);
  }

  int get capacidadeTotal {
    final espacos = currais.isEmpty ? baias : [for (final c in currais) ...baiasDe(c)];
    return espacos
        .where((b) => ocupacao(b).situacao != 'Manutenção')
        .fold(0, (a, b) => a + (id(b['capacidade']) ?? 0));
  }

  // ------------------------------------------------------------------- dietas
  Reg? ingrediente(dynamic produtoId) {
    for (final i in lista('ingredientes')) {
      if (id(i['produtoId']) == id(produtoId)) return i;
    }
    return null;
  }

  List<Reg> itensDa(dynamic dietaId) =>
      lista('itens').where((i) => id(i['dietaId']) == id(dietaId)).toList();

  double _ms(dynamic produtoId) {
    final ms = n(ingrediente(produtoId)?['ms']);
    return ms > 0 ? ms / 100 : 1;
  }

  /// Matéria seca da dieta (0 a 1).
  double msDaDieta(dynamic dietaId) {
    var parte = 0.0, natural = 0.0;
    for (final i in itensDa(dietaId)) {
      parte += n(i['percentual']);
      natural += n(i['percentual']) / _ms(i['produtoId']);
    }
    if (natural > 0) return parte / natural;
    final informado = n(porId('dietas', dietaId)?['msPercentual']);
    return informado > 0 ? informado / 100 : 1;
  }

  /// Quebra o total de materia natural em kg por ingrediente.
  List<({int produtoId, double kg, double valor})> ingredientesDe(
      dynamic dietaId, double mn) {
    final itens = itensDa(dietaId);
    final natural = itens.fold(
        0.0, (a, i) => a + n(i['percentual']) / _ms(i['produtoId']));
    if (natural == 0) return const [];
    return [
      for (final i in itens)
        () {
          final kg = mn * (n(i['percentual']) / _ms(i['produtoId'])) / natural;
          final preco = n(ingrediente(i['produtoId'])?['precoKg']);
          return (produtoId: id(i['produtoId']) ?? 0, kg: kg, valor: kg * preco);
        }()
    ];
  }

  double precoMnDaDieta(dynamic dietaId) => ingredientesDe(dietaId, 1)
      .fold(0.0, (a, i) => a + i.valor);

  /// Fase do protocolo no dia de cocho do lote.
  ({int dia, String fase, int? dietaId, int? proximaEm}) faseDo(Lote l) {
    final dia = l.dias + 1;
    final codigo = '${l.reg['protocolo'] ?? ''}';
    final fases = lista('protocolos').where((p) => '${p['codigo']}' == codigo).toList()
      ..sort((a, b) => n(a['diaInicio']).compareTo(n(b['diaInicio'])));
    if (fases.isEmpty) {
      final dieta = porId('dietas', l.reg['dietaId']);
      return (dia: dia, fase: '${dieta?['fase'] ?? ''}', dietaId: id(l.reg['dietaId']), proximaEm: null);
    }
    final i = fases.indexWhere((f) => dia >= n(f['diaInicio']) && dia <= n(f['diaFim']));
    final f = fases[i < 0 ? fases.length - 1 : i];
    return (
      dia: dia,
      fase: '${f['fase'] ?? ''}',
      dietaId: id(f['dietaId']),
      proximaEm: i >= 0 && i + 1 < fases.length ? n(f['diaFim']).toInt() - dia + 1 : null
    );
  }

  // ------------------------------------------------------------------- lotes
  List<Lote> get ativos =>
      lotes.where((l) => l.qtd > 0 && l.status != 'Encerrado').toList();

  Lote? lote(dynamic pk) {
    for (final l in lotes) {
      if (l.pk == id(pk)) return l;
    }
    return null;
  }

  List<Reg> pesagensDe(int loteId) => lista('pesagens')
      .where((p) => id(p['loteId']) == loteId && p['animalId'] == null)
      .toList()
    ..sort((a, b) => '${a['data']}'.compareTo('${b['data']}'));

  List<Lote> _lotes() {
    final saida = [
      for (final r in lista('lotes'))
        if (r['tipo'] != 'LEITE') _medir(Lote(r), hoje)
    ]..sort((a, b) => a.codigo.compareTo(b.codigo));
    // Custo fixo do mes mais recente, rateado por cabeca-dia entre os lotes.
    final fixos = lista('custos').where((c) => c['loteId'] == null).toList();
    final meses = fixos.map((c) => '${c['competencia']}').toList()..sort();
    final doMes = meses.isEmpty
        ? 0.0
        : fixos.where((c) => c['competencia'] == meses.last).fold(0.0, (a, c) => a + n(c['valor']));
    final cabecas = saida.where((l) => l.qtd > 0).fold(0, (a, l) => a + l.qtd);
    final fixoCabDia = cabecas > 0 ? doMes / 30 / cabecas : 0.0;
    for (final l in saida) {
      l.operacional += fixoCabDia * l.qtd * l.dias;
    }
    return saida;
  }

  /// Desempenho e custo do lote ate [ate].
  Lote medidoEm(Lote l, DateTime ate) => _medir(Lote(l.reg), ate);

  Lote _medir(Lote l, DateTime ate) {
    final pk = l.pk;
    final movimentos = lista('movimentos').where((m) => id(m['loteId']) == pk).toList();
    final estornados = movimentos.map((m) => id(m['estornoDeId'])).nonNulls.toSet();
    final entradas = movimentos
        .where((m) =>
            n(m['quantidade']) > 0 &&
            m['estornoDeId'] == null &&
            !estornados.contains(id(m['id'])))
        .toList()
      ..sort((a, b) => '${a['data']}'.compareTo('${b['data']}'));
    l.qtd = movimentos.fold(0, (a, m) => a + n(m['quantidade']).toInt());
    final somaEntradas = entradas.fold(0, (a, m) => a + n(m['quantidade']).toInt());
    l.qtdEnt = id(l.reg['qtdEntrada']) ?? somaEntradas;
    l.mortos = -movimentos
        .where((m) => m['tipo'] == 'MORTE')
        .fold(0, (a, m) => a + n(m['quantidade']).toInt());
    l.entrada = data(l.reg['entrada']) ??
        (entradas.isEmpty ? null : data(entradas.first['data']));
    l.dias = l.entrada == null ? 0 : diasEntre(l.entrada!, ate).clamp(0, 100000);

    final pesos = pesagensDe(pk);
    final entradaPesada = pesos.where((p) => p['tipo'] == 'Entrada').toList();
    final pesoCompra = entradas.fold(0.0, (a, m) => a + n(m['pesoTotal']));
    l.pesoEnt = n(l.reg['pesoEntrada']) > 0
        ? n(l.reg['pesoEntrada'])
        : entradaPesada.isNotEmpty
            ? n(entradaPesada.first['pesoMedio'])
            : somaEntradas > 0 && pesoCompra > 0
                ? pesoCompra / somaEntradas
                : pesos.isNotEmpty
                    ? n(pesos.first['pesoMedio'])
                    : 0.0;
    final validas = pesos.where((p) {
      final d = data(p['data']);
      return d != null && !d.isAfter(ate);
    }).toList();
    l.pesagens = validas.length;
    l.pesoHoje = l.pesoEnt;
    if (validas.isNotEmpty && l.entrada != null) {
      final ultima = validas.last;
      final quando = data(ultima['data'])!;
      final dias = diasEntre(l.entrada!, quando);
      if (dias > 0) l.gmd = (n(ultima['pesoMedio']) - l.pesoEnt) / dias;
      // Ultima pesagem projetada pelo GMD ate a data de referencia.
      l.pesoHoje = n(ultima['pesoMedio']) + l.gmd * diasEntre(quando, ate).clamp(0, 100000);
    }
    if (l.gmd > 0 && l.pesoAlvo > 0) {
      l.previsaoSaida = ate.add(Duration(days: (l.faltaKg / l.gmd).ceil()));
    }

    l.rcEntrada = n(l.reg['rcEntrada']) > 0 ? n(l.reg['rcEntrada']) : 50;
    final cruzado = RegExp('angus|cruzad', caseSensitive: false).hasMatch('${l.reg['raca']}');
    final padrao = cruzado ? premissas.rcCruzado : premissas.rcNelore;
    l.rc = l.rcEntrada + (padrao - l.rcEntrada) * (l.dias / 100).clamp(0.0, 1.0);
    l.arrobasEnt = l.pesoEnt * l.rcEntrada / 100 / 15;
    l.arrobasHoje = l.pesoHoje * l.rc / 100 / 15;

    final tratos = lista('tratos').where((t) {
      final d = data(t['data']);
      return id(t['loteId']) == pk && t['status'] == 'EXECUTADO' && d != null && !d.isAfter(ate);
    }).toList();
    final diasTratados = tratos.map((t) => '${t['data']}').toSet().length;
    l.msTotal = tratos.fold(0.0, (a, t) => a + n(t['kgExecutado']) * msDaDieta(t['dietaId']));
    l.alimentar = tratos.fold(0.0, (a, t) => a + n(t['custo']));
    final cabDias = diasTratados * l.qtd;
    l.ims = cabDias > 0 ? l.msTotal / cabDias : 0;
    l.custoAlimCabDia = cabDias > 0 ? l.alimentar / cabDias : 0;
    final pesoMedio = (l.pesoEnt + l.pesoHoje) / 2;
    l.imsPV = pesoMedio > 0 ? l.ims / pesoMedio * 100 : 0;
    // Conversao por lote sobre o periodo com trato registrado.
    final ganhoPeriodo = l.gmd * l.qtd * diasTratados;
    l.ca = ganhoPeriodo > 0 ? l.msTotal / ganhoPeriodo : 0;

    l.sanitario = lista('sanidade')
        .where((s) => id(s['loteId']) == pk)
        .fold(0.0, (a, s) => a + n(s['custo']));
    l.operacional = lista('custos')
        .where((c) => id(c['loteId']) == pk)
        .fold(0.0, (a, c) => a + n(c['valor']));
    final compraLancada = entradas.fold(0.0, (a, m) => a + n(m['valor']));
    final double porCabeca = n(l.reg['arrobaCompra']) > 0
        ? l.arrobasEnt * n(l.reg['arrobaCompra'])
        : somaEntradas > 0
            ? compraLancada / somaEntradas
            : 0.0;
    l.aquisicao = porCabeca * l.qtd;
    l.financeiro = l.aquisicao * premissas.custoFinanceiroAM / 100 * (l.dias / 30);
    l.receitaProj = l.arrobasHoje * l.qtd * premissas.precoArroba;

    final leituras = lista('leituras').where((x) => id(x['loteId']) == pk).toList()
      ..sort((a, b) => '${b['data']}${b['hora']}'.compareTo('${a['data']}${a['hora']}'));
    l.ultimaLeitura = leituras.isEmpty ? null : leituras.first;
    return l;
  }

  // ----------------------------------------------------------------- sanidade
  /// Registros de sanidade com carencia ainda em curso.
  List<({Reg registro, DateTime liberacao})> get emCarencia => [
        for (final s in lista('sanidade'))
          if (n(s['carenciaDias']) > 0 && data(s['data']) != null)
            (registro: s, liberacao: data(s['data'])!.add(Duration(days: n(s['carenciaDias']).toInt())))
      ].where((e) => diasEntre(hoje, e.liberacao) > 0).toList();

  List<Reg> get emTratamento =>
      lista('sanidade').where((s) => s['status'] == 'Em tratamento').toList();

  // ------------------------------------------------------------------ alertas
  List<Alerta> alertas() {
    final saida = <Alerta>[];
    final ls = ativos;
    final semLeitura = ls.where((l) {
      final d = data(l.ultimaLeitura?['data']);
      return d == null || diasEntre(d, hoje) > 1;
    }).toList();
    if (semLeitura.isNotEmpty) {
      saida.add(Alerta(
          'medio',
          '${semLeitura.length} lotes sem leitura de cocho recente',
          '${semLeitura.map((l) => l.codigo).join(', ')}: sem leitura, o ajuste da oferta vira chute.',
          'Registrar a leitura de cocho',
          'manejo'));
    }
    for (final l in ls) {
      final leitura = l.ultimaLeitura;
      final escore = id(leitura?['escore']);
      if (escore != null && escore >= 3) {
        saida.add(Alerta(escore == 4 ? 'alto' : 'medio', 'Sobra alta no cocho: ${l.codigo}',
            'Escore $escore. ${escalaCocho[escore]?.$3 ?? ''}', 'Ajustar a oferta', 'manejo'));
      }
      if (escore == 0) {
        saida.add(Alerta('baixo', 'Cocho limpo antes do trato: ${l.codigo}',
            'O lote pode estar sob restrição de consumo.', 'Avaliar aumento da oferta', 'manejo'));
      }
      if (l.imsPV > 0 && l.imsPV < 1.7) {
        saida.add(Alerta('medio', 'Consumo abaixo do esperado: ${l.codigo}',
            'Matéria seca em ${l.imsPV.toStringAsFixed(2)}% do peso vivo (referência 2,0 a 2,6%).',
            'Revisar dieta, água e sanidade', 'lotes'));
      }
      if (l.dias > 25 && l.gmd > 0 && l.gmd < 1.1) {
        saida.add(Alerta('alto', 'Ganho abaixo do esperado: ${l.codigo}',
            'GMD de ${l.gmd.toStringAsFixed(3)} kg/dia em ${l.dias} dias.',
            'Analisar desempenho', 'desempenho'));
      }
    }
    final pendentes = lista('tratos').where((t) {
      final d = data(t['data']);
      return t['status'] != 'EXECUTADO' && d != null && diasEntre(d, hoje) == 0;
    }).toList();
    if (pendentes.isNotEmpty) {
      final kg = pendentes.fold(0.0, (a, t) => a + n(t['kgPrevisto']));
      saida.add(Alerta('medio', '${pendentes.length} tratos planejados ainda não executados',
          '${kg.round()} kg de matéria natural previstos para hoje.', 'Executar os tratos', 'manejo'));
    }
    for (final b in [...baias, ...currais]) {
      final o = ocupacao(b);
      if (o.situacao == 'Superlotada') {
        saida.add(Alerta('alto', 'Baia superlotada: ${b['codigo']}',
            '${o.qtd} cabeças para capacidade de ${o.cap}.', 'Transferir lote', 'currais'));
      } else if (o.situacao == 'No limite') {
        saida.add(Alerta('baixo', 'Baia no limite: ${b['codigo']}',
            '${o.qtd} de ${o.cap} cabeças (${o.pct}%).', 'Avaliar remanejamento', 'currais'));
      }
    }
    final prontos = ls.where((l) => l.prontoAbate).toList();
    if (prontos.isNotEmpty) {
      saida.add(Alerta(
          'baixo',
          '${prontos.length} lotes próximos do ponto de abate',
          prontos.map((l) => '${l.codigo} (${l.pesoHoje.round()} de ${l.pesoAlvo.round()} kg)').join(', '),
          'Planejar o embarque',
          'saida'));
    }
    if (emTratamento.isNotEmpty) {
      saida.add(Alerta('medio', '${emTratamento.length} animais em tratamento sanitário',
          emTratamento.map((s) => '${s['brinco'] ?? s['diagnostico'] ?? ''}').join(', '),
          'Acompanhar na ronda', 'sanidade'));
    }
    if (emCarencia.isNotEmpty) {
      saida.add(Alerta('alto', '${emCarencia.length} registros em carência de medicamento',
          'O embarque fica bloqueado até a liberação.', 'Conferir antes de embarcar', 'sanidade'));
    }
    const ordem = {'alto': 0, 'medio': 1, 'baixo': 2};
    saida.sort((a, b) => ordem[a.grau]!.compareTo(ordem[b.grau]!));
    return saida;
  }

  /// Serie para os graficos: um ponto por data de pesagem.
  List<({DateTime data, double peso, double gmd, double ims, double custo})> serie([Lote? so]) {
    final ls = so != null ? [so] : ativos;
    final datas = <String>{
      for (final l in ls)
        for (final p in pesagensDe(l.pk)) '${p['data']}'
    }.toList()
      ..sort();
    final saida = <({DateTime data, double peso, double gmd, double ims, double custo})>[];
    for (final texto in datas) {
      final d = data(texto);
      if (d == null) continue;
      var cab = 0;
      var peso = 0.0, gmd = 0.0, ims = 0.0, custo = 0.0;
      for (final l in ls) {
        if (l.entrada == null || l.entrada!.isAfter(d)) continue;
        final m = medidoEm(l, d);
        cab += l.qtd;
        peso += m.pesoHoje * l.qtd;
        gmd += m.gmd * l.qtd;
        ims += m.ims * l.qtd;
        custo += m.custoAlimCabDia * l.qtd;
      }
      if (cab > 0) {
        saida.add((data: d, peso: peso / cab, gmd: gmd / cab, ims: ims / cab, custo: custo / cab));
      }
    }
    return saida;
  }
}

/// Totais da unidade: razoes de totais, nao medias de razoes.
class Totais {
  final List<Lote> lotes;
  Totais(this.lotes);
  double _soma(double Function(Lote) f) => lotes.fold(0.0, (a, l) => a + f(l));
  int get cabecas => lotes.fold(0, (a, l) => a + l.qtd);
  int get entrados => lotes.fold(0, (a, l) => a + l.qtdEnt);
  int get mortos => lotes.fold(0, (a, l) => a + l.mortos);
  double _pond(double Function(Lote) f) =>
      cabecas > 0 ? _soma((l) => f(l) * l.qtd) / cabecas : 0;
  double get pesoMedio => _pond((l) => l.pesoHoje);
  double get pesoEntMedio => _pond((l) => l.pesoEnt);
  double get cabDias => _soma((l) => (l.qtd * l.dias).toDouble());
  double get ganho => _soma((l) => l.ganhoLote);
  double get gmd => cabDias > 0 ? ganho / cabDias : 0;
  double get ims => _pond((l) => l.ims);
  double get imsPV => _pond((l) => l.imsPV);
  double get ca => ganho > 0 ? _soma((l) => l.ca * l.ganhoLote) / ganho : 0;
  double get engorda => _soma((l) => l.engorda);
  double get custoAlimCabDia => _pond((l) => l.custoAlimCabDia);
  double get custoCabDia => cabDias > 0 ? engorda / cabDias : 0;
  double get custoKgGanho => ganho > 0 ? engorda / ganho : 0;
  double get arrobas => _soma((l) => l.arrobasProduzidas);
  double get custoArroba => arrobas > 0 ? engorda / arrobas : 0;
  double get diasMedios => _pond((l) => l.dias.toDouble());
  double get mortalidade => entrados > 0 ? mortos * 100 / entrados : 0;
  double get arrobasEstoque => _soma((l) => l.arrobasHoje * l.qtd);
  double get capital => _soma((l) => l.total);
  double get receita => _soma((l) => l.receitaProj);
}
