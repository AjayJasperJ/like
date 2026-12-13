# Deferred Loading Performance Report

## Environment Note

`flutter` and `dart` were not available on `PATH` in the workspace shell where this refactoring was authored. All code changes are complete, but build outputs and Chrome DevTools Network measurements below are marked **Pending local run**.

## Measurement Template

Run the following commands in an environment with Flutter SDK installed:

```bash
dart format .
flutter analyze
flutter test
flutter build web --release
flutter build web --wasm --enable-wasm-deferred-loading
```

| Metric | Before | After |
|---|---|---|
| Initial JS download | Pending local run | Pending local run |
| Initial WASM download | Pending local run | Pending local run |
| Initial bundle size | Pending local run | Pending local run |
| Time to first frame | Pending local run | Pending local run |
| Time to usable Home screen | Pending local run | Pending local run |
| Discover module download | N/A | Pending local run |
| Planner module download | N/A | Pending local run |

## Verification Checklist

- [ ] `flutter build web --release` emits separate `main.dart.js_*.part.js` chunks for `discover`, `meal_planner`, `favorites`, and `settings`.
- [ ] Chrome DevTools → Network confirms deferred `.part.js` chunks are only downloaded when their corresponding tab is opened.
- [ ] Repeat navigation to an already-loaded tab does not re-download the chunk.
- [ ] `flutter build web --wasm --enable-wasm-deferred-loading` tested and console/network behavior recorded.
- [ ] `flutter test` and Android/iOS builds pass without regression.
