## 0.0.3

**BREAKING CHANGES**

* Moved all top-level utility functions (`formatBytes`, `getUserInitials`, `getUserName`, `formattedDateTimeRep`, `calculateChatMessages`, `getPreviewData`) into the `ChatCoreFunctions` class
* Moved all top-level regex constants (`regexEmail`, `regexImageContentType`, `regexLink`, `urlRegex`, `looseUrlRegex`, `protocolIdentifierRegex`) into the `ChatCoreRegex` class
* Removed `ChatL10n` and all locale implementations (`ChatL10nEn`, `ChatL10nDe`, `ChatL10nEs`, etc.)
* Merged `preview_data_fetcher.dart` into `functions.dart`; `getPreviewData` now lives on `ChatCoreFunctions`
* Barrel now exports all symbols from `regex.dart` and `functions.dart` (no longer selectively exported)

## 0.0.2

* misc fixes and improvements

## 0.0.1

* Initial release.