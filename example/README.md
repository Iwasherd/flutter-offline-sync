# offline_sync example

A small notes app that works offline, built on `offline_sync`. There is no real
server: `lib/demo_backend.dart` wraps the package's in-memory server and adds a
network switch, so everything runs on one device.

What to try:

1. Add and edit notes. They appear at once; the status chip counts the changes
   still waiting.
2. Turn the network switch off, edit more, and turn it on. The queue drains and
   the chip clears.
3. Use "simulate silent push" to run the same bounded background sync a push
   notification would trigger.
4. While offline, pick "Edit first note on another device" from the menu and
   then edit the same note here. After reconnecting, the conflict is merged field by field, or parked for you to
   resolve when both sides changed the same field.

Run it:

```sh
flutter pub get
flutter run          # any device or simulator
flutter test         # widget test of the demo
```

The interesting wiring is in `lib/main.dart` (engine, coordinator, store) and
`lib/notes_page.dart` (reading from the local cache only).
