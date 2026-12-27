import 'dart:io';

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

  /// Pretend to be the iPhone browser, so sites send the normal page
  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) '
        'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
  };

  static Future<Directory> _folder() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/saved_poses');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String _extension(String path) {
    final dot = path.lastIndexOf('.');
    return dot < 0 ? '' : path.substring(dot).toLowerCase();
  }

  static Future<File> _newFile(String extension) async {
    final dir = await _folder();
    _counter++;
    final name =
        'pose_${DateTime.now().millisecondsSinceEpoch}_$_counter$extension';
    return File('${dir.path}/$name');
  }

  /// All saved poses, newest first
  static Future<List<File>> list() async {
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
  static Future<File> importFile(String path) async {
    var extension = _extension(path);
    if (!_imageExtensions.contains(extension)) extension = '.jpg';
    final target = await _newFile(extension);
    return File(path).copy(target.path);
  }

  /// Whether [candidate] has the same file contents as any saved pose.
  static Future<bool> containsSameImage(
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

  static Future<void> delete(File pose) async {
    if (await pose.exists()) await pose.delete();
  }

  /// Saves a photo from a link.
  /// Direct image link → saved as is.
  /// Web page (e.g. a Pinterest Pin) → uses the page's preview image (og:image).
  static Future<File> saveFromLink(String input) async {
    final uri = Uri.tryParse(input.trim());
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      throw const PoseLinkException("That doesn't look like a web link");
    }

    final client = http.Client();
    try {
      var response = await _get(client, uri);
      var type = _contentType(response);

      if (!type.startsWith('image/')) {
        final imageUrl = _findImageInPage(response.body, uri);
        if (imageUrl == null) {
          throw const PoseLinkException("Couldn't find a photo on that page");
        }
        response = await _get(client, imageUrl);
        type = _contentType(response);
        if (!type.startsWith('image/')) {
          throw const PoseLinkException("That link didn't lead to a photo");
        }
      }

      if (response.bodyBytes.length > _maxDownloadBytes) {
        throw const PoseLinkException('That photo is too large');
      }

      final extension = switch (type) {
        'image/png' => '.png',
        'image/webp' => '.webp',
        'image/gif' => '.gif',
        _ => '.jpg',
      };
      final file = await _newFile(extension);
      return file.writeAsBytes(response.bodyBytes);
    } finally {
      client.close();
    }
  }

  static Future<http.Response> _get(http.Client client, Uri uri) async {
    final response = await client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const PoseLinkException("Couldn't open that link");
    }
    return response;
  }

  /// "image/jpeg; charset=…" → "image/jpeg"
  static String _contentType(http.Response response) =>
      (response.headers['content-type'] ?? '')
          .split(';')
          .first
          .trim()
          .toLowerCase();

  /// Finds <meta property="og:image" content="…"> (or twitter:image) in a page
  static Uri? _findImageInPage(String html, Uri page) {
    final metaTag = RegExp(r'<meta\b[^>]*>', caseSensitive: false);
    const keys = ['og:image:secure_url', 'og:image', 'twitter:image'];

    for (final key in keys) {
      for (final match in metaTag.allMatches(html)) {
        final tag = match.group(0)!;
        final name = _attribute(tag, 'property') ?? _attribute(tag, 'name');
        if (name?.toLowerCase() != key) continue;

        final content = _attribute(tag, 'content');
        if (content == null || content.isEmpty) continue;

        final url = page.resolve(content.replaceAll('&amp;', '&'));
        if (url.isScheme('https') || url.isScheme('http')) return url;
      }
    }
    return null;
  }

  static String? _attribute(String tag, String name) {
    final pattern = RegExp('$name\\s*=\\s*[^"\']*["\']', caseSensitive: false);
    return pattern.firstMatch(tag)?.group(1);
  }
}
