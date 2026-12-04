# Changelog

## 0.1.1

- Documentation: use the canonical ingest host `bugwatch-api.querymindx.tech`.
  The previous `bugwatch-api.loadmindx.com` has no DNS record.

## 0.1.0

- Initial release of the official Bugwatch SDK for Dart & Flutter.
- `Bugwatch.init(dsn)` with environment, release and platform tags.
- `captureException` and `captureMessage` with level support.
- Breadcrumbs, user context and tags via the scope API.
- Zero runtime dependencies beyond `http`; HTTPS-only DSN by default.
- Async delivery with `flush()` for short-lived scripts.
