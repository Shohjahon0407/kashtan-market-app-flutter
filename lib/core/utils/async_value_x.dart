import 'package:flutter_riverpod/flutter_riverpod.dart';

extension KeepShownValue<T> on AsyncValue<T> {
  /// Qayta yuklash (invalidate, realtime hodisa, internet qaytishi) paytida
  /// ekranda bor ma'lumot spinner yoki xato sahifasi bilan almashmasin.
  ///
  /// Riverpod 3 `invalidate` dan keyin eski qiymatni saqlagan holda
  /// `AsyncLoading`/`AsyncError` beradi; `switch (async)` esa uni
  /// `AsyncData` deb tanimaydi. Qiymat bo'lsa — `AsyncData`, aks holda
  /// o'zi (birinchi yuklash yoki qiymatsiz xato).
  AsyncValue<T> get keepingShownValue =>
      hasValue && (isLoading || hasError) ? AsyncData<T>(requireValue) : this;
}
