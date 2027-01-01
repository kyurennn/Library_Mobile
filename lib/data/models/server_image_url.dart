String? serverImageUrl(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.host.isEmpty ||
      !const {'https', 'http'}.contains(uri.scheme)) {
    return null;
  }
  return uri.toString();
}
