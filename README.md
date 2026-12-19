# Fieldbook

An Android visit log built with Flutter and Codex. The two screens cover today's stops and a new visit. Choose an outcome and optionally add a note.

## Run

With Flutter stable (Dart version in pubspec.yaml), Android SDK, JDK 17 and one running Android emulator or connected phone, run from the repository root

```sh
flutter run
```

Flutter resolves packages automatically. The first build needs internet. No account, server or API key is required.

## Try a dropped connection

1. Turn on airplane mode and turn off Wi-Fi. Log a shop visit.
2. Check for **Pending · Saved on phone**. Force-stop and reopen Fieldbook. The visit should still be there.
3. Restore connectivity. Wait up to ten seconds or tap the sync icon. The row should show **Synced** without a second visit appearing.

## How it works

- [The form](lib/main.dart) waits for SQLite to commit before returning to the list. A failed save keeps the form open. Today's list uses local midnight boundaries.
- [The store](lib/store.dart) uses the visits table as a durable queue. Sync runs on launch, save, resume, manual refresh and every ten seconds while active. It retries older days too. Closing the app pauses retries.
- The fake endpoint is a second SQLite table called inbox. A network interface stands in for server availability, so Wi-Fi without internet can still count as online. **Synced** means the local stub accepted the record. There is no remote backup.
- Delivery precedes acknowledgment. If interrupted between them, retrying replaces the inbox row with the same ID. A failed row stays pending without blocking others.

## Checks

Run `flutter test` for failed delivery, retry and lost acknowledgment scenarios. Run `flutter analyze` for static checks.

## What I'd change next

Replace the stub with an authenticated API using globally unique visit IDs, then move retries into Android WorkManager with exponential backoff so they can continue after the app closes.
