import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../generated/l10n/app_localizations.dart';
import '../../network/connectivity_controller.dart';

/// Butun ilova tepasidagi offline yo'lagi.
///
/// `MaterialApp.router` ning `builder` ida turadi — BARCHA ekranlarni qamraydi.
/// Ekranlarni to'smaydi: yo'lak ko'ringanda ular biroz pastga suriladi.
/// Online qaytganda o'zi animatsiya bilan yig'iladi.
///
/// Internet talab qiladigan amal offline bosilganda [OfflineGate.notify]
/// chaqiriladi — belgi yorishib, yengil silkinadi (animatsiyali ogohlantirish).
class OfflineBanner extends ConsumerStatefulWidget {
  const OfflineBanner({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends ConsumerState<OfflineBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    OfflineGate.instance._attach(_onBlockedAction);
  }

  @override
  void dispose() {
    OfflineGate.instance._detach(_onBlockedAction);
    _pulse.dispose();
    super.dispose();
  }

  void _onBlockedAction() {
    if (!mounted) return;
    _pulse.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final connectivity = ref.watch(connectivityControllerProvider);
    final l10n = AppLocalizations.of(context);
    final show = connectivity.needsRecovery;
    final media = MediaQuery.of(context);
    // Ekran USTIGA emas, tepasiga chiqadi: avvalgi suzuvchi belgi sarlavha,
    // qo'ng'iroq va savat tugmalarini to'sib qo'yardi. Strip status bar
    // joyini o'zi egallaydi — ostidagi ekranlar yuqori bo'shliqni qayta
    // qo'shmasin (daraxt tuzilishi o'zgarmaydi, ekran holati saqlanadi).
    return Column(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: show
              ? _BannerBody(
                  key: const ValueKey('offline-banner'),
                  pulse: _pulse,
                  onRetry: () => unawaited(
                    ref.read(connectivityControllerProvider.notifier).recheck(),
                  ),
                  isChecking: connectivity.isChecking,
                  retryLabel: l10n.commonRetry,
                  text: connectivity.isServerUnavailable
                      ? l10n.connectionServerUnavailable
                      : connectivity.isStale
                      ? '${l10n.offlineBanner} · ${l10n.offlineStaleData}'
                      : l10n.offlineBanner,
                )
              : const SizedBox(width: double.infinity),
        ),
        Expanded(
          child: MediaQuery(
            data: show ? media.removePadding(removeTop: true) : media,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

class _BannerBody extends StatelessWidget {
  const _BannerBody({
    required this.pulse,
    required this.text,
    required this.onRetry,
    required this.isChecking,
    required this.retryLabel,
    super.key,
  });

  final AnimationController pulse;
  final String text;
  final VoidCallback onRetry;
  final bool isChecking;
  final String retryLabel;

  static const _background = Color(0xFFFFF4D6);
  static const _foreground = Color(0xFF5C4300);

  @override
  Widget build(BuildContext context) {
    // Navigator ustida Material yo'q: shrift mavzudan aniq olinadi (aks holda
    // tizimning "zaxira" shrifti chiqib, matn monospace ko'rinardi).
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: _foreground,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.none,
    );
    return ColoredBox(
      color: _background,
      child: SafeArea(
        bottom: false,
        child: Semantics(
          liveRegion: true,
          container: true,
          child: AnimatedBuilder(
            animation: pulse,
            builder: (context, child) {
              // Internet kerak amal bosilganda: yengil silkinish.
              final t = pulse.value;
              final emphasis = t == 0 ? 0.0 : (1 - t);
              final shake = emphasis == 0
                  ? 0.0
                  : 6 *
                        emphasis *
                        (0.5 - ((t * 4) - (t * 4).floorToDouble())).sign;
              return Transform.translate(
                offset: Offset(shake, 0),
                child: child,
              );
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 4, 2),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 18,
                    color: _foreground,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: retryLabel,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: isChecking ? null : onRetry,
                      child: SizedBox(
                        width: 44,
                        height: 40,
                        child: Center(
                          child: isChecking
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _foreground,
                                  ),
                                )
                              : const Icon(
                                  Icons.refresh,
                                  color: _foreground,
                                  size: 22,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Internet talab qiladigan amallar uchun darvoza.
///
/// Ekranlar `OfflineGate.check(ref)` chaqiradi: online bo'lsa `true`,
/// offline bo'lsa `false` qaytadi va yuqoridagi belgi animatsiya bilan
/// e'tiborni tortadi — alohida dialog/snackbar shart emas.
class OfflineGate {
  OfflineGate._();

  static final instance = OfflineGate._();

  final _listeners = <void Function()>[];

  void _attach(void Function() listener) => _listeners.add(listener);

  void _detach(void Function() listener) => _listeners.remove(listener);

  /// Amalni bajarish mumkinmi? Offline bo'lsa belgini "silkitadi".
  static bool check(WidgetRef ref) {
    if (!ref.read(isOfflineProvider)) return true;
    unawaited(ref.read(connectivityControllerProvider.notifier).recheck());
    notify();
    return false;
  }

  /// Belgini qo'lda silkitish (masalan server NetworkFailure qaytarganda).
  static void notify() {
    for (final listener in List.of(instance._listeners)) {
      listener();
    }
  }
}
