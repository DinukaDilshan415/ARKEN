import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/security/clipboard_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late FakeClipboard clipboard;
  late ClipboardService service;

  setUp(() {
    clipboard = FakeClipboard();
    service = ClipboardService(
      clipboard,
      clearAfter: const Duration(milliseconds: 80),
    );
  });
  tearDown(() => service.dispose());

  test('copies, then clears after the timeout', () async {
    await service.copy('hunter2');
    expect(clipboard.current, 'hunter2');
    expect(service.hasPendingClear, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(clipboard.current, '');
    expect(service.hasPendingClear, isFalse);
  });

  test('defaults to 30 seconds', () {
    expect(ClipboardService(clipboard).clearAfter, const Duration(seconds: 30));
  });

  test('a new copy restarts the timer', () async {
    await service.copy('first');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await service.copy('second');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(clipboard.current, 'second');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(clipboard.current, '');
    expect(clipboard.writes, ['first', 'second', '']);
  });

  test('clearNow wipes immediately and cancels the timer', () async {
    await service.copy('secret');
    await service.clearNow();
    expect(clipboard.current, '');
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(clipboard.writes, ['secret', '']);
  });

  test('clearNow without a pending copy leaves the clipboard alone', () async {
    await service.clearNow();
    expect(clipboard.writes, isEmpty);
  });
}
