import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/ofiyat_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../analytics/domain/screen_tracker.dart';
import '../../cart/domain/cart_controller.dart';
import '../../catalog/data/product_models.dart';
import '../../catalog/domain/catalog_controller.dart';
import '../../catalog/presentation/widgets/product_card.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../../catalog/presentation/widgets/product_photo_viewer.dart';
import '../../catalog/presentation/widgets/product_share_button.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../domain/dish_selection.dart';
import '../domain/dish_sizes.dart';
import '../domain/restaurant_menu_providers.dart';
import 'widgets/addon_group_picker.dart';
import 'widgets/restaurant_choice_chip.dart';
import 'widgets/restaurant_size_picker.dart';

/// Menyudagi taomni pastdan chiquvchi oynada ochadi. Savatga qo'shilsa
/// oyna yopiladi va menyuda "qo'shildi" xabari chiqadi.
Future<void> showRestaurantDishSheet(
  BuildContext context,
  ProductSummary dish,
) async {
  final added = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    backgroundColor: OfiyatBackground.canvas,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
      ),
      child: OfiyatBackground(
        child: RestaurantDishBody(
          productId: dish.id,
          initial: dish,
          onAdded: () => Navigator.of(sheetContext).pop(true),
        ),
      ),
    ),
  );
  if (added == true && context.mounted) showProductAddedSnackBar(context);
}

/// Taomga to'g'ridan-to'g'ri havola (global qidiruv, buyurtma, video):
/// oynadagi bilan bir xil tarkib, alohida sahifada.
class RestaurantDishPage extends StatelessWidget {
  const RestaurantDishPage({required this.productId, super.key});

  final String productId;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: OfiyatBackground.canvas,
    appBar: AppBar(
      backgroundColor: OfiyatBackground.canvas,
      leading: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => appBack(context),
        icon: const Icon(Icons.arrow_back),
      ),
      actions: [ProductShareButton(productId: productId)],
    ),
    body: OfiyatBackground(
      child: SafeArea(
        top: false,
        child: RestaurantDishBody(productId: productId, expand: true),
      ),
    ),
  );
}

/// Taom tarkibi: rasm, nom, narx, variant/qo'shimchalar, soni va
/// "Savatga qo'shish".
///
/// Ro'yxatdagi ma'lumot ([initial]) darhol ko'rsatiladi; qo'shimchalar,
/// to'liq rasmlar va tavsif detail so'rovidan keladi.
class RestaurantDishBody extends ConsumerStatefulWidget {
  const RestaurantDishBody({
    required this.productId,
    this.initial,
    this.onAdded,
    this.expand = false,
    super.key,
  });

  final String productId;
  final ProductSummary? initial;

  /// Qo'shilgandan keyin (oynada — yopish). Berilmasa snackbar chiqadi.
  final VoidCallback? onAdded;

  /// Sahifada butun balandlikni egallaydi (tugma pastga yopishadi).
  final bool expand;

  @override
  ConsumerState<RestaurantDishBody> createState() => _RestaurantDishBodyState();
}

class _RestaurantDishBodyState extends ConsumerState<RestaurantDishBody> {
  // Analitika: taom qancha vaqt ko'rilgani (tovar sahifasidagi kabi).
  late final InteractionTracker _tracker;
  final Stopwatch _viewed = Stopwatch();

  @override
  void initState() {
    super.initState();
    _tracker = ref.read(interactionTrackerProvider);
    _viewed.start();
    if (!widget.expand) {
      // Pastdan chiquvchi oyna marshrut emas — ekran sifatida qo'lda yoziladi.
      ref.read(screenTrackerProvider).showOverlay('dish_detail', {
        'product_id': widget.productId,
        'store_type': StoreType.restaurant.wire,
      });
    }
  }

  @override
  void dispose() {
    _viewed.stop();
    final tracker = _tracker;
    final productId = _productId;
    final dwell = _viewed.elapsed;
    // Provider holatini widget daraxti yopilayotganda o'zgartirib bo'lmaydi.
    scheduleMicrotask(
      () => tracker.recordView(
        productId: productId,
        dwell: dwell,
        scrollDepth: 0,
        storeType: StoreType.restaurant,
        notify: false,
      ),
    );
    super.dispose();
  }

  DishSelection? _selection;
  bool _showValidation = false;
  bool _adding = false;

  /// Tanlangan o'lcham (o'lchamli taomda boshqa mahsulotga o'tiladi).
  late String _productId = widget.productId;
  ProductSummary? _sizeInitial;
  bool _resetAddons = false;

  ProductSummary? get _initial =>
      _productId == widget.productId ? widget.initial : _sizeInitial;

  /// O'lcham almashadi: soni saqlanadi, qo'shimchalar (har o'lchamniki o'zi)
  /// tozalanadi. Mahsulot menyu ro'yxatidan olinadi, bo'lmasa vaqtinchalik.
  void _selectSize(SizeOption size, ProductSummary current) {
    if (_adding || size.productId == current.id) return;
    final menu = ref.exists(restaurantDishesProvider)
        ? ref.read(restaurantDishesProvider).value
        : null;
    final next =
        menu?.where((dish) => dish.id == size.productId).firstOrNull ??
        current.forSize(size);
    final quantity = _selection?.quantity ?? 1;
    setState(() {
      _resetAddons = _selection?.selectedAddons.isNotEmpty ?? false;
      _productId = next.id;
      _sizeInitial = next;
      _selection = DishSelection.initial(next).withQuantity(quantity);
      _showValidation = false;
    });
  }

  DishSelection _sync(ProductSummary product, ProductDetail? detail) {
    final current = _selection;
    var selection = current != null && current.product.id == product.id
        ? current
        : DishSelection.initial(
            product,
            addonGroups: detail?.addonGroups ?? const [],
          ).withQuantity(current?.quantity ?? 1);
    if (detail != null &&
        !identical(selection.addonGroups, detail.addonGroups)) {
      selection = selection.withDetail(detail.product, detail.addonGroups);
    }
    return _selection = selection;
  }

  void _update(DishSelection next) => setState(() {
    if (_adding) return;
    if (next.selectedAddons.isNotEmpty) _resetAddons = false;
    _selection = next;
  });

  Future<void> _add(ProductSummary product, DishSelection selection) async {
    if (_adding) return;
    if (!selection.isValid) {
      setState(() => _showValidation = true);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _adding = true);
    final cart = cartControllerProvider(StoreType.restaurant);
    // Savat hali kelmagan (sekin tarmoq) yoki xato bergan: avval uni kutamiz,
    // aks holda tugma aylanib, hech narsa qo'shilmay qolardi.
    if (ref.read(cart).value == null) {
      if (ref.read(cart).hasError) await ref.read(cart.notifier).refresh();
      try {
        await ref.read(cart.future).timeout(const Duration(seconds: 20));
      } on Object {
        // Pastda umumiy xabar ko'rsatiladi.
      }
      if (!mounted) return;
    }
    final added = await ref
        .read(cart.notifier)
        .addProduct(
          product,
          variant: selection.variant,
          addons: selection.selectedAddons,
          quantity: selection.quantity,
        );
    if (!mounted) return;
    setState(() => _adding = false);
    if (added) {
      unawaited(HapticFeedback.lightImpact());
      final onAdded = widget.onAdded;
      if (onAdded != null) {
        onAdded();
      } else {
        // Havoladan ochilgan sahifa: savatga yo'lni xabarning o'zi beradi.
        final router = GoRouter.maybeOf(context);
        showProductAddedSnackBar(
          context,
          onOpenCart: router == null
              ? null
              : () {
                  _tracker.recordTap(
                    'added_cart',
                    storeType: StoreType.restaurant,
                  );
                  AppBackCoordinator.of(
                    router,
                  ).go(Routes.storeCart(StoreType.restaurant.wire));
                },
        );
      }
      return;
    }
    final failure = ref.read(cart).value?.mutationFailure;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(failure?.localize(l10n) ?? l10n.errorNetwork),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detailAsync = ref.watch(productDetailProvider(_productId));
    final detail = detailAsync.value;
    final initial = _initial;
    final product = detail?.product ?? initial;

    if (product == null) {
      final error = detailAsync.error;
      final state = error != null
          ? StoreErrorView(
              message: error is ApiFailure
                  ? error.localize(l10n)
                  : l10n.errorUnknown,
              onRetry: () => ref.invalidate(productDetailProvider(_productId)),
            )
          : const OrnamentLoading();
      return widget.expand ? state : SizedBox(height: 280, child: state);
    }
    if (product.storeType != null &&
        product.storeType != StoreType.restaurant) {
      return StoreEmptyView(
        icon: Icons.warning_amber_rounded,
        title: l10n.unsupportedStoreMessage,
      );
    }

    final selection = _sync(product, detail);
    final scroll = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        0,
        AppSpacing.screenH,
        AppSpacing.lg,
      ),
      child: AbsorbPointer(
        absorbing: _adding,
        child: _DishContent(
          product: product,
          detail: detail,
          detailAsync: detailAsync,
          imageUrl:
              initial?.imageUrl ?? widget.initial?.imageUrl ?? product.imageUrl,
          selection: selection,
          showValidation: _showValidation,
          resetAddons: _resetAddons,
          onSelection: _update,
          onSize: (size) => _selectSize(size, product),
          onRetryDetail: () =>
              ref.invalidate(productDetailProvider(_productId)),
        ),
      ),
    );
    return Column(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.expand) Expanded(child: scroll) else Flexible(child: scroll),
        _BottomBar(
          product: product,
          selection: selection,
          waitingForDetail: product.requiresConfiguration && detail == null,
          adding: _adding,
          onQuantity: (value) => _update(selection.withQuantity(value)),
          onAdd: () => _add(detail?.product ?? product, selection),
        ),
      ],
    );
  }
}

class _DishContent extends StatelessWidget {
  const _DishContent({
    required this.product,
    required this.detail,
    required this.detailAsync,
    required this.imageUrl,
    required this.selection,
    required this.showValidation,
    required this.resetAddons,
    required this.onSelection,
    required this.onSize,
    required this.onRetryDetail,
  });

  final ProductSummary product;
  final ProductDetail? detail;
  final AsyncValue<ProductDetail> detailAsync;
  final String? imageUrl;
  final DishSelection selection;
  final bool showValidation, resetAddons;
  final ValueChanged<DishSelection> onSelection;
  final ValueChanged<SizeOption> onSize;
  final VoidCallback onRetryDetail;

  List<String> get _photos {
    final full = [
      for (final image in detail?.images ?? const <ProductImage>[])
        if (image.url != null && image.url!.isNotEmpty) image.url!,
    ];
    if (full.isNotEmpty) return full;
    final fallback = detail?.product.imageUrl ?? imageUrl;
    return fallback == null || fallback.isEmpty ? const [] : [fallback];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final decodeWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(720, 1440);
    final photos = _photos;
    final unit = product.unit.trim();
    final price = Uzs.format(selection.unitPrice ?? product.price);
    final description = product.description.trim();
    final variants = selection.activeVariants;
    final sizes = product.sizeGroup;
    final title = dishTitle(product);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .38,
                ),
                child: _DishPhotos(
                  photos: photos,
                  fallbackUrl: imageUrl,
                  title: title,
                  decodeWidth: decodeWidth,
                ),
              ),
              if (ModalRoute.of(context) is ModalBottomSheetRoute)
                Positioned(
                  left: 6,
                  top: 6,
                  child: IconButton.filledTonal(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: colors.onSurface,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                title,
                key: const ValueKey('restaurant-dish-title'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            // Oynada AppBar yo'q — ulashish taom nomi yonida (rasm ustidagi
            // burchaklar yopish va kattalashtirish tugmalari bilan band).
            if (ModalRoute.of(context) is ModalBottomSheetRoute)
              ProductShareButton(productId: product.id),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: price,
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (unit.isNotEmpty)
                TextSpan(
                  text: ' · $unit',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
            ],
          ),
          style: theme.textTheme.titleMedium,
        ),
        if (sizes != null) ...[
          const SizedBox(height: AppSpacing.lg),
          RestaurantSizePicker(
            group: sizes,
            selectedId: product.id,
            onSelect: onSize,
          ),
          if (resetAddons)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.restaurantSizeReset,
                style: theme.textTheme.bodyMedium,
              ),
            ),
        ],
        if (description.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        if (variants.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          Text(
            l10n.productVariant,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final variant in variants)
                restaurantChoiceChip(
                  context,
                  key: ValueKey('restaurant-variant-${variant.id}'),
                  label: '${variant.name} · ${Uzs.format(variant.price)}',
                  selected: selection.variantId == variant.id,
                  onSelected: (_) =>
                      onSelection(selection.selectVariant(variant.id)),
                ),
            ],
          ),
        ],
        for (final group in selection.addonGroups)
          if (group.options.any((option) => option.isAvailable) ||
              DishSelection.minimumFor(group) > 0) ...[
            const SizedBox(height: AppSpacing.xl),
            AddonGroupPicker(
              group: group,
              selection: selection,
              showValidation: showValidation,
              onToggle: (option) {
                final result = selection.toggle(group, option);
                if (result.maxReached) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text(l10n.productChooseMax),
                      ),
                    );
                  return;
                }
                onSelection(result.selection);
              },
            ),
          ],
        if (detail == null && product.requiresConfiguration) ...[
          const SizedBox(height: AppSpacing.xl),
          if (detailAsync.hasError)
            Row(
              children: [
                Expanded(child: Text(l10n.errorUnknown)),
                TextButton(
                  key: const ValueKey('restaurant-dish-retry'),
                  onPressed: onRetryDetail,
                  child: Text(l10n.commonRetry),
                ),
              ],
            )
          else
            const LinearProgressIndicator(
              key: ValueKey('restaurant-dish-loading'),
            ),
        ],
        if (selection.isUnsatisfiable) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            l10n.productUnavailable,
            key: const ValueKey('restaurant-dish-unsatisfiable'),
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
          ),
        ],
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.product,
    required this.selection,
    required this.waitingForDetail,
    required this.adding,
    required this.onQuantity,
    required this.onAdd,
  });

  final ProductSummary product;
  final DishSelection selection;
  final bool waitingForDetail;
  final bool adding;
  final ValueChanged<int> onQuantity;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final available =
        product.isPurchasable && !product.isSoldOut && !product.inReview;
    final enabled = available && !selection.isUnsatisfiable;
    final total = selection.totalPrice;
    final String label;
    String? totalText;
    if (product.inReview) {
      label = l10n.productInReview;
    } else if (product.isSoldOut) {
      label = l10n.productSoldOut;
    } else if (!enabled) {
      label = l10n.productUnavailable;
    } else {
      label = l10n.productAddToCart;
      totalText = total == null ? null : Uzs.format(total);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.md,
          AppSpacing.screenH,
          AppSpacing.md,
        ),
        child: Row(
          children: [
            if (enabled) ...[
              _QuantityStepper(
                value: selection.quantity,
                onChanged: adding ? null : onQuantity,
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: SizedBox(
                height: 52,
                child: FilledButton(
                  key: const ValueKey('restaurant-dish-add'),
                  onPressed: enabled && !waitingForDetail && !adding
                      ? onAdd
                      : null,
                  child: adding
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      // Ikki qator: yozuv va jami — matn kichraymasin.
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                label,
                                maxLines: 1,
                                // Rang tugmadan meros (yoqilgan/o'chiq).
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  height: 1.15,
                                ),
                              ),
                              if (totalText != null)
                                Text(
                                  totalText,
                                  key: const ValueKey('restaurant-dish-total'),
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                  ),
                                ),
                            ],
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
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final change = onChanged;
    // Och kulrang fon emas — oq fonda aniq chegara (savatdagi stepper kabi).
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.primary),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('restaurant-dish-decrease'),
            tooltip: l10n.cartDecreaseQuantity,
            onPressed: change == null || value <= 1
                ? null
                : () => change(value - 1),
            color: colors.primary,
            icon: const Icon(Icons.remove),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24),
            child: Text(
              '$value',
              key: const ValueKey('restaurant-dish-quantity'),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            key: const ValueKey('restaurant-dish-increase'),
            tooltip: l10n.cartIncreaseQuantity,
            onPressed: change == null || value >= DishSelection.maxQuantity
                ? null
                : () => change(value + 1),
            color: colors.primary,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

/// Taom rasmlari: bitta bo'lsa oddiy rasm, ko'p bo'lsa yonga suriladi
/// (pastda nuqtalar). O'ng yuqorida "kattalashtirish" belgisi — bosilsa
/// to'liq ekran ko'rgich ochiladi.
class _DishPhotos extends StatefulWidget {
  const _DishPhotos({
    required this.photos,
    required this.fallbackUrl,
    required this.title,
    required this.decodeWidth,
  });

  final List<String> photos;
  final String? fallbackUrl;
  final String title;
  final int decodeWidth;

  @override
  State<_DishPhotos> createState() => _DishPhotosState();
}

class _DishPhotosState extends State<_DishPhotos> {
  final _controller = PageController();
  int _index = 0;

  @override
  void didUpdateWidget(covariant _DishPhotos oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Detail yuklanib rasmlar soni o'zgarsa — birinchisiga qaytamiz.
    if (oldWidget.photos.length != widget.photos.length && _index != 0) {
      _index = 0;
      if (_controller.hasClients) _controller.jumpToPage(0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openViewer() async {
    final photos = widget.photos;
    if (photos.isEmpty) return;
    final index = await showProductPhotoViewer(
      context,
      photos: photos,
      initialIndex: _index,
      title: widget.title,
    );
    if (!mounted || index == null || index == _index) return;
    if (photos.length > 1 && _controller.hasClients) {
      _controller.jumpToPage(index);
    }
  }

  Widget _image(String? url) => ProductImageView(
    imageUrl: url,
    memCacheWidth: widget.decodeWidth,
    keepPreviousImage: true,
  );

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final many = photos.length > 1;
    return AspectRatio(
      // Menyudagi kartalar kabi kvadrat.
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              key: const ValueKey('restaurant-dish-photo'),
              onTap: photos.isEmpty ? null : () => unawaited(_openViewer()),
              child: many
                  ? PageView.builder(
                      key: const ValueKey('restaurant-dish-photos'),
                      controller: _controller,
                      itemCount: photos.length,
                      onPageChanged: (index) => setState(() => _index = index),
                      itemBuilder: (context, index) => _image(photos[index]),
                    )
                  : _image(widget.fallbackUrl ?? photos.firstOrNull),
            ),
            if (photos.isNotEmpty)
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: _ZoomHint(onTap: () => unawaited(_openViewer())),
              ),
            if (many)
              Positioned(
                left: 0,
                right: 0,
                bottom: AppSpacing.sm,
                child: IgnorePointer(
                  child: _Dots(count: photos.length, index: _index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ZoomHint extends StatelessWidget {
  const _ZoomHint({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: AppLocalizations.of(context).productPhotoZoom,
    child: Material(
      key: const ValueKey('restaurant-dish-zoom'),
      color: Colors.black.withValues(alpha: .45),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(7),
          child: Icon(
            Icons.zoom_out_map_rounded,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Center(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                width: i == index ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: i == index ? 1 : .6),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
