import 'dart:async';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/localization/failure_l10n.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/platform/external_app_launcher.dart';
import '../../../../core/platform/sms_autofill_service.dart';
import '../../../../core/platform/telegram_login_bridge.dart';
import '../../../../core/routing/auth_gate.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../checkout/domain/free_delivery.dart';
import '../../../recommendations/domain/interaction_tracker.dart';
import '../../data/auth_models.dart';
import '../../domain/auth_controller.dart';
import '../../domain/auth_state.dart';
import '../../domain/telegram_login_controller.dart';
import '../../domain/uzbek_phone.dart';
import '../widgets/otp_code_field.dart';
import '../widgets/phone_field.dart';

/// Telefon va OTP'ni bitta ixcham, blur fonli oynada boshqaradi.
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({this.returnTo, this.isModalPrompt = false, super.key});

  final String? returnTo;
  final bool isModalPrompt;

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen>
    with WidgetsBindingObserver {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  // Servis havolasi initState'da olinadi: `dispose` ichida `ref.read`
  // qilib bo'lmaydi (Riverpod 3).
  late final SmsAutofillService _smsAutofill;
  StreamSubscription<String>? _smsSub;
  ProviderSubscription<bool>? _otpStepSub;
  ProviderSubscription<bool>? _authSub;
  bool _smsListening = false;
  Timer? _ticker;
  String? _localError;
  // OTP bosqichidagi mahalliy xabar (Telegram ochilmadi / buferda kod yo'q).
  String? _otpNotice;
  String? _autoSubmittedCode;
  bool _suppressFailure = false;
  bool _completed = false;
  int _resendLeft = 0;
  int _expiryLeft = 0;

  String get _digits => PhoneField.localDigitsOf(_phoneController);
  bool get _phoneComplete => _digits.length == UzbekPhone.localLength;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _smsAutofill = ref.read(smsAutofillServiceProvider);
    _smsSub = _smsAutofill.codes.listen(_applyAutofilledCode);
    // OTP bosqichiga kirganda SMS tinglash yoqiladi, chiqqanda o'chadi.
    // Telegram kanalida SMS kutilmaydi — tinglash ham yo'q.
    // `fireImmediately`: modal to'g'ridan-to'g'ri OTP bosqichida ochilishi
    // mumkin (ilova fondan qaytganda yoki kod allaqachon yuborilgan bo'lsa).
    _otpStepSub = ref.listenManual<bool>(
      authControllerProvider.select(
        (auth) => _isOtpStep(auth) && auth.channel == OtpChannel.sms,
      ),
      (_, isOtpStep) => isOtpStep ? _startSmsAutofill() : _stopSmsAutofill(),
      fireImmediately: true,
    );
    _syncCountdown();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncCountdown(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authControllerProvider).isAuthenticated) {
        _finishAuthenticated();
      }
    });
    // Sessiya fonda tiklansa (sekin `me()` keyinroq kelsa) oyna "tekshirilmoqda"
    // holatida qotib qolmasin.
    _authSub = ref.listenManual<bool>(
      authControllerProvider.select((auth) => auth.isAuthenticated),
      (_, authenticated) {
        if (!authenticated) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _finishAuthenticated();
        });
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _otpStepSub?.close();
    _authSub?.close();
    unawaited(_smsSub?.cancel());
    unawaited(_smsAutofill.stop());
    _ticker?.cancel();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _syncCountdown();
    // Faqat IDEMPOTENT start: tizim ruxsat oynasi alohida Activity, u
    // ochilganda ham shu yerga tushamiz. `stop(); start()` qilinsa uchayotgan
    // natija yo'qolardi. Listener 5 daqiqadan keyin o'zi o'ladi, shunda
    // servis "faol emas" holatiga o'tadi va bu chaqiruv uni qayta yoqadi.
    if (_smsListening && _isOtpStep(ref.read(authControllerProvider))) {
      unawaited(_smsAutofill.start(mode: ref.read(smsAutofillModeProvider)));
    }
  }

  void _startSmsAutofill() {
    if (_smsListening) return;
    _smsListening = true;
    unawaited(_smsAutofill.start(mode: ref.read(smsAutofillModeProvider)));
  }

  void _stopSmsAutofill() {
    if (!_smsListening) return;
    _smsListening = false;
    unawaited(_smsAutofill.stop());
  }

  /// SMS'dan kelgan kodni maydonga yozadi va mavjud auto-verify yo'lini
  /// QO'LDA ishga tushiradi.
  ///
  /// `controller` ga dasturiy yozuv `TextField.onChanged` ni CHAQIRMAYDI —
  /// boxlar qayta chiziladi (ValueListenableBuilder), lekin `_onCodeChanged`
  /// ishlamaydi. OTP bosqichida "yuborish" tugmasi yo'q, ya'ni kod yozilib
  /// qolgan holda muzlab qolardi.
  void _applyAutofilledCode(String code) {
    if (!mounted || _completed) return;
    if (!_isOtpStep(ref.read(authControllerProvider))) return;
    if (_codeController.text == code) return;
    // `.text =` selection'ni -1 ga tashlaydi va fokusdagi maydonda IME
    // muammosiga olib keladi — to'liq qiymat yoziladi.
    _codeController.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
    _onCodeChanged(code);
  }

  bool _isOtpStep(AuthState auth) =>
      auth.phone != null &&
      (auth.status == AuthStatus.codeSent ||
          auth.status == AuthStatus.verifying ||
          auth.codeSentAt != null);

  void _syncCountdown() {
    if (!mounted) return;
    final auth = ref.read(authControllerProvider);
    final sentAt = auth.codeSentAt;
    final now = DateTime.now();
    // Muddatlar server javobidan (AuthState); ular yo'q holatda
    // codeSentAt + OtpPolicy zaxirasi.
    final resend = sentAt == null
        ? 0
        : _secondsUntil(
            auth.resendAvailableAt ?? sentAt.add(OtpPolicy.resendCooldown),
            now,
          );
    final expiry = sentAt == null
        ? 0
        : _secondsUntil(
            auth.codeExpiresAt ?? sentAt.add(OtpPolicy.codeLifetime),
            now,
          );
    if (resend == _resendLeft && expiry == _expiryLeft) return;
    setState(() {
      _resendLeft = resend;
      _expiryLeft = expiry;
    });
  }

  /// [deadline] gacha qolgan soniyalar, yuqoriga yaxlitlangan (0..3600).
  static int _secondsUntil(DateTime deadline, DateTime now) {
    final ms = deadline.difference(now).inMilliseconds;
    return ms <= 0 ? 0 : ((ms + 999) ~/ 1000).clamp(0, 3600);
  }

  /// Telefon maydonini tekshiradi; xato bo'lsa maydon ostida ko'rsatadi.
  bool _validatePhoneInput() {
    final l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    if (_digits.length != UzbekPhone.localLength) {
      setState(() => _localError = l10n.authErrorInvalidPhone);
      return false;
    }
    if (!UzbekPhone.isValidLocal(_digits)) {
      setState(() => _localError = l10n.authPhoneInvalidOperator);
      return false;
    }
    setState(() {
      _localError = null;
      _otpNotice = null;
      _suppressFailure = false;
    });
    return true;
  }

  Future<void> _sendCode() async {
    if (!_validatePhoneInput()) return;
    await ref.read(authControllerProvider.notifier).sendCode(_digits);
    if (!mounted) return;
    _syncCountdown();
    setState(() {});
  }

  /// Telefon ekranidan: kodni Telegram'dagi @beshkashtan_bot orqali olish.
  Future<void> _sendViaTelegram() async {
    if (!_validatePhoneInput()) return;
    final ok = await ref
        .read(authControllerProvider.notifier)
        .requestTelegramCode(_digits);
    if (!mounted) return;
    _syncCountdown();
    if (ok) await _openTelegram();
  }

  /// «Telegram orqali kirish» (Android): raqam kiritish shart emas — raqamni
  /// Telegram tasdiqlaydi. Natija `telegramLoginControllerProvider` da,
  /// muvaffaqiyatda esa `_authSub` oynani yopadi.
  Future<void> _startTelegramLogin() async {
    ref.read(interactionTrackerProvider).recordTap('login_telegram');
    FocusScope.of(context).unfocus();
    setState(() {
      _localError = null;
      _otpNotice = null;
      _suppressFailure = true;
    });
    await ref.read(telegramLoginControllerProvider.notifier).start();
  }

  /// SMS OTP ekranidan («SMS kelmadimi?») Telegram kanaliga o'tish.
  Future<void> _switchToTelegram() async {
    _codeController.clear();
    _autoSubmittedCode = null;
    setState(() {
      _otpNotice = null;
      _suppressFailure = false;
    });
    final ok = await ref
        .read(authControllerProvider.notifier)
        .requestTelegramCode();
    if (!mounted) return;
    _syncCountdown();
    if (ok) await _openTelegram();
  }

  /// Kirish botini Telegram ilovasida ochadi (yo'q bo'lsa brauzer `t.me`
  /// sahifasi Telegram'ni o'rnatishni taklif qiladi).
  Future<void> _openTelegram() async {
    final url = ref.read(authControllerProvider).telegramUrl;
    if (url == null) return;
    final failedText = AppLocalizations.of(context).authTelegramOpenFailed;
    final launched = await ref.read(externalAppLauncherProvider)(url);
    if (!mounted) return;
    setState(() => _otpNotice = launched ? null : failedText);
  }

  /// Telegram'dagi «Kodni nusxalash» tugmasidan keyin: buferdagi 6 xonali
  /// kodni maydonga qo'yadi va SMS autofill yo'li bilan avto-tasdiqlaydi.
  Future<void> _pasteCode() async {
    final emptyText = AppLocalizations.of(context).authOtpPasteEmpty;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final code = extractOtpCode(data?.text);
    if (code == null) {
      setState(() => _otpNotice = emptyText);
      return;
    }
    setState(() => _otpNotice = null);
    _applyAutofilledCode(code);
  }

  void _onCodeChanged(String value) {
    setState(() {
      _suppressFailure = true;
      _otpNotice = null;
    });
    final complete =
        value.length == OtpPolicy.codeLength &&
        RegExp(r'^\d+$').hasMatch(value);
    if (!complete) {
      _autoSubmittedCode = null;
      return;
    }
    final auth = ref.read(authControllerProvider);
    if (auth.isBusy || _autoSubmittedCode == value) return;
    _autoSubmittedCode = value;
    unawaited(_verify(value));
  }

  static bool _retryableVerifyFailure(ApiFailure? failure) =>
      failure is NetworkFailure ||
      failure is ServerFailure ||
      failure is UnknownFailure;

  Future<void> _verify(String code) async {
    setState(() => _suppressFailure = false);
    await ref.read(authControllerProvider.notifier).verifyCode(code);
    if (!mounted || !ref.read(authControllerProvider).isAuthenticated) return;
    _finishAuthenticated();
  }

  void _finishAuthenticated() {
    if (_completed || !mounted) return;
    _completed = true;
    if (widget.isModalPrompt) {
      final coordinator = ref.read(authPromptCoordinatorProvider);
      context.pop(true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        coordinator.complete(true);
      });
    } else {
      context.go(_safeReturnTo(widget.returnTo));
    }
  }

  Future<void> _resend() async {
    _codeController.clear();
    _autoSubmittedCode = null;
    // Eski kod uchun kutayotgan sessiya yopiladi: birinchi SMS kechikib
    // kelsa, allaqachon bekor qilingan kod avtomatik yuborilmasin.
    _stopSmsAutofill();
    _startSmsAutofill();
    setState(() {
      _suppressFailure = false;
      _otpNotice = null;
    });
    await ref.read(authControllerProvider.notifier).resendCode();
    _syncCountdown();
  }

  void _editPhone() {
    _codeController.clear();
    _autoSubmittedCode = null;
    _stopSmsAutofill();
    ref.read(authControllerProvider.notifier).editPhone();
    setState(() {
      _localError = null;
      _otpNotice = null;
      _suppressFailure = false;
      _resendLeft = 0;
      _expiryLeft = 0;
    });
  }

  void _close() {
    _resetTransientAuth();
    ref.read(telegramLoginControllerProvider.notifier).dismiss();
    ref.read(authPromptCoordinatorProvider).complete(false);
    if (widget.isModalPrompt) {
      context.pop(false);
    } else {
      context.go(Routes.home);
    }
  }

  void _resetTransientAuth() {
    if (_completed) return;
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated && !auth.isCheckingSession) {
      ref.read(authControllerProvider.notifier).editPhone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final telegramBusy = ref.watch(
      telegramLoginControllerProvider.select((login) => login.isBusy),
    );
    // Kod tasdiqlangach `phone` tozalanadi; oyna yopilguncha (savat merge)
    // telefon bosqichiga qaytib, ikki bosqich ustma-ust ko'rinmasin.
    final finishing = auth.isAuthenticated || _completed;
    final otpStep = finishing || _isOtpStep(auth);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_completed) {
          _resetTransientAuth();
          ref.read(telegramLoginControllerProvider.notifier).dismiss();
          ref.read(authPromptCoordinatorProvider).complete(false);
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Fon: ilgari shu yerda ikkinchi HomeScreen (va ikkinchi video
            // lenta — 2-3 yashirin video yuklab) qurilardi; statik fon yetarli.
            if (!widget.isModalPrompt)
              ColoredBox(color: Theme.of(context).colorScheme.surface),
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.28)),
            ),
            SafeArea(
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + viewInsets.bottom,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 420,
                      maxHeight: 620,
                    ),
                    child: Material(
                      key: const ValueKey('auth-prompt-modal'),
                      color: Theme.of(context).colorScheme.surface,
                      elevation: 18,
                      shadowColor: Colors.black38,
                      borderRadius: BorderRadius.circular(24),
                      clipBehavior: Clip.antiAlias,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                key: const ValueKey('auth-prompt-close'),
                                tooltip: AppLocalizations.of(
                                  context,
                                ).commonClose,
                                onPressed:
                                    auth.isBusy || telegramBusy || finishing
                                    ? null
                                    : _close,
                                icon: const Icon(Icons.close),
                              ),
                            ),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: otpStep
                                  ? _buildOtpStep(context, auth)
                                  : _buildPhoneStep(context, auth),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _showNumber = false;
  bool _botCode = false;

  void _chooseNumber({required bool bot}) {
    ref
        .read(interactionTrackerProvider)
        .recordTap(bot ? 'login_telegram' : 'login_phone');
    setState(() {
      _showNumber = true;
      _botCode = bot;
      _localError = null;
      _suppressFailure = true;
    });
  }

  Widget _buildPhoneStep(BuildContext context, AuthState auth) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final failure = !_suppressFailure && auth.failure != null
        ? auth.failure!.localize(l10n)
        : null;
    final telegramLogin = ref.watch(telegramLoginControllerProvider);
    final oidc = ref.watch(telegramLoginBridgeProvider).isSupported;
    final locked = auth.isSendingCode || telegramLogin.isBusy;
    // Telefonda katta harf tanlangan bo'lsa izoh kirish tugmalarini ekrandan
    // pastga surib yuborardi — u holda tugmalardan keyin turadi.
    // Raqam yozilayotganda esa umuman yo'q: klaviatura ochiq paytda u «Davom
    // etish» tugmasini yashirib qo'yardi.
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    return Column(
      key: const ValueKey('auth-phone-step'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              'web/icons/Icon-192.png',
              width: 64,
              height: 64,
              excludeFromSemantics: true,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.authRequiredTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        if (!largeText && !_showNumber) ...[
          const _WhyLogin(),
          const SizedBox(height: 14),
        ],
        Text(
          l10n.authRequiredSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const ValueKey('auth-telegram-login'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xff0077b5),
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 54),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: locked
              ? null
              : oidc
              ? _startTelegramLogin
              : () => _chooseNumber(bot: true),
          icon: telegramLogin.isBusy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.telegram_rounded, size: 26),
          label: Text(l10n.authTelegramLogin, textAlign: TextAlign.center),
        ),
        if (oidc) _TelegramLoginStatus(telegramLogin),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(l10n.authOr, style: theme.textTheme.labelMedium),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
        if (!_showNumber || _botCode)
          OutlinedButton.icon(
            key: const ValueKey('auth-by-phone'),
            onPressed: locked ? null : () => _chooseNumber(bot: false),
            icon: const Icon(Icons.phone_outlined, size: 20),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 52),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            label: Text(l10n.authByPhone, textAlign: TextAlign.center),
          ),
        if (_showNumber) ...[
          if (_botCode) const SizedBox(height: 14),
          Text(
            _botCode ? l10n.authBotNumber : l10n.authPhoneTitle,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          PhoneField(
            controller: _phoneController,
            autofocus: true,
            enabled: !locked,
            errorText: _localError ?? failure,
            onChanged: (_) => setState(() {
              _localError = null;
              _suppressFailure = true;
            }),
            onSubmitted: _botCode ? _sendViaTelegram : _sendCode,
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: ValueKey(
              _botCode ? 'auth-telegram-continue' : 'auth-prompt-continue',
            ),
            onPressed: locked || !_phoneComplete
                ? null
                : _botCode
                ? _sendViaTelegram
                : _sendCode,
            child: auth.isSendingCode
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _botCode ? l10n.authTelegramContinue : l10n.commonContinue,
                    textAlign: TextAlign.center,
                  ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (largeText && !_showNumber) ...[
          const _WhyLogin(),
          const SizedBox(height: AppSpacing.md),
        ],
        // Play/huquqiy talab: kirishda foydalanish shartlariga rozilik.
        const _AuthConsentText(),
      ],
    );
  }

  Widget _buildOtpStep(BuildContext context, AuthState auth) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final failure = !_suppressFailure && auth.failure != null
        ? auth.failure!.localize(l10n)
        : null;
    final telegramLogin = ref.watch(telegramLoginControllerProvider);
    final oidc = ref.watch(telegramLoginBridgeProvider).isSupported;
    // Muvaffaqiyatli kirishdan keyin oyna yopilguncha "tekshirilmoqda" holati.
    final verifying = auth.isVerifying || auth.isAuthenticated || _completed;
    final locked = auth.isBusy || verifying || telegramLogin.isBusy;
    final telegram = auth.channel == OtpChannel.telegram;
    // Telegram kodi bot yuborgan paytdan amal qiladi — taymer ko'rsatilmaydi.
    final expired = !telegram && auth.codeSentAt != null && _expiryLeft == 0;
    final phone = auth.phone == null ? '' : UzbekPhone.formatFull(auth.phone!);
    final errorStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.error,
    );
    return Column(
      key: const ValueKey('auth-otp-step'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.authOtpTitle, style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Text(
          telegram
              ? l10n.authOtpSubtitleTelegram(phone)
              : l10n.authOtpSubtitle(phone),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        OtpCodeField(
          controller: _codeController,
          enabled: !verifying,
          hasError: failure != null,
          onChanged: _onCodeChanged,
        ),
        const SizedBox(height: AppSpacing.md),
        if (verifying)
          const Center(
            child: SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else if (failure != null) ...[
          Text(failure, textAlign: TextAlign.center, style: errorStyle),
          // Tarmoq/server xatosi: AYNI kod bilan qayta yuborish (kod o'zgarmasa
          // avtomatik yuborilmaydi va foydalanuvchi raqamni o'chirib qayta
          // yozishi kerak bo'lardi).
          if (_retryableVerifyFailure(auth.failure) &&
              _codeController.text.length == OtpPolicy.codeLength)
            TextButton(
              key: const ValueKey('auth-otp-retry'),
              onPressed: locked
                  ? null
                  : () => unawaited(_verify(_codeController.text)),
              child: Text(l10n.commonRetry),
            ),
        ] else if (_otpNotice != null)
          Text(
            _otpNotice!,
            key: const ValueKey('auth-otp-notice'),
            textAlign: TextAlign.center,
            style: errorStyle,
          )
        else if (expired)
          Text(
            l10n.authOtpExpired,
            textAlign: TextAlign.center,
            style: errorStyle,
          )
        else if (!telegram && _expiryLeft > 0)
          Text(
            l10n.authOtpExpiresIn(_expiryLeft),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        if (telegram) ...[
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonalIcon(
            key: const ValueKey('auth-telegram-open'),
            onPressed: locked ? null : _openTelegram,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: Text(l10n.authTelegramOpen),
          ),
          TextButton.icon(
            key: const ValueKey('auth-otp-paste'),
            onPressed: locked ? null : _pasteCode,
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            label: Text(l10n.authOtpPaste),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        TextButton(
          key: const ValueKey('auth-change-number'),
          onPressed: locked ? null : _editPhone,
          child: Text(l10n.authChangeNumber),
        ),
        if (telegram)
          // Server cooldown'i SMS bilan umumiy: 429 bo'lsa `_sendTo` taymerni
          // serverning `retry_after` qiymatiga qo'yadi.
          TextButton(
            key: const ValueKey('auth-otp-sms'),
            onPressed: locked ? null : _resend,
            child: Text(l10n.authOtpViaSms),
          )
        else ...[
          if (_resendLeft > 0)
            Text(
              l10n.authOtpResendIn(_resendLeft),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            )
          else
            TextButton(
              onPressed: locked ? null : _resend,
              child: Text(l10n.authOtpResend),
            ),
          if (oidc) ...[
            // Android: SMS kelmasa — kodsiz «Telegram orqali kirish».
            TextButton(
              key: const ValueKey('auth-otp-telegram-login'),
              onPressed: locked ? null : _startTelegramLogin,
              child: Text(l10n.authOtpTelegramLogin),
            ),
            _TelegramLoginStatus(telegramLogin),
          ] else
            TextButton(
              key: const ValueKey('auth-otp-telegram'),
              onPressed: locked ? null : _switchToTelegram,
              child: Text(l10n.authOtpTelegramFallback),
            ),
        ],
      ],
    );
  }
}

/// «Telegram orqali kirish» holati: kutish izohi yoki xato.
class _TelegramLoginStatus extends StatelessWidget {
  const _TelegramLoginStatus(this.login);

  final TelegramLoginState login;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (String? text, bool isError) = switch (login) {
      TelegramLoginState(failure: final ApiFailure failure) => (
        failure.localize(l10n),
        true,
      ),
      TelegramLoginState(notice: TelegramLoginNotice.openFailed) => (
        l10n.authTelegramOpenFailed,
        true,
      ),
      TelegramLoginState(notice: TelegramLoginNotice.cancelled) => (
        l10n.authTelegramLoginCancelled,
        true,
      ),
      TelegramLoginState(phase: TelegramLoginPhase.waiting) => (
        l10n.authTelegramLoginHint,
        false,
      ),
      TelegramLoginState(phase: TelegramLoginPhase.completing) => (
        l10n.authTelegramLoginCompleting,
        false,
      ),
      _ => (null, false),
    };
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Text(
        text,
        key: const ValueKey('auth-telegram-login-status'),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: isError
              ? theme.colorScheme.error
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Buferdagi matndan 6 xonali kodni ajratadi: «123456», «123 456» yoki
/// butun xabar («...kirish kodi: 123456. ...»). Topilmasa `null`.
@visibleForTesting
String? extractOtpCode(String? text) {
  if (text == null) return null;
  final compact = text.replaceAll(RegExp(r'\s'), '');
  if (RegExp(r'^\d{6}$').hasMatch(compact)) return compact;
  final match = RegExp(r'(?<!\d)\d{6}(?!\d)').firstMatch(text);
  return match?.group(0);
}

String _safeReturnTo(String? raw) {
  if (raw == null || raw.isEmpty) return Routes.home;
  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.path.startsWith('/') || uri.hasAuthority) {
    return Routes.home;
  }
  if (Routes.authEntry.contains(uri.path) || uri.path == Routes.splash) {
    return Routes.home;
  }
  return uri.toString();
}

/// Kirish nega kerakligi va (aksiya yoqilgan bo'lsa) bepul yetkazish.
class _WhyLogin extends ConsumerWidget {
  const _WhyLogin();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final promo = ref.watch(allowanceProvider).asData?.value;
    return Column(
      children: [
        Text(
          l10n.authWhyNeeded,
          key: const ValueKey('auth-why'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        if (promo != null && promo.guest && promo.left > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.promoGuest(promo.limit),
              key: const ValueKey('auth-free-delivery'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}

/// "Davom etish orqali ... rozilik bildirasiz" — Shartlar va Maxfiylik
/// havolalari bosiladigan. Recognizer'lar State'da yashaydi (dispose shart).
class _AuthConsentText extends StatefulWidget {
  const _AuthConsentText();

  @override
  State<_AuthConsentText> createState() => _AuthConsentTextState();
}

class _AuthConsentTextState extends State<_AuthConsentText> {
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()..onTap = () => _open(AppConfig.termsUrl);
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => _open(AppConfig.privacyPolicyUrl);
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _open(String url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final base = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final link = base?.copyWith(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: theme.colorScheme.primary,
    );
    return Text.rich(
      key: const ValueKey('auth-consent-text'),
      TextSpan(
        style: base,
        children: [
          TextSpan(text: l10n.authConsentPrefix),
          TextSpan(
            text: l10n.authConsentTerms,
            style: link,
            recognizer: _termsTap,
          ),
          TextSpan(text: l10n.authConsentAnd),
          TextSpan(
            text: l10n.authConsentPrivacy,
            style: link,
            recognizer: _privacyTap,
          ),
          TextSpan(text: l10n.authConsentSuffix),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
