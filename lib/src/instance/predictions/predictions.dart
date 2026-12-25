import 'dart:async';
import '../../base/predictions_base.dart';
import '../../models/paginated.dart';
import '../../models/predictions/fetched_prediction.dart';
import '../../models/predictions/prediction.dart';
import '../../models/predictions/stream_event.dart';
import '../../network/http_client.dart';
import '../../utils/enum.dart';

class ReplicatePrediction implements ReplicatePredictionBase {
  final ReplicateHttpClient _http;
  ReplicatePrediction([ReplicateHttpClient? transport])
      : _http = transport ?? ReplicateHttpClient.legacy();

  @override
  Future<Map<String, dynamic>> cancel({required String id}) =>
      _http.object('POST', ['predictions', id, 'cancel']);

  Future<Prediction> cancelPrediction({required String id}) async =>
      Prediction.fromJson(await cancel(id: id));

  @override
  Future<Prediction> create({
    required String version,
    required Map<String, dynamic> input,
    String? webhook,
    List<String>? webhookEventsFilter,
    bool wait = false,
    int? waitSeconds,
    String? cancelAfter,
  }) {
    if (version.isEmpty) throw ArgumentError.value(version);
    return _create(['predictions'], input,
        version: version,
        webhook: webhook,
        webhookEventsFilter: webhookEventsFilter,
        wait: wait,
        waitSeconds: waitSeconds,
        cancelAfter: cancelAfter);
  }

  /// Dedicated official-model endpoint; no version is required.
  Future<Prediction> createForModel({
    required String modelOwner,
    required String modelName,
    required Map<String, dynamic> input,
    String? webhook,
    List<String>? webhookEventsFilter,
    bool wait = false,
    int? waitSeconds,
    String? cancelAfter,
  }) =>
      _create(['models', modelOwner, modelName, 'predictions'], input,
          webhook: webhook,
          webhookEventsFilter: webhookEventsFilter,
          wait: wait,
          waitSeconds: waitSeconds,
          cancelAfter: cancelAfter);

  Future<Prediction> createForDeployment({
    required String deploymentOwner,
    required String deploymentName,
    required Map<String, dynamic> input,
    String? webhook,
    List<String>? webhookEventsFilter,
    bool wait = false,
    int? waitSeconds,
    String? cancelAfter,
  }) =>
      _create(['deployments', deploymentOwner, deploymentName, 'predictions'],
          input,
          webhook: webhook,
          webhookEventsFilter: webhookEventsFilter,
          wait: wait,
          waitSeconds: waitSeconds,
          cancelAfter: cancelAfter);

  Future<Prediction> _create(
    List<String> path,
    Map<String, dynamic> input, {
    String? version,
    String? webhook,
    List<String>? webhookEventsFilter,
    bool wait = false,
    int? waitSeconds,
    String? cancelAfter,
  }) async {
    if (waitSeconds != null && (waitSeconds < 1 || waitSeconds > 60)) {
      throw ArgumentError.value(
          waitSeconds, 'waitSeconds', 'Expected 1–60 seconds');
    }
    if (webhookEventsFilter != null && webhook == null) {
      throw ArgumentError('webhookEventsFilter requires a webhook URL.');
    }
    final response = await _http.object(
      'POST',
      path,
      body: {
        if (version != null) 'version': version,
        'input': input,
        if (webhook != null) 'webhook': webhook,
        if (webhookEventsFilter != null)
          'webhook_events_filter': webhookEventsFilter,
      },
      headers: {
        if (waitSeconds != null)
          'Prefer': 'wait=$waitSeconds'
        else if (wait)
          'Prefer': 'wait',
        if (cancelAfter != null) 'Cancel-After': cancelAfter,
      },
    );
    return Prediction.fromJson(response);
  }

  @override
  Future<FetchedPrediction> get({required String id}) async =>
      FetchedPrediction.fromJson(
          await _http.object('GET', ['predictions', id]));

  Future<ReplicatePage<Prediction>> list({
    DateTime? createdAfter,
    DateTime? createdBefore,
    String? source,
  }) async =>
      ReplicatePage.fromJson(
          await _http.object('GET', [
            'predictions'
          ], query: {
            if (createdAfter != null)
              'created_after': createdAfter.toUtc().toIso8601String(),
            if (createdBefore != null)
              'created_before': createdBefore.toUtc().toIso8601String(),
            if (source != null) 'source': source,
          }),
          Prediction.fromJson,
          _http);

  /// Immediate first fetch, then non-overlapping polling. Canceling a
  /// subscription cancels the pending timer; any already in-flight request
  /// is ignored. Errors terminate rather than silently retrying.
  @override
  Stream<Prediction> snapshots({
    required String id,
    Duration pollingInterval = const Duration(seconds: 3),
    bool shouldTriggerOnlyStatusChanges = true,
    bool stopPollingRequestsOnPredictionTermination = true,
  }) {
    if (pollingInterval <= Duration.zero) {
      throw ArgumentError.value(pollingInterval);
    }
    late StreamController<Prediction> controller;
    Timer? timer;
    var stopped = false;
    var inFlight = false;
    PredictionStatus? previous;

    void stop() {
      stopped = true;
      timer?.cancel();
    }

    late Future<void> Function() poll;

    void schedule() {
      if (!stopped && !controller.isPaused && !inFlight) {
        timer?.cancel();
        timer = Timer(pollingInterval, poll);
      }
    }

    poll = () async {
      if (stopped || inFlight || controller.isPaused) return;
      inFlight = true;
      try {
        final prediction = await get(id: id);
        if (stopped) return;
        final changed = previous != prediction.status;
        if (!shouldTriggerOnlyStatusChanges || changed) {
          controller.add(prediction);
        }
        previous = prediction.status;
        if (prediction.isTerminated &&
            stopPollingRequestsOnPredictionTermination) {
          stop();
          unawaited(controller.close());
        }
      } catch (error, stack) {
        if (!stopped) {
          controller.addError(error, stack);
          stop();
          unawaited(controller.close());
        }
      } finally {
        inFlight = false;
        schedule();
      }
    };
    controller = StreamController<Prediction>(
      onListen: () {
        unawaited(poll());
      },
      onPause: () {
        timer?.cancel();
      },
      onResume: schedule,
      onCancel: stop,
    );
    return controller.stream;
  }

  Stream<PredictionStatus> statusSnapshots({
    required String id,
    Duration pollingInterval = const Duration(seconds: 3),
  }) =>
      snapshots(id: id, pollingInterval: pollingInterval).map((p) => p.status);

  Stream<String> logsSnapshots({
    required String id,
    Duration pollingInterval = const Duration(seconds: 3),
    bool shouldTriggerOnlyStatusChanges = false,
    bool stopPollingRequestsOnPredictionTermination = true,
  }) =>
      snapshots(
        id: id,
        pollingInterval: pollingInterval,
        shouldTriggerOnlyStatusChanges: shouldTriggerOnlyStatusChanges,
        stopPollingRequestsOnPredictionTermination:
            stopPollingRequestsOnPredictionTermination,
      ).map((p) => p.logs ?? '');

  /// Wait for one prediction to reach any terminal status.
  /// A local timeout stops waiting, not the remote prediction.
  Future<Prediction> waitFor(
    String id, {
    Duration pollingInterval = const Duration(seconds: 3),
    Duration timeout = const Duration(minutes: 10),
  }) async {
    if (timeout <= Duration.zero) throw ArgumentError.value(timeout);
    final completer = Completer<Prediction>();
    late final StreamSubscription<Prediction> subscription;
    final timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.completeError(
            TimeoutException('Prediction wait timed out.', timeout));
      }
    });
    subscription = snapshots(id: id, pollingInterval: pollingInterval).listen(
      (value) {
        if (value.isTerminated && !completer.isCompleted) {
          completer.complete(value);
        }
      },
      onError: (Object e, StackTrace st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.completeError(
              StateError('Polling ended before a terminal state.'));
        }
      },
    );
    try {
      return await completer.future;
    } finally {
      timer.cancel();
      await subscription.cancel();
    }
  }

  /// True SSE model output streaming, distinct from polling snapshots.
  Stream<PredictionStreamEvent> stream(Prediction prediction) async* {
    final url = prediction.urls.stream;
    if (url == null || url.isEmpty) {
      throw StateError('This prediction does not expose a stream URL.');
    }
    final response = await _http.openStream(url);
    await for (final event in PredictionStreamEvent.decode(response.stream)) {
      yield event;
      if (event.event == 'done') return;
    }
    throw const FormatException('Replicate SSE ended before a done event.');
  }
}
