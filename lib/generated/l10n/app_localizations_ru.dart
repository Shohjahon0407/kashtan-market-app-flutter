// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get catalogFilters => 'Фильтры';

  @override
  String get orderCheckPending => 'Проверить заказ';

  @override
  String get orderDamaged =>
      'Не удалось восстановить попытку. Проверьте заказы перед новой покупкой.';

  @override
  String get orderChecked => 'Я проверил заказы';

  @override
  String get orderAgain => 'Повторить заказ';

  @override
  String get orderAddAvailable => 'Добавить выбранное в корзину';

  @override
  String get orderRecheck => 'Цена или наличие изменились. Проверьте ещё раз.';

  @override
  String get orderReselect => 'Выберите заново';

  @override
  String get orderLastSync => 'Последнее обновление';

  @override
  String get orderStale => 'Не удалось обновить. Данные устарели.';

  @override
  String get searchAvailable => 'В наличии';

  @override
  String get searchPopular => 'Популярные запросы';

  @override
  String get paymeCheckFailed => 'Не удалось проверить доступность Payme';

  @override
  String get homeMarinade => 'Маринады';

  @override
  String get homeNoStores => 'Пока нет доступных магазинов';

  @override
  String get shashlikSubtitle => 'Маринованные продукты для приготовления';

  @override
  String get shashlikSearchHint => 'Шашлык, уголь или другой товар';

  @override
  String get shashlikKg => 'кг';

  @override
  String get shashlikCartUpdated => 'Корзина обновлена';

  @override
  String get shashlikSaveQuantity => 'Сохранить количество';

  @override
  String get shashlikChooseQuantity => 'Выбрать количество';

  @override
  String get shashlikPieceUnit => 'шт.';

  @override
  String get shashlikKilogramUnit => 'кг';

  @override
  String cartItemsInCartTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товара в корзине',
      many: '$count товаров в корзине',
      few: '$count товара в корзине',
      one: '$count товар в корзине',
    );
    return '$_temp0';
  }

  @override
  String get cartCheckoutAction => 'Оформить';

  @override
  String get cartOrderSummaryTitle => 'Ваш заказ';

  @override
  String cartItemsLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товара',
      many: '$count товаров',
      few: '$count товара',
      one: '$count товар',
    );
    return '$_temp0';
  }

  @override
  String get cartDiscount => 'Скидка';

  @override
  String cartPerUnit(String price) {
    return '$price/шт';
  }

  @override
  String get deliveryEstimateTitle => 'Ориентировочный срок доставки';

  @override
  String get deliveryEstimateAvailabilityHint =>
      'Уточняется с учётом наличия товаров';

  @override
  String cartMinimumHint(String amount) {
    return 'Минимальный заказ для доставки — ещё $amount';
  }

  @override
  String get checkoutReceiveMethod => 'Способ получения';

  @override
  String get checkoutCourier => 'Курьер';

  @override
  String get checkoutPickupFree => 'бесплатно';

  @override
  String get checkoutChooseAddressHint => 'выберите адрес';

  @override
  String get checkoutChangeOther => 'Выбрать другой';

  @override
  String get checkoutChooseAddressAction => 'Выбрать адрес';

  @override
  String get checkoutDeliveryAddressLabel => 'Адрес доставки';

  @override
  String get checkoutPickupStoreLabel => 'Самовывоз из магазина';

  @override
  String get checkoutQuoteCalculating => 'Рассчитываем стоимость доставки…';

  @override
  String get checkoutRecipient => 'Получатель';

  @override
  String get checkoutRecipientName => 'Имя';

  @override
  String get checkoutRecipientPhone => 'Номер телефона';

  @override
  String get checkoutRecipientSave => 'Сохранить';

  @override
  String get checkoutRecipientReset => 'Получу сам';

  @override
  String get checkoutRecipientPhoneInvalid => 'Введите корректный номер';

  @override
  String get checkoutRecipientNameRequired => 'Введите имя получателя';

  @override
  String get checkoutPickupReadyHint => 'Сообщим, когда заказ будет готов';

  @override
  String get checkoutPaymentType => 'Способ оплаты';

  @override
  String get checkoutOrderSummary => 'Ваш заказ';

  @override
  String get checkoutPayOnReceive => 'Оплата при получении';

  @override
  String get checkoutPayOnReceiveCaption => 'Наличными курьеру или в магазине';

  @override
  String get checkoutPayOnlineCaption =>
      'Payme — UZCARD, HUMO, Visa, Mastercard';

  @override
  String get checkoutPayWithPayme => 'Оплатить через Payme';

  @override
  String get checkoutDeliveryFree => 'Бесплатно';

  @override
  String get checkoutTotal => 'Итого';

  @override
  String get checkoutMinimumTitle => 'Не набрана минимальная сумма заказа';

  @override
  String get cartContinueOrder => 'Продолжить оформление';

  @override
  String get cartSelectDeliveryAddress => 'Выбрать адрес доставки';

  @override
  String get cartMinimumRecommendations => 'Дополните заказ до минимума';

  @override
  String get cartAllProducts => 'Все товары';

  @override
  String get cartUpdating => 'Обновляем расчёт…';

  @override
  String get cartDeliveryUnknown =>
      'Стоимость доставки рассчитаем после выбора адреса';

  @override
  String get cartEdit => 'Редактировать корзину';

  @override
  String get cartChoosePickup => 'Выберите филиал для самовывоза';

  @override
  String get cartOrderChanged =>
      'Условия заказа изменились. Проверьте корзину.';

  @override
  String get cartStockUnavailable =>
      'Выбранного количества сейчас нет в наличии. Уменьшите количество.';

  @override
  String cartStockAvailableOnly(int count) {
    return 'На складе осталось только $count шт.';
  }

  @override
  String cartWeightLimit(String kg) {
    return 'За один заказ можно не более $kg кг мяса';
  }

  @override
  String cartQuantityLimit(int count) {
    return 'Одного товара можно добавить не более $count шт.';
  }

  @override
  String get cartProductsTitle => 'Товары';

  @override
  String get cartDeliveryNotAvailable => 'Доставка по этому адресу недоступна';

  @override
  String get cartRefreshError =>
      'Не удалось обновить корзину. Попробуйте ещё раз.';

  @override
  String get checkoutReviewTitle => 'Проверьте заказ';

  @override
  String checkoutProductsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товара',
      many: '$count товаров',
      few: '$count товара',
      one: '$count товар',
    );
    return '$_temp0';
  }

  @override
  String get checkoutEditCart => 'Редактировать корзину';

  @override
  String get checkoutCartChanged =>
      'Корзина изменилась. Проверьте состав и сумму и подтвердите снова.';

  @override
  String get checkoutReceiptOpen => 'Посмотреть товары';

  @override
  String get deliveryAddressTitle => 'Адрес доставки';

  @override
  String get deliveryAddressSubtitle => 'Куда доставить заказ?';

  @override
  String get deliveryAddressSavedHint =>
      'Выберите сохранённый адрес для заказа.';

  @override
  String get deliveryAddressConfirm => 'Доставить по выбранному адресу';

  @override
  String get deliveryAddressAdd => 'Добавить новый адрес';

  @override
  String get deliveryAddressAddOnMap => 'Добавить адрес на карте';

  @override
  String get deliveryAddressEmpty =>
      'Добавьте адрес доставки для этого заказа.';

  @override
  String get deliveryAddressSave => 'Сохранить адрес';

  @override
  String get deliveryAddressChange => 'Выбрать другой адрес';

  @override
  String get deliveryAddressCalculating => 'Рассчитываем стоимость доставки…';

  @override
  String get deliveryAddressGpsHint =>
      'Вы можете выбрать сохранённый адрес даже без GPS.';

  @override
  String get checkoutMinimumIncludesDelivery =>
      'Учитывается сумма товаров и стоимость доставки.';

  @override
  String get checkoutMinimumNeedsAddress =>
      'Выберите адрес, чтобы рассчитать доставку.';

  @override
  String get addressCoverageLoading => 'Загружаем данные карты…';

  @override
  String get addressRadiusLimit =>
      'Выберите точку внутри зелёного круга. Адрес за пределами зоны подтвердить нельзя.';

  @override
  String get mapLocateMe => 'Где я';

  @override
  String get mapChooseHere => 'Выбрать это место';

  @override
  String get mapAddressDetails => 'Детали адреса';

  @override
  String get mapMoveHint => 'Переместите карту или нажмите на нужное место';

  @override
  String get promoTitle => 'Мои бесплатные доставки';

  @override
  String promoGuest(int count) {
    return 'Бесплатная доставка первых $count заказов';
  }

  @override
  String promoLeft(int limit, int count) {
    return 'Бесплатных доставок: $count из $limit';
  }

  @override
  String get promoRules =>
      'Общий лимит для всех магазинов. Товары оплачиваются отдельно. На устройстве только для первого подтверждённого аккаунта.';

  @override
  String get promoDiscount => 'Скидка на доставку';

  @override
  String promoSaved(String amount, int count) {
    return 'Экономия: $amount · Останется: $count';
  }

  @override
  String get promoChanged =>
      'Стоимость доставки изменилась. Проверьте итоговую сумму.';

  @override
  String get addressAddTitle => 'Добавить новый адрес';

  @override
  String get addressEditTitle => 'Изменить адрес';

  @override
  String get addressSelectPoint => 'Укажите точку доставки';

  @override
  String get addressMapHelp => 'Как выбрать адрес?';

  @override
  String get addressMapHelpBody =>
      'Нажмите GPS или передвиньте карту, чтобы выбрать любую точку. Выберите дом или работу и оставьте курьеру ориентир или код домофона. Адрес сохранится только после подтверждения. Возможность и стоимость доставки проверяются при оформлении заказа.';

  @override
  String get addressTypeHome => 'Дом';

  @override
  String get addressTypeWork => 'Работа';

  @override
  String get addressTypeOther => 'Другое';

  @override
  String get addressTypeLabel => 'ТИП АДРЕСА';

  @override
  String get addressCourierNote => 'Комментарий к адресу (необязательно)';

  @override
  String get addressCourierNoteHint =>
      'Например: ворота за магазином, код домофона 124';

  @override
  String get addressConfirmPoint => 'Подтвердить этот адрес';

  @override
  String get addressMapRetry => 'Карта не загрузилась. Повторить';

  @override
  String get categoryAdDetails => 'Подробнее';

  @override
  String get categorySearchHint => 'Поиск товаров в этой категории…';

  @override
  String get categoryRecommendationsTitle => 'Рекомендуем вам';

  @override
  String get categoryProductsTitle => 'Товары категории';

  @override
  String get categorySearchFallback =>
      'В этой категории не найдено. Результаты из других категорий Xozmak:';

  @override
  String get appUpdateTitle => 'Доступно обновление';

  @override
  String appUpdateBody(String version) {
    return 'Вышла версия $version. Обновите приложение, чтобы воспользоваться новыми возможностями и улучшениями.';
  }

  @override
  String get appUpdateDownload => 'Скачать';

  @override
  String get appUpdateLater => 'Позже';

  @override
  String get appUpdateOpenFailed =>
      'Не удалось открыть магазин приложений. Попробуйте ещё раз или обновите приложение позже.';

  @override
  String get checkoutAddressActionHint => 'Выберите, куда доставить заказ';

  @override
  String get checkoutReceiptTitle => 'Состав заказа';

  @override
  String checkoutCartCount(int count) {
    return 'Товары: $count';
  }

  @override
  String get checkoutOptional => 'Необязательно';

  @override
  String get checkoutPaymentHint => 'Выберите удобный способ';

  @override
  String get checkoutPayOnline => 'Оплата онлайн';

  @override
  String get checkoutPayOnReceipt => 'При получении';

  @override
  String get checkoutPayOnPickup => 'При самовывозе';

  @override
  String get checkoutNotePlaceholder =>
      'Например, код двери или пожелания по доставке...';

  @override
  String get checkoutNoteNoBell => 'Не звоните в дверной звонок';

  @override
  String get checkoutNoteCall => 'Позвоните по прибытии';

  @override
  String get checkoutNoteNoOnion => 'Без лука';

  @override
  String get checkoutNotePickupPlaceholder =>
      'Например, когда заберёте заказ, или пожелания к нему...';

  @override
  String get checkoutNoteCallWhenReady => 'Позвоните, когда будет готово';

  @override
  String get checkoutCostBreakdown => 'Стоимость заказа';

  @override
  String get checkoutGrandTotal => 'Итого к оплате';

  @override
  String get checkoutSelectedAddress => 'Выбран';

  @override
  String get checkoutReviewHint =>
      'Проверьте адрес и заказ перед подтверждением';

  @override
  String get checkoutReviewHintPickup =>
      'Проверьте филиал и заказ перед подтверждением';

  @override
  String get checkoutHelpTitle => 'Об оформлении заказа';

  @override
  String get checkoutHelpBody =>
      'Выберите адрес и способ оплаты. Зона доставки показана на карте. Заказ можно подтвердить после проверки адреса и стоимости доставки. Для самовывоза выберите подходящий филиал.';

  @override
  String get catalogImagelessPull =>
      'Потяните вверх ещё раз, чтобы увидеть товары без фото';

  @override
  String get catalogImagelessRelease => 'Отпустите';

  @override
  String get catalogImagelessShow => 'Показать товары без фото';

  @override
  String get catalogUnavailableShow => 'Показать товары не в наличии';

  @override
  String get addressLocationUnavailable =>
      'Не удалось определить местоположение. Проверьте GPS или выберите точку на карте.';

  @override
  String get appName => 'Besh Kashtan';

  @override
  String get commonRetry => 'Повторить';

  @override
  String get commonFieldRequired => 'Заполните это поле';

  @override
  String get commonCancel => 'Отмена';

  @override
  String get commonSave => 'Сохранить';

  @override
  String get commonContinue => 'Продолжить';

  @override
  String get commonClose => 'Закрыть';

  @override
  String get commonSearch => 'Поиск';

  @override
  String get commonAll => 'Все';

  @override
  String get commonLoading => 'Загрузка...';

  @override
  String get commonLoadingSlow => 'Загрузка занимает чуть больше времени…';

  @override
  String get commonEmpty => 'Пока пусто';

  @override
  String get commonYes => 'Да';

  @override
  String get commonNo => 'Нет';

  @override
  String get offlineBanner => 'Нет интернета';

  @override
  String get connectionServerUnavailable => 'Пока не удалось подключиться';

  @override
  String get offlineStaleData => 'Сохранённые данные';

  @override
  String get errorNetwork =>
      'Не удалось подключиться к интернету. Проверьте соединение и попробуйте ещё раз.';

  @override
  String get errorNetworkSlow =>
      'Загрузка заняла слишком много времени. Проверьте интернет и попробуйте ещё раз.';

  @override
  String get errorServer =>
      'Пока не удалось выполнить действие. Попробуйте ещё раз немного позже.';

  @override
  String get errorUnknown =>
      'Не удалось выполнить действие. Попробуйте ещё раз.';

  @override
  String get errorSessionExpired =>
      'Чтобы продолжить, войдите в приложение снова.';

  @override
  String get errorThrottled => 'Слишком много попыток. Подождите немного.';

  @override
  String get errorNotFound => 'Не найдено.';

  @override
  String get errorForbidden => 'Нет доступа к этому действию.';

  @override
  String get authPhoneTitle => 'Ваш номер телефона';

  @override
  String get authPhoneSubtitle => 'Введите номер для входа';

  @override
  String get authRequiredTitle => 'Добро пожаловать!';

  @override
  String get authRequiredSubtitle => 'Выберите способ входа';

  @override
  String get authWhyNeeded =>
      'Номер нужен, чтобы доставить заказ и связаться с вами.';

  @override
  String get authByPhone => 'Войти по номеру телефона';

  @override
  String get authOr => 'или';

  @override
  String get authBotNumber => 'Введите номер, чтобы получить код от бота';

  @override
  String get authPhoneHint => '90 123 45 67';

  @override
  String get authSendCode => 'Получить код';

  @override
  String get authOtpTitle => 'Код подтверждения';

  @override
  String authOtpSubtitle(String phone) {
    return 'Введите 6-значный код, отправленный на $phone';
  }

  @override
  String get authOtpResend => 'Отправить код повторно';

  @override
  String authOtpResendIn(int seconds) {
    return 'Повторная отправка через $seconds сек.';
  }

  @override
  String authOtpExpiresIn(int seconds) {
    return 'Код истечёт через $seconds сек.';
  }

  @override
  String get authConsentPrefix => 'Продолжая, вы соглашаетесь с ';

  @override
  String get authConsentTerms => 'Условиями использования';

  @override
  String get authConsentAnd => ' и ';

  @override
  String get authConsentPrivacy => 'Политикой конфиденциальности';

  @override
  String get authConsentSuffix => '.';

  @override
  String get authLogout => 'Выйти';

  @override
  String get authErrorOtpCooldown =>
      'Подождите немного перед повторной отправкой.';

  @override
  String get authErrorOtpHourLimit => 'Не более 9 кодов в час.';

  @override
  String get authErrorOtpInvalid => 'Неверный код. Проверьте ещё раз.';

  @override
  String get authErrorOtpExpired =>
      'Срок действия кода истёк. Запросите новый.';

  @override
  String get authErrorOtpAttempts => 'Попытки исчерпаны. Запросите новый код.';

  @override
  String get authErrorSmsFailed => 'SMS не отправлено. Попробуйте позже.';

  @override
  String get authErrorInvalidPhone => 'Неверный номер телефона.';

  @override
  String get onboardingNameTitle => 'Ваше имя';

  @override
  String get onboardingNameSubtitle => 'Будет показано в заказах';

  @override
  String get onboardingLocationTitle => 'Ваш адрес';

  @override
  String get onboardingLocationSubtitle =>
      'Нужен для расчёта стоимости доставки';

  @override
  String get storeGrocery => 'Продукты';

  @override
  String get storeHousehold => 'Товары для дома';

  @override
  String get storeRestaurant => 'Ресторан';

  @override
  String get storeShashlik => 'Шашлык';

  @override
  String get storeMeat => 'Мясные продукты';

  @override
  String get storeMeatAssortment => 'Говядина, баранина, конина, казы';

  @override
  String get meatShop => 'Мясная лавка';

  @override
  String get meatSearch => 'Поиск мяса и казы';

  @override
  String get meatBeef => 'Говядина';

  @override
  String get meatLamb => 'Баранина';

  @override
  String get meatHorse => 'Конина';

  @override
  String get meatLiver => 'Печень';

  @override
  String get meatOther => 'Другое';

  @override
  String get meatChooseWeight => 'Выбрать вес';

  @override
  String get meatChooseCount => 'Выбрать количество';

  @override
  String get meatWeight => 'Вес';

  @override
  String get meatGram => 'г';

  @override
  String get meatKg => 'кг';

  @override
  String meatRemaining(String kg) {
    return 'Можно добавить ещё $kg кг';
  }

  @override
  String get meatLimitReached => 'Достигнут лимит веса';

  @override
  String get meatOrderWeight => 'Вес заказа';

  @override
  String meatOverLimit(String kg) {
    return 'Уменьшите вес на $kg кг';
  }

  @override
  String get meatProductLamb => 'Баранина';

  @override
  String get meatProductBeef => 'Говядина';

  @override
  String get meatProductHorse => 'Конина';

  @override
  String get meatProductQazi => 'Казы';

  @override
  String get meatProductBeefLiver => 'Говяжья печень';

  @override
  String get meatProductLambLiver => 'Баранья печень';

  @override
  String get shashlikSectionKebabs => 'Шашлыки';

  @override
  String get shashlikSectionCharcoal => 'Уголь';

  @override
  String get shashlikSectionOther => 'Другое';

  @override
  String get shashlikCharcoalNudgeTitle => 'Уголь тоже нужен?';

  @override
  String get shashlikCharcoalNudgeBody =>
      'Добавьте уголь, чтобы пожарить шашлык.';

  @override
  String get shashlikCharcoalNudgeAction => 'Выбрать уголь';

  @override
  String get shashlikFamilyBeefJazz => 'Говяжий шашлык';

  @override
  String get shashlikFamilyLambJazz => 'Бараний шашлык';

  @override
  String get shashlikFamilyChicken => 'Куриные крылышки';

  @override
  String get shashlikFamilyLiver => 'Печень';

  @override
  String get shashlikFamilyMince => 'Фарш';

  @override
  String get shashlikOptionSkewered => 'На шампуре';

  @override
  String get shashlikOptionByKilo => 'На вес';

  @override
  String get shashlikOptionMince => 'Фарш';

  @override
  String get shashlikOptionBreadMince => 'Фарш с хлебом';

  @override
  String get shashlikOptionKiloMince => 'Фарш на вес';

  @override
  String get shashlikChooseProduct => 'Выберите вид продукта и количество';

  @override
  String get shashlikQuantity => 'Количество';

  @override
  String get shashlikQuantityHint =>
      'Прокрутите для выбора или нажмите число для ввода';

  @override
  String shashlikQuantityInvalid(int max) {
    return 'Введите целое число от 1 до $max';
  }

  @override
  String meatWeightLimitHint(String kg) {
    return 'Не более $kg кг за один заказ';
  }

  @override
  String get shashlikAddToCart => 'Добавить в корзину';

  @override
  String shashlikPriceFrom(String price) {
    return 'от $price';
  }

  @override
  String shashlikKilogramPrice(String price) {
    return 'За килограмм $price';
  }

  @override
  String shashlikPieceQuantity(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count штуки',
      many: '$count штук',
      few: '$count штуки',
      one: '$count штука',
    );
    return '$_temp0';
  }

  @override
  String shashlikKilogramQuantity(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count килограмма',
      many: '$count килограммов',
      few: '$count килограмма',
      one: '$count килограмм',
    );
    return '$_temp0';
  }

  @override
  String shashlikInCart(int count) {
    return 'В корзине: $count';
  }

  @override
  String get cartTitle => 'Корзина';

  @override
  String get cartEmpty => 'Корзина пуста';

  @override
  String get cartEmptyNow => 'Ваша корзина пока пуста';

  @override
  String get cartRecommendationsTitle => 'Может пригодиться';

  @override
  String get mapAttributionTitle => 'Источники карты';

  @override
  String checkoutDeliveryMinimum(String amount) {
    return 'Минимальная сумма для доставки: $amount';
  }

  @override
  String checkoutMinimumRemaining(String amount) {
    return 'До минимального заказа ещё $amount';
  }

  @override
  String get checkoutMinimumReached => 'Минимальная сумма заказа набрана';

  @override
  String get checkoutAddProducts => 'Добавить товары';

  @override
  String get cartEmptyStore => 'Корзина пуста';

  @override
  String get cartMainSubtitle =>
      'Каждый магазин доставляет и оформляет заказ отдельно';

  @override
  String cartItemsCount(int count) {
    return '$count шт.';
  }

  @override
  String get cartCheckout => 'Оформить заказ';

  @override
  String get cartTotal => 'Итого';

  @override
  String get cartSubtotal => 'Товары';

  @override
  String get cartDeliveryFee => 'Доставка';

  @override
  String get ordersTitle => 'Заказы';

  @override
  String get ordersEmpty => 'Пока нет заказов';

  @override
  String get profileTitle => 'Профиль';

  @override
  String get profilePrivacyPolicy => 'Политика конфиденциальности';

  @override
  String profileAppVersion(String version) {
    return 'Версия $version';
  }

  @override
  String get profileDeleteAccount => 'Удалить аккаунт';

  @override
  String get profileDeleteAccountTitle => 'Полное удаление аккаунта';

  @override
  String get profileDeleteAccountWarning =>
      'Ваше имя, номер телефона, адреса, корзина, избранное и отзывы будут удалены. Это действие необратимо. Для подтверждения мы отправим SMS-код.';

  @override
  String get profileDeleteAccountSendCode => 'Отправить код';

  @override
  String get profileDeleteAccountCodeHint =>
      'Введите код, отправленный на ваш телефон. После подтверждения аккаунт будет удалён немедленно.';

  @override
  String get profileDeleteAccountConfirm => 'Удалить навсегда';

  @override
  String get profileLanguage => 'Язык';

  @override
  String get profileAddresses => 'Адреса';

  @override
  String get profileSectionAccount => 'Аккаунт';

  @override
  String get profileSectionHelp => 'Помощь';

  @override
  String get profileSectionLegal => 'Правовая информация';

  @override
  String get profileNotifications => 'Уведомления';

  @override
  String get profileSupport => 'Помощь';

  @override
  String get languageUz => 'O\'zbekcha';

  @override
  String get languageUzCyrl => 'Ўзбекча';

  @override
  String get languageRu => 'Русский';

  @override
  String get devPlaygroundTitle => 'Проверка API';

  @override
  String get devPlaygroundSubtitle => 'Ответ GET /home/ и переключение языка';

  @override
  String get devFetch => 'Отправить запрос';

  @override
  String get devApiLang => 'Отправлено на сервер lang';

  @override
  String get devScript => 'Письменность';

  @override
  String get devResponseSize => 'Размер ответа';

  @override
  String devItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count элементов',
      few: '$count элемента',
      one: '$count элемент',
      zero: 'Нет элементов',
    );
    return '$_temp0';
  }

  @override
  String errorThrottledSeconds(int seconds) {
    return 'Слишком много попыток. Повторите через $seconds сек.';
  }

  @override
  String get authChangeNumber => 'Изменить номер';

  @override
  String get authOtpHint => '6-значный код из SMS';

  @override
  String get authOtpExpired => 'Срок действия кода истёк';

  @override
  String get authPhoneInvalidOperator => 'Такого кода оператора не существует.';

  @override
  String get authTelegramContinue => 'Получить код в Telegram';

  @override
  String get authOtpTelegramFallback =>
      'Не пришло SMS? Получите код в Telegram';

  @override
  String authOtpSubtitleTelegram(String phone) {
    return 'Код для $phone придёт в Telegram-бот Besh Kashtan: нажмите в боте «Запустить» (Start) и введите код здесь.';
  }

  @override
  String get authTelegramOpen => 'Открыть Telegram';

  @override
  String get authOtpPaste => 'Вставить код';

  @override
  String get authOtpPasteEmpty => 'Скопированный 6-значный код не найден.';

  @override
  String get authOtpViaSms => 'Получить код по SMS';

  @override
  String get authErrorTelegramUnavailable =>
      'Вход через Telegram сейчас недоступен. Получите код по SMS.';

  @override
  String get authTelegramOpenFailed =>
      'Не удалось открыть Telegram. Проверьте, что он установлен, или получите код по SMS.';

  @override
  String get authTelegramLogin => 'Войти через Telegram';

  @override
  String get authOtpTelegramLogin => 'Не пришло SMS? Войдите через Telegram';

  @override
  String get authTelegramLoginHint =>
      'Подтвердите вход в Telegram и разрешите доступ к номеру телефона.';

  @override
  String get authTelegramLoginCompleting => 'Выполняется вход…';

  @override
  String get authTelegramLoginCancelled =>
      'Вход в Telegram не подтверждён. Попробуйте ещё раз или войдите по SMS.';

  @override
  String get authErrorTelegramLoginExpired =>
      'Время входа истекло. Нажмите «Войти через Telegram» ещё раз.';

  @override
  String get authErrorTelegramLoginFailed =>
      'Не удалось войти через Telegram. Попробуйте ещё раз или войдите по SMS.';

  @override
  String get authErrorTelegramPhoneRequired =>
      'Telegram не передал ваш номер. Попробуйте ещё раз и разрешите доступ к номеру или войдите по SMS.';

  @override
  String get authErrorTelegramPhoneNotUz =>
      'Номер в вашем Telegram не узбекский. Войдите по SMS.';

  @override
  String get authErrorAccountBlocked =>
      'Этот аккаунт заблокирован. Обратитесь в службу поддержки.';

  @override
  String get homeGreeting => 'Добро пожаловать!';

  @override
  String get homePlaceholder =>
      'Главная страница будет построена на следующем этапе.';

  @override
  String get homeDeliverTitle => 'Доставим к вам домой';

  @override
  String get homeAddressNotSelected => 'Адрес не выбран';

  @override
  String get homeReturn => 'Вернуться на главную';

  @override
  String get homeMeatLabel => 'Мясо';

  @override
  String get homeSearchHint => 'Поиск товаров и блюд';

  @override
  String get homeTrackOrder => 'Отследить заказ';

  @override
  String get homeStoresTitle => 'Магазины';

  @override
  String get homePreparedGrill => 'Готовый шашлык';

  @override
  String get homeHouseholdBrand => 'Хозмак';

  @override
  String get homeMarinadeCaption => 'Для мангала';

  @override
  String get homePreparedMeals => 'Готовые блюда';

  @override
  String get homeHouseholdDescription => 'Хозмак · На каждый день';

  @override
  String get homeShashlikTitle => 'Шашлык в маринаде';

  @override
  String get homeShashlikDescription => 'Можно сразу на мангал';

  @override
  String get homeOfiyatTitle => 'Ресторан «Офият»';

  @override
  String get homeOfiyatSubtitle => 'Национальная кухня';

  @override
  String get homeOfiyatOrderAction => 'Открыть меню';

  @override
  String get homeGrocerySubtitle => 'Товары на каждый день';

  @override
  String get homeHouseholdSubtitle => 'Товары для дома';

  @override
  String get homeShashlikSubtitle => 'Готово к приготовлению';

  @override
  String get homeMissingProductAction => 'Не нашли нужный товар?';

  @override
  String get homeRequestText => 'Текст';

  @override
  String get homeRequestImage => 'Фото';

  @override
  String get homeRequestVoice => 'Голос';

  @override
  String get searchHint => 'Найти товар';

  @override
  String get searchStartTyping => 'Начните вводить запрос';

  @override
  String get searchEmpty => 'Ничего не найдено';

  @override
  String searchResultsCount(String count) {
    return 'Результаты $count';
  }

  @override
  String get searchMissingTitle => 'Не нашли нужный товар?';

  @override
  String get searchMissingSubtitle =>
      'Оставьте заявку текстом, фотографией или голосом';

  @override
  String get storeComingSoon => 'Этот раздел будет построен на следующем этапе';

  @override
  String get profileSheetTitle => 'Профиль';

  @override
  String get profileUnnamed => 'Пользователь';

  @override
  String get profileChooseStore => 'Выберите магазин';

  @override
  String get notificationsComingSoon => 'Уведомления скоро появятся';

  @override
  String get commonDelete => 'Удалить';

  @override
  String get commonEdit => 'Изменить';

  @override
  String get commonDone => 'Готово';

  @override
  String get commonAdd => 'Добавить';

  @override
  String get navHome => 'Главная';

  @override
  String get navVideos => 'Видео';

  @override
  String get navProducts => 'Товары';

  @override
  String get navFavorites => 'Избранное';

  @override
  String get navCart => 'Корзина';

  @override
  String get navOrders => 'Заказы';

  @override
  String get catalogTitle => 'Товары';

  @override
  String catalogProductVarietyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товара',
      many: '$count товаров',
      few: '$count товара',
      one: '$count товар',
    );
    return '$_temp0';
  }

  @override
  String get catalogAllProducts => 'Все товары';

  @override
  String get catalogEmpty => 'В этом магазине пока нет товаров';

  @override
  String get catalogSearchHint => 'Поиск в этом магазине';

  @override
  String get catalogCategoryFilter => 'Категории';

  @override
  String get householdSearchHint => 'Поиск в Xozmak';

  @override
  String get catalogSort => 'Сортировка';

  @override
  String get catalogStandard => 'По умолчанию';

  @override
  String get catalogCheapest => 'Сначала дешевле';

  @override
  String get catalogExpensive => 'Сначала дороже';

  @override
  String get catalogBestRated => 'Высокий рейтинг';

  @override
  String get catalogPrice => 'Цена';

  @override
  String get catalogPriceMin => 'От';

  @override
  String get catalogPriceMax => 'До';

  @override
  String get catalogInvalidRange =>
      'Минимальная цена не должна превышать максимальную';

  @override
  String get catalogReset => 'Сбросить фильтры';

  @override
  String get catalogApply => 'Применить';

  @override
  String get catalogExplore => 'Смотреть';

  @override
  String get householdCategorySearchHint => 'Поиск категории';

  @override
  String get householdSectionHomeTools => 'Дом, ремонт и инструменты';

  @override
  String get householdSectionTechTransport => 'Техника и транспорт';

  @override
  String get householdSectionKitchenLiving => 'Кухня и хозяйство';

  @override
  String get householdSectionClothingCare => 'Одежда и уход';

  @override
  String get householdSectionKidsHobbyOther => 'Дети, хобби и другое';

  @override
  String get restaurantCartDishes => 'Блюда';

  @override
  String get restaurantPriceList => 'Цены';

  @override
  String get restaurantGrid => 'Карточки';

  @override
  String get restaurantOnlyAvailable => 'Только в наличии';

  @override
  String get restaurantRecent => 'Недавние запросы';

  @override
  String get restaurantPair => 'Вместе вкуснее';

  @override
  String get restaurantSizeReset => 'Размер изменён. Выберите добавки заново.';

  @override
  String get restaurantMore => 'Ещё';

  @override
  String get restaurantClearHistory => 'Очистить';

  @override
  String get restaurantLess => 'Свернуть';

  @override
  String get restaurantPopularSearch => 'Популярные блюда';

  @override
  String get restaurantMenuTab => 'Меню';

  @override
  String get restaurantCategories => 'Другие блюда';

  @override
  String get restaurantPullForCategories => 'Потяните вверх или нажмите';

  @override
  String get restaurantRecommended => 'Рекомендуем';

  @override
  String get restaurantOfiyatSubtitle => 'национальная кухня';

  @override
  String get restaurantCategoryOsh => 'Плов';

  @override
  String get restaurantCategorySoup => 'Супы';

  @override
  String get restaurantCategoryMains => 'Основные блюда';

  @override
  String get restaurantCategoryGrill => 'Шашлыки';

  @override
  String get restaurantCategorySalad => 'Салаты';

  @override
  String get restaurantCategoryBread => 'Лепёшки и самса';

  @override
  String get restaurantCategoryDrinks => 'Напитки';

  @override
  String get restaurantCategoryDesserts => 'Десерты';

  @override
  String get restaurantGroupHalim => 'Халим';

  @override
  String get restaurantGroupBeshbarmoq => 'Бешбармак';

  @override
  String get restaurantSearchHint => 'Поиск блюд';

  @override
  String get restaurantBackToMenu => 'Вернуться в меню';

  @override
  String get restaurantOtherDishes => 'Другие блюда';

  @override
  String get restaurantChooseOne => 'Выберите один вариант';

  @override
  String restaurantChooseUpTo(int count) {
    return 'Выберите до $count';
  }

  @override
  String restaurantMinimumOrder(String amount) {
    return 'Минимальный заказ для доставки: $amount';
  }

  @override
  String get restaurantPaymentCash => 'Оплата наличными';

  @override
  String get restaurantLoginToOrder => 'Войдите, чтобы оформить заказ';

  @override
  String get catalogFeatured => 'Рекомендуем';

  @override
  String get catalogDiscounted => 'Скидки';

  @override
  String get catalogPopular => 'Популярное';

  @override
  String get catalogNew => 'Новинки';

  @override
  String get favoritesTitle => 'Избранное';

  @override
  String get favoritesEmpty => 'В этом магазине нет избранных товаров';

  @override
  String get productUnavailable => 'Сейчас недоступно для покупки';

  @override
  String get productSoldOut => 'Закончилось';

  @override
  String get productSoldOutDetail => 'Это блюдо сейчас закончилось.';

  @override
  String get productOutOfStockDetail => 'Этого товара нет на складе.';

  @override
  String productStockLeft(int count) {
    return 'Остаток: $count шт.';
  }

  @override
  String productInStock(int count) {
    return 'В наличии: $count шт.';
  }

  @override
  String get paymeAwaitingPayment => 'Ожидаем оплату';

  @override
  String get paymePaymentRefundPending =>
      'Заказ отменён. Ожидается возврат денег.';

  @override
  String get paymePaymentRefunded => 'Деньги возвращены';

  @override
  String get paymePayButton => 'Оплатить через Payme';

  @override
  String get paymeCheckPayment => 'Проверить оплату';

  @override
  String get paymeUnavailable => 'Оплата через Payme временно недоступна';

  @override
  String get cartStoreConflict =>
      'В корзине есть товары другого магазина. Очистите корзину и добавьте товар снова.';

  @override
  String get paymePaymentPaid => 'Оплата выполнена';

  @override
  String get paymePaymentPending =>
      'Оплата ещё не подтверждена. Проверьте чуть позже';

  @override
  String get paymePaymentFailed => 'Оплата не прошла. Попробуйте ещё раз';

  @override
  String get paymePaymentCancelled => 'Оплата отменена';

  @override
  String get paymeLinkOpenFailed => 'Не удалось открыть страницу оплаты';

  @override
  String get productInReview => 'На проверке';

  @override
  String get productInReviewDetail =>
      'Этот товар на проверке. Пока недоступен для покупки.';

  @override
  String get reportProductButton => 'Неверный товар';

  @override
  String get reportProductConfirmTitle => 'Отправить администратору?';

  @override
  String get reportProductConfirmBody =>
      'Товар с неверным фото или категорией будет отправлен на проверку и временно снят с продажи до исправления.';

  @override
  String get reportProductConfirmAction => 'Отправить';

  @override
  String get reportProductSuccess => 'Отправлено. Товар взят на проверку.';

  @override
  String get productChooseOptions => 'Выбрать';

  @override
  String get productAddToCart => 'Добавить в корзину';

  @override
  String get productBuy => 'Купить';

  @override
  String get productAddShort => 'В корзину';

  @override
  String get productGoToCart => 'Перейти в корзину';

  @override
  String get productAdded => 'Товар добавлен в корзину';

  @override
  String get productAddedOpenCart => 'В корзину';

  @override
  String productImageCount(int count) {
    return 'Изображений: $count';
  }

  @override
  String get productDescription => 'Описание';

  @override
  String get productRelated => 'Похожие товары';

  @override
  String get productShare => 'Поделиться';

  @override
  String get productShareNotFound => 'Товар не найден или снят с продажи.';

  @override
  String get homeForYou => 'Блюда для вас';

  @override
  String get homeForYouSubtitle => 'Подобрали по вашим интересам';

  @override
  String catalogSimilarTo(String name) {
    return 'Похожие на «$name»';
  }

  @override
  String get productVariant => 'Выберите вариант';

  @override
  String get productAddons => 'Дополнения';

  @override
  String get productRequired => 'Обязательно';

  @override
  String get productChooseMin => 'Выберите не меньше указанного количества';

  @override
  String get productChooseMax => 'Достигнут предел выбора';

  @override
  String get productNote => 'Комментарий';

  @override
  String get productNoteHint => 'Например, без лука';

  @override
  String get cartClear => 'Очистить корзину';

  @override
  String get cartClearConfirm => 'Удалить все товары из корзины?';

  @override
  String get cartEmptyHint => 'Добавьте товары из каталога';

  @override
  String get cartVariant => 'Вариант';

  @override
  String get cartAddons => 'Дополнения';

  @override
  String get cartIncreaseQuantity => 'Увеличить количество';

  @override
  String get cartDecreaseQuantity => 'Уменьшить количество';

  @override
  String get checkoutTitle => 'Оформление заказа';

  @override
  String get checkoutFulfillment => 'Способ получения';

  @override
  String get checkoutDelivery => 'Доставка';

  @override
  String get checkoutPickup => 'Самовывоз';

  @override
  String get checkoutAddress => 'Адрес доставки';

  @override
  String get checkoutSelectAddress => 'Выберите адрес';

  @override
  String get checkoutAddAddress => 'Новый адрес';

  @override
  String get checkoutLocationPromptTitle => 'Выберите место доставки';

  @override
  String get checkoutLocationPromptHint =>
      'Для каждого заказа добавьте новое местоположение или заново выберите сохранённый адрес.';

  @override
  String get checkoutAddNewLocation => 'Добавить новое местоположение';

  @override
  String get checkoutSavedLocations => 'Сохранённые адреса';

  @override
  String get checkoutChooseOrChangeAddress => 'Выбрать или изменить адрес';

  @override
  String get checkoutBranch => 'Филиал самовывоза';

  @override
  String get checkoutSelectBranch => 'Выберите филиал';

  @override
  String get checkoutMixedStorePickup =>
      'Товары в корзине из разных физических магазинов. Самовывоз недоступен; выберите доставку или разделите корзину.';

  @override
  String get checkoutEstimateUnavailable =>
      'Доставка по этому адресу недоступна';

  @override
  String get checkoutDistance => 'Расстояние';

  @override
  String get checkoutPaymentMethod => 'Способ оплаты';

  @override
  String get checkoutPayPayme => 'Payme';

  @override
  String get checkoutPayCashCourier => 'Наличными курьеру';

  @override
  String get checkoutPayCashStore => 'Наличными в магазине';

  @override
  String get checkoutNote => 'Комментарий к заказу';

  @override
  String get checkoutSubmit => 'Подтвердить заказ';

  @override
  String get checkoutEmptyCart => 'Корзина пуста';

  @override
  String get addressTitle => 'Название адреса';

  @override
  String get addressTitleOptional => 'Название адреса (необязательно)';

  @override
  String get addressUnnamed => 'Точка на карте';

  @override
  String get addressDistrict => 'Район';

  @override
  String get addressNeighborhood => 'Махалля';

  @override
  String get addressStreet => 'Улица';

  @override
  String get addressHouse => 'Дом';

  @override
  String get addressApartment => 'Квартира';

  @override
  String get addressLandmark => 'Ориентир';

  @override
  String get addressSetDefault => 'Сделать основным';

  @override
  String get addressChooseOnMap => 'Выберите точку на карте';

  @override
  String get addressCurrentLocation => 'Определить моё местоположение';

  @override
  String get mapZoomIn => 'Увеличить карту';

  @override
  String get mapZoomOut => 'Уменьшить карту';

  @override
  String get addressLocationDenied =>
      'Доступ к геолокации не предоставлен. Выберите точку на карте вручную.';

  @override
  String get addressLocationRequired => 'Выберите точку на карте';

  @override
  String get addressesEmpty => 'Адреса пока не добавлены';

  @override
  String get addressDefaultLabel => 'Основной';

  @override
  String get orderOverdueTitle => 'Заказ задерживается';

  @override
  String get orderOverdueHint =>
      'Извините за задержку. Если есть вопросы, напишите в поддержку.';

  @override
  String orderCancelReason(String reason) {
    return 'Причина: $reason';
  }

  @override
  String get cartDeliveryFeePending => 'Рассчитается после выбора адреса';

  @override
  String get storeOpenNow => 'Открыто';

  @override
  String storeOpenUntil(String time) {
    return 'Открыто · до $time';
  }

  @override
  String get storeClosedNow => 'Сейчас закрыто';

  @override
  String storeClosedOpensAt(String time) {
    return 'Закрыто · откроется в $time';
  }

  @override
  String storeClosedOpensTomorrow(String time) {
    return 'Закрыто · откроется завтра в $time';
  }

  @override
  String get ordersToday => 'Активные и сегодня';

  @override
  String get ordersHistory => 'История';

  @override
  String get ordersTodayEmpty => 'Активных заказов нет';

  @override
  String get ordersHistoryEmpty => 'История заказов пуста';

  @override
  String ordersCartWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'В корзине $count товара',
      many: 'В корзине $count товаров',
      few: 'В корзине $count товара',
      one: 'В корзине $count товар',
    );
    return '$_temp0 — заказ ещё не оформлен';
  }

  @override
  String ordersMoreProducts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товара',
      many: '$count товаров',
      few: '$count товара',
      one: '$count товар',
    );
    return '+$_temp0';
  }

  @override
  String get ordersLoadMore => 'Показать ещё';

  @override
  String get ordersRecommendedTitle => 'Вам может понравиться';

  @override
  String get orderItems => 'Товары';

  @override
  String get orderAddress => 'Адрес';

  @override
  String get orderPickupBranch => 'Филиал самовывоза';

  @override
  String get orderCourier => 'Курьер';

  @override
  String get orderCancel => 'Отменить заказ';

  @override
  String get orderCancelConfirm => 'Отменить заказ?';

  @override
  String get orderCancelCallCourier =>
      'Курьер забрал заказ и уже в пути. Для отмены позвоните курьеру.';

  @override
  String get orderCancelCallAction => 'Позвонить курьеру';

  @override
  String get orderCourierPhoneUnavailable =>
      'Номер телефона курьера пока недоступен.';

  @override
  String get unsupportedStoreTitle => 'Неизвестный магазин';

  @override
  String get unsupportedStoreMessage =>
      'Этот тип магазина не поддерживается приложением.';

  @override
  String get unsupportedStoreBack => 'Вернуться на главную';

  @override
  String get routeNotFoundTitle => 'Страница не найдена';

  @override
  String get routeNotFoundMessage =>
      'Ссылка устарела или требует новой версии приложения.';

  @override
  String get supportCenterTitle => 'Помощь и обращения';

  @override
  String get supportFormIntro =>
      'Не нашли нужный товар, есть предложение или вопрос? Отправьте текст, изображение или голосовое сообщение.';

  @override
  String get supportMissingProductTitle => 'Запросить отсутствующий товар';

  @override
  String get supportMissingProductSubtitle =>
      'Сообщите нам о товаре, которого нет в приложении';

  @override
  String get supportMissingProductHint => 'Подробно опишите нужный товар';

  @override
  String get supportSuggestionTitle => 'Отправить предложение';

  @override
  String get supportSuggestionHint => 'Напишите, как можно улучшить приложение';

  @override
  String get supportHelpTitle => 'Получить помощь';

  @override
  String get supportHelpHint => 'Опишите проблему или вопрос';

  @override
  String get supportStoreLabel => 'Магазин';

  @override
  String get supportMessageLabel => 'Сообщение';

  @override
  String get supportAddImage => 'Добавить фото';

  @override
  String get supportTakePhoto => 'Сделать фото';

  @override
  String get supportChooseGallery => 'Выбрать из галереи';

  @override
  String get supportRecordVoice => 'Записать голос';

  @override
  String get supportStopRecording => 'Остановить';

  @override
  String get supportRecording => 'Идёт запись';

  @override
  String get supportMicrophoneDenied =>
      'Нет доступа к микрофону. Можно отправить текст или изображение.';

  @override
  String get supportRecordingFailed =>
      'Не удалось записать голос. Попробуйте ещё раз.';

  @override
  String get supportMediaReadFailed => 'Не удалось прочитать файл.';

  @override
  String get supportImageTooLarge =>
      'Размер изображения не должен превышать 8 МБ.';

  @override
  String get supportVoiceTooLarge =>
      'Размер голосового сообщения не должен превышать 10 МБ.';

  @override
  String get supportAtLeastOne =>
      'Отправьте хотя бы текст, изображение или голосовое сообщение.';

  @override
  String get supportSelectStore =>
      'Выберите магазин для отсутствующего товара.';

  @override
  String get supportSend => 'Отправить';

  @override
  String get supportSending => 'Отправка...';

  @override
  String get supportSent => 'Обращение отправлено';

  @override
  String get supportHistory => 'История обращений';

  @override
  String get supportHistoryEmpty => 'Вы ещё не отправляли обращения';

  @override
  String get supportStatusOpen => 'Новое';

  @override
  String get supportStatusInProgress => 'На рассмотрении';

  @override
  String get supportStatusClosed => 'Завершено';

  @override
  String get supportContactMissing => 'Имя и фамилия не указаны';

  @override
  String get supportContactNeededTitle => 'Контактные данные';

  @override
  String get supportContactNeededSubtitle =>
      'Укажите имя и фамилию, чтобы администратор мог с вами связаться.';

  @override
  String get supportFirstName => 'Имя';

  @override
  String get supportLastName => 'Фамилия';

  @override
  String get supportRequestProductAction => 'Запросить этот товар';

  @override
  String get supportRemoveAttachment => 'Удалить вложение';

  @override
  String get supportImageAttached => 'Изображение прикреплено';

  @override
  String get supportVoiceAttached => 'Голосовое сообщение прикреплено';

  @override
  String get supportOneAttachment => 'Не более 1 файла';

  @override
  String get supportChooseStoreQuestion => 'Из какого магазина?';

  @override
  String get supportResponseHint => 'Оператор рассмотрит ваше обращение';

  @override
  String get videoFeedTitle => 'Видеолента';

  @override
  String get videoProductView => 'Посмотреть товар';

  @override
  String get videoCommentsTitle => 'Комментарии';

  @override
  String get videoCommentHint => 'Напишите комментарий...';

  @override
  String get videoCommentSend => 'Отправить';

  @override
  String get videoCommentsEmpty => 'Комментариев пока нет';

  @override
  String get videoLoadError => 'Не удалось загрузить видео.';

  @override
  String get videoLike => 'Нравится';

  @override
  String get videoUnmute => 'Включить звук';

  @override
  String get videoMute => 'Выключить звук';

  @override
  String get videoGoToStore => 'Перейти в магазин';

  @override
  String get videoProductsTitle => 'Товары для вас';

  @override
  String get videoSeeAllProducts => 'Посмотреть все';

  @override
  String get videoProductsLoadError => 'Не удалось загрузить товары.';

  @override
  String get videoYou => 'Вы';

  @override
  String orderWaitingElapsed(Object elapsed) {
    return 'Ожидание: $elapsed';
  }

  @override
  String get orderStatusDelivering => 'Курьер в пути';

  @override
  String get orderStageAwaiting => 'Ожидаем подтверждения заказа';

  @override
  String get orderStageAwaitingHint => 'Курьер рассматривает ваш заказ';

  @override
  String get orderStagePreparing => 'Ваш заказ готовится';

  @override
  String get orderStagePreparingHint => 'Курьер едет в магазин';

  @override
  String get orderStageOnWay => 'Курьер выехал к вам';

  @override
  String get orderStageOnWayHint => 'Ваш заказ направляется к вашему адресу';

  @override
  String get orderStageDelivered => 'Заказ доставлен';

  @override
  String get orderStageDeliveredHint => 'Спасибо за покупку!';

  @override
  String get orderDeliveryWindowTitle => 'Время доставки';

  @override
  String get orderDeliveryWindowPending =>
      'Уточним после подтверждения курьером';

  @override
  String orderDeliveredAt(String time) {
    return 'Доставлен · $time';
  }

  @override
  String get orderSummaryTitle => 'Детали заказа';

  @override
  String orderSummaryProducts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товара',
      many: '$count товаров',
      few: '$count товара',
      one: '$count товар',
    );
    return '$_temp0';
  }

  @override
  String get orderDeliveryDetails => 'Детали доставки';

  @override
  String get orderRecipientPhone => 'Номер получателя';

  @override
  String get orderPaymentMethodLabel => 'Способ оплаты';

  @override
  String get orderPaymentCash => 'Наличными курьеру';

  @override
  String get orderPaymentPayme => 'Payme';

  @override
  String get orderDeliveryFree => 'Бесплатно';

  @override
  String get orderBackToOrder => 'Вернуться к заказу';

  @override
  String get orderHelp => 'Помощь';

  @override
  String get orderOpenMap => 'Развернуть карту';

  @override
  String get orderStatusAwaiting => 'Ждёт подтверждения';

  @override
  String get orderStatusPreparing => 'Готовится';

  @override
  String get orderCourierRole => 'Курьер';

  @override
  String get orderVehicleFoot => 'Пешком';

  @override
  String get orderVehicleBicycle => 'Велосипед';

  @override
  String get orderVehicleMotorcycle => 'Мотоцикл';

  @override
  String get orderVehicleCar => 'Автомобиль';

  @override
  String get orderStatusDelivered => 'Доставлен';

  @override
  String get orderStatusCancelled => 'Отменён';

  @override
  String get orderStatusProcessing => 'В обработке';

  @override
  String orderArrivesInMinutes(Object minutes) {
    return 'В течение $minutes мин.';
  }

  @override
  String get orderCallCourier => 'Позвонить';

  @override
  String get orderCopyPhone => 'Скопировать номер';

  @override
  String get orderPhoneCopied => 'Номер телефона скопирован';

  @override
  String orderLocationUpdated(Object seconds) {
    return 'Геопозиция обновлена $seconds сек. назад';
  }

  @override
  String get orderLocationDelayed => 'Обновление геопозиции задерживается';

  @override
  String get orderLocationUnavailable =>
      'Геопозиция курьера временно недоступна';

  @override
  String get orderRouteUnavailable =>
      'Маршрут недоступен. Показана текущая позиция курьера.';

  @override
  String orderMapEta(Object minutes) {
    return 'По карте: $minutes мин.';
  }

  @override
  String get orderVehicle => 'Транспорт';

  @override
  String get notificationsTitle => 'Уведомления';

  @override
  String get notificationsEmpty => 'Уведомлений пока нет';

  @override
  String get notificationsReadAll => 'Прочитать все';

  @override
  String get notificationOpen => 'Открыть';

  @override
  String get productReviewsTitle => 'Оценки и отзывы';

  @override
  String get productReviewsEmpty => 'Отзывов пока нет';

  @override
  String get productReviewWrite => 'Оценить и написать отзыв';

  @override
  String get productReviewPurchasedOnly =>
      'Отзыв можно оставить после доставки товара';

  @override
  String get productReviewAlreadyWritten =>
      'Вы уже оставили отзыв на этот товар';

  @override
  String get productReviewCommentHint => 'Ваше мнение о товаре';

  @override
  String get productReviewSubmit => 'Отправить';

  @override
  String get productPhotoZoom => 'Увеличить фото';

  @override
  String productReviewStarLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count звёзд',
      few: '$count звезды',
      one: '$count звезда',
    );
    return '$_temp0';
  }

  @override
  String get productReviewSuccess => 'Ваша оценка и отзыв отправлены';

  @override
  String get orderDeliveryWithinOneDay => 'Доставка в течение 1 дня';

  @override
  String get orderDeliveryWithinTwoDays => 'Доставка в течение 2 дней';

  @override
  String get ugcPolicyTitle => 'Правила сообщества';

  @override
  String get ugcPolicySummary =>
      'Перед публикацией примите условия использования и правила сообщества. Оскорбления, спам и неприемлемый контент запрещены.';

  @override
  String get ugcPolicyConsent =>
      'Я прочитал(а) и принимаю условия использования и правила сообщества';

  @override
  String get ugcAccept => 'Принять';

  @override
  String get ugcTerms => 'Условия использования';

  @override
  String get ugcCommunityGuidelines => 'Правила сообщества';

  @override
  String get ugcContentActions => 'Действия с контентом';

  @override
  String get ugcReport => 'Пожаловаться';

  @override
  String get ugcReportTitle => 'Выберите причину жалобы';

  @override
  String get ugcReportSubmit => 'Отправить жалобу';

  @override
  String get ugcReportSent => 'Жалоба отправлена';

  @override
  String get ugcReportDetails => 'Дополнительная информация (необязательно)';

  @override
  String get ugcReasonSpam => 'Спам';

  @override
  String get ugcReasonAbuse => 'Оскорбление или травля';

  @override
  String get ugcReasonInappropriate => 'Неприемлемый контент';

  @override
  String get ugcReasonOther => 'Другая причина';

  @override
  String get ugcBlockUser => 'Заблокировать пользователя';

  @override
  String get ugcBlock => 'Заблокировать';

  @override
  String get ugcUnblock => 'Разблокировать';

  @override
  String get ugcUserBlocked =>
      'Пользователь заблокирован. Его комментарии больше не отображаются.';

  @override
  String get ugcBlockedUsers => 'Заблокированные пользователи';

  @override
  String get ugcBlockedUsersEmpty => 'Заблокированных пользователей нет';

  @override
  String ugcBlockConfirmation(String name) {
    return 'Заблокировать пользователя $name? Его публичные комментарии и отзывы больше не будут вам видны.';
  }

  @override
  String get checkoutDeliveryMapTitle => 'Карта доставки';

  @override
  String get checkoutMapStore => 'Магазин';

  @override
  String get checkoutMapAddress => 'Адрес доставки';

  @override
  String get checkoutMapYou => 'Вы здесь';

  @override
  String get checkoutMapFit => 'Показать всё';

  @override
  String get checkoutMapExpand => 'Развернуть';

  @override
  String get checkoutMapLocating => 'Определяем местоположение';

  @override
  String get checkoutMapGpsUnavailable =>
      'Не удалось определить местоположение телефона. Можно выбрать адрес вручную.';

  @override
  String get checkoutGpsDenied =>
      'Доступ к геолокации не разрешён. Адрес доставки можно выбрать вручную.';

  @override
  String get checkoutGpsDeniedForever =>
      'Разрешите геолокацию в настройках телефона или выберите адрес вручную.';

  @override
  String get checkoutGpsDisabled =>
      'GPS выключен. Включите его или выберите адрес вручную.';

  @override
  String get checkoutGpsTimeout =>
      'GPS не ответил вовремя. Повторите попытку или выберите адрес вручную.';

  @override
  String get checkoutGpsStale =>
      'Данные GPS устарели. Обновите местоположение или выберите адрес вручную.';

  @override
  String get checkoutGpsApproximate =>
      'Местоположение приблизительное. Включите точную геолокацию или обновите GPS.';

  @override
  String get checkoutGpsSettings => 'Открыть настройки';

  @override
  String get checkoutMapTilesUnavailable =>
      'Не загрузились изображения карты. Метки адресов работают.';

  @override
  String get checkoutMapCoverageUnavailable =>
      'Не удалось показать филиал на карте. Вы можете выбрать сохранённый адрес.';

  @override
  String checkoutCoverageRadius(String radius) {
    return 'Радиус доставки: $radius км';
  }

  @override
  String checkoutOutsideRadius(String radius) {
    return 'Адрес вне зоны доставки (радиус $radius км). Выберите другой адрес.';
  }

  @override
  String get checkoutPickupUnavailable =>
      'Самовывоз в этом магазине недоступен. Выберите доставку.';

  @override
  String get checkoutTariffUnavailable =>
      'Пока не удалось определить стоимость доставки по этому адресу.';

  @override
  String get checkoutMapPreviewHint =>
      'Это предварительный просмотр зоны филиала. Выберите адрес доставки для заказа.';

  @override
  String get cartUnavailable =>
      'Этот товар сейчас недоступен для заказа. Удалите его из корзины.';

  @override
  String get cartVariantUnavailable =>
      'Выбранный вариант недоступен. Выберите товар заново.';

  @override
  String get cartAddonsUnavailable =>
      'Выбранные дополнения недоступны. Выберите товар заново.';

  @override
  String get orderCancellationUnavailable =>
      'Этот заказ уже нельзя отменить. Обновите статус заказа.';

  @override
  String get errorValidation => 'Проверьте данные и попробуйте снова.';

  @override
  String get checkoutResumePending =>
      'Нужно проверить результат предыдущего заказа. Продолжите.';

  @override
  String get catalogSwipeProducts => 'Листайте вбок';

  @override
  String get storeSwitchTitle => 'Сменить магазин';

  @override
  String get storeSwitchKeepsCart =>
      'Корзина и выбранные параметры каждого магазина сохранятся.';

  @override
  String get addressPinnedOnMap => 'Точка на карте';

  @override
  String addressDistanceFromStore(String distance) {
    return '$distance от магазина';
  }

  @override
  String dishPriceFrom(String price) {
    return 'от $price';
  }

  @override
  String dishSizeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count размера',
      many: '$count размеров',
      few: '$count размера',
      one: '$count размер',
    );
    return '$_temp0';
  }

  @override
  String get dishSizeTitle => 'Размер';

  @override
  String dishServingGrams(int grams) {
    return '≈ $grams г';
  }

  @override
  String distanceKm(String value) {
    return '$value км';
  }

  @override
  String distanceMeters(int value) {
    return '$value м';
  }

  @override
  String get orderStageStorePreparingHint => 'Магазин собирает ваш заказ';

  @override
  String get launchStoryCta => 'За покупками';
}
