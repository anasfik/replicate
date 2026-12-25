import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../exceptions/missing_api_key_exception.dart';
import '../exceptions/replicate_exception.dart';
import 'builder/headers.dart';
import '../utils/logger.dart';

typedef JsonObject = Map<String, dynamic>;

/// A scoped transport. No global client or API token is shared between
/// independently configured clients.
class ReplicateHttpClient {
  final http.Client client;
  final bool _ownsClient;
  final String? _apiToken;
  final Uri baseUri;
  final Duration timeout;

  ReplicateHttpClient({
    String? apiToken,
    http.Client? client,
    Uri? baseUri,
    this.timeout = const Duration(seconds: 90),
  })  : _ownsClient = client == null,
        client = client ?? http.Client(),
        _apiToken = apiToken,
        baseUri = baseUri ?? Uri.parse('https://api.replicate.com/v1/') {
    if (!this.baseUri.hasAuthority ||
        (this.baseUri.scheme != 'https' &&
            !(apiToken == null &&
                this.baseUri.scheme == 'http' &&
                const {'localhost', '127.0.0.1', '::1', '10.0.2.2'}
                    .contains(this.baseUri.host))) ||
        this.baseUri.userInfo.isNotEmpty ||
        this.baseUri.hasQuery ||
        this.baseUri.hasFragment) {
      throw ArgumentError(
          'baseUri must be a clean HTTPS API base URL (HTTP is allowed only for a tokenless local proxy).');
    }
    if (apiToken != null && apiToken.trim().isEmpty) {
      throw MissingApiKeyException('A non-empty API token is required.');
    }
    if (timeout <= Duration.zero) throw ArgumentError.value(timeout);
  }

  factory ReplicateHttpClient.legacy() {
    final token = HeaderBuilder.apiKey;
    if (token == null || token.trim().isEmpty) {
      throw MissingApiKeyException(
          'Set Replicate.apiKey or construct a ReplicateClient.');
    }
    return ReplicateHttpClient(apiToken: token);
  }

  Uri endpoint(List<String> segments, [Map<String, String>? query]) {
    if (segments.any((s) => s.isEmpty || s == '.' || s == '..')) {
      throw ArgumentError('API path segments cannot be empty or dot segments.');
    }
    final prefix = baseUri.pathSegments.where((s) => s.isNotEmpty);
    return baseUri.replace(
      pathSegments: [...prefix, ...segments],
      queryParameters: query == null || query.isEmpty ? null : query,
    );
  }

  bool _sameOrigin(Uri uri) =>
      uri.hasAuthority &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.origin == baseUri.origin;
  bool _inApiBase(Uri uri) {
    final prefix = baseUri.pathSegments.where((s) => s.isNotEmpty).toList();
    final parts = uri.pathSegments;
    return parts.length >= prefix.length &&
        List.generate(prefix.length, (i) => prefix[i] == parts[i])
            .every((e) => e);
  }

  void _validateApiUrl(Uri uri) {
    if (!uri.hasAuthority ||
        !_sameOrigin(uri) ||
        !_inApiBase(uri) ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw ArgumentError(
          'Refusing an API URL outside the configured API base.');
    }
  }

  /// Continuation URLs are treated as opaque but must stay within the API base.
  Uri continuation(String link) {
    final base = baseUri.path.endsWith('/')
        ? baseUri
        : baseUri.replace(path: '${baseUri.path}/');
    final uri = base.resolve(link);
    _validateApiUrl(uri);
    return uri;
  }

  Map<String, String> _headers({
    bool json = false,
    String accept = 'application/json',
    Map<String, String>? extras,
    bool authenticate = true,
  }) =>
      {
        if (authenticate && _apiToken != null)
          'Authorization': 'Bearer $_apiToken',
        'Accept': accept,
        if (json) 'Content-Type': 'application/json',
        ...?extras,
      };

  Future<http.Response> _perform(http.BaseRequest request) async {
    // Never follow API redirects with credentials or retry chargeable POSTs.
    request.followRedirects = false;
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(timeout);
    ReplicateLogger.logRequest(request.method, response.statusCode);
    _check(response);
    return response;
  }

  void _check(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    String? message;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map) {
        final detail =
            decoded['detail'] ?? decoded['error'] ?? decoded['title'];
        if (detail is String) message = detail;
        if (detail is Map && detail['message'] is String) {
          message = detail['message'] as String;
        }
      }
    } on FormatException {
      // A gateway can return non-JSON errors; keep status even then.
    }
    throw ReplicateException(
      message: message ?? 'Replicate HTTP request failed',
      statsCode: response.statusCode,
      retryAfter: response.headers['retry-after'],
      requestId: response.headers['x-request-id'],
    );
  }

  Future<http.Response> _request(
    String method,
    Uri uri, {
    JsonObject? body,
    Map<String, String>? headers,
    String accept = 'application/json',
    bool authenticate = true,
  }) {
    _validateApiUrl(uri);
    final request = http.Request(method, uri)
      ..headers.addAll(_headers(
          json: body != null,
          extras: headers,
          accept: accept,
          authenticate: authenticate));
    if (body != null) request.body = jsonEncode(body);
    return _perform(request);
  }

  dynamic _decode(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  JsonObject _object(http.Response response) {
    final decoded = _decode(response);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
          'Replicate API returned a non-object JSON response.');
    }
    return decoded;
  }

  Future<JsonObject> object(
    String method,
    List<String> path, {
    JsonObject? body,
    Map<String, String>? query,
    Map<String, String>? headers,
  }) async =>
      _object(await _request(method, endpoint(path, query),
          body: body, headers: headers));

  Future<JsonObject> getContinuation(String link) async =>
      _object(await _request('GET', continuation(link)));

  Future<List<dynamic>> array(List<String> path) async {
    final decoded = _decode(await _request('GET', endpoint(path)));
    if (decoded is! List<dynamic>) {
      throw const FormatException('Expected a JSON array.');
    }
    return decoded;
  }

  Future<String> text(List<String> path) async => utf8.decode(
      (await _request('GET', endpoint(path), accept: 'text/plain')).bodyBytes);

  Future<void> delete(List<String> path) async {
    await _request('DELETE', endpoint(path));
  }

  /// Downloads a signed URL in the API base, without adding the API token.
  Future<Uint8List> signedDownload(String url) async =>
      (await _request('GET', continuation(url),
              accept: 'application/octet-stream', authenticate: false))
          .bodyBytes;

  Future<JsonObject> upload({
    required List<int> bytes,
    required String filename,
    String? contentType,
    JsonObject? metadata,
  }) async {
    final request = http.MultipartRequest('POST', endpoint(['files']))
      ..headers.addAll(_headers())
      ..files.add(http.MultipartFile.fromBytes('content', bytes,
          filename: filename,
          contentType:
              contentType == null ? null : MediaType.parse(contentType)));
    request.fields['filename'] = filename;
    if (contentType != null) request.fields['type'] = contentType;
    if (metadata != null) request.fields['metadata'] = jsonEncode(metadata);
    return _object(await _perform(request));
  }

  /// Streaming URLs are capabilities returned by the API. Attach credentials
  /// only to the documented authenticated Replicate streaming endpoint.
  Future<http.StreamedResponse> openStream(String url) async {
    final uri = Uri.parse(url);
    const streamHosts = {
      'stream.replicate.com',
      'streaming.api.replicate.com',
      'api.replicate.com',
    };
    final trusted = _sameOrigin(uri) && _inApiBase(uri) ||
        _apiToken != null &&
            uri.scheme == 'https' &&
            streamHosts.contains(uri.host) &&
            uri.port == 443;
    if (!uri.hasAuthority ||
        !trusted ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw ArgumentError('Untrusted prediction stream URL.');
    }
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['Accept'] = 'text/event-stream';
    if (_apiToken != null &&
        uri.scheme == 'https' &&
        uri.port == 443 &&
        (uri.host == 'streaming.api.replicate.com' ||
            uri.host == 'api.replicate.com')) {
      request.headers['Authorization'] = 'Bearer $_apiToken';
    }
    final response = await client.send(request).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // Drain so the HTTP client can release the connection.
      _check(await http.Response.fromStream(response).timeout(timeout));
    }
    if (!(response.headers['content-type'] ?? '')
        .toLowerCase()
        .startsWith('text/event-stream')) {
      await response.stream.drain<void>().timeout(timeout);
      throw const FormatException('Expected a server-sent event stream.');
    }
    return response;
  }

  void close() {
    if (_ownsClient) client.close();
  }
}
