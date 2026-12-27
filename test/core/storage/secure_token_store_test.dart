import 'package:beshkashtan_customer/core/storage/secure_token_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Storage extends Mock implements FlutterSecureStorage {}

void main() {
  late _Storage storage;
  late SecureTokenStore tokens;
  setUp(() {
    storage = _Storage();
    when(
      () => storage.read(key: any(named: 'key')),
    ).thenAnswer((_) async => null);
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((_) async {});
    when(() => storage.delete(key: any(named: 'key'))).thenAnswer((_) async {});
    tokens = SecureTokenStore(storage);
  });

  test('a failed refresh write never publishes a partial login', () async {
    when(
      () => storage.write(key: 'auth.refresh_token', value: 'r'),
    ).thenThrow(StateError('keystore'));
    await expectLater(tokens.save(access: 'a', refresh: 'r'), throwsStateError);
    expect(await tokens.readAccess(), isNull);
    expect(await tokens.readRefresh(), isNull);
    verify(() => storage.delete(key: 'auth.access_token')).called(1);
    verify(() => storage.delete(key: 'auth.refresh_token')).called(1);
  });

  test('clear still removes refresh after access deletion fails', () async {
    await tokens.save(access: 'a', refresh: 'r');
    when(
      () => storage.delete(key: 'auth.access_token'),
    ).thenThrow(StateError('delete'));
    await tokens.clear();
    verify(() => storage.write(key: 'auth.access_token', value: '')).called(1);
    verify(() => storage.delete(key: 'auth.refresh_token')).called(1);
    expect(await tokens.readAccess(), isNull);
    expect(await tokens.readRefresh(), isNull);
  });
}
