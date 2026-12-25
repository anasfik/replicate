/// Compatibility holder for the legacy singleton.
class HeaderBuilder {
  static String? apiKey;

  static Map<String, String> build([bool includeContentType = false]) => {
        if (apiKey != null) 'Authorization': 'Bearer $apiKey',
        'Accept': 'application/json',
        if (includeContentType) 'Content-Type': 'application/json',
      };
  HeaderBuilder._();
}
