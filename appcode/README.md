# zer0mi1es

Flutter client for Zero Miles. Android and iOS only.

The server address and publishable key are passed in at build time from
`.env`. Run from this folder:

```bash
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```
