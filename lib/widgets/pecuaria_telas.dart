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
const _loteObrigatorio = Campo('loteId', 'Lote',
    tipo: Tipo.referencia, recurso: 'rebanho/lotes', obrigatorio: true);
const _local = Campo('localId', 'Local',
    tipo: Tipo.referencia, recurso: 'rebanho/locais');
const _animal = Campo('animalId', 'Animal',
    tipo: Tipo.referencia, recurso: 'rebanho/animais');
const _dieta = Campo('dietaId', 'Dieta',
    tipo: Tipo.referencia,
    recurso: 'confinamento/dietas',
    obrigatorio: true);
const _data = Campo('data', 'Data (AAAA-MM-DD)',
    tipo: Tipo.data, obrigatorio: true);
const _quantidade = Campo('quantidade', 'Cabeças',
    tipo: Tipo.inteiro, obrigatorio: true);
const _competencia =
    Campo('competencia', 'Competência (AAAA-MM)', obrigatorio: true);

const _fato = [
  _categoria,
  _quantidade,
  Campo('data', 'Data (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('valorUnitario', 'Valor por cabeça', tipo: Tipo.decimal),
  Campo('cfop', 'CFOP (vazio = padrão)'),
  Campo('gta', 'Número da GTA'),
  Campo('observacao', 'Observação'),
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
    Acao('Morte', _rebanhoFatos, campos: _fato, fixos: {'tipo': 'MORTE'}),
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

const _abaSanidade = [
  _data,
  _lote,
  _animal,
  Campo('sintoma', 'Sintoma'),
  Campo('diagnostico', 'Diagnóstico'),
  Campo('medicamento', 'Medicamento'),
  Campo('dose', 'Dose'),
  Campo('custo', 'Custo', tipo: Tipo.decimal),
  Campo('retorno', 'Retorno (AAAA-MM-DD)', tipo: Tipo.data),
];

const _camposCusto = [
  _competencia,
  _lote,
  Campo('natureza', 'Natureza (ex.: Alimentação, Mão de obra)'),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('valor', 'Valor', tipo: Tipo.decimal, obrigatorio: true),
];

String _executar(Map<String, dynamic> r) =>
    'confinamento/tratos/${r['id']}/executar';
String _estornarTrato(Map<String, dynamic> r) =>
    'confinamento/tratos/${r['id']}/estornar';
String _planejar(Map<String, dynamic> _) => 'confinamento/tratos/planejar';
bool _executado(Map<String, dynamic> r) => r['status'] == 'EXECUTADO';
bool _pendente(Map<String, dynamic> r) => r['status'] != 'EXECUTADO';

const abasConfinamento = [
  Aba('Painel', 'confinamento/resultado', consulta: true),
  Aba('Dietas', 'confinamento/dietas', campos: [
    Campo('codigo', 'Código', obrigatorio: true),
    Campo('versao', 'Versão', tipo: Tipo.inteiro, obrigatorio: true),
    Campo('descricao', 'Descrição', obrigatorio: true),
    Campo('msPercentual', 'Matéria seca (%)', tipo: Tipo.decimal),
  ]),
  Aba('Ingredientes', 'confinamento/dieta-itens', campos: [
    _dieta,
    Campo('produtoId', 'Ingrediente', tipo: Tipo.produto, obrigatorio: true),
    Campo('percentual', 'Participação (%)',
        tipo: Tipo.decimal, obrigatorio: true),
  ]),
  Aba('Protocolos', 'confinamento/protocolos', campos: [
    Campo('codigo', 'Código', obrigatorio: true),
    Campo('fase', 'Fase', obrigatorio: true),
    Campo('diaInicio', 'Dia inicial', tipo: Tipo.inteiro),
    Campo('diaFim', 'Dia final', tipo: Tipo.inteiro),
    _dieta,
  ]),
  Aba('Tratos', 'confinamento/tratos', campos: [
    _data,
    _loteObrigatorio,
    _dieta,
    Campo('ordem', 'Ordem', tipo: Tipo.inteiro),
    Campo('kgPrevisto', 'Previsto (kg)',
        tipo: Tipo.decimal, obrigatorio: true),
    Campo('notaCocho', 'Leitura de cocho (nota)', tipo: Tipo.inteiro),
    Campo('ajustePercentual', 'Ajuste da oferta (%)', tipo: Tipo.decimal),
    Campo('ocorrencia', 'Ocorrência'),
  ], topo: [
    Acao('Planejar o dia', _planejar, campos: [
      _data,
      _loteObrigatorio,
      _dieta,
      Campo('kgTotal', 'Total do dia (kg)',
          tipo: Tipo.decimal, obrigatorio: true),
      Campo('vezes', 'Número de tratos',
          tipo: Tipo.inteiro, obrigatorio: true),
    ]),
  ], linha: [
    Acao('Executar', _executar, visivel: _pendente, campos: [
      Campo('kgExecutado', 'Executado (kg, vazio = previsto ajustado)',
          tipo: Tipo.decimal),
    ]),
    Acao('Estornar', _estornarTrato, visivel: _executado),
  ]),
  Aba('Sanidade', 'confinamento/sanidade', campos: _abaSanidade),
  Aba('Pesagens', 'confinamento/pesagens', campos: [
    _data,
    _loteObrigatorio,
    _animal,
    Campo('cabecas', 'Cabeças pesadas', tipo: Tipo.inteiro),
    Campo('pesoMedio', 'Peso médio (kg)',
        tipo: Tipo.decimal, obrigatorio: true),
  ]),
  Aba('Embarques', 'confinamento/embarques', campos: [
    _data,
    _loteObrigatorio,
    Campo('cabecas', 'Cabeças', tipo: Tipo.inteiro, obrigatorio: true),
    Campo('comprador', 'Comprador'),
    Campo('transportadora', 'Transportadora'),
    Campo('pesoVivo', 'Peso vivo total (kg)', tipo: Tipo.decimal),
    Campo('pesoCarcaca', 'Peso de carcaça total (kg)', tipo: Tipo.decimal),
    Campo('valor', 'Valor da venda', tipo: Tipo.decimal),
    Campo('numeroNfe', 'Número da NF-e'),
  ]),
  Aba('Custos', 'confinamento/custos', campos: _camposCusto),
];

String _importarProducao(Map<String, dynamic> _) =>
    'leite/producoes/importar';
String _importarLaudos(Map<String, dynamic> _) => 'leite/laudos/importar';
String _fechar(Map<String, dynamic> _) => 'leite/apuracao/fechar';
String _reabrir(Map<String, dynamic> _) => 'leite/apuracao/reabrir';

const abasLeite = [
  Aba('Painel', 'leite/apuracao', consulta: true, filtros: [
    _competencia,
    Campo('produtoLeiteId', 'Produto leite (receita pela NF-e)',
        tipo: Tipo.produto),
    Campo('precoLitro', 'Simular preço do litro', tipo: Tipo.decimal),
    Campo('variacaoAlimentacao', 'Simular alimentação (+/- %)',
        tipo: Tipo.decimal),
  ], topo: [
    Acao('Fechar competência', _fechar, usaFiltros: true),
    Acao('Reabrir', _reabrir, usaFiltros: true),
  ]),
  Aba('Produção', 'leite/producoes', campos: [
    _data,
    _lote,
    _local,
    Campo('periodo', 'Período',
        tipo: Tipo.opcoes, opcoes: ['MANHA', 'TARDE', 'NOITE']),
    Campo('litros', 'Litros', tipo: Tipo.decimal, obrigatorio: true),
    Campo('vacas', 'Vacas ordenhadas', tipo: Tipo.inteiro),
  ], topo: [
    Acao('Importar CSV (data;litros;periodo;vacas)', _importarProducao,
        csv: true),
  ]),
  Aba('Destinação', 'leite/destinacoes', campos: [
    _data,
    Campo('destino', 'Destino',
        tipo: Tipo.opcoes,
        obrigatorio: true,
        opcoes: ['VENDA', 'BEZERROS', 'DESCARTE', 'CONSUMO']),
    Campo('litros', 'Litros', tipo: Tipo.decimal, obrigatorio: true),
  ]),
  Aba('Conciliação', 'leite/conciliacao',
      consulta: true, filtros: [_competencia]),
  Aba('Grupos', 'leite/grupos', consulta: true, filtros: [_competencia]),
  Aba('Lactações', 'leite/lactacoes', campos: [
    Campo('animalId', 'Animal',
        tipo: Tipo.referencia,
        recurso: 'rebanho/animais',
        obrigatorio: true),
    Campo('numero', 'Lactação nº', tipo: Tipo.inteiro),
    Campo('parto', 'Parto (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true),
    Campo('secagemPrevista', 'Secagem prevista (AAAA-MM-DD)', tipo: Tipo.data),
    Campo('secagem', 'Secagem (AAAA-MM-DD)', tipo: Tipo.data),
  ]),
  Aba('Laudos', 'leite/laudos', campos: [
    _data,
    _local,
    _animal,
    Campo('gordura', 'Gordura (%)', tipo: Tipo.decimal),
    Campo('proteina', 'Proteína (%)', tipo: Tipo.decimal),
    Campo('ccs', 'CCS (mil/mL)', tipo: Tipo.inteiro),
    Campo('cbt', 'CBT (mil/mL)', tipo: Tipo.inteiro),
  ], topo: [
    Acao('Importar CSV (data;ccs;cbt;gordura;proteina)', _importarLaudos,
        csv: true),
  ]),
  Aba('Sanidade', 'leite/sanidade', campos: _abaSanidade),
  Aba('Custos', 'leite/custos', campos: _camposCusto),
];
