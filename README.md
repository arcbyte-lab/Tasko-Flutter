# Tasko (Flutter)

Team and personal tasks. The thinking lives in arcbyte (`ideas/tasko/`); this
repo is the code.

The app talks to the Tasko API,
[tasko-go](https://github.com/arcbyte-lab/tasko-go) (Go, MySQL); its README
covers MySQL, the seed and `go run .`. Tests run on `FakeTasksApi` and the
`fixtures/variants.json` that `go run . seed variants ../tasko-flutter`
exports.

On the Android emulator, with tasko-go running on port 9000:

```
adb reverse tcp:9000 tcp:9000
flutter run --dart-define=API_URL=http://localhost:9000
flutter analyze && flutter test
```

Without `API_URL` the app uses the old staging Worker (tasko-cloudflare,
frozen).
