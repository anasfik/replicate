import 'package:equatable/equatable.dart';

class PredictionUrls extends Equatable {
  final String get;
  final String cancel;
  final String? stream;
  final String? web;

  const PredictionUrls(
      {required this.get, required this.cancel, this.stream, this.web});

  factory PredictionUrls.fromJson(Map<String, dynamic> json) => PredictionUrls(
        get: json['get'] as String? ?? '',
        cancel: json['cancel'] as String? ?? '',
        stream: json['stream'] as String?,
        web: json['web'] as String?,
      );

  @override
  List<Object?> get props => [get, cancel, stream, web];
}
