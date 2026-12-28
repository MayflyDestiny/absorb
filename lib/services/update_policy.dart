class UpdateReleaseAsset {
  final String name;
  final String downloadUrl;

  /// What GitHub lists for the file, when it says: its size in bytes and its
  /// SHA-256 as lowercase hex.
  final int? size;
  final String? sha256;

  const UpdateReleaseAsset({
    required this.name,
    required this.downloadUrl,
    this.size,
    this.sha256,
  });
}

/// The Windows installer among a release's files.
UpdateReleaseAsset? selectWindowsUpdateAsset(List<UpdateReleaseAsset> assets) {
  for (final asset in assets) {
    if (asset.name.toLowerCase().endsWith('-windows-setup.exe')) return asset;
  }
  return null;
}

/// Whether [url] is a file of one of [repo]'s own releases on GitHub. The
/// Windows app runs what it downloads, so nothing else is accepted.
bool isReleaseDownloadUrl(String url, String repo) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host != 'github.com') return false;
  return uri.path.startsWith('/$repo/releases/download/');
}

/// The hex out of GitHub's "sha256:<hex>" asset digest, null for anything else.
String? sha256FromAssetDigest(Object? digest) {
  if (digest is! String) return null;
  final m = RegExp(r'^sha256:([0-9a-f]{64})$', caseSensitive: false).firstMatch(digest.trim());
  return m?.group(1)!.toLowerCase();
}

const supportedAndroidUpdateAbis = <String>{
  'armeabi-v7a',
  'arm64-v8a',
  'x86_64',
};

/// The GMS-free release uses the same Android ABI tokens as the
/// Google-services one and is separated solely by the `-fdroid-` filename
/// marker. Older releases used ELF architecture names (`aarch64`, `armv7`,
/// `amd64`), so both spellings stay accepted for fdroid lookups. Installing
/// the wrong flavor would put Google Play Services back on a device that asked
/// not to have them.
const fdroidAbiTokens = <String, List<String>>{
  'armeabi-v7a': ['armeabi-v7a', 'armv7'],
  'arm64-v8a': ['arm64-v8a', 'aarch64'],
  'x86_64': ['x86_64', 'amd64'],
};

UpdateReleaseAsset? selectAndroidUpdateAsset({
  required List<UpdateReleaseAsset> assets,
  required List<String> supportedAbis,
  bool fdroid = false,
}) {
  final apks = assets
      .where((asset) => asset.name.toLowerCase().endsWith('.apk'))
      .where((asset) => _isFdroidAsset(asset.name) == fdroid)
      .toList();

  for (final abi in supportedAbis.map((value) => value.toLowerCase())) {
    if (!supportedAndroidUpdateAbis.contains(abi)) continue;
    final tokens = fdroid ? fdroidAbiTokens[abi]! : [abi];
    for (final asset in apks) {
      if (tokens.any((token) => _hasFilenameToken(asset.name, token))) {
        return asset;
      }
    }
  }

  final universalTokens = fdroid
      ? const ['all-universal', 'universal', 'all']
      : const ['all-universal', 'universal'];
  for (final asset in apks) {
    if (universalTokens.any((token) => _hasFilenameToken(asset.name, token))) {
      return asset;
    }
  }

  if (apks.length == 1 && !_isAbiSpecific(apks.single.name, fdroid)) {
    return apks.single;
  }
  return null;
}

String currentUpdateVersion({
  required String versionName,
  required String packageBuildNumber,
  int? baseBuildNumber,
}) {
  final build = baseBuildNumber != null && baseBuildNumber > 0
      ? baseBuildNumber.toString()
      : packageBuildNumber;
  return '$versionName+$build';
}

int compareUpdateVersions(String a, String b) {
  final (aSem, aBuild) = _parseVersion(a);
  final (bSem, bBuild) = _parseVersion(b);
  for (int i = 0; i < 3; i++) {
    if (aSem[i] != bSem[i]) return aSem[i] - bSem[i];
  }
  if (aBuild != null || bBuild != null) {
    final aB = aBuild ?? 0;
    final bB = bBuild ?? 0;
    if (aB != bB) return aB - bB;
  }
  return 0;
}

String androidUpdatePackageLabel(UpdateReleaseAsset asset) {
  var packageKind = 'Universal';
  for (final entry in fdroidAbiTokens.entries) {
    if (entry.value.any((token) => _hasFilenameToken(asset.name, token))) {
      packageKind = entry.key;
      break;
    }
  }

  // Tolerant on purpose: the flavor infix sits between the build number and
  // the package kind, but old assets put -pre there (fdroid prereleases) and
  // new ones carry -gms, while -pre also trails the package kind. The
  // "all-universal" spelling only ever precedes "universal", so list it first.
  final build = RegExp(
    r'-(\d+)(?:-pre)?(?:-fdroid|-gms)?-(?:all-universal|universal|all|armeabi-v7a|armv7|arm64-v8a|aarch64|x86_64|amd64)(?:-pre)?\.apk$',
    caseSensitive: false,
  ).firstMatch(asset.name)?.group(1);
  return build == null
      ? '$packageKind APK'
      : '$packageKind APK • build $build';
}

bool _isFdroidAsset(String name) => _hasFilenameToken(name, 'fdroid');

bool _isAbiSpecific(String name, bool fdroid) {
  final tokens = fdroid
      ? [
          ...supportedAndroidUpdateAbis,
          ...fdroidAbiTokens.values.expand((entry) => entry),
        ]
      : supportedAndroidUpdateAbis.toList();
  return tokens.any((token) => _hasFilenameToken(name, token));
}

bool _hasFilenameToken(String filename, String token) {
  final pattern = RegExp(
    '(^|[-_.])${RegExp.escape(token)}(?=[-_.]|\$)',
    caseSensitive: false,
  );
  return pattern.hasMatch(filename);
}

(List<int>, int?) _parseVersion(String version) {
  final sem = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(version);
  final parts = [
    for (var i = 1; i <= 3; i++) int.parse(sem?.group(i) ?? '0'),
  ];
  final build = RegExp(r'[-+](\d+)$').firstMatch(version);
  return (parts, build == null ? null : int.parse(build.group(1)!));
}
