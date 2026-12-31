String firstName(String? name, {String fallback = 'Your partner'}) {
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty || trimmed == 'Partner') return fallback;
  return trimmed.split(RegExp(r'\s+')).first;
}
