import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/platform/external_app_launcher.dart';
import '../../../core/platform/telegram_login_bridge.dart';
import '../data/auth_models.dart';
import '../data/telegram_oauth_client.dart';
import 'auth_controller.dart';

/// «Telegram orqali kirish» bosqichlari.
enum TelegramLoginPhase {
  idle,

  /// `telegram-login/start` so‘rovi va Telegram’ni ochish.
  starting,

  /// Telegram ochildi — mijoz u yerda tasdiqlashini kutamiz.
  waiting,

  /// Telegram qaytardi — `telegram-login/complete` so‘rovi.
  completing,
}

/// Server xatosi bo‘lmagan, lekin mijozga aytiladigan natija.
enum TelegramLoginNotice {
  /// Telegram ilovasi (yoki brauzer) ochilmadi.
  openFailed,

  /// Mijoz Telegram’da kirishni rad etdi (`error=access_denied`).
  cancelled,
}

class TelegramLoginState {
  const TelegramLoginState({
    this.phase = TelegramLoginPhase.idle,
    this.failure,
    this.notice,
  });

  final TelegramLoginPhase phase;
  final ApiFailure? failure;
  final TelegramLoginNotice? notice;

  bool get isBusy =>
      phase == TelegramLoginPhase.starting ||
      phase == TelegramLoginPhase.completing;
}

final telegramLoginControllerProvider =
    NotifierProvider<TelegramLoginController, TelegramLoginState>(
      TelegramLoginController.new,
    );

/// «Telegram orqali kirish» (OpenID Connect) — SMS kodsiz.
///
/// 1. Server `state` va Telegram manzillarini beradi (PKCE kaliti serverda).
/// 2. Telegram ilovasida tasdiq oynasi ochiladi: «Log In» → raqamga «Allow».
/// 3. Telegram ilovani App Link bilan qaytaradi ([handleRedirect]) → server
///    kodni almashtiradi va `verify-otp` kabi tokenlar beradi.
///
/// Urinish (`state`) diskda saqlanadi: mijoz Telegram’da turganda Android
/// ilova jarayonini o‘ldirsa ham qaytgach kirish davom etadi.
class TelegramLoginController extends Notifier<TelegramLoginState> {
  static const String _kPending = 'auth.telegram_login.pending';

  StreamSubscription<Uri>? _redirects;

  @override
  TelegramLoginState build() {
    ref.onDispose(() => unawaited(_redirects?.cancel()));
    return const TelegramLoginState();
  }

  /// Qaytish havolalarini tinglashni boshlaydi. `main()` dan chaqiriladi —
  /// cold start’dagi havola ham shu obunada keladi.
  void attach() {
    _redirects ??= ref
        .read(telegramLoginBridgeProvider)
        .redirects
        .listen((uri) => unawaited(handleRedirect(uri)), onError: (_) {});
  }

  Future<void> start() async {
    final bridge = ref.read(telegramLoginBridgeProvider);
    if (!bridge.isSupported || state.isBusy) return;
    attach();
    state = const TelegramLoginState(phase: TelegramLoginPhase.starting);
    try {
      final signingCerts = await bridge.signingCerts();
      if (!ref.mounted) return;
      final login = await ref
          .read(authApiProvider)
          .startTelegramLogin(
            platform: bridge.platform,
            signingCerts: signingCerts,
          );
      if (!ref.mounted) return;
      await _savePending(login);
      if (!ref.mounted) return;
      // Telegram ilovasidagi tasdiq oynasi; olinmasa — brauzerdagi sahifa.
      final appLink = await ref.read(telegramAppLinkResolverProvider)(
        login.crossappUrl,
      );
      if (!ref.mounted) return;
      final launch = ref.read(externalAppLauncherProvider);
      var opened = false;
      if (appLink != null) {
        try {
          opened = await launch(appLink);
        } on Object {
          /* Web fallback. */
        }
      }
      if (!opened && ref.mounted) {
        // Telegram o‘rnatilmagan. iPhone’da kirish ilova ichidagi tizim
        // oynasida tugaydi (Safari’ga chiqarib yuborilmaydi).
        final web = await bridge.webLogin(
          authUrl: login.authUrl,
          redirectUri: login.redirectUri,
        );
        if (!ref.mounted) return;
        switch (web) {
          case TelegramWebLoginRedirected(:final uri):
            await handleRedirect(uri);
            // Havola bu urinishniki bo‘lmasa holat «boshlanmoqda»da qolmasin.
            if (ref.mounted && state.phase == TelegramLoginPhase.starting) {
              state = const TelegramLoginState(
                failure: AuthCodeFailure('', AuthErrorCode.telegramLoginFailed),
              );
            }
            return;
          case TelegramWebLoginCancelled():
            await _clearPending();
            if (!ref.mounted) return;
            state = const TelegramLoginState(
              notice: TelegramLoginNotice.cancelled,
            );
            return;
          case TelegramWebLoginUnavailable():
            if (appLink != login.authUrl) opened = await launch(login.authUrl);
        }
      }
      if (!ref.mounted) return;
      if (!opened) {
        await _clearPending();
        if (!ref.mounted) return;
        state = const TelegramLoginState(
          notice: TelegramLoginNotice.openFailed,
        );
        return;
      }
      // Qaytish havolasi ochilish paytidayoq kelgan bo‘lishi mumkin.
      if (state.phase == TelegramLoginPhase.starting) {
        state = const TelegramLoginState(phase: TelegramLoginPhase.waiting);
      }
    } on ApiFailure catch (failure) {
      if (!ref.mounted) return;
      state = TelegramLoginState(failure: failure);
    } on Object {
      // Masalan diskka yozib bo‘lmadi.
      if (!ref.mounted) return;
      state = const TelegramLoginState(failure: UnknownFailure());
    }
  }

  /// Telegram’dan qaytish havolasi:
  /// `https://app<id>-login.tg.dev/tglogin?code=...` (yoki `error=...`).
  Future<void> handleRedirect(Uri uri) async {
    if (ref.read(authControllerProvider).isAuthenticated) {
      await _clearPending();
      return;
    }
    final pending = _loadPending();
    // Kutilmagan, eski yoki begona havola — joriy holatga tegmaydi.
    if (pending == null || !_sameEndpoint(uri, pending.redirectUri)) return;
    final params = uri.queryParameters;
    final returnedState = params['state'];
    if (returnedState != null &&
        returnedState.isNotEmpty &&
        returnedState != pending.state) {
      return;
    }
    final code = params['code'];
    if (code == null || code.isEmpty) {
      await _clearPending();
      if (!ref.mounted) return;
      state = params['error'] == 'access_denied'
          ? const TelegramLoginState(notice: TelegramLoginNotice.cancelled)
          : const TelegramLoginState(
              failure: AuthCodeFailure('', AuthErrorCode.telegramLoginFailed),
            );
      return;
    }
    // Takror kelgan havola (masalan, Telegram ikki marta ochdi).
    if (state.phase == TelegramLoginPhase.completing) return;
    state = const TelegramLoginState(phase: TelegramLoginPhase.completing);
    try {
      // Bir martalik: server ham urinishni faqat bir marta qabul qiladi.
      await _clearPending();
      await ref
          .read(authControllerProvider.notifier)
          .completeTelegramLogin(loginState: pending.state, code: code);
      if (!ref.mounted) return;
      state = const TelegramLoginState();
    } on ApiFailure catch (failure) {
      if (!ref.mounted) return;
      state = TelegramLoginState(failure: failure);
    } on Object {
      if (!ref.mounted) return;
      state = const TelegramLoginState(failure: UnknownFailure());
    }
  }

  /// Kirish oynasi yopilganda: xabarlar tozalanadi. Urinish saqlanib qoladi —
  /// mijoz Telegram’da baribir tasdiqlasa, ilova qaytgach kiradi.
  void dismiss() {
    if (state.isBusy) return;
    state = const TelegramLoginState();
  }

  static bool _sameEndpoint(Uri uri, Uri expected) =>
      uri.scheme == expected.scheme &&
      uri.host == expected.host &&
      _path(uri) == _path(expected);

  /// `https://x` va `https://x/` — bitta manzil (iOS’da yo‘l bo‘sh).
  static String _path(Uri uri) => uri.path.isEmpty ? '/' : uri.path;

  Future<void> _savePending(TelegramLoginStart login) => ref
      .read(prefsStoreProvider)
      .setString(
        _kPending,
        jsonEncode({
          'state': login.state,
          'redirect_uri': login.redirectUri.toString(),
        }),
      );

  ({String state, Uri redirectUri})? _loadPending() {
    final raw = ref.read(prefsStoreProvider).getString(_kPending);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final loginState = decoded['state'];
      final redirect = decoded['redirect_uri'];
      final redirectUri = redirect is String ? Uri.tryParse(redirect) : null;
      if (loginState is! String || loginState.isEmpty || redirectUri == null) {
        return null;
      }
      return (state: loginState, redirectUri: redirectUri);
    } on FormatException {
      return null;
    }
  }

  Future<void> _clearPending() =>
      ref.read(prefsStoreProvider).remove(_kPending);
}
