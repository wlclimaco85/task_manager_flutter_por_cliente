/// Calculos das telas de leite. Cada dia conta um nivel de apontamento so
/// (tanque, senao grupo, senao individual), como no servidor.
library;

import 'confinamento_modelo.dart' show Reg, n, id, data, diasEntre;

const recursosLeite = {
  'animais': 'rebanho/animais',
  'lotes': 'rebanho/lotes',
  'producoes': 'leite/producoes',
  'destinacoes': 'leite/destinacoes',
  'lactacoes': 'leite/lactacoes',
  'laudos': 'leite/laudos',
  'sanidade': 'leite/sanidade',
  'custos': 'leite/custos',
  'rateios': 'leite/rateios',
  'faixas': 'leite/faixas',
  'politicas': 'leite/politicas',
  'movimentacoes': 'leite/movimentacoes-grupo',
};

const destinos = {
  'VENDA': 'Volume vendido',
  'BEZERRA': 'Leite para as bezerras',
  'DESCARTE': 'Leite descartado',
  'CONSUMO': 'Consumo interno',
  'OUTRA': 'Outras destinações',
};

class Vaca {
  final Reg animal, lactacao;
  final int del;
  final bool seca;
  const Vaca(this.animal, this.lactacao, this.del, this.seca);
  String get brinco => '${animal['brinco'] ?? '-'}';
}

class Leite {
  final Map<String, List<Reg>> dados;
  final DateTime hoje;

  /// `AAAA-MM`.
  final String competencia;

  /// Resposta de `leite/apuracao` da competencia.
  final Reg apuracao;
  final List<Reg> conciliacao, grupos;
  /// Apuracao de cada competencia recente, para o historico.
  final Map<String, Reg> historico;
  Leite(this.dados,
      {required this.competencia,
      this.historico = const {},
      this.apuracao = const {},
      this.conciliacao = const [],
      this.grupos = const [],
      DateTime? hoje})
      : hoje = hoje ?? DateTime.now();

  List<Reg> lista(String chave) => dados[chave] ?? const [];
  Reg get politica => lista('politicas').isEmpty ? const {} : lista('politicas').first;
  double get metaCcs => politica['metaCcs'] == null ? 400 : n(politica['metaCcs']);
  double get metaCbt => politica['metaCbt'] == null ? 100 : n(politica['metaCbt']);
  double get metaDescarte => politica['metaDescarte'] == null ? 1 : n(politica['metaDescarte']);
  double get precoLitro => n(politica['precoLitro']);

  bool _noMes(Reg r) => '${r['data']}'.startsWith(competencia);

  /// Litros por dia, um nivel de apontamento por dia.
  late final Map<String, double> porDia = () {
    final dias = <String, Map<String, double>>{};
    for (final p in lista('producoes')) {
      final nivel = '${p['modalidade'] ?? 'TANQUE'}';
      final d = dias.putIfAbsent('${p['data']}', () => {});
      d[nivel] = (d[nivel] ?? 0) + n(p['litros']);
    }
    return {
      for (final e in dias.entries)
        e.key: e.value['TANQUE'] ?? e.value['GRUPO'] ?? e.value['INDIVIDUAL'] ?? 0
    };
  }();

  double get producaoHoje =>
      porDia[hoje.toIso8601String().substring(0, 10)] ?? 0;
  List<MapEntry<String, double>> get diasDoMes =>
      porDia.entries.where((e) => e.key.startsWith(competencia)).toList()
        ..sort((a, b) => a.key.compareTo(b.key));
  double get producaoMes => diasDoMes.fold(0.0, (a, e) => a + e.value);

  double destinado(String destino) => lista('destinacoes')
      .where((d) => _noMes(d) && '${d['destino']}'.toUpperCase().startsWith(destino))
      .fold(0.0, (a, d) => a + n(d['litros']));
  double get destinadoTotal => lista('destinacoes')
      .where(_noMes)
      .fold(0.0, (a, d) => a + n(d['litros']));
  double get diferenca => producaoMes - destinadoTotal;

  /// Ultima lactacao de cada vaca.
  late final List<Vaca> vacas = () {
    final porAnimal = <int, Reg>{};
    for (final l in lista('lactacoes')) {
      final a = id(l['animalId']);
      if (a == null) continue;
      if (porAnimal[a] == null || '${l['parto']}'.compareTo('${porAnimal[a]!['parto']}') > 0) {
        porAnimal[a] = l;
      }
    }
    final animais = {for (final a in lista('animais')) id(a['id']): a};
    return [
      for (final e in porAnimal.entries)
        if (animais[e.key] != null && data(e.value['parto']) != null)
          () {
            final secagem = data(e.value['secagem']);
            final seca = secagem != null && !secagem.isAfter(hoje);
            return Vaca(animais[e.key]!, e.value,
                diasEntre(data(e.value['parto'])!, seca ? secagem : hoje), seca);
          }()
    ]..sort((a, b) => a.brinco.compareTo(b.brinco));
  }();

  List<Vaca> get lactantes => vacas.where((v) => !v.seca).toList();
  List<Vaca> get secas => vacas.where((v) => v.seca).toList();

  /// Secas com parto previsto perto: secagem ha mais de 30 dias.
  int get preParto => secas
      .where((v) => diasEntre(data(v.lactacao['secagem'])!, hoje) > 30)
      .length;

  /// Femeas sem lactacao (bezerras e novilhas).
  int get recria {
    final comLactacao = vacas.map((v) => id(v.animal['id'])).toSet();
    return lista('animais')
        .where((a) => a['sexo'] == 'F' && '${a['status'] ?? 'ATIVO'}' == 'ATIVO' && !comLactacao.contains(id(a['id'])))
        .length;
  }

  double get delMedio => lactantes.isEmpty
      ? 0
      : lactantes.fold(0, (a, v) => a + v.del) / lactantes.length;
  double get litrosVacaDia => lactantes.isEmpty || diasDoMes.isEmpty
      ? 0
      : producaoMes / diasDoMes.length / lactantes.length;

  /// Curva: media de litros por vaca e por dia em cada mes de lactacao.
  List<({int mes, double litros})> curva([int? animalId]) {
    final partos = <int, List<DateTime>>{};
    for (final l in lista('lactacoes')) {
      final a = id(l['animalId']), p = data(l['parto']);
      if (a != null && p != null) partos.putIfAbsent(a, () => []).add(p);
    }
    final porVacaDia = <String, (int, double)>{};
    for (final p in lista('producoes')) {
      final a = id(p['animalId']), d = data(p['data']);
      if (a == null || d == null || (animalId != null && a != animalId)) continue;
      final anteriores = (partos[a] ?? []).where((x) => !x.isAfter(d)).toList()..sort();
      if (anteriores.isEmpty) continue;
      final chave = '$a-${p['data']}';
      porVacaDia[chave] = (diasEntre(anteriores.last, d) ~/ 30 + 1, (porVacaDia[chave]?.$2 ?? 0) + n(p['litros']));
    }
    final meses = <int, List<double>>{};
    for (final v in porVacaDia.values) {
      meses.putIfAbsent(v.$1, () => []).add(v.$2);
    }
    return [
      for (final m in meses.keys.toList()..sort())
        (mes: m, litros: meses[m]!.fold(0.0, (a, x) => a + x) / meses[m]!.length)
    ];
  }

  // ------------------------------------------------------------------ qualidade
  List<Reg> get laudosDoTanque =>
      lista('laudos').where((l) => l['animalId'] == null).toList()
        ..sort((a, b) => '${a['data']}'.compareTo('${b['data']}'));

  /// Media dos laudos de tanque da competencia; nulo se nao houver.
  double? media(String campo) {
    final v = [
      for (final l in laudosDoTanque)
        if (_noMes(l) && l[campo] != null) n(l[campo])
    ];
    return v.isEmpty ? null : v.fold(0.0, (a, x) => a + x) / v.length;
  }

  /// Bonus ou desconto por litro das faixas em que a media do tanque cai.
  List<({Reg faixa, double valor})> get remuneracao => [
        for (final f in lista('faixas'))
          if (media('${f['indicador']}'.toLowerCase()) case final m?)
            if ((f['de'] == null || m >= n(f['de'])) && (f['ate'] == null || m <= n(f['ate'])))
              (faixa: f, valor: n(f['ajusteLitro']))
      ];
  double get ajusteQualidade => remuneracao.fold(0.0, (a, r) => a + r.valor);

  // ------------------------------------------------------------------ historico
  /// O mesmo rebanho visto em outra competencia.
  Leite noMes(String c) => Leite(dados, competencia: c, apuracao: historico[c] ?? const {}, historico: historico, hoje: hoje);

  /// Competencias com apuracao carregada, da mais antiga para a atual.
  List<Leite> get meses => [for (final c in historico.keys.toList()..sort()) noMes(c)];

  double get litrosVendidos => destinado('VENDA');
  double get precoLiquido => litrosVendidos > 0 ? receita / litrosVendidos : precoLitro;
  double pct(String destino) => producaoMes > 0 ? destinado(destino) * 100 / producaoMes : 0;

  // ------------------------------------------------------------------- ordenhas
  static int ordenha(Reg p) => switch ('${p['periodo'] ?? ''}'.toUpperCase()) {
        'TARDE' => 2,
        'NOITE' => 3,
        _ => 1,
      };

  List<Reg> nivel(String nivel) =>
      lista('producoes').where((p) => '${p['modalidade'] ?? 'TANQUE'}' == nivel).toList();

  /// Controle individual: uma linha por vaca e dia, com as tres ordenhas.
  List<({String dia, int animal, List<double> ordenhas, double total, List<Reg> registros})> get controles {
    final m = <String, List<Reg>>{};
    for (final p in nivel('INDIVIDUAL')) {
      if (id(p['animalId']) != null && _noMes(p)) m.putIfAbsent('${p['data']}|${id(p['animalId'])}', () => []).add(p);
    }
    return [
      for (final e in m.entries)
        (
          dia: e.key.split('|').first,
          animal: int.parse(e.key.split('|').last),
          ordenhas: [for (var o = 1; o <= 3; o++) e.value.where((p) => ordenha(p) == o).fold(0.0, (a, p) => a + n(p['litros']))],
          total: e.value.fold(0.0, (a, p) => a + n(p['litros'])),
          registros: e.value
        )
    ]..sort((a, b) => a.dia == b.dia ? a.animal.compareTo(b.animal) : b.dia.compareTo(a.dia));
  }

  Map<String, double> litrosPorDia(String modalidade) {
    final m = <String, double>{};
    for (final p in nivel(modalidade)) {
      if (_noMes(p)) m['${p['data']}'] = (m['${p['data']}'] ?? 0) + n(p['litros']);
    }
    return m;
  }

  /// Avisos do portal: controle incompleto, producao muito baixa e divergencia com o tanque (acima de 5%).
  List<({String titulo, String detalhe})> get validacoes {
    final avisos = <({String titulo, String detalhe})>[];
    final todos = controles;
    if (todos.isNotEmpty) {
      final dia = todos.first.dia;
      final medidas = todos.where((c) => c.dia == dia).map((c) => c.animal).toSet();
      final faltam = lactantes.where((v) => !medidas.contains(id(v.animal['id']))).length;
      if (faltam > 0) avisos.add((titulo: 'Controle incompleto', detalhe: '$faltam vaca(s) em lactação sem medição em $dia.'));
      for (final c in todos.where((c) => c.dia == dia)) {
        final suas = todos.where((x) => x.animal == c.animal).toList();
        final media = suas.fold(0.0, (a, x) => a + x.total) / suas.length;
        if (suas.length > 1 && c.total < media * 0.6) {
          avisos.add((titulo: 'Produção muito baixa', detalhe: 'Vaca ${brinco(c.animal)}: ${c.total.round()} L contra média de ${media.round()} L.'));
        }
      }
    }
    final tanque = litrosPorDia('TANQUE');
    for (final par in [('INDIVIDUAL', 'individual'), ('GRUPO', 'grupos')]) {
      for (final e in litrosPorDia(par.$1).entries) {
        final t = tanque[e.key];
        if (t != null && t > 0 && (e.value - t).abs() / t > 0.05) {
          avisos.add((titulo: 'Divergência entre ${par.$2} e tanque', detalhe: '${e.key}: ${e.value.round()} L contra ${t.round()} L no tanque.'));
        }
      }
    }
    return avisos;
  }

  String brinco(dynamic animalId) {
    for (final a in lista('animais')) {
      if (id(a['id']) == id(animalId)) return '${a['brinco']}';
    }
    return '-';
  }

  Reg? ultimoLaudoDaVaca(dynamic animalId) {
    final seus = lista('laudos').where((l) => id(l['animalId']) == id(animalId)).toList()
      ..sort((a, b) => '${a['data']}'.compareTo('${b['data']}'));
    return seus.isEmpty ? null : seus.last;
  }

  /// Destinacao de cada dia da competencia, por destino.
  Map<String, List<Reg>> get destinacaoPorDia {
    final m = <String, List<Reg>>{};
    for (final d in lista('destinacoes')) {
      if (_noMes(d)) m.putIfAbsent('${d['data']}', () => []).add(d);
    }
    return {for (final k in m.keys.toList()..sort((a, b) => b.compareTo(a))) k: m[k]!};
  }

  Map<String, double> get custoPorNatureza {
    final m = <String, double>{};
    void soma(String natureza, double v) {
      if (v != 0) m[natureza] = (m[natureza] ?? 0) + v;
    }

    soma('Alimentação', alimentacao);
    soma('Sanidade (ronda)', sanidadeDoMes);
    for (final c in custosDoMes) {
      if (!_alimentacao(c)) soma('${c['natureza'] ?? 'Outros'}', n(c['valor']) * percentualDoLeite('${c['natureza'] ?? ''}'));
    }
    return m;
  }

  // --------------------------------------------------------------------- custos
  List<Reg> get custosDoMes =>
      lista('custos').where((c) => '${c['competencia']}' == competencia).toList();

  double percentualDoLeite(String? natureza) {
    for (final r in lista('rateios')) {
      if ('${r['natureza']}'.toUpperCase() == (natureza ?? '').toUpperCase()) {
        return n(r['percentualLeite']) / 100;
      }
    }
    return 1;
  }

  bool _alimentacao(Reg c) => '${c['natureza']}'.toUpperCase().startsWith('ALIMENTA');

  double get alimentacao => n(apuracao['custoAlimentacao']);

  double get sanidadeDoMes => lista('sanidade').where(_noMes).fold(0.0, (a, s) => a + n(s['custo']));

  double _rateados(bool Function(Reg) filtro) => custosDoMes
      .where((c) => !_alimentacao(c) && filtro(c))
      .fold(0.0, (a, c) => a + n(c['valor']) * percentualDoLeite('${c['natureza'] ?? ''}'));

  static bool _naoDesembolso(Reg c) =>
      c['classe'] == 'Depreciação' || c['classe'] == 'Pró-labore';

  /// Custo operacional efetivo (desembolso) e total (com depreciacao e pro-labore).
  double get coe => alimentacao + sanidadeDoMes + _rateados((c) => !_naoDesembolso(c));
  double get cot => coe + _rateados(_naoDesembolso);
  double get litros => producaoMes;
  double porLitro(double valor) => litros > 0 ? valor / litros : 0;

  /// Receita das NF-e autorizadas; sem nota, estima pelo preco da politica.
  double get receita {
    final notas = n(apuracao['receita']);
    return notas > 0 ? notas : destinado('VENDA') * (precoLitro + ajusteQualidade);
  }

  bool get receitaEstimada => n(apuracao['receita']) <= 0;
  double get margemCot => receita - cot;
  double get iofc => receita - alimentacao;

  List<({String grau, String titulo, String detalhe, String tela})> get alertas => [
        if ((media('ccs') ?? 0) > metaCcs)
          (grau: 'alto', titulo: 'CCS acima da meta', detalhe: 'Média do tanque ${media('ccs')!.round()} mil/mL (meta ${metaCcs.round()}).', tela: 'laudos'),
        if ((media('cbt') ?? 0) > metaCbt)
          (grau: 'alto', titulo: 'CBT acima da meta', detalhe: 'Média do tanque ${media('cbt')!.round()} mil UFC/mL (meta ${metaCbt.round()}).', tela: 'laudos'),
        if (producaoMes > 0 && destinado('DESCARTE') * 100 / producaoMes > metaDescarte)
          (grau: 'medio', titulo: 'Descarte de leite acima de ${metaDescarte.toStringAsFixed(0)}%', detalhe: '${destinado('DESCARTE').round()} L descartados na competência.', tela: 'destinacao'),
        if (diferenca.abs() >= 1)
          (grau: 'medio', titulo: 'Diferença de conciliação de volume', detalhe: '${diferenca.round()} L entre produção e destinação.', tela: 'destinacao'),
      ];
}
