dynamic toJsonCompatible(dynamic value) {
  if (value == null) return null;
  if (value is num || value is String || value is bool) return value;
  if (value is DateTime) return value.toIso8601String();

  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), toJsonCompatible(v)));
  }

  if (value is Iterable) {
    return value.map(toJsonCompatible).toList();
  }

  try {
    final json = (value as dynamic).toJson();
    return toJsonCompatible(json);
  } catch (_) {
    return value.toString();
  }
}

Map<String, dynamic> toJsonCompatibleMap(Map<String, dynamic> json) {
  return Map<String, dynamic>.from(toJsonCompatible(json) as Map);
}

