import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:task_manager_flutter/services/ged_download_service.dart';

void main() {
  test('download GED salva bytes e compartilha o arquivo recebido', () async {
    final directory = await Directory.systemTemp.createTemp('ged-download-');
    addTearDown(() => directory.delete(recursive: true));
    String? compartilhado;

    final service = GedDownloadService(
      request: (uri, headers) async {
        expect(uri.path, endsWith('/api/arquivos/download/2983'));
        return http.Response('pdf-real', 200,
            headers: {'content-type': 'application/pdf'});
      },
      web: false,
      temporaryDirectory: () async => directory,
      share: (path, fileName) async => compartilhado = '$path|$fileName',
    );

    final path = await service.download(2983, 'documento.pdf');

    expect(await File(path).readAsString(), 'pdf-real');
    expect(compartilhado, '$path|documento.pdf');
  });

  test('download GED transforma resposta HTTP em erro tipado', () async {
    final service = GedDownloadService(
      request: (_, __) async => http.Response('nao encontrado', 404),
      temporaryDirectory: Directory.systemTemp.createTemp,
      share: (_, __) async {},
    );

    expect(() => service.download(2983, 'documento.pdf'),
        throwsA(isA<GedDownloadException>()));
  });

  test('na web baixa pelo navegador, sem path_provider', () async {
    String? baixado;

    final service = GedDownloadService(
      request: (_, __) async => http.Response('pdf-real', 200),
      web: true,
      temporaryDirectory: () => throw StateError('path_provider nao existe na web'),
      browserDownload: (bytes, fileName, mimeType) async => baixado =
          '${String.fromCharCodes(bytes)}|$fileName|$mimeType',
    );

    expect(await service.download(221, '112026 HOLERITE.pdf'),
        '112026 HOLERITE.pdf');
    expect(baixado, 'pdf-real|112026 HOLERITE.pdf|application/pdf');
  });
}
