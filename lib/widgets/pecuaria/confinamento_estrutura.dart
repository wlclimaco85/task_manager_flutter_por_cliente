/// Telas 1 a 3: painel, currais e baias, lotes.
library;

import 'package:flutter/material.dart';

import 'confinamento_base.dart';
import 'confinamento_campos.dart';
import 'confinamento_modelo.dart';
import 'pecuaria_kit.dart';

// ---------------------------------------------------------------- 1. painel
List<Widget> telaPainel(Ctx x) {
  final t = Totais(x.lotes);
  final capacidade = x.c.capacidadeTotal;
  final ocupacao = capacidade > 0 ? (t.cabecas * 100 / capacidade).round() : 0;
  final alertas = x.c.alertas();
  final serie = x.c.serie();
  final datas = [for (final p in serie) dataBr(p.data)];
  return [
    Faixa([
      Indicador('Animais confinados', nf(t.cabecas, 0), destaque: true, sub: '${x.lotes.length} lotes ativos'),
      Indicador('Ocupação da unidade', '', pct: ocupacao, sub: '${t.cabecas} de $capacidade cabeças'),
      Indicador('Peso médio', '${nf(t.pesoMedio, 1)} kg', sub: 'entrada média ${nf(t.pesoEntMedio, 1)} kg'),
      Indicador('GMD médio', '${nf(t.gmd, 3)} kg/dia', sub: 'ganho ÷ cabeças-dia', tom: t.gmd >= 1.3 ? Tom.bom : t.gmd < 1.1 ? Tom.ruim : Tom.neutro),
      Indicador('Consumo de matéria seca', '${nf(t.ims)} kg/cab/dia', sub: '${nf(t.imsPV)}% do peso vivo'),
      Indicador('Conversão alimentar', '${nf(t.ca)} : 1', sub: 'kg de MS por kg ganho', tom: t.ca > 8 ? Tom.ruim : Tom.neutro),
    ]),
    const SizedBox(height: 8),
    Faixa([
      Indicador('Custo alimentar', moeda(t.custoAlimCabDia), destaque: true, sub: 'por cabeça, por dia com trato'),
      Indicador('Custo total de engorda', moeda(t.custoCabDia), sub: 'por cabeça, por dia confinado'),
      Indicador('Custo por kg ganho', moeda(t.custoKgGanho), sub: 'engorda ÷ kg de ganho'),
      Indicador('Custo por arroba produzida', moeda(t.custoArroba), destaque: true,
          sub: 'boi gordo a ${moeda(x.c.premissas.precoArroba)}/@',
          tom: t.custoArroba > x.c.premissas.precoArroba ? Tom.ruim : Tom.bom),
      Indicador('Dias médios de cocho', '${nf(t.diasMedios, 0)} dias', sub: 'da entrada até hoje'),
      Indicador('Mortalidade', '${nf(t.mortalidade)}%', sub: '${t.mortos} de ${t.entrados} animais', tom: t.mortalidade > 1.5 ? Tom.ruim : Tom.bom),
    ]),
    const SizedBox(height: 8),
    Lado([
      Cartao('Evolução do peso médio e do ganho diário',
          sub: 'Peso médio do confinamento e GMD a cada data de pesagem.',
          child: GraficoLinhas(rotulos: datas, series: [
            Serie('Peso médio (kg)', [for (final p in serie) p.peso]),
            Serie('GMD (kg/dia)', [for (final p in serie) p.gmd], fator: 300),
          ])),
      Cartao('Consumo de matéria seca e custo alimentar',
          sub: 'Ingestão por cabeça/dia e o que ela custa.',
          child: GraficoLinhas(rotulos: datas, series: [
            Serie('Consumo de MS (kg/cab/dia)', [for (final p in serie) p.ims]),
            Serie('Custo alimentar (R\$/cab/dia)', [for (final p in serie) p.custo]),
          ])),
    ]),
    Cartao('Ocupação por curral',
        sub: 'Cabeças alojadas sobre a capacidade de cada curral.',
        child: Column(children: [
          if (x.c.currais.isEmpty) const Text('Nenhum curral cadastrado.'),
          for (final curral in x.c.currais)
            () {
              final o = x.c.ocupacaoCurral(curral);
              return InkWell(
                onTap: () => x.irPara('currais'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${curral['codigo']} — ${curral['descricao']} · ${o.qtd}/${o.cap}'),
                    Barra(o.pct),
                  ]),
                ),
              );
            }(),
        ])),
    Secao('Alertas Operacionais', total: alertas.length),
    if (alertas.isEmpty)
      const Text('Nenhum alerta: cocho lido, tratos em dia, consumo e lotação dentro do esperado.'),
    for (final a in alertas)
      Card(
        child: ListTile(
          leading: Icon(a.grau == 'alto' ? Icons.warning_amber : Icons.info_outline,
              color: corDoTom(x.context, a.grau == 'alto' ? Tom.ruim : a.grau == 'medio' ? Tom.atencao : Tom.neutro)),
          title: Text(a.titulo),
          subtitle: Text('${a.detalhe}\n${a.acao}'),
          trailing: TextButton(onPressed: () => x.irPara(a.tela), child: const Text('Abrir rotina')),
        ),
      ),
    Secao('Lotes Ativos', total: x.lotes.length),
    Grade<Lote>(linhas: x.lotes, aoAbrir: (l) => x.irPara('lotes', l.pk), colunas: [
      Coluna.texto('Lote', (l) => l.codigo),
      Coluna.texto('Descrição', (l) => l.descricao),
      Coluna.texto('Baia', (l) => '${x.c.porId('locais', l.reg['localId'])?['codigo'] ?? '-'}'),
      Coluna('Fase', (l) => selo(l.status)),
      Coluna.texto('Cabeças', (l) => '${l.qtd}', numero: true),
      Coluna.texto('Dias', (l) => '${l.dias}', numero: true),
      Coluna.texto('Peso médio', (l) => nf(l.pesoHoje, 1), numero: true),
      Coluna.texto('GMD', (l) => nf(l.gmd, 3), numero: true),
      Coluna.texto('MS kg/dia', (l) => nf(l.ims), numero: true),
      Coluna.texto('CA', (l) => nf(l.ca), numero: true),
      Coluna.texto('R\$/cab/dia', (l) => nf(l.custoCabDia), numero: true),
      Coluna.texto('R\$/@ produzida', (l) => nf(l.custoArroba), numero: true),
      Coluna.texto('Peso-alvo', (l) => nf(l.pesoAlvo, 0), numero: true),
      Coluna.texto('Falta kg', (l) => nf(l.faltaKg, 0), numero: true),
      Coluna.texto('Prev. saída', (l) => dataBr(l.previsaoSaida)),
      Coluna('Situação', (l) => selo(l.prontoAbate ? 'Pronto para abate' : 'Em engorda')),
    ]),
    Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text('${t.cabecas} cabeças · ${nf(t.arrobasEstoque, 0)} @ em estoque · capital empatado ${moeda(t.capital)}'),
    ),
  ];
}

// ------------------------------------------------------- 2. currais e baias
List<Widget> telaCurrais(Ctx x) {
  final baias = x.c.baias;
  final ocupacoes = baias.map(x.c.ocupacao).toList();
  final capacidade = x.c.capacidadeTotal;
  final alojados = Totais(x.c.ativos).cabecas;
  return [
    Faixa([
      Indicador('Capacidade instalada', '${nf(capacidade, 0)} cabeças', destaque: true,
          sub: '${ocupacoes.where((o) => o.situacao != 'Manutenção').length} baias ativas'),
      Indicador('Alojados', '${nf(alojados, 0)} cabeças', sub: '${capacidade - alojados} vagas livres'),
      Indicador('Ocupação', '', pct: capacidade > 0 ? (alojados * 100 / capacidade).round() : 0),
      Indicador('Baias vazias', '${ocupacoes.where((o) => o.situacao == 'Vazia').length}', sub: 'prontas para receber lote'),
      Indicador('Baias no limite', '${ocupacoes.where((o) => o.situacao == 'No limite' || o.situacao == 'Superlotada').length}',
          tom: ocupacoes.any((o) => o.situacao == 'Superlotada') ? Tom.ruim : Tom.neutro),
      Indicador('Em manutenção', '${ocupacoes.where((o) => o.situacao == 'Manutenção').length}', sub: 'fora de operação'),
    ]),
    Secao('Mapa de Ocupação', total: baias.length, acoes: [
      x.novo('Curral', () => x.editar('locais', 'Novo curral', camposCurral, null, {'tipo': 'CURRAL'})),
      x.novo('Baia', () => x.editar('locais', 'Nova baia', camposBaia, null, {'tipo': 'BAIA', 'status': 'Ativa'})),
    ]),
    for (final curral in x.c.currais)
      () {
        final o = x.c.ocupacaoCurral(curral);
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                    child: Text('${curral['codigo']} — ${curral['descricao']} · ${o.qtd}/${o.cap} · ${o.pct}%',
                        style: Theme.of(x.context).textTheme.titleSmall)),
                ...x.linha('locais', 'Curral', camposCurral, curral),
              ]),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in x.c.baiasDe(curral).map(x.c.ocupacao)) _baia(x, b),
              ]),
            ]),
          ),
        );
      }(),
    const Secao('Baias'),
    Grade<Ocupacao>(
        linhas: ocupacoes,
        acoes: (o) => x.linha('locais', 'Baia', camposBaia, o.local),
        colunas: [
          Coluna.texto('Baia', (o) => '${o.local['codigo']}'),
          Coluna.texto('Curral', (o) => '${x.c.porId('locais', o.local['paiId'])?['codigo'] ?? '-'}'),
          Coluna.texto('Capacidade', (o) => '${o.cap}', numero: true),
          Coluna.texto('Alojados', (o) => '${o.qtd}', numero: true),
          Coluna.texto('m²/cab', (o) => o.qtd > 0 ? nf(n(o.local['area']) / o.qtd) : '-', numero: true),
          Coluna.texto('cm cocho/cab', (o) => o.qtd > 0 ? nf(n(o.local['cocho']) * 100 / o.qtd, 0) : '-', numero: true),
          Coluna.texto('Bebedouros', (o) => '${o.local['bebedouros'] ?? '-'}', numero: true),
          Coluna.texto('Lotes', (o) => o.lotes.map((l) => l.codigo).join(', ')),
          Coluna('Situação', (o) => selo(o.situacao)),
        ]),
  ];
}

Widget _baia(Ctx x, Ocupacao o) {
  final tema = Theme.of(x.context);
  return Container(
    width: 150,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
        border: Border.all(
            color: corDoTom(x.context, o.situacao == 'Superlotada' ? Tom.ruim : o.situacao == 'No limite' || o.situacao == 'Manutenção' ? Tom.atencao : o.qtd == 0 ? Tom.neutro : Tom.bom)),
        borderRadius: BorderRadius.circular(8)),
    child: InkWell(
      onTap: o.lotes.isEmpty ? null : () => x.irPara('lotes', o.lotes.first.pk),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${o.local['codigo']}', style: tema.textTheme.titleSmall),
        Barra(o.pct),
        Text('${o.qtd} / ${o.cap} cabeças', style: tema.textTheme.bodySmall),
        Text(o.lotes.isEmpty ? o.situacao : o.lotes.map((l) => l.codigo).join(', '), style: tema.textTheme.bodySmall),
      ]),
    ),
  );
}

// ----------------------------------------------------------------- 3. lotes
List<Widget> telaLotes(Ctx x) {
  final sel = x.loteSel == null ? null : x.c.lote(x.loteSel);
  return [
    Secao('Lotes de Confinamento', total: x.lotes.length, acoes: [
      x.novo('Novo lote', () => x.editar('lotes', 'Novo lote de confinamento', camposLote, null, {'tipo': 'CONFINAMENTO'})),
    ]),
    Grade<Lote>(
        linhas: x.lotes,
        aoAbrir: (l) => x.irPara('lotes', l.pk),
        acoes: (l) => [
              IconButton(tooltip: 'Transferir de baia', icon: const Icon(Icons.swap_horiz), onPressed: () => x.transferir(l)),
              ...x.linha('lotes', 'Lote', camposLote, l.reg),
            ],
        colunas: [
          Coluna.texto('Lote', (l) => l.codigo),
          Coluna.texto('Descrição', (l) => l.descricao),
          Coluna.texto('Entrada', (l) => dataBr(l.entrada)),
          Coluna.texto('Cabeças', (l) => '${l.qtd} / ${l.qtdEnt}', numero: true),
          Coluna.texto('Raça', (l) => '${l.reg['raca'] ?? '-'}'),
          Coluna('Situação', (l) => selo(l.status)),
        ]),
    if (sel != null) _FichaDoLote(x, sel),
  ];
}

class _FichaDoLote extends StatelessWidget {
  final Ctx x;
  final Lote l;
  const _FichaDoLote(this.x, this.l);

  @override
  Widget build(BuildContext context) {
    final fase = x.c.faseDo(l);
    final dieta = x.c.porId('dietas', fase.dietaId ?? l.reg['dietaId']);
    final serie = x.c.serie(l);
    final movimentos = x.c.lista('movimentos').where((m) => id(m['loteId']) == l.pk).toList();
    final brincos = x.c.lista('animais').where((a) => id(a['loteId']) == l.pk).toList();
    final pesagens = x.c.pesagensDe(l.pk);
    final sanidade = x.c.lista('sanidade').where((s) => id(s['loteId']) == l.pk).toList();
    final tratos = x.c.lista('tratos').where((t) => id(t['loteId']) == l.pk).toList();
    Widget aba(Widget filho) => SingleChildScrollView(child: Padding(padding: const EdgeInsets.only(top: 8), child: filho));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Secao('Ficha do lote ${l.codigo} — ${l.descricao}', acoes: [
        OutlinedButton(onPressed: () => x.transferir(l), child: const Text('Transferir de baia')),
        OutlinedButton(
            onPressed: () => x.editar('leituras', 'Leitura de cocho', camposLeitura, null, {'data': x.c.hoje.toIso8601String().substring(0, 10), 'loteId': l.pk}),
            child: const Text('Registrar leitura')),
        OutlinedButton(
            onPressed: () => x.editar('sanidade', 'Ocorrência sanitária', camposSanidade, null, {'data': x.c.hoje.toIso8601String().substring(0, 10), 'loteId': l.pk, 'status': 'Em tratamento'}),
            child: const Text('Nova aplicação')),
        OutlinedButton(
            onPressed: () => x.editar('pesagens', 'Pesagem', camposPesagem, null, {'data': x.c.hoje.toIso8601String().substring(0, 10), 'loteId': l.pk, 'tipo': 'Intermediária'}),
            child: const Text('Pesar lote')),
      ]),
      DefaultTabController(
        length: 6,
        child: Column(children: [
          const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Dados Gerais'), Tab(text: 'Animais'), Tab(text: 'Movimentações'),
            Tab(text: 'Pesagens'), Tab(text: 'Alimentação'), Tab(text: 'Desempenho'),
          ]),
          SizedBox(
            height: 420,
            child: TabBarView(children: [
              aba(Faixa([
                Indicador('Cabeças', '${l.qtd}', sub: '${l.qtdEnt} na entrada', destaque: true),
                Indicador('Entrada', dataBr(l.entrada), sub: '${l.dias} dias de cocho'),
                Indicador('Baia', '${x.c.porId('locais', l.reg['localId'])?['codigo'] ?? '-'}'),
                Indicador('Categoria', '${l.reg['categoria'] ?? '-'}', sub: '${l.reg['raca'] ?? ''}'),
                Indicador('Protocolo', '${l.reg['protocolo'] ?? '-'}', sub: 'dia ${fase.dia} · ${fase.fase}'),
                Indicador('Dieta atual', '${dieta?['codigo'] ?? '-'}', sub: fase.proximaEm == null ? null : 'troca em ${fase.proximaEm} dias'),
                Indicador('Origem', '${l.reg['origem'] ?? '-'}', sub: 'compra a ${moeda(n(l.reg['arrobaCompra']))}/@'),
              ])),
              aba(Grade<Reg>(linhas: brincos, colunas: [
                Coluna.texto('Brinco', (a) => '${a['brinco']}'),
                Coluna.texto('Sexo', (a) => '${a['sexo'] ?? '-'}'),
                Coluna.texto('Raça', (a) => '${a['raca'] ?? '-'}'),
                Coluna('Situação', (a) => selo('${a['status'] ?? 'ATIVO'}')),
              ])),
              aba(Grade<Reg>(linhas: movimentos, colunas: [
                Coluna.texto('Data', (m) => dataBr(data(m['data']))),
                Coluna.texto('Tipo', (m) => '${m['tipo']}'),
                Coluna.texto('Cabeças', (m) => '${m['quantidade']}', numero: true),
                Coluna.texto('GTA', (m) => '${m['gta'] ?? '-'}'),
                Coluna.texto('Observação', (m) => '${m['observacao'] ?? ''}'),
              ])),
              aba(Grade<Reg>(linhas: pesagens, colunas: [
                Coluna.texto('Data', (p) => dataBr(data(p['data']))),
                Coluna.texto('Tipo', (p) => '${p['tipo'] ?? '-'}'),
                Coluna.texto('Cabeças', (p) => '${p['cabecas'] ?? '-'}', numero: true),
                Coluna.texto('Peso médio', (p) => nf(n(p['pesoMedio']), 1), numero: true),
              ])),
              aba(Column(children: [
                Faixa([
                  Indicador('Consumo de MS', '${nf(l.ims)} kg/cab/dia', sub: '${nf(l.imsPV)}% do peso vivo'),
                  Indicador('Matéria seca total', '${nf(l.msTotal, 0)} kg'),
                  Indicador('Custo alimentar', moeda(l.alimentar), sub: '${moeda(l.custoAlimCabDia)} por cabeça/dia'),
                ]),
                Grade<Reg>(linhas: tratos, colunas: [
                  Coluna.texto('Data', (t) => dataBr(data(t['data']))),
                  Coluna.texto('Previsto', (t) => nf(n(t['kgPrevisto']), 0), numero: true),
                  Coluna.texto('Executado', (t) => t['kgExecutado'] == null ? '-' : nf(n(t['kgExecutado']), 0), numero: true),
                  Coluna('Situação', (t) => selo('${t['status'] ?? 'Planejado'}')),
                ]),
              ])),
              aba(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Faixa([
                  Indicador('Peso hoje', '${nf(l.pesoHoje, 1)} kg', sub: 'entrada ${nf(l.pesoEnt, 1)} kg'),
                  Indicador('GMD', '${nf(l.gmd, 3)} kg/dia'),
                  Indicador('Conversão', '${nf(l.ca)} : 1'),
                  Indicador('Rendimento estimado', '${nf(l.rc, 1)}%'),
                  Indicador('@ produzidas', nf(l.arrobasProduzidas, 0)),
                  Indicador('Previsão de saída', dataBr(l.previsaoSaida), sub: 'alvo ${nf(l.pesoAlvo, 0)} kg'),
                  Indicador('Sanidade', '${sanidade.length} ocorrências', sub: moeda(l.sanitario)),
                ]),
                const SizedBox(height: 8),
                Cartao('Curva de peso',
                    child: GraficoLinhas(
                        rotulos: [for (final p in serie) dataBr(p.data)],
                        series: [Serie('Peso médio (kg)', [for (final p in serie) p.peso])])),
              ])),
            ]),
          ),
        ]),
      ),
    ]);
  }
}
