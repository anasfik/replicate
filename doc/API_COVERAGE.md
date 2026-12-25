# HTTP API coverage audit

The [official machine-readable Replicate OpenAPI schema](https://api.replicate.com/openapi.json) was fetched 2026-12-25. It declares 26 paths and 36 HTTP operations (GET, POST, PATCH, DELETE, PUT counted by method). The SHA-256 of the fetched schema was `4500bf86453ef1ab65a9e133929ce97f468cff9aa62ab7512d00fd588abb8b39`. This is a point-in-time routing audit, not a guarantee of every model-specific schema or real service behavior.

The Dart client maps the operations below. Regression tests exercise routes using mocked HTTP requests; no live API token or paid operation is used.

| Method | Path (relative to /v1) | Client method |
| --- | --- | --- |
| GET | `/account` | `account()` |
| GET | `/collections` | `collections.list()` |
| GET | `/collections/{collection_slug}` | `collections.get(slug)` |
| GET | `/deployments` | `deployments.list()` |
| POST | `/deployments` | `deployments.create(...)` |
| DELETE | `/deployments/{deployment_owner}/{deployment_name}` | `deployments.delete(...)` |
| GET | `/deployments/{deployment_owner}/{deployment_name}` | `deployments.get(...)` |
| PATCH | `/deployments/{deployment_owner}/{deployment_name}` | `deployments.update(...)` |
| POST | `/deployments/{deployment_owner}/{deployment_name}/predictions` | `predictions.createForDeployment(...)` |
| GET | `/files` | `files.list()` |
| POST | `/files` | `files.create(...)` |
| DELETE | `/files/{file_id}` | `files.delete(id)` |
| GET | `/files/{file_id}` | `files.get(id)` |
| GET | `/files/{file_id}/download` | `files.download(signedUrl)` |
| GET | `/hardware` | `hardware()` |
| GET | `/models` | `models.list(...)` |
| POST | `/models` | `models.create(...)` |
| DELETE | `/models/{model_owner}/{model_name}` | `models.deleteModel(...)` |
| GET | `/models/{model_owner}/{model_name}` | `models.get(...)` |
| PATCH | `/models/{model_owner}/{model_name}` | `models.update(...)` |
| GET | `/models/{model_owner}/{model_name}/examples` | `models.examples(...)` |
| POST | `/models/{model_owner}/{model_name}/predictions` | `predictions.createForModel(...)` |
| GET | `/models/{model_owner}/{model_name}/readme` | `models.readme(...)` |
| GET | `/models/{model_owner}/{model_name}/versions` | `models.versions(...)` |
| DELETE | `/models/{model_owner}/{model_name}/versions/{version_id}` | `models.delete(...)` |
| GET | `/models/{model_owner}/{model_name}/versions/{version_id}` | `models.version(...)` |
| POST | `/models/{model_owner}/{model_name}/versions/{version_id}/trainings` | `trainings.create(...)` |
| GET | `/predictions` | `predictions.list(...)` |
| POST | `/predictions` | `predictions.create(...)` |
| GET | `/predictions/{prediction_id}` | `predictions.get(id: ...)` |
| POST | `/predictions/{prediction_id}/cancel` | `predictions.cancel(...) / cancelPrediction(...)` |
| GET | `/search` | `search(...)` |
| GET | `/trainings` | `trainings.list()` |
| GET | `/trainings/{training_id}` | `trainings.get(id)` |
| POST | `/trainings/{training_id}/cancel` | `trainings.cancel(id)` |
| GET | `/webhooks/default/secret` | `defaultWebhookSecret()` |

## Non-HTTP behavior and remaining boundaries

- Polling retries only through explicit repeated GETs while subscribed; no chargeable mutation is replayed. HTTP timeout is not a server-side cancel.
- SSE is based on the [separate streaming guide](https://replicate.com/docs/topics/predictions/streaming/), and is not included in the 36-operation count. Supported model events output/error/done, wire framing, premature EOF and timeout are mock-tested. The legacy documented authenticated stream host is allowlisted; signed stream URLs omit the provider token. Proxy mode requires same-origin stream URLs and server implementation.
- Account credentials, actual provider CORS policy and authenticated live model calls were not tested or used. Browser JS compilation is not a real Flutter device/browser service integration test. Older buffered browser HTTP transports cannot guarantee progressive delivery; browser SSE requires a streaming-capable HTTP client and an unbuffered backend.
- Prediction/model/version/collection objects are typed; the remaining resources expose JSON objects. File operations are buffered in memory; no large streaming upload/download, generalized output-file wrapper, webhook signature verifier or automatic SSE reconnection is offered.
- Webhooks are submitted in prediction/training requests; validation of incoming webhook signatures remains the consuming backend's responsibility.
- Provider limits, retention, resource permissions and model availability remain provider-controlled.

## Existing issue mapping

| Issue | Change | Verification |
| --- | --- | --- |
| #2 log decoding | Nullable logs converted without invalid map casts | Mock fixture, null logs |
| #3 Flutter dependency conflict | Dart 3.3+ / http 1.x; meta range permits 1.8.x rather than forcing 1.9+; no overrides | Modern Dart dependency resolution; old 2023 Flutter toolchain intentionally unsupported |
| #4 prediction-create null cast | Nullable response data, correct HTTP error handling, model errors distinct from HTTP errors | Mock create/get, absent metrics/input, model failure |
| #5 empty stream | Restore polling with cancellation, terminal completion, status filters; add true SSE | Polling/timeout/subscription and SSE framing/error tests |
| #7 localhost CORS | Remove VM-only transport import, add tokenless same-origin backend proxy mode and secure documentation | Mock proxy + JS compile; actual CORS requires the user's backend, not a package-level workaround |
| #8 metrics cast | Empty metrics while in flight, numeric conversion and total time | Mock int/double/null fixture |

Issue reports may describe provider behavior not reproduced against the live service. Keep issues open until review and release verification.
