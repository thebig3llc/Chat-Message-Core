# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository layout

The repo holds one pure-Dart package, `chat_message_core/`, plus a CLI example at `chat_message_core/example/` that depends on it by path. Run all commands below from `chat_message_core/` unless noted.

The package is the data layer for [`chat_message_ui_kit`](https://github.com/thebig3llc/Chat-Message-Ui-Kit), which re-exports every symbol from it. Any change to the public API also breaks or changes that package.

**Pure Dart only.** Never import `package:flutter` or `dart:ui`. Anything that needs platform info (such as image dimensions in link previews) is injected by the caller as a callback.

## Commands

```bash
dart pub get
dart analyze
dart format .
dart run build_runner build --delete-conflicting-outputs   # regenerate *.g.dart after any model change
dart test                                                   # full suite
dart test test/models/room_test.dart                        # one file
dart test -N "keeps roomId"                                 # tests whose name matches
cd example && dart run bin/main.dart                        # smoke-run; the last section makes a real HTTP request
```

- Lints: `analysis_options.yaml` includes `package:lints/recommended.yaml` and excludes `*.g.dart`. The example has its own `lints` dev dependency so the inherited include resolves.
- Tests live in `test/models/` and `test/utils/`, with shared fixtures in `test/support/fixtures.dart`. Link preview tests wrap calls in `http.runWithClient(..., () => MockClient(...))` and must never hit the real network.

## CI and releasing

Workflows live in `.github/workflows/` at the repo root. `verify.yml` is the shared check: format, `analyze --fatal-infos` (package and example), stale `.g.dart` detection and `dart test`. It runs `pub get --enforce-lockfile`, so commit lock file changes. `ci.yml` runs it on PRs and pushes to `main`.

To release:
1. Bump `version` in `chat_message_core/pubspec.yaml`.
2. Add a matching `## <version>` heading to `CHANGELOG.md`, and merge to `main`.
3. Run `git tag v<version> && git push origin v<version>`.

`publish.yml` then checks that the tag matches the pubspec version, that the CHANGELOG has the heading and that the commit is on `main`. It runs verify, then publishes through `dart-lang/setup-dart`'s reusable workflow using OIDC (no secrets) in the `pub.dev` GitHub environment, which requires approval. pub.dev only accepts tag-triggered runs matching the configured pattern `v{{version}}`.

## Architecture

### Public surface
`lib/chat_message_core.dart` is the only entry point and exports every file under `lib/src/`. A new public file must be added there. `CHANGELOG.md` is the source of truth for API changes; breaking changes go under **BREAKING CHANGES** in the version entry.

### Model pattern (every file in `lib/src/models/`)
Each serializable model follows the same shape. Copy it exactly when adding a model or a field:

1. A public `abstract class X extends Equatable` (messages extend `MessageModel`), annotated `@JsonSerializable()` and `@immutable`.
2. A private `X._({...})` constructor that holds the fields.
3. `const factory X({...}) = _X;`, which is the constructor callers use.
4. An abstract `copyWith` on `X`, implemented by the private `class _X extends X`.
5. A file-local `class _Unset {}` sentinel. Nullable `copyWith` params are declared `dynamic foo = _Unset`, so callers can set a field to `null` explicitly.
6. `props` must list every field, or equality silently ignores the missing one.
7. `part 'x.g.dart';` with `fromJson`/`toJson` that delegate to the generated `_$XFromJson`/`_$XToJson`.

Adding a field means touching the `._` constructor, the const factory, `fromPartial` (for messages), both `copyWith` signatures, `props`, and then regenerating the `.g.dart` file.

Every nullable `copyWith` param in an impl needs the `= _Unset` default. Without it, an omitted param arrives as `null` and silently clears the field. The `copyWith` tests in `test/models/` iterate over all message types to catch this.

### Message polymorphism
- `MessageModel.fromJson` switches on the `type` string (`MessageType.name`) to choose the subclass. A new `MessageType` value needs a new case there and a new subclass.
- Each subclass's `._` constructor defaults `type` to its own `MessageType`.
- `repliedMessage` is a nested `MessageModel` and deserializes through the same factory.

### JSON specifics
- `build.yaml` sets `explicit_to_json: true` for every model, so `toJson()` is **deep**: nested models and lists become plain maps. `fromJson` expects nested `Map`s, so `X.fromJson(x.toJson())` round-trips directly. Keep this option on; without it, nested values stay as objects and the direct round trip throws.
- Enums serialize by name. `Duration` serializes as integer microseconds. Timestamps (`createdAt`, `updatedAt`) are `int` milliseconds since epoch.

### Other model kinds
- **Partial models** (`Partial*Model`): plain `@immutable` JSON classes with no `Equatable` and no `copyWith`. They hold a message's content before it has an id or author. `XMessageModel.fromPartial(partialX: ..., id: ..., author: ...)` turns one into a full message.
- **UI helper models** (`DateHeader`, `MessageSpacer`, `UnreadHeaderData`, `PreviewImage`): `Equatable` only, with no JSON. They are produced by `calculateChatMessages`.

### Utilities (`lib/src/utils/`)
- `ChatCoreFunctions` is a stateless class with instance methods (called as `ChatCoreFunctions().formatBytes(...)`). `ChatCoreRegex` holds static regex patterns.
- `calculateChatMessages(messages, currentUser, ...)` takes messages newest-first and returns `[List<Object> chatItems, List<PreviewImage> gallery]`. `chatItems` is newest-first; `gallery` is **oldest-first**. Message entries in `chatItems` are **`Map`s** with the keys `message`, `nextMessageInGroup`, `showName` and `showStatus`, not bare `MessageModel`s. They are mixed with `DateHeader`, `MessageSpacer` and `UnreadHeaderData`. The UI kit depends on this shape and these keys.
- `getPreviewData(text, ...)` takes the first non-email URL in the text and parses OG/Twitter meta tags with `package:html`. Key points:
  - **Fetching:** it sends a streamed request through `http.Client()` (so `http.runWithClient` mocks work) with defaults user agent `WhatsApp/2` and a 5 s timeout that covers the whole fetch. It checks status and `Content-Type` before reading the body. Non-2xx throws a `ClientException` into the catch path. `image/*` returns an image preview without downloading the body (SVG and GIF are skipped, like in `_getActualImageUrl`). Only HTML or a missing content type is read and parsed.
  - **Decoding:** it uses the header or `<meta>` charset via `Encoding.getByName`, or UTF-8 with `allowMalformed`. Unsupported charsets return link only.
  - **Proxy:** `proxy` prefixes the request and image URLs, never `PreviewData.link`.
  - **Image sizes:** they come from the optional `imageSizeResolver` callback and default to `0.0`.
  - **Errors:** it catches every error, returns the `PreviewData` built so far, calls `onError`, and logs with `dart:developer` in debug builds only (assert-guarded, because messages can contain user URLs).
- `Room` equality is deep over `lastMessages`. Don't use `Room` as a map or set key; key by `room.id`.
