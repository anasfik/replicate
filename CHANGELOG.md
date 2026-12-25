## 2.0.0 (unreleased)

- Align API authentication, endpoints, request headers and model identifiers
  with Replicate's current public OpenAPI schema.
- Introduce independently configured clients and a tokenless backend proxy.
- Fix null/removed prediction data, logs and metrics decoding; preserve HTTP
  errors separately from failed model predictions.
- Restore polling, typed terminal statuses, prediction pagination and add SSE.
- Add modern model search/metadata, deployments, trainings, files, collections,
  account, hardware and default webhook secret lookups.
- Update Dart/HTTP dependencies and replace stale live tests with deterministic
  mock-HTTP tests. No live API calls are required.
- Migration: Dart >=3.3, new terminal/unknown enum values; legacy singleton and
  statsCode/cancel APIs retained. Not published yet.

## 1.0.0

- Added the rest of models methods.
- Added documentation and clarification
- Figured the way of sending requests with files
- Fixed the delete method issue resulting of returning nothin, with documenting the behavior of the library of it.

## 0.9.5

- Added implementation of getting collection.
- Added more documentation.

## 0.8.5

- Fixed Issues.
- Added documentation for README.me

## 0.7.5

- Added models methods.
- Added more documentation.
- Fixed types issue.
- Improved developer experience with methods.

## 0.4.5

- Fixed issues
- added more examples
- added tests for all predictions methods

## 0.4.0

- Added documentation for every single memebr related to predictions.

## 0.3.0

- Added predictions pagination lists methods
- Added more configuration flexibility for listening to a predictions snapshots stream.
- Added stream for just logs, status of a prediction.
- Code Improvements.

## 0.2.0

- Add predictions methods.
- Add stream predictions methods.
