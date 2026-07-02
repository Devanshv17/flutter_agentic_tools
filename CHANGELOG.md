# Changelog

## [0.1.0] — 2026-07-02

Initial release.

- `ClipboardTools` — `clipboard_read`, `clipboard_write`.
- `FileTools(baseDir)` — `file_write` (with append), `file_read`, `file_list`, `file_delete`; sandboxed to `baseDir` with path-traversal rejection and configurable read/write size limits.
- `HttpTools` — `http_get`, `http_post_json`; optional host allow-list, response truncation, timeout, injectable `http.Client`.
- `SystemTools` — `system_info` (platform, OS version, locale, time zone).
- All tools return structured error maps to the model instead of throwing.
