/// Parceiro (matriz ou filial) que o login pode assumir como parceiro ativo.
class ParceiroAcesso {
  final int parceiroId;
  final String nome;
  final String? cpfCnpj;
  final String? tipoEstabelecimento;
  final bool ativo;

  const ParceiroAcesso({
    required this.parceiroId,
    required this.nome,
    this.cpfCnpj,
    this.tipoEstabelecimento,
    this.ativo = false,
  });

  bool get ehFilial => (tipoEstabelecimento ?? '').toUpperCase() == 'FILIAL';

  factory ParceiroAcesso.fromJson(Map<String, dynamic> json) {
    return ParceiroAcesso(
      parceiroId: (json['parceiroId'] as num).toInt(),
      nome: (json['nome'] ?? '').toString(),
      cpfCnpj: json['cpfCnpj']?.toString(),
      tipoEstabelecimento: json['tipoEstabelecimento']?.toString(),
      ativo: json['ativo'] == true,
    );
  }
}
