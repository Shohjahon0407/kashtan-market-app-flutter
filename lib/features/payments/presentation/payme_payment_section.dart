import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/offline/offline_banner.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../orders/data/order_models.dart';
import '../data/payment_models.dart';
import '../domain/payme_payment_controller.dart';
import '../domain/payment_availability.dart';

/// Payme brend rangi. Real logotip keyin `assets/brand/` ga qo'shilsa
/// (pubspec o'zgarmaydi) tugma ichida Image.asset bilan ishlatiladi.
const _paymeBrandColor = Color(0xFF33CCCC);

/// Buyurtma tafsilotidagi Payme to'lov bo'limi.
///
/// Yakuniy holat manbai — `order.paymentStatus` (backend). Controller faqat
/// jarayonni (yaratish / kutish / tekshirish) boshqaradi.
class PaymePaymentSection extends ConsumerStatefulWidget {
  const PaymePaymentSection({
    required this.order,
    this.autoStart = false,
    super.key,
  });

  final OrderData order;

  /// Checkout'dan Payme tanlab kelindi — to'lov bir marta o'zi boshlanadi.
  final bool autoStart;

  @override
  ConsumerState<PaymePaymentSection> createState() =>
      _PaymePaymentSectionState();
}

/// Sessiya davomida Payme o'zi ochilgan buyurtmalar. Bo'lim qayta
/// yaratilganda (ro'yxat tuzilishi o'zgarib, holat yangilanganda) to'lov
/// sahifasi foydalanuvchi bekor qilganidan keyin yana o'zi ochilmasin.
final _paymeAutoStarted = <String>{};

class _PaymePaymentSectionState extends ConsumerState<PaymePaymentSection> {
  AppLifecycleListener? _lifecycle;
  StoreType? get _store => StoreType.fromWire(widget.order.storeTypeWire);

  /// Payme'dan har bir qaytishda FAQAT bitta avto-tekshiruv. Tekshiruv
  /// "hali kutilmoqda" desa (faza yana awaitingReturn'ga qaytadi) bayroq
  /// build'dagi listener'da tiklanadi — keyingi qaytish ham tekshiriladi.
  bool _resumeCheckDone = false;

  /// Avtomatik urinishda xizmat mavjud bo'lmasa foydalanuvchini bezovta
  /// qilmaymiz — u shunchaki buyurtma sahifasida qoladi.
  bool _silenceUnavailable = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    final status = PaymentStatus.fromWire(widget.order.paymentStatus);
    if (ref.read(paymeEnabledProvider) &&
        _store != null &&
        widget.order.paymentMethod == 'payme' &&
        widget.autoStart &&
        // Faqat hali to'lanmagan buyurtma: bekor qilingan/xato to'lov va
        // bekor qilingan buyurtmada avtomatik ochilmaydi.
        (status == PaymentStatus.pending || status == PaymentStatus.unknown) &&
        widget.order.status != 'cancelled' &&
        _paymeAutoStarted.add(widget.order.id)) {
      _silenceUnavailable = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startPayment();
      });
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  void _onResume() {
    if (ref.read(paymeEnabledProvider)) {
      ref.invalidate(paymentCapabilitiesProvider);
    }
    final controller = paymePaymentControllerProvider(widget.order.id);
    if (ref.read(controller).phase != PaymePhase.awaitingReturn) return;
    if (_resumeCheckDone) return;
    _resumeCheckDone = true;
    ref.read(controller.notifier).checkStatus();
  }

  Future<void> _startPayment() async {
    final store = _store;
    if (!ref.read(paymeEnabledProvider) || store == null) {
      return;
    }
    if (!OfflineGate.check(ref)) return;
    _resumeCheckDone = false;
    await ref
        .read(paymePaymentControllerProvider(widget.order.id).notifier)
        .startPayment(store);
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(paymeEnabledProvider) &&
        widget.order.paymentMethod != 'payme') {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(paymePaymentControllerProvider(widget.order.id));

    ref.listen(paymePaymentControllerProvider(widget.order.id), (prev, next) {
      // Faza awaitingReturn'ga QAYTA kirdi (checking → awaitingReturn):
      // to'lov hali kutilmoqda, foydalanuvchi yana Payme'ga o'tishi mumkin —
      // keyingi resume'da avto-tekshiruv yana ishlasin.
      if (next.phase == PaymePhase.awaitingReturn &&
          prev?.phase != PaymePhase.awaitingReturn) {
        _resumeCheckDone = false;
      }
      final failure = next.failure;
      if (failure == null || identical(failure, prev?.failure)) return;
      if (next.serviceUnavailable && _silenceUnavailable) {
        _silenceUnavailable = false;
        return;
      }
      final text = next.serviceUnavailable
          ? l10n.paymeUnavailable
          : failure.message.isEmpty
          ? l10n.paymeLinkOpenFailed
          : failure.localize(l10n);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    });

    final status = PaymentStatus.fromWire(widget.order.paymentStatus);
    if (status == PaymentStatus.refundPending ||
        status == PaymentStatus.refunded) {
      return Text(
        status == PaymentStatus.refunded
            ? l10n.paymePaymentRefunded
            : l10n.paymePaymentRefundPending,
      );
    }
    if (status == PaymentStatus.paid) {
      return Row(
        children: [
          Icon(Icons.check_circle, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              l10n.paymePaymentPaid,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      );
    }

    if (widget.order.status == 'cancelled') {
      return Text(l10n.paymePaymentCancelled);
    }
    final store = _store;
    final available = store != null && ref.watch(paymeAvailableProvider(store));
    final creating = state.phase == PaymePhase.creating;
    final checkingOrReturning =
        state.phase == PaymePhase.checking ||
        state.phase == PaymePhase.awaitingReturn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (status == PaymentStatus.failed) ...[
          Text(
            l10n.paymePaymentFailed,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (status == PaymentStatus.cancelled) ...[
          Text(l10n.paymePaymentCancelled, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (available || creating)
          FilledButton.icon(
            key: ValueKey('payme-pay-${widget.order.id}'),
            onPressed: state.busy
                ? null
                : () {
                    _silenceUnavailable = false;
                    _startPayment();
                  },
            // Oq matn #33CCCC ustida 1,97:1 — o'qib bo'lmasdi. To'q matn
            // (#0F172A) 9:1, brend rangi saqlanadi.
            style: FilledButton.styleFrom(
              backgroundColor: _paymeBrandColor,
              foregroundColor: const Color(0xFF0F172A),
            ),
            icon: state.phase == PaymePhase.creating
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF0F172A),
                    ),
                  )
                : const Icon(Icons.account_balance_wallet_outlined),
            label: Text(l10n.paymePayButton),
          )
        else if (!checkingOrReturning)
          Text(l10n.paymeUnavailable),
        if (checkingOrReturning) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.paymePaymentPending,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            key: ValueKey('payme-check-${widget.order.id}'),
            onPressed: state.busy
                ? null
                : () => ref
                      .read(
                        paymePaymentControllerProvider(
                          widget.order.id,
                        ).notifier,
                      )
                      .checkStatus(),
            icon: state.phase == PaymePhase.checking
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            label: Text(l10n.paymeCheckPayment),
          ),
        ],
      ],
    );
  }
}
