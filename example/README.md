# Replicate Dart example

Set `REPLICATE_API_TOKEN` in a trusted local environment and run:

```sh
dart pub get
dart run bin/example.dart
```

The default only gets account metadata. An explicit `--run` flag creates
a real model prediction and **may incur charges**. Do not use that flag in CI.

For Flutter, configure an authenticated backend proxy and never embed the
Replicate API token in a distributed application. See the package README.
