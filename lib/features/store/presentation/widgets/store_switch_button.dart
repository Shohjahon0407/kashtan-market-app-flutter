import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/back_navigation.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../core/ui/widgets/ornament_loading.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../home/data/home_models.dart';
import '../../../home/domain/home_controller.dart';
import '../../../home/presentation/store_hub_copy.dart';

/// Do'kon ekrani sarlavhasi: «Xozmak ▾». Bosilsa do'kon tanlash oynasi
/// ochiladi.
///
/// Avval AppBar'da alohida ⇄ belgisi turardi — uning ma'nosi tushunarsiz edi.
/// Endi sarlavhaning o'zi tanlov tugmasi va u faqat do'konning asosiy
/// (katalog/menyu) ekranida turadi; kategoriya, savat, sevimlilar va
/// buyurtmalarda oddiy sarlavha. Do'konlar ro'yxati faqat oyna ochilganda
/// so'raladi. Auth yoki savat o'zgarishi yo'q.
class StoreSwitchTitle extends StatefulWidget {
  const StoreSwitchTitle({
    required this.storeType,
    required this.child,
    super.key,
  });
  final StoreType storeType;

  /// Sarlavha matni (yoki Ofiyat'dagi kabi belgi + matn).
  final Widget child;

  @override
  State<StoreSwitchTitle> createState() => _StoreSwitchTitleState();
}

class _StoreSwitchTitleState extends State<StoreSwitchTitle> {
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    FocusScope.of(context).unfocus();
    setState(() => _opening = true);
    try {
      final target = await showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => _StorePicker(current: widget.storeType),
      );
      if (!mounted || target == null) return;
      // A push retains the source shell (scroll/tab/cart) underneath. Choosing
      // a store already in the return path restores it rather than nesting it.
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        final coordinator = AppBackCoordinator.of(router);
        if (target == Routes.home) {
          coordinator.clear();
          router.go(Routes.home);
        } else {
          coordinator.go(target, keepCurrentPage: true);
        }
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    hint: AppLocalizations.of(context).storeSwitchTitle,
    child: InkWell(
      key: const ValueKey('store-switch-button'),
      onTap: _opening ? null : _open,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: widget.child),
            const SizedBox(width: 2),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
          ],
        ),
      ),
    ),
  );
}

class _StorePicker extends ConsumerWidget {
  const _StorePicker({required this.current});
  final StoreType current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final home = ref.watch(homeControllerProvider);
    final stores = <StoreType, StoreHubItem>{};
    for (final item in home.value?.storeHub ?? const <StoreHubItem>[]) {
      if (item.isEnabled && item.storeType != null) {
        stores.putIfAbsent(item.storeType!, () => item);
      }
    }
    final choices = stores.values.toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      child: SingleChildScrollView(
        key: const ValueKey('store-switch-picker'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.storeSwitchTitle,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            ListTile(
              key: const ValueKey('switch-home'),
              leading: const Icon(Icons.home_outlined),
              title: Text(l10n.homeReturn),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, Routes.home),
            ),
            const Divider(),
            Text(l10n.storeSwitchKeepsCart),
            const SizedBox(height: 12),
            if (home.isLoading && choices.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: OrnamentLoading(compact: true),
              )
            else if (home.hasError && choices.isEmpty)
              Column(
                children: [
                  Text(l10n.errorNetwork),
                  TextButton(
                    onPressed: () =>
                        ref.read(homeControllerProvider.notifier).refresh(),
                    child: Text(l10n.commonRetry),
                  ),
                ],
              )
            else if (choices.isEmpty)
              Text(l10n.catalogEmpty),
            for (final item in choices)
              ListTile(
                key: ValueKey('switch-store-${item.storeTypeWire}'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                leading: const Icon(Icons.storefront_outlined),
                // Restoran bosh sahifada «Ofiyat restorani» — tanlovda ham.
                title: Text(
                  item.storeType == StoreType.restaurant ||
                          item.label.trim().isEmpty
                      ? _label(l10n, item.storeType!)
                      : item.label,
                ),
                subtitle: switch (storeHubSubtitle(item, l10n)) {
                  '' => null,
                  final subtitle => Text(subtitle),
                },
                trailing: item.storeType == current
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(
                  context,
                  item.storeType == current
                      ? null
                      : Routes.storeCatalog(item.storeTypeWire),
                ),
              ),
            const Divider(),
            TextButton.icon(
              onPressed: () => Navigator.pop(context, Routes.stores),
              icon: const Icon(Icons.apps_outlined),
              label: Text(l10n.homeStoresTitle),
            ),
          ],
        ),
      ),
    );
  }

  String _label(AppLocalizations l10n, StoreType type) => switch (type) {
    StoreType.household => l10n.storeHousehold,
    StoreType.grocery => l10n.storeGrocery,
    StoreType.restaurant => l10n.homeOfiyatTitle,
    StoreType.shashlik => l10n.storeShashlik,
    StoreType.meat => l10n.storeMeat,
  };
}
