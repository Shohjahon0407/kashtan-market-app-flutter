import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/locale_controller.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../app_update/presentation/update_navigation_gate.dart';
import '../../../auth/domain/auth_controller.dart';
import '../../../checkout/domain/free_delivery.dart';
import '../../../splash/presentation/startup_intro.dart';
import '../home_palette.dart';

/// Presents the welcome offer once per installation, on the visible Home.
class FreeDeliveryIntro extends ConsumerStatefulWidget {
  const FreeDeliveryIntro({super.key});

  static const seenKey = 'promo.free_delivery.intro.v1.seen';

  @override
  ConsumerState<FreeDeliveryIntro> createState() => _FreeDeliveryIntroState();
}

class _FreeDeliveryIntroState extends ConsumerState<FreeDeliveryIntro>
    with WidgetsBindingObserver {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_shown) setState(() {});
  }

  void _tryShow() {
    if (!mounted || _shown || ModalRoute.isCurrentOf(context) != true) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final gate = ref.read(updateNavigationGateProvider);
    if (gate.hasPopup ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
        !TickerMode.valuesOf(context).enabled ||
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        !ref.read(startupIntroFinishedProvider) ||
        ref.read(authControllerProvider).isCheckingSession) {
      return;
    }
    final allowance = ref.read(allowanceProvider).asData?.value;
    if (allowance == null || allowance.left <= 0) return;
    final prefs = ref.read(prefsStoreProvider);
    if (prefs.getString(FreeDeliveryIntro.seenKey) == '1') return;
    _shown = true;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        useSafeArea: true,
        isScrollControlled: true,
        // The hero draws its own handle; don't add a second one from the theme.
        showDragHandle: false,
        constraints: const BoxConstraints(maxWidth: 520),
        backgroundColor: HomePalette.canvas,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (_) => _FreeDeliverySheet(allowance: allowance),
      ),
    );
    unawaited(
      prefs.setString(FreeDeliveryIntro.seenKey, '1').catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_shown ||
        !ref.watch(startupIntroFinishedProvider) ||
        ref.watch(
          authControllerProvider.select((auth) => auth.isCheckingSession),
        )) {
      return const SizedBox.shrink();
    }
    final allowance = ref.watch(allowanceProvider).asData?.value;
    if (allowance == null || allowance.left <= 0) {
      return const SizedBox.shrink();
    }
    final gate = ref.watch(updateNavigationGateProvider);
    return ListenableBuilder(
      listenable: gate,
      builder: (_, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _tryShow());
        return const SizedBox.shrink();
      },
    );
  }
}

class _FreeDeliverySheet extends StatelessWidget {
  const _FreeDeliverySheet({required this.allowance});

  final DeliveryAllowance allowance;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = allowance.left == allowance.limit
        ? l10n.promoGuest(allowance.limit)
        : l10n.promoLeft(allowance.limit, allowance.left);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DeliveryCampaignHero(title: title),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.promoRules,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HomePalette.subtitle,
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: HomePalette.accent,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(l10n.commonContinue),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryCampaignHero extends StatelessWidget {
  const _DeliveryCampaignHero({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // On large text settings, the copy gets its own space rather than
        // shrinking the font or hiding part of the offer.
        final largeText = MediaQuery.textScalerOf(context).scale(26) > 36;
        final textWidth = largeText ? width - 40 : width * 0.55 - 20;
        final minHeight = (width * 0.60).clamp(204.0, 290.0);
        return Stack(
          fit: StackFit.passthrough,
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFF00513B))),
            Positioned.fill(
              child: Image.asset(
                'assets/brand/free-delivery-campaign.webp',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: largeText
                        ? const [Color(0xEA002D22), Color(0xBB002D22)]
                        : const [
                            Color(0xDD002D22),
                            Color(0xAA002D22),
                            Color(0x00002D22),
                          ],
                    stops: largeText ? null : const [0, 0.46, 0.73],
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 49, 20, 24),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: SizedBox(
                    width: textWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: HomePalette.gold,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            child: Text(
                              'BESH KASHTAN',
                              style: TextStyle(
                                color: Color(0xFF163528),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: width < 360 ? 25 : 28,
                              height: 1.08,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.only(top: 9),
                width: 34,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white70,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            PositionedDirectional(
              top: 8,
              end: 8,
              child: IconButton.filled(
                tooltip: l10n.commonClose,
                style: IconButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: const Color(0xC2003024),
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        );
      },
    );
  }
}
