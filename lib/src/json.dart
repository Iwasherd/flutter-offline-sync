import 'dart:convert';

/// A JSON object.
typedef JsonMap = Map<String, Object?>;

String encodeJson(JsonMap value) => jsonEncode(value);

JsonMap decodeJson(String source) =>
    Map<String, Object?>.from(jsonDecode(source) as Map);

JsonMap? decodeJsonOrNull(String? source) =>
    source == null ? null : decodeJson(source);
