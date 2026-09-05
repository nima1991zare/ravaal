class ApiConfig {
  const ApiConfig._(this.baseUri, this.appVersion);

  static const compiledBase = String.fromEnvironment('RAVAAL_API_BASE_URL');
  static const compiledAppVersion = String.fromEnvironment(
    'RAVAAL_APP_VERSION',
    defaultValue: '0.1.0',
  );

  final Uri baseUri;
  final String appVersion;

  static ApiConfig? fromCompileTime() {
    final raw = compiledBase.trim();
    if (raw.isEmpty) return null;
    return fromValues(raw, appVersion: compiledAppVersion);
  }

  static ApiConfig fromValues(String base, {String appVersion = 'test'}) {
    final uri = Uri.tryParse(base.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw StateError('RAVAAL_API_BASE_URL must be an HTTPS origin');
    }
    final normalized = uri.path == '/' ? uri.replace(path: '') : uri;
    return ApiConfig._(normalized, appVersion);
  }

  Uri endpoint(String path) {
    final basePath = baseUri.path.endsWith('/')
        ? baseUri.path.substring(0, baseUri.path.length - 1)
        : baseUri.path;
    return baseUri.replace(path: '$basePath$path');
  }
}
