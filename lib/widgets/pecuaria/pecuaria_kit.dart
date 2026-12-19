/// Componentes visuais dos prototipos (faixa de indicadores, cartoes, grafico,
/// grade, alertas). So cores do tema do app; no celular tudo empilha.
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../searchable_dropdown.dart';

/// Filtro/selecao com o popup de busca padrao do sistema.
Widget filtroBusca({
  Key? key,
  required String rotulo,
  required String? valor,
  required List<Map<String, dynamic>> itens,
  required ValueChanged<String?> aoMudar,
  String? nulo = 'Todos',
}) =>
    SearchableDropdownField(
      key: key,
      label: rotulo,
      value: valor,
      items: itens,
      valueField: 'id',
      displayField: 'nome',
      nullable: nulo != null,
      nullLabel: nulo ?? '',
      hintText: nulo,
      onChanged: aoMudar,
    );

/// Numero no formato brasileiro.
String nf(num? v, [int casas = 2]) {
  if (v == null || v.isNaN || v.isInfinite) return '-';
  final partes = v.abs().toStringAsFixed(casas).split('.');
  final inteiro = partes.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  final decimal = partes.length > 1 ? ',${partes[1]}' : '';
  return '${v < 0 ? '-' : ''}$inteiro$decimal';
}

String moeda(num? v) => 'R\$ ${nf(v)}';
String dataBr(DateTime? d) => d == null
    ? '-'
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

enum Tom { neutro, bom, atencao, ruim }

Color corDoTom(BuildContext c, Tom tom) {
  final cores = Theme.of(c).colorScheme;
  return switch (tom) {
    Tom.bom => cores.primary,
    Tom.atencao => cores.tertiary,
    Tom.ruim => cores.error,
    Tom.neutro => cores.onSurface,
  };
}

class Indicador {
  final String rotulo, valor;
  final String? sub;
  final Tom tom;
  final bool destaque;

  /// Barra de 0 a 100 no lugar do valor (ocupacao).
  final int? pct;
  const Indicador(this.rotulo, this.valor,
      {this.sub, this.tom = Tom.neutro, this.destaque = false, this.pct});
}

/// Faixa de indicadores (`banda` do prototipo).
class Faixa extends StatelessWidget {
  final List<Indicador> itens;
  const Faixa(this.itens, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final colunas = ((c.maxWidth / 185).floor() < 2 ? 2 : (c.maxWidth / 185).floor()).clamp(1, itens.isEmpty ? 1 : itens.length);
        final largura = (c.maxWidth - 8 * (colunas - 1)) / colunas;
        final tema = Theme.of(context);
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final i in itens)
            Container(
              width: largura,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: i.destaque
                    ? tema.colorScheme.primaryContainer
                    : tema.colorScheme.surface,
                border: Border.all(color: tema.dividerColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i.rotulo, style: tema.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  if (i.pct != null)
                    Barra(i.pct!)
                  else
                    Text(i.valor,
                        style: tema.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: i.tom == Tom.neutro
                                ? null
                                : corDoTom(context, i.tom))),
                  if (i.sub != null)
                    Text(i.sub!, style: tema.textTheme.bodySmall),
                ],
              ),
            ),
        ]);
      });
}

Tom tomDaOcupacao(int pct) =>
    pct > 95 ? Tom.ruim : pct > 85 ? Tom.atencao : Tom.bom;

class Barra extends StatelessWidget {
  final int pct;
  final Tom? tom;
  const Barra(this.pct, {super.key, this.tom});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (pct / 100).clamp(0, 1),
              minHeight: 10,
              color: corDoTom(context, tom ?? tomDaOcupacao(pct)),
              semanticsLabel: '$pct%',
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$pct%'),
      ]);
}

/// Cartao com titulo e legenda (`pcard` do prototipo).
class Cartao extends StatelessWidget {
  final String titulo;
  final String? sub;
  final Widget child;
  const Cartao(this.titulo, {super.key, this.sub, required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: tema.textTheme.titleMedium),
            if (sub != null) Text(sub!, style: tema.textTheme.bodySmall),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// Dois cartoes lado a lado em tela larga; um abaixo do outro no celular.
class Lado extends StatelessWidget {
  final List<Widget> filhos;
  const Lado(this.filhos, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        if (c.maxWidth < 760) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final f in filhos)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: f)
              ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < filhos.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: filhos[i]),
          ]
        ]);
      });
}

/// Titulo de secao com contador (`nest` do prototipo).
class Secao extends StatelessWidget {
  final String titulo;
  final int? total;
  final List<Widget> acoes;
  const Secao(this.titulo, {super.key, this.total, this.acoes = const []});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(total == null ? titulo : '$titulo ($total)',
                style: Theme.of(context).textTheme.titleMedium),
            ...acoes,
          ],
        ),
      );
}

class Selo extends StatelessWidget {
  final String texto;
  final Tom tom;
  const Selo(this.texto, {super.key, this.tom = Tom.neutro});

  @override
  Widget build(BuildContext context) {
    final cor = corDoTom(context, tom);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
          border: Border.all(color: cor),
          borderRadius: BorderRadius.circular(12)),
      child: Text(texto, style: TextStyle(color: cor, fontSize: 12)),
    );
  }
}

class Serie {
  final String nome;
  final List<double> valores;

  /// Multiplicador so para caber na mesma escala; o balao mostra o valor real.
  final double fator;
  const Serie(this.nome, this.valores, {this.fator = 1});
}

class GraficoLinhas extends StatelessWidget {
  final List<String> rotulos;
  final List<Serie> series;
  const GraficoLinhas(
      {super.key, required this.rotulos, required this.series});

  @override
  Widget build(BuildContext context) {
    if (rotulos.isEmpty) {
      return const SizedBox(
          height: 120, child: Center(child: Text('Sem dados no período.')));
    }
    final cores = Theme.of(context).colorScheme;
    final paleta = [cores.primary, cores.tertiary, cores.secondary, cores.error];
    final estilo = Theme.of(context).textTheme.bodySmall;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 12, children: [
        for (var i = 0; i < series.length; i++)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, color: paleta[i % 4]),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                  series[i].fator == 1
                      ? series[i].nome
                      : '${series[i].nome} (×${series[i].fator.round()} na escala)',
                  style: estilo),
            ),
          ]),
      ]),
      const SizedBox(height: 8),
      SizedBox(
        height: 170,
        child: LineChart(LineChartData(
          minY: 0,
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: true, reservedSize: 44, maxIncluded: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: 24,
                getTitlesWidget: (v, meta) {
                  final i = v.round();
                  if (v != i || (i != 0 && i != rotulos.length - 1)) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                      meta: meta,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                      child: Text(rotulos[i], style: estilo));
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (pontos) => [
                for (final p in pontos)
                  LineTooltipItem(
                      '${rotulos[p.x.round()]} · ${series[p.barIndex].nome}: '
                      '${nf(series[p.barIndex].valores[p.x.round()])}',
                      TextStyle(color: cores.surface)),
              ],
            ),
          ),
          lineBarsData: [
            for (var i = 0; i < series.length; i++)
              LineChartBarData(
                color: paleta[i % 4],
                barWidth: 2,
                spots: [
                  for (var j = 0; j < series[i].valores.length; j++)
                    FlSpot(j.toDouble(), series[i].valores[j] * series[i].fator)
                ],
              ),
          ],
        )),
      ),
    ]);
  }
}

class Coluna<T> {
  final String titulo;
  final bool numero;
  final Widget Function(T) celula;
  const Coluna(this.titulo, this.celula, {this.numero = false});

  static Coluna<T> texto<T>(String titulo, String Function(T) valor,
          {bool numero = false}) =>
      Coluna<T>(titulo, (r) => Text(valor(r)), numero: numero);
}

/// Grade: tabela rolavel na horizontal; no celular vira cartoes.
class Grade<T> extends StatelessWidget {
  final List<Coluna<T>> colunas;
  final List<T> linhas;
  final void Function(T)? aoAbrir;
  final List<Widget> Function(T)? acoes;
  const Grade(
      {super.key,
      required this.colunas,
      required this.linhas,
      this.aoAbrir,
      this.acoes});

  @override
  Widget build(BuildContext context) {
    if (linhas.isEmpty) {
      return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: Text('Nenhum registro.')));
    }
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 600) {
        return Column(children: [
          for (final r in linhas)
            Card(
              child: InkWell(
                onTap: aoAbrir == null ? null : () => aoAbrir!(r),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final col in colunas)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(children: [
                            Expanded(
                                child: Text(col.titulo,
                                    style:
                                        Theme.of(context).textTheme.bodySmall)),
                            Flexible(child: col.celula(r)),
                          ]),
                        ),
                      if (acoes != null) Wrap(spacing: 4, children: acoes!(r)),
                    ],
                  ),
                ),
              ),
            ),
        ]);
      }
      return Card(
        margin: EdgeInsets.zero,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              showCheckboxColumn: false,
              columnSpacing: 20,
              columns: [
                for (final col in colunas)
                  DataColumn(label: Text(col.titulo), numeric: col.numero),
                if (acoes != null) const DataColumn(label: Text('Ações')),
              ],
              rows: [
                for (final r in linhas)
                  DataRow(
                    onSelectChanged:
                        aoAbrir == null ? null : (_) => aoAbrir!(r),
                    cells: [
                      for (final col in colunas) DataCell(col.celula(r)),
                      if (acoes != null)
                        DataCell(Row(
                            mainAxisSize: MainAxisSize.min,
                            children: acoes!(r))),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
