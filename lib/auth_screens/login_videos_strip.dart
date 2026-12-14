import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/api_links.dart';
import '../utils/app_logger.dart';
import '../utils/grid_colors.dart';

class _LoginVideo {
  final String arquivo;
  final String titulo;
  final String duracao;
  const _LoginVideo(this.arquivo, this.titulo, this.duracao);
}

/// Faixa "Veja o sistema em acao" da pagina inicial. Para publicar outro video:
/// copiar o .mp4 para `AppAcademia/src/main/resources/static/videos/` e incluir
/// uma linha em [_videos]. Cores vem so dos tokens do proprio app (GridColors).
class LoginVideosStrip extends StatelessWidget {
  /// Largura conhecida (desktop, dentro de IntrinsicHeight): LayoutBuilder nao
  /// suporta altura intrinseca e derrubava a vitrine inteira.
  final double? width;
  const LoginVideosStrip({super.key, this.width});

  static const List<_LoginVideo> _videos = [
    _LoginVideo('tour_todas_as_telas', 'Tour pelo sistema', '3:28'),
    _LoginVideo('nfe_saida', 'Emitir NF-e de saída', '1:22'),
    _LoginVideo('importar_xml_nfe', 'Importar XML de NF-e', '0:38'),
    _LoginVideo('regua_cobranca', 'Régua de cobrança', '0:52'),
  ];

  Future<void> _abrir(BuildContext context, _LoginVideo v) async {
    try {
      final ok = await launchUrl(Uri.parse(ApiLinks.videoUrl(v.arquivo)),
          mode: LaunchMode.externalApplication);
      if (!ok) throw StateError('launchUrl retornou false');
    } catch (e) {
      AppLogger.i.warn('Falha ao abrir video ${v.arquivo}: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o vídeo agora.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Veja o sistema em ação',
          style: TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.2),
        ),
        const SizedBox(height: 4),
        if (width != null)
          _grade(context, width!)
        else
          LayoutBuilder(builder: (context, c) => _grade(context, c.maxWidth)),
      ],
    );
  }

  Widget _grade(BuildContext context, double maxWidth) {
    final cols = maxWidth >= 560 ? 4 : 2;
    const gap = 6.0;
    final w = (maxWidth - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final v in _videos)
          SizedBox(width: w, child: _VideoCard(video: v, onTap: () => _abrir(context, v))),
      ],
    );
  }
}

class _VideoCard extends StatelessWidget {
  final _LoginVideo video;
  final VoidCallback onTap;
  const _VideoCard({required this.video, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                    color: GridColors.primary, shape: BoxShape.circle),
                child: const Icon(Icons.play_arrow_rounded,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(video.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800)),
                    Text(video.duracao,
                        style: const TextStyle(
                            color: Colors.black54, fontSize: 10.5)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
