/// Formularios das telas de confinamento.
library;

import '../pecuaria_telas.dart';

const _lote = Campo('loteId', 'Lote', tipo: Tipo.referencia, recurso: 'rebanho/lotes');
const _loteObrigatorio = Campo('loteId', 'Lote',
    tipo: Tipo.referencia, recurso: 'rebanho/lotes', obrigatorio: true);
const _dieta = Campo('dietaId', 'Dieta',
    tipo: Tipo.referencia, recurso: 'confinamento/dietas', obrigatorio: true);
const _data = Campo('data', 'Data (AAAA-MM-DD)', tipo: Tipo.data, obrigatorio: true);
const _fases = ['Adaptação', 'Crescimento', 'Terminação', 'Enfermaria'];

const camposCurral = [
  Campo('codigo', 'Código', obrigatorio: true),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['CURRAL'], obrigatorio: true),
  Campo('finalidade', 'Finalidade', tipo: Tipo.opcoes, opcoes: _fases),
  Campo('area', 'Área (m²)', tipo: Tipo.decimal),
  Campo('cobertura', 'Cobertura', tipo: Tipo.opcoes, opcoes: ['Não', 'Parcial', 'Total']),
  Campo('capacidade', 'Capacidade (se não tiver baias)', tipo: Tipo.inteiro),
];

const camposBaia = [
  Campo('codigo', 'Código', obrigatorio: true),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['BAIA'], obrigatorio: true),
  Campo('paiId', 'Curral', tipo: Tipo.referencia, recurso: 'rebanho/locais', obrigatorio: true),
  Campo('capacidade', 'Capacidade (cabeças)', tipo: Tipo.inteiro, obrigatorio: true),
  Campo('area', 'Área (m²)', tipo: Tipo.decimal),
  Campo('cocho', 'Cocho (metros)', tipo: Tipo.decimal),
  Campo('bebedouros', 'Bebedouros', tipo: Tipo.inteiro),
  Campo('status', 'Situação', tipo: Tipo.opcoes, opcoes: ['Ativa', 'Manutenção']),
];

const camposLote = [
  Campo('codigo', 'Código', obrigatorio: true),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['CONFINAMENTO'], obrigatorio: true),
  Campo('localId', 'Baia', tipo: Tipo.referencia, recurso: 'rebanho/locais'),
  Campo('entrada', 'Entrada (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('qtdEntrada', 'Cabeças na entrada', tipo: Tipo.inteiro),
  Campo('categoria', 'Categoria', tipo: Tipo.opcoes, opcoes: ['Macho inteiro', 'Macho castrado', 'Fêmea']),
  Campo('raca', 'Raça'),
  Campo('pesoEntrada', 'Peso de entrada (kg)', tipo: Tipo.decimal),
  Campo('protocolo', 'Código do protocolo'),
  Campo('dietaId', 'Dieta atual', tipo: Tipo.referencia, recurso: 'confinamento/dietas'),
  Campo('pesoAlvo', 'Peso-alvo (kg)', tipo: Tipo.decimal),
  Campo('origem', 'Origem'),
  Campo('arrobaCompra', 'Arroba de compra (R\$)', tipo: Tipo.decimal),
  Campo('rcEntrada', 'Rendimento de entrada (%)', tipo: Tipo.decimal),
  Campo('status', 'Situação', tipo: Tipo.opcoes, opcoes: ['Em adaptação', 'Em crescimento', 'Em terminação', 'Em tratamento', 'Encerrado']),
  Campo('obs', 'Observação'),
];

const camposTransferir = [
  Campo('localId', 'Baia de destino', tipo: Tipo.referencia, recurso: 'rebanho/locais', obrigatorio: true),
  Campo('obs', 'Motivo'),
];

const camposAplicarDieta = [
  _loteObrigatorio,
];

const camposCopiarDieta = [
  Campo('origemId', 'Copiar composição de', tipo: Tipo.referencia, recurso: 'confinamento/dietas', obrigatorio: true),
];

const camposAjuste = [
  Campo('ajustePercentual', 'Ajuste aprovado pelo operador (%)', tipo: Tipo.decimal, obrigatorio: true),
  Campo('ocorrencia', 'Justificativa'),
];

const camposDieta = [
  Campo('codigo', 'Código', obrigatorio: true),
  Campo('versao', 'Versão', tipo: Tipo.inteiro, obrigatorio: true),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('fase', 'Fase', tipo: Tipo.opcoes, opcoes: _fases),
  Campo('vigencia', 'Vigência (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('status', 'Situação', tipo: Tipo.opcoes, opcoes: ['Vigente', 'Rascunho', 'Inativa']),
  Campo('imsAlvo', 'Consumo alvo (% do peso vivo)', tipo: Tipo.decimal),
  Campo('obs', 'Observação'),
];

const camposItemDieta = [
  _dieta,
  Campo('produtoId', 'Ingrediente', tipo: Tipo.produto, obrigatorio: true),
  Campo('percentual', 'Participação na matéria seca (%)', tipo: Tipo.decimal, obrigatorio: true),
];

const camposIngrediente = [
  Campo('produtoId', 'Produto', tipo: Tipo.produto, obrigatorio: true),
  Campo('grupo', 'Grupo', tipo: Tipo.opcoes, opcoes: ['Volumoso', 'Concentrado energético', 'Concentrado proteico', 'Mineral', 'Aditivo']),
  Campo('ms', 'Matéria seca (%)', tipo: Tipo.decimal),
  Campo('precoKg', 'Preço por kg (R\$)', tipo: Tipo.decimal),
  Campo('pb', 'Proteína bruta (%)', tipo: Tipo.decimal),
  Campo('ndt', 'NDT (%)', tipo: Tipo.decimal),
];

const camposProtocolo = [
  Campo('codigo', 'Código', obrigatorio: true),
  Campo('fase', 'Fase', tipo: Tipo.opcoes, opcoes: _fases, obrigatorio: true),
  Campo('diaInicio', 'Dia inicial', tipo: Tipo.inteiro, obrigatorio: true),
  Campo('diaFim', 'Dia final', tipo: Tipo.inteiro, obrigatorio: true),
  _dieta,
];

const camposPlano = [
  _data,
  _loteObrigatorio,
  _dieta,
  Campo('kgTotal', 'Total do dia (kg de matéria natural)', tipo: Tipo.decimal, obrigatorio: true),
  Campo('vezes', 'Número de tratos', tipo: Tipo.inteiro, obrigatorio: true),
  Campo('vagao', 'Vagão'),
  Campo('operador', 'Operador'),
];

const camposTrato = [
  _data,
  _loteObrigatorio,
  _dieta,
  Campo('ordem', 'Ordem', tipo: Tipo.inteiro),
  Campo('hora', 'Hora (HH:MM)'),
  Campo('kgPrevisto', 'Previsto (kg)', tipo: Tipo.decimal, obrigatorio: true),
  Campo('notaCocho', 'Escore de cocho', tipo: Tipo.inteiro),
  Campo('ajustePercentual', 'Ajuste da oferta (%)', tipo: Tipo.decimal),
  Campo('vagao', 'Vagão'),
  Campo('operador', 'Operador'),
  Campo('ocorrencia', 'Ocorrência'),
];

const camposExecucao = [
  Campo('kgExecutado', 'Executado (kg, vazio = previsto ajustado)', tipo: Tipo.decimal),
];

const camposLeitura = [
  _data,
  Campo('hora', 'Hora (HH:MM)'),
  _loteObrigatorio,
  Campo('escore', 'Escore (0 a 4)', tipo: Tipo.opcoes, opcoes: ['0', '1', '2', '3', '4'], obrigatorio: true),
  Campo('sobraKg', 'Sobra estimada (kg)', tipo: Tipo.decimal),
  Campo('responsavel', 'Responsável'),
  Campo('obs', 'Observação'),
];

const camposOcorrencia = [
  _data,
  _lote,
  Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['Falta de água', 'Falha no vagão', 'Falta de insumo', 'Cocho aquecido', 'Chuva / lama', 'Animal fora da baia', 'Outro'], obrigatorio: true),
  Campo('descricao', 'Descrição'),
  Campo('acao', 'Ação tomada'),
  Campo('responsavel', 'Responsável'),
  Campo('status', 'Situação', tipo: Tipo.opcoes, opcoes: ['Aberta', 'Resolvida']),
];

const camposMorte = [
  Campo('data', 'Data', tipo: Tipo.data),
  Campo('loteId', 'Lote', tipo: Tipo.referencia, recurso: 'rebanho/lotes'),
  Campo('observacao', 'Causa'),
];

const camposSanidade = [
  _data,
  _lote,
  Campo('brinco', 'Brinco'),
  Campo('sintoma', 'Sintoma'),
  Campo('diagnostico', 'Diagnóstico'),
  Campo('medicamento', 'Medicamento'),
  Campo('dose', 'Dose'),
  Campo('via', 'Via', tipo: Tipo.opcoes, opcoes: ['Intramuscular', 'Subcutânea', 'Intravenosa', 'Oral']),
  Campo('carenciaDias', 'Carência (dias)', tipo: Tipo.inteiro),
  Campo('custo', 'Custo (R\$)', tipo: Tipo.decimal),
  Campo('responsavel', 'Responsável'),
  Campo('retorno', 'Retorno (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('status', 'Situação', tipo: Tipo.opcoes, opcoes: ['Em tratamento', 'Encerrado']),
];

const camposPesagem = [
  _data,
  _loteObrigatorio,
  Campo('tipo', 'Tipo', tipo: Tipo.opcoes, opcoes: ['Entrada', 'Intermediária', 'Pré-embarque'], obrigatorio: true),
  Campo('animalId', 'Animal (vazio = lote)', tipo: Tipo.referencia, recurso: 'rebanho/animais'),
  Campo('cabecas', 'Cabeças pesadas', tipo: Tipo.inteiro),
  Campo('pesoMedio', 'Peso médio (kg)', tipo: Tipo.decimal, obrigatorio: true),
  Campo('jejum', 'Em jejum', tipo: Tipo.opcoes, opcoes: ['S', 'N']),
];

const camposEmbarque = [
  _data,
  _loteObrigatorio,
  Campo('cabecas', 'Cabeças', tipo: Tipo.inteiro, obrigatorio: true),
  Campo('comprador', 'Comprador'),
  Campo('transportadora', 'Transportadora'),
  Campo('veiculo', 'Veículo'),
  Campo('pesoSaidaMedio', 'Peso de saída médio (kg)', tipo: Tipo.decimal),
  Campo('pesoVivo', 'Peso vivo total (kg)', tipo: Tipo.decimal),
  Campo('precoArroba', 'Preço da arroba (R\$)', tipo: Tipo.decimal),
  Campo('status', 'Situação', tipo: Tipo.opcoes, opcoes: ['Planejado', 'Embarcado', 'Abate confirmado']),
  Campo('obs', 'Observação'),
];

const camposAbate = [
  ...camposEmbarque,
  Campo('dtAbate', 'Data do abate (AAAA-MM-DD)', tipo: Tipo.data),
  Campo('pesoCarcaca', 'Peso de carcaça total (kg)', tipo: Tipo.decimal),
  Campo('tipificacao', 'Tipificação'),
  Campo('valor', 'Valor recebido (R\$)', tipo: Tipo.decimal),
  Campo('numeroNfe', 'Número da NF-e'),
];

const camposCusto = [
  Campo('competencia', 'Competência (AAAA-MM)', obrigatorio: true),
  Campo('loteId', 'Lote (vazio = custo fixo mensal)', tipo: Tipo.referencia, recurso: 'rebanho/lotes'),
  Campo('natureza', 'Natureza', tipo: Tipo.opcoes, opcoes: ['Mão de obra', 'Operacional', 'Serviços', 'Depreciação', 'Outros']),
  Campo('descricao', 'Descrição', obrigatorio: true),
  Campo('valor', 'Valor (R\$)', tipo: Tipo.decimal, obrigatorio: true),
];

const camposPremissas = [
  Campo('precoArroba', 'Preço de referência da arroba (R\$)', tipo: Tipo.decimal),
  Campo('custoFinanceiroAm', 'Custo financeiro (% ao mês)', tipo: Tipo.decimal),
  Campo('rcNelore', 'Rendimento padrão Nelore (%)', tipo: Tipo.decimal),
  Campo('rcCruzado', 'Rendimento padrão cruzado (%)', tipo: Tipo.decimal),
  Campo('quebraTransporte', 'Quebra de transporte (%)', tipo: Tipo.decimal),
];
