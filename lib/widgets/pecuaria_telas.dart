/// Declaracao das telas de pecuaria: a mesma estrutura em Web, Windows e Mobile.
library;

enum Tipo { texto, inteiro, decimal, data, opcoes, referencia, produto, parceiro }

class Campo {
  final String chave, rotulo;
  final Tipo tipo;
  final bool obrigatorio;
  final List<String> opcoes;

  /// Para [Tipo.referencia]: caminho da lista, ex. `rebanho/lotes`.
  final String? recurso;
  const Campo(this.chave, this.rotulo,
      {this.tipo = Tipo.texto,
      this.obrigatorio = false,
      this.opcoes = const [],
      this.recurso});
}

class Acao {
  final String rotulo;

  /// Recebe o registro (vazio nas acoes do topo).
  final String Function(Map<String, dynamic> r) caminho;

  /// Sem campos, a acao so pede confirmacao.
  final List<Campo> campos;

  /// Valores fixos enviados junto (ex.: tipo do fato).
  final Map<String, dynamic> fixos;
  final bool put;

  /// Campo de formulario preenchido com o conteudo de um arquivo CSV.
  final bool csv;

  /// Os filtros da consulta viram parametros da URL.
  final bool usaFiltros;
  final bool Function(Map<String, dynamic> r)? visivel;
  const Acao(this.rotulo, this.caminho,
      {this.campos = const [],
      this.fixos = const {},
      this.put = false,
      this.csv = false,
      this.usaFiltros = false,
      this.visivel});
}

class Aba {
  final String titulo, caminho;
  final List<Campo> campos;

  /// Consulta (relatorio): sem cadastro, com [filtros].
  final bool consulta;
  final List<Campo> filtros;
  final bool podeAlterar;
  final List<Acao> linha, topo;
  const Aba(this.titulo, this.caminho,
      {this.campos = const [],
      this.consulta = false,
      this.filtros = const [],
      this.podeAlterar = true,
      this.linha = const [],
      this.topo = const []});
}

const _categoria = Campo('categoriaId', 'Categoria',
    tipo: Tipo.referencia, recurso: 'rebanho/categorias', obrigatorio: true);
const _lote = Campo('loteId', 'Lote',
    tipo: Tipo.referencia, recurso: 'rebanho/lotes');
const _local = Campo('localId', 'Local',
    tipo: Tipo.referencia, recurso: 'rebanho/locais');
const _quantidade = Campo('quantidade', 'Cabeças',
    tipo: Tipo.inteiro, obrigatorio: true);

const _fatoBase = [
  _categoria,
  _quantidade,
  Campo('data', 'Data (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('valorUnitario', 'Valor por cabeça', tipo: Tipo.decimal),
  Campo('cfop', 'CFOP (vazio = padrão)'),
  Campo('gta', 'Número da GTA'),
];

const _fato = [..._fatoBase, Campo('observacao', 'Observação')];
const _fatoMorte = [
  ..._fatoBase,
  Campo('observacao', 'Motivo da morte', obrigatorio: true),
];

String _rebanhoFatos(Map<String, dynamic> _) => 'rebanho/fatos';

const abasRebanho = [
  Aba('Animais', 'rebanho/animais', campos: [
    Campo('brinco', 'Brinco', obrigatorio: true),
    Campo('sexo', 'Sexo', tipo: Tipo.opcoes, opcoes: ['M', 'F']),
    Campo('raca', 'Raça'),
    Campo('nascimento', 'Nascimento (AAAA-MM-DD)', tipo: Tipo.data),
    Campo('categoriaId', 'Categoria',
        tipo: Tipo.referencia, recurso: 'rebanho/categorias'),
    _lote,
    Campo('status', 'Situação',
        tipo: Tipo.opcoes, opcoes: ['ATIVO', 'BAIXADO', 'MORTO']),
  ]),
  Aba('Lotes', 'rebanho/lotes', campos: [
    Campo('codigo', 'Código', obrigatorio: true),
    Campo('descricao', 'Descrição', obrigatorio: true),
    Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['CONFINAMENTO', 'LEITE']),
    _local,
  ]),
  Aba('Locais', 'rebanho/locais', campos: [
    Campo('codigo', 'Código', obrigatorio: true),
    Campo('descricao', 'Descrição', obrigatorio: true),
    Campo('tipo', 'Tipo',
        tipo: Tipo.opcoes, opcoes: ['CURRAL', 'BAIA', 'PIQUETE', 'TANQUE']),
    Campo('capacidade', 'Capacidade (cabeças)', tipo: Tipo.inteiro),
  ]),
  Aba('Categorias', 'rebanho/categorias', campos: [
    Campo('nome', 'Nome da categoria', obrigatorio: true),
    Campo('produtoId', 'Produto (usado na NF-e)',
        tipo: Tipo.produto, obrigatorio: true),
    Campo('inicio', 'Contar NF-e a partir de (AAAA-MM-DD)', tipo: Tipo.data),
  ]),
  Aba('Movimentos', 'rebanho/movimentos', podeAlterar: false, campos: [
    Campo('tipo', 'Tipo',
        tipo: Tipo.opcoes,
        obrigatorio: true,
        opcoes: ['SALDO_INICIAL', 'AJUSTE_ENTRADA', 'AJUSTE_SAIDA']),
    _categoria,
    _quantidade,
    Campo('data', 'Data (AAAA-MM-DD)', tipo: Tipo.data),
    _lote,
    Campo('pesoTotal', 'Peso total (kg)', tipo: Tipo.decimal),
    Campo('gta', 'Número da GTA'),
    Campo('observacao', 'Observação'),
  ], topo: [
    Acao('Nascimento', _rebanhoFatos,
        campos: _fato, fixos: {'tipo': 'NASCIMENTO'}),
    Acao('Morte', _rebanhoFatos, campos: _fatoMorte, fixos: {'tipo': 'MORTE'}),
    Acao('Transferência', _rebanhoFatos, campos: [
      Campo('parceiroDestinoId', 'Fazenda de destino',
          tipo: Tipo.parceiro, obrigatorio: true),
      ..._fato,
    ], fixos: {
      'tipo': 'TRANSFERENCIA'
    }),
  ], linha: [
    Acao('Brincos / GTA', _vinculo, put: true, campos: [
      Campo('brincos', 'Brincos (separados por vírgula)'),
      Campo('gta', 'Número da GTA'),
      _lote,
      Campo('pesoTotal', 'Peso total (kg)', tipo: Tipo.decimal),
    ]),
    Acao('Estornar', _estornoMovimento, visivel: _estornavel),
  ]),
];

String _vinculo(Map<String, dynamic> r) =>
    'rebanho/movimentos/${r['id']}/vinculo';
String _estornoMovimento(Map<String, dynamic> r) =>
    'rebanho/movimentos/${r['id']}/estorno';
bool _estornavel(Map<String, dynamic> r) =>
    r['estornoDeId'] == null && r['origem'] != 'NFE';

