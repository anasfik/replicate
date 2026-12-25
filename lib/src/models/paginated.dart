import '../exceptions/exceptions.dart';
import '../network/http_client.dart';

/// A page of results with opaque API continuation URLs.
class ReplicatePage<T> {
  final List<T> results;
  final String? nextApiUrl;
  final String? previousApiUrl;
  final Future<ReplicatePage<T>> Function(String) _load;

  ReplicatePage._(
      this.results, this.nextApiUrl, this.previousApiUrl, this._load);

  factory ReplicatePage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) decode,
    ReplicateHttpClient transport,
  ) {
    final items = json['results'];
    if (items is! List) {
      throw const FormatException('Expected paginated results.');
    }
    return ReplicatePage._(
      List.unmodifiable(
          items.map((item) => decode(item as Map<String, dynamic>))),
      json['next'] as String?,
      json['previous'] as String?,
      (url) async => ReplicatePage.fromJson(
          await transport.getContinuation(url), decode, transport),
    );
  }

  bool get hasNextPage => nextApiUrl != null;
  bool get hasPreviousPage => previousApiUrl != null;
  Future<ReplicatePage<T>> next() async {
    final url = nextApiUrl;
    if (url == null) throw const NoNextPageException();
    return _load(url);
  }

  Future<ReplicatePage<T>> previous() async {
    final url = previousApiUrl;
    if (url == null) throw const NoPreviousPageException();
    return _load(url);
  }
}
