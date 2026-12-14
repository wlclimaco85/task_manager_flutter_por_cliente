import 'package:flutter/material.dart';

/// Secoes da pagina de login (hero, faixa de numeros, "por que escolher" e
/// chamada final). So layout: textos, acoes e cores chegam por parametro, entao
/// o mesmo arquivo serve aos apps sem misturar identidade visual de um com o
/// outro. Nada aqui usa IntrinsicHeight/LayoutBuilder dentro de IntrinsicHeight.
class LoginLandingPalette {
  /// Fundo da pagina e das secoes principais.
  final Color fundo;

  /// Fundo das secoes alternadas.
  final Color fundoAlt;

  /// Cor de destaque (circulo dos icones nos cartoes claros).
  final Color destaque;

  /// Texto/icone sobre [destaque].
  final Color sobreDestaque;

  const LoginLandingPalette({
    required this.fundo,
    required this.fundoAlt,
    required this.destaque,
    this.sobreDestaque = Colors.white,
  });
}

class LoginPainelItem {
  final IconData icone;
  final String titulo;

  const LoginPainelItem(this.icone, this.titulo);
}

class LoginNumero {
  final String valor;
  final String rotulo;

  const LoginNumero(this.valor, this.rotulo);
}

class LoginArgumento {
  final IconData icone;
  final String titulo;
  final String descricao;

  const LoginArgumento(this.icone, this.titulo, this.descricao);
}

/// Faixa de largura total com conteudo centralizado em 1200px.
class LoginSecao extends StatelessWidget {
  final Color fundo;
  final bool compact;
  final Widget child;

  const LoginSecao({
    super.key,
    required this.fundo,
    required this.compact,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: fundo,
      padding: EdgeInsets.symmetric(
        vertical: compact ? 32 : 56,
        horizontal: compact ? 16 : 32,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: child,
        ),
      ),
    );
  }
}

class LoginTituloSecao extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final bool compact;

  const LoginTituloSecao({
    super.key,
    required this.titulo,
    this.subtitulo,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 24 : 32,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        if (subtitulo != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitulo!,
            style: TextStyle(
              color: Colors.white70,
              fontSize: compact ? 14 : 16,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Hero: titulo grande + subtitulo + 2 acoes, com um painel grafico montado
/// so com widgets (sem imagem) ao lado.
class LoginHero extends StatelessWidget {
  final LoginLandingPalette palette;
  final bool compact;
  final String eyebrow;
  final String titulo;
  final String subtitulo;
  final String rotuloPrimaria;
  final VoidCallback onPrimaria;
  final String rotuloSecundaria;
  final VoidCallback onSecundaria;
  final List<LoginPainelItem> painelItens;

  const LoginHero({
    super.key,
    required this.palette,
    required this.compact,
    required this.eyebrow,
    required this.titulo,
    required this.subtitulo,
    required this.rotuloPrimaria,
    required this.onPrimaria,
    required this.rotuloSecundaria,
    required this.onSecundaria,
    required this.painelItens,
  });

  @override
  Widget build(BuildContext context) {
    final texto = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          titulo,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 30 : 48,
            fontWeight: FontWeight.w800,
            height: 1.1,
            letterSpacing: compact ? 0 : -1,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          subtitulo,
          style: TextStyle(
            color: Colors.white.withOpacity(0.85),
            fontSize: compact ? 16 : 18,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ElevatedButton(
              key: const Key('login_hero_primaria'),
              onPressed: onPrimaria,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: palette.fundo,
                minimumSize: Size(compact ? 0 : 200, compact ? 44 : 52),
                padding: const EdgeInsets.symmetric(horizontal: 22),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              child: Text(rotuloPrimaria),
            ),
            OutlinedButton(
              key: const Key('login_hero_secundaria'),
              onPressed: onSecundaria,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white70, width: 1.5),
                minimumSize: Size(compact ? 0 : 160, compact ? 44 : 52),
                padding: const EdgeInsets.symmetric(horizontal: 22),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              child: Text(rotuloSecundaria),
            ),
          ],
        ),
      ],
    );

    final painel = _PainelModulos(palette: palette, itens: painelItens);

    return LoginSecao(
      fundo: palette.fundo,
      compact: compact,
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [texto, const SizedBox(height: 28), painel],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 11, child: texto),
                const SizedBox(width: 40),
                Expanded(flex: 9, child: painel),
              ],
            ),
    );
  }
}

/// Janela estilizada com os modulos do sistema (so icones e nomes reais).
class _PainelModulos extends StatelessWidget {
  final LoginLandingPalette palette;
  final List<LoginPainelItem> itens;

  const _PainelModulos({required this.palette, required this.itens});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final _ in const [0, 1, 2])
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: const BoxDecoration(
                      color: Colors.white38, shape: BoxShape.circle),
                ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, c) {
            final colunas = c.maxWidth >= 420 ? 3 : 2;
            const gap = 10.0;
            final w = (c.maxWidth - gap * (colunas - 1)) / colunas;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final item in itens)
                  SizedBox(
                    width: w,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: palette.destaque,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(item.icone,
                                size: 20, color: palette.sobreDestaque),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.titulo,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

/// Faixa de numeros: so valores que existem nos dados da propria tela.
class LoginNumerosFaixa extends StatelessWidget {
  final LoginLandingPalette palette;
  final bool compact;
  final List<LoginNumero> itens;

  const LoginNumerosFaixa({
    super.key,
    required this.palette,
    required this.compact,
    required this.itens,
  });

  @override
  Widget build(BuildContext context) {
    return LoginSecao(
      fundo: palette.fundoAlt,
      compact: compact,
      child: LayoutBuilder(builder: (context, c) {
        final colunas = compact ? 2 : itens.length;
        final w = c.maxWidth / colunas;
        return Wrap(
          runSpacing: 20,
          children: [
            for (final n in itens)
              SizedBox(
                width: w,
                child: Column(
                  children: [
                    Text(
                      n.valor,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 28 : 40,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      n.rotulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      }),
    );
  }
}

/// Bloco "por que escolher": cartoes claros com icone, titulo e texto.
class LoginPorQueEscolher extends StatelessWidget {
  final LoginLandingPalette palette;
  final bool compact;
  final String titulo;
  final List<LoginArgumento> argumentos;

  const LoginPorQueEscolher({
    super.key,
    required this.palette,
    required this.compact,
    required this.titulo,
    required this.argumentos,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LoginTituloSecao(titulo: titulo, compact: compact),
        LayoutBuilder(builder: (context, c) {
          final colunas = c.maxWidth >= 560 ? 2 : 1;
          const gap = 16.0;
          final w = (c.maxWidth - gap * (colunas - 1)) / colunas;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final a in argumentos)
                SizedBox(
                  width: w,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: palette.destaque,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(a.icone,
                              size: 22, color: palette.sobreDestaque),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.titulo,
                                style: TextStyle(
                                  color: const Color(0xFF0F172A),
                                  fontSize: compact ? 16 : 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                a.descricao,
                                style: const TextStyle(
                                  color: Color(0xFF475569),
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }
}

/// Faixa final de chamada: "Entrar" so rola ate a barra de login (nao repete campos).
class LoginChamadaFinal extends StatelessWidget {
  final LoginLandingPalette palette;
  final bool compact;
  final String titulo;
  final String subtitulo;
  final String rotuloPrimaria;
  final VoidCallback onPrimaria;
  final VoidCallback onEntrar;

  const LoginChamadaFinal({
    super.key,
    required this.palette,
    required this.compact,
    required this.titulo,
    required this.subtitulo,
    required this.rotuloPrimaria,
    required this.onPrimaria,
    required this.onEntrar,
  });

  @override
  Widget build(BuildContext context) {
    final texto = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 24 : 32,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitulo,
          style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
        ),
      ],
    );
    final acoes = Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        ElevatedButton(
          key: const Key('login_chamada_primaria'),
          onPressed: onPrimaria,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: palette.fundo,
            minimumSize: const Size(180, 48),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
          child: Text(rotuloPrimaria),
        ),
        OutlinedButton(
          key: const Key('login_chamada_entrar'),
          onPressed: onEntrar,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white70, width: 1.5),
            minimumSize: const Size(120, 48),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
          child: const Text('Entrar'),
        ),
      ],
    );
    return LoginSecao(
      fundo: palette.fundoAlt,
      compact: compact,
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [texto, const SizedBox(height: 20), acoes],
            )
          : Row(
              children: [
                Expanded(child: texto),
                const SizedBox(width: 24),
                acoes,
              ],
            ),
    );
  }
}
