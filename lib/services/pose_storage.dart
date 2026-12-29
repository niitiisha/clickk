import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:html/parser.dart' as html;

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// NEW: SAVED POSES: shown to the user when a link can't be saved
class PoseLinkException implements Exception {
  const PoseLinkException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// NEW: SAVED POSES: reads and writes pose photos in Click's own folder.
/// The folder is private to Click and stays until the app is deleted.
class PoseStorage {
  final String? accountId;
  final Directory? documents;
  const PoseStorage({this.accountId, this.documents});

  static const _imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.heic',
  };
  static const _maxDownloadBytes = 25 * 1024 * 1024; // 25 MB limit
  static int _counter =
      0; // Keeps file names unique within the same millisecond

  Future<Directory> _folder() async {
    final docs = documents ?? await getApplicationDocumentsDirectory();
    final owner = accountId;
    final root = owner == null
        ? docs.path
        : '${docs.path}/accounts/${Uri.encodeComponent(owner)}';
    final dir = Directory('$root/saved_poses');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String _extension(String path) {
    final dot = path.lastIndexOf('.');
    return dot < 0 ? '' : path.substring(dot).toLowerCase();
  }

  Future<File> _newFile(String extension) async {
    final dir = await _folder();
    _counter++;
    final name =
        'pose_${DateTime.now().millisecondsSinceEpoch}_$_counter$extension';
    return File('${dir.path}/$name');
  }

  Future<String> stage(String id, List<int> bytes) async {
    if (id.contains('/') ||
        id.contains('\\') ||
        !_imageExtensions.contains(_extension(id)))
      throw const FormatException();
    final file = File('${(await _folder()).path}/$id.partial');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  void finish(String id, String path) {
    final file = File(path);
    if (file.uri.pathSegments.last != '$id.partial')
      throw const FormatException();
    file.renameSync(path.substring(0, path.length - 8));
  }

  /// All saved poses, newest first
  Future<List<File>> list() async {
    final dir = await _folder();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => _imageExtensions.contains(_extension(f.path)))
        .toList();
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  /// Copies a photo (e.g. from the Photos picker) into the folder
  Future<File> importFile(String path) async {
    var extension = _extension(path);
    if (!_imageExtensions.contains(extension)) extension = '.jpg';
    final target = await _newFile(extension);
    return File(path).copy(target.path);
  }

  /// Whether [candidate] has the same file contents as any saved pose.
  Future<bool> containsSameImage(
    File candidate, {
    Iterable<File> additional = const [],
  }) async {
    final candidateLength = await candidate.length();
    final candidateHandle = await candidate.open();
    const chunkSize = 64 * 1024;

    try {
      for (final savedPose in [...await list(), ...additional]) {
        if (candidate.path == savedPose.path) return true;
        if (await savedPose.length() != candidateLength) continue;

        final savedHandle = await savedPose.open();
        try {
          await candidateHandle.setPosition(0);
          var remaining = candidateLength;

          while (remaining > 0) {
            final bytesToRead = remaining < chunkSize ? remaining : chunkSize;
            final candidateBytes = await candidateHandle.read(bytesToRead);
            final savedBytes = await savedHandle.read(bytesToRead);
            if (candidateBytes.isEmpty ||
                candidateBytes.length != savedBytes.length) {
              break;
            }

            var matches = true;
            for (var i = 0; i < candidateBytes.length; i++) {
              if (candidateBytes[i] != savedBytes[i]) {
                matches = false;
                break;
              }
            }
            if (!matches) break;

            remaining -= candidateBytes.length;
          }

          if (remaining == 0) return true;
        } finally {
          await savedHandle.close();
        }
      }

      return false;
    } finally {
      await candidateHandle.close();
    }
  }

  Future<void> delete(File pose) async {
    if (pose.parent.path != (await _folder()).path)
      throw ArgumentError('Outside current library');
    if (await pose.exists()) await pose.delete();
  }

  static String extractLink(String text) {
    final trimmed = text.trim();
    final match = RegExp(
      r'https?://[^\s<>"“”]+',
      caseSensitive: false,
    ).firstMatch(trimmed);
    return match?.group(0)?.replaceFirst(RegExp(r'[.,!;]+$'), '') ?? trimmed;
  }

  Future<File> saveFromLink(String input, {http.Client? client}) async {
    if (accountId == null)
      throw const PoseLinkException('Sign in to import a linked pose.');
    final url = Uri.tryParse(extractLink(input));
    if (url == null ||
        url.host.isEmpty ||
        !['https', 'http'].contains(url.scheme))
      throw const PoseLinkException('Enter a full photo link.');
    final session = client ?? http.Client();
    try {
      final result = await _download(
        session,
        url,
      ).timeout(const Duration(seconds: 30));
      final file = await _newFile(result.extension);
      return await file.writeAsBytes(result.bytes);
    } on TimeoutException {
      throw const PoseLinkException(
        'The site took too long. Try again or use a direct photo link.',
      );
    } on http.ClientException {
      throw const PoseLinkException(
        'Could not reach the site. Check your connection or try another link.',
      );
    } finally {
      if (client == null) session.close();
    }
  }

  Future<({Uint8List bytes, String extension})> _download(
    http.Client client,
    Uri url,
  ) async {
    var uri = url;
    var pageSeen = false;
    for (var hop = 0; hop < 10; hop++) {
      if (!['https', 'http'].contains(uri.scheme) ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty)
        break;
      final request = http.Request('GET', uri)..followRedirects = false;
      request.headers['Accept'] =
          'image/jpeg,image/png,image/webp,image/gif,text/html,*/*;q=0.5';
      final reply = await client.send(request);
      final location = reply.headers['location'];
      if (reply.statusCode >= 300 &&
          reply.statusCode < 400 &&
          location != null) {
        await reply.stream.listen(null).cancel();
        uri = uri.resolve(location);
        continue;
      }
      if (reply.statusCode < 200 || reply.statusCode >= 300) {
        await reply.stream.listen(null).cancel();
        if ([401, 403, 429].contains(reply.statusCode))
          throw const PoseLinkException(
            'This site restricted access. Try a public image link or Add local photos.',
          );
        throw PoseLinkException(
          'The site returned ${reply.statusCode}. Check that the link is public.',
        );
      }
      final body = BytesBuilder(copy: false);
      await for (final chunk in reply.stream) {
        if (body.length + chunk.length > _maxDownloadBytes)
          throw const PoseLinkException('Choose an image under 25 MB.');
        body.add(chunk);
      }
      final bytes = body.takeBytes();
      final ext = _format(bytes);
      if (ext != null) return (bytes: bytes, extension: ext);
      if (pageSeen || bytes.isEmpty || bytes.length > 5 * 1024 * 1024) break;
      pageSeen = true;
      final doc = html.parse(utf8.decode(bytes, allowMalformed: true));
      final base = uri.resolve(
        doc.querySelector('base[href]')?.attributes['href'] ?? '',
      );
      String? source;
      for (final key in [
        'og:image:secure_url',
        'og:image',
        'og:image:url',
        'twitter:image',
        'twitter:image:src',
        'image',
      ]) {
        for (final element in doc.querySelectorAll('meta')) {
          final attrs = element.attributes;
          final prop = attrs['property'] ?? attrs['name'] ?? attrs['itemprop'];
          final value = attrs['content']?.trim();
          if (prop?.toLowerCase() == key && value != null && value.isNotEmpty) {
            source = value;
            break;
          }
        }
        if (source != null) break;
      }
      source ??= doc.querySelector('link[rel="image_src"]')?.attributes['href'];
      final images = doc.querySelectorAll('img[src]');
      if (source == null && images.length == 1)
        source = images.single.attributes['src'];
      if (source == null || source.isEmpty) break;
      uri = base.resolve(source);
    }
    throw const PoseLinkException(
      'No downloadable photo found. Try a direct image URL or Add local photos.',
    );
  }

  static String? _format(Uint8List b) {
    if (b.length < 12) return null;
    if (b[0] == 255 && b[1] == 216 && b[2] == 255) return '.jpg';
    if (b[0] == 137 && String.fromCharCodes(b, 1, 4) == 'PNG') return '.png';
    if (String.fromCharCodes(b, 0, 3) == 'GIF') return '.gif';
    if (String.fromCharCodes(b, 0, 4) == 'RIFF' &&
        String.fromCharCodes(b, 8, 12) == 'WEBP')
      return '.webp';
    if (String.fromCharCodes(b, 4, 8) == 'ftyp' &&
        ['heic', 'heix'].contains(String.fromCharCodes(b, 8, 12)))
      return '.heic';
    return null;
  }
}
