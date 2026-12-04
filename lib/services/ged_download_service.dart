import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../helpers/download_helper.dart';
import '../utils/api_links.dart';
import '../utils/ged_file_type.dart';
import '../utils/tenant_context.dart';

typedef GedDownloadRequest = Future<http.Response> Function(
  Uri uri,
  Map<String, String> headers,
);

class GedDownloadException implements Exception {
  final int statusCode;
  const GedDownloadException(this.statusCode);
  @override
  String toString() => 'Falha ao baixar arquivo (HTTP $statusCode)';
}

typedef GedBrowserDownload = Future<void> Function(
  List<int> bytes,
  String fileName,
  String mimeType,
);

class GedDownloadService {
  final GedDownloadRequest _request;
  final Future<Directory> Function() _temporaryDirectory;
  final Future<void> Function(String path, String fileName) _share;

  final bool _web;
  final GedBrowserDownload _browserDownload;

  GedDownloadService({
    GedDownloadRequest? request,
    Future<Directory> Function()? temporaryDirectory,
    Future<void> Function(String path, String fileName)? share,
    bool? web,
    GedBrowserDownload? browserDownload,
  })  : _request =
            request ?? ((uri, headers) => http.get(uri, headers: headers)),
        _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
        _share = share ?? _shareFile,
        _web = web ?? kIsWeb,
        _browserDownload = browserDownload ?? _downloadInBrowser;

  Future<String> download(int fileId, String fileName) async {
    final response = await _request(
      Uri.parse(TenantContext.applyToUrl(ApiLinks.downloadArquivo('$fileId'))),
      TenantContext.headers,
    );
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw GedDownloadException(response.statusCode);
    }
    final safeName = _safeFileName(fileName, fileId);
    // Na web (inclusive tela estreita, que usa o GED mobile) path_provider nao existe.
    if (_web) {
      await _browserDownload(
          response.bodyBytes, safeName, gedMimeTypeForFileName(safeName));
      return safeName;
    }
    final directory = await _temporaryDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(response.bodyBytes);
    await _share(file.path, safeName);
    return file.path;
  }

  static String _safeFileName(String fileName, int fileId) {
    final normalized = fileName.trim().replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    return normalized.isEmpty ? 'arquivo_$fileId' : normalized;
  }

  static Future<void> _downloadInBrowser(
          List<int> bytes, String fileName, String mimeType) =>
      downloadBytes(bytes, fileName, mimeType: mimeType);

  static Future<void> _shareFile(String path, String fileName) async {
    await Share.shareXFiles(
      [XFile(path, name: fileName)],
      sharePositionOrigin: ui.Rect.largest,
    );
  }
}
