/// Canonical ABS direct-play track URL rules shared by the player, the session
/// cache and the URL builder.
///
/// A direct-play track is identified only by its server-relative file path
/// (`.../api/items/<itemId>/file/<ino>`). Hosts and `?token=` credentials
/// belong to the moment a source or request is built, never to cached track
/// descriptors: caching an absolute URL bakes in the host of the server that
/// happened to be active, and its token expires at the next rotation.
final RegExp _absItemFilePattern = RegExp(
  r'/api/items/[^/?#]+/file/[^/?#]+',
);

/// The server-relative path of [url] when it addresses an ABS item file
/// (`.../api/items/<itemId>/file/<ino>`), for relative or absolute URLs alike.
/// Returns null for external/CDN URLs, transcodes (HLS manifests) and other
/// paths. Query and fragment are not part of the returned path.
String? absItemFilePath(String url) {
  if (url.isEmpty) return null;
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final path = uri.path;
  if (path.isEmpty || !_absItemFilePattern.hasMatch(path)) return null;
  return path;
}

bool isAbsItemFileUrl(String url) => absItemFilePath(url) != null;

/// Reduces an ABS item-file URL to its canonical relative form:
/// - absolute URLs (including an older server host or the current one) keep
///   only their path: no host, no fragment, no `token` and no other query;
/// - relative URLs keep their path and non-token query parameters, dropping
///   `token`;
/// - non-ABS URLs (external CDN/direct sources, HLS manifests) are returned
///   unchanged.
String canonicalAbsTrackUrl(String url) {
  final path = absItemFilePath(url);
  if (path == null) return url;
  final uri = Uri.parse(url);
  if (uri.hasAuthority) return path;
  if (!uri.queryParameters.containsKey('token')) return url;
  final params = Map<String, dynamic>.from(uri.queryParametersAll)
    ..remove('token');
  if (params.isEmpty) {
    return path + (uri.hasFragment ? '#${uri.fragment}' : '');
  }
  return uri.replace(queryParameters: params).toString();
}
