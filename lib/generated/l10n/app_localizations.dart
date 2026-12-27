import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ru.dart';
import 'app_localizations_uz.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('uz'),
    Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl'),
    Locale('ru'),
  ];

  /// No description provided for @catalogFilters.
  ///
  /// In uz, this message translates to:
  /// **'Filtrlar'**
  String get catalogFilters;

  /// No description provided for @orderCheckPending.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani tekshirish'**
  String get orderCheckPending;

  /// No description provided for @orderDamaged.
  ///
  /// In uz, this message translates to:
  /// **'Oldingi urinishni tiklab bo‘lmadi. Yangi xariddan oldin buyurtmalaringizni tekshiring.'**
  String get orderDamaged;

  /// No description provided for @orderChecked.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmalarni tekshirdim'**
  String get orderChecked;

  /// No description provided for @orderAgain.
  ///
  /// In uz, this message translates to:
  /// **'Qayta buyurtma'**
  String get orderAgain;

  /// No description provided for @orderAddAvailable.
  ///
  /// In uz, this message translates to:
  /// **'Tanlanganlarni savatga qo‘shish'**
  String get orderAddAvailable;

  /// No description provided for @orderRecheck.
  ///
  /// In uz, this message translates to:
  /// **'Narx yoki qoldiq o‘zgardi. Qayta tekshiring.'**
  String get orderRecheck;

  /// No description provided for @orderReselect.
  ///
  /// In uz, this message translates to:
  /// **'Qayta tanlang'**
  String get orderReselect;

  /// No description provided for @orderLastSync.
  ///
  /// In uz, this message translates to:
  /// **'Oxirgi yangilanish'**
  String get orderLastSync;

  /// No description provided for @orderStale.
  ///
  /// In uz, this message translates to:
  /// **'Yangilanmadi. Eski ma’lumot ko‘rsatilmoqda.'**
  String get orderStale;

  /// No description provided for @searchAvailable.
  ///
  /// In uz, this message translates to:
  /// **'Faqat mavjud'**
  String get searchAvailable;

  /// No description provided for @searchPopular.
  ///
  /// In uz, this message translates to:
  /// **'Ommabop qidiruvlar'**
  String get searchPopular;

  /// No description provided for @paymeCheckFailed.
  ///
  /// In uz, this message translates to:
  /// **'Payme holatini tekshirib bo‘lmadi'**
  String get paymeCheckFailed;

  /// No description provided for @homeMarinade.
  ///
  /// In uz, this message translates to:
  /// **'Marinovka'**
  String get homeMarinade;

  /// No description provided for @homeNoStores.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha ochiq do‘kon yo‘q'**
  String get homeNoStores;

  /// No description provided for @shashlikSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Pishirishga tayyor marinadlangan mahsulotlar'**
  String get shashlikSubtitle;

  /// No description provided for @shashlikSearchHint.
  ///
  /// In uz, this message translates to:
  /// **'Shashlik, ko‘mir yoki boshqa mahsulot'**
  String get shashlikSearchHint;

  /// No description provided for @shashlikKg.
  ///
  /// In uz, this message translates to:
  /// **'kg'**
  String get shashlikKg;

  /// No description provided for @shashlikCartUpdated.
  ///
  /// In uz, this message translates to:
  /// **'Savat yangilandi'**
  String get shashlikCartUpdated;

  /// No description provided for @shashlikSaveQuantity.
  ///
  /// In uz, this message translates to:
  /// **'Miqdorni saqlash'**
  String get shashlikSaveQuantity;

  /// No description provided for @shashlikChooseQuantity.
  ///
  /// In uz, this message translates to:
  /// **'Miqdorni tanlash'**
  String get shashlikChooseQuantity;

  /// No description provided for @shashlikPieceUnit.
  ///
  /// In uz, this message translates to:
  /// **'dona'**
  String get shashlikPieceUnit;

  /// No description provided for @shashlikKilogramUnit.
  ///
  /// In uz, this message translates to:
  /// **'kilogram'**
  String get shashlikKilogramUnit;

  /// No description provided for @cartItemsInCartTitle.
  ///
  /// In uz, this message translates to:
  /// **'{count} ta tovar savatda'**
  String cartItemsInCartTitle(int count);

  /// No description provided for @cartCheckoutAction.
  ///
  /// In uz, this message translates to:
  /// **'Rasmiylashtirish'**
  String get cartCheckoutAction;

  /// No description provided for @cartOrderSummaryTitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmangiz'**
  String get cartOrderSummaryTitle;

  /// No description provided for @cartItemsLine.
  ///
  /// In uz, this message translates to:
  /// **'{count} ta mahsulot'**
  String cartItemsLine(int count);

  /// No description provided for @cartDiscount.
  ///
  /// In uz, this message translates to:
  /// **'Chegirma'**
  String get cartDiscount;

  /// No description provided for @cartPerUnit.
  ///
  /// In uz, this message translates to:
  /// **'{price}/dona'**
  String cartPerUnit(String price);

  /// No description provided for @deliveryEstimateTitle.
  ///
  /// In uz, this message translates to:
  /// **'Taxminiy yetkazish vaqti'**
  String get deliveryEstimateTitle;

  /// No description provided for @deliveryEstimateAvailabilityHint.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot mavjudligiga qarab aniqlashtiriladi'**
  String get deliveryEstimateAvailabilityHint;

  /// No description provided for @cartMinimumHint.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish uchun minimal buyurtma — yana {amount}'**
  String cartMinimumHint(String amount);

  /// No description provided for @checkoutReceiveMethod.
  ///
  /// In uz, this message translates to:
  /// **'Olish usuli'**
  String get checkoutReceiveMethod;

  /// No description provided for @checkoutCourier.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer'**
  String get checkoutCourier;

  /// No description provided for @checkoutPickupFree.
  ///
  /// In uz, this message translates to:
  /// **'bepul'**
  String get checkoutPickupFree;

  /// No description provided for @checkoutChooseAddressHint.
  ///
  /// In uz, this message translates to:
  /// **'manzil tanlang'**
  String get checkoutChooseAddressHint;

  /// No description provided for @checkoutChangeOther.
  ///
  /// In uz, this message translates to:
  /// **'Boshqasini tanlash'**
  String get checkoutChangeOther;

  /// No description provided for @checkoutChooseAddressAction.
  ///
  /// In uz, this message translates to:
  /// **'Manzil tanlash'**
  String get checkoutChooseAddressAction;

  /// No description provided for @checkoutDeliveryAddressLabel.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazib berish manzili'**
  String get checkoutDeliveryAddressLabel;

  /// No description provided for @checkoutPickupStoreLabel.
  ///
  /// In uz, this message translates to:
  /// **'Do‘kondan olib ketish'**
  String get checkoutPickupStoreLabel;

  /// No description provided for @checkoutQuoteCalculating.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish narxi hisoblanmoqda…'**
  String get checkoutQuoteCalculating;

  /// No description provided for @checkoutRecipient.
  ///
  /// In uz, this message translates to:
  /// **'Oluvchi'**
  String get checkoutRecipient;

  /// No description provided for @checkoutRecipientName.
  ///
  /// In uz, this message translates to:
  /// **'Ism'**
  String get checkoutRecipientName;

  /// No description provided for @checkoutRecipientPhone.
  ///
  /// In uz, this message translates to:
  /// **'Telefon raqami'**
  String get checkoutRecipientPhone;

  /// No description provided for @checkoutRecipientSave.
  ///
  /// In uz, this message translates to:
  /// **'Saqlash'**
  String get checkoutRecipientSave;

  /// No description provided for @checkoutRecipientReset.
  ///
  /// In uz, this message translates to:
  /// **'O‘zimga'**
  String get checkoutRecipientReset;

  /// No description provided for @checkoutRecipientPhoneInvalid.
  ///
  /// In uz, this message translates to:
  /// **'Telefon raqamini to‘g‘ri kiriting'**
  String get checkoutRecipientPhoneInvalid;

  /// No description provided for @checkoutRecipientNameRequired.
  ///
  /// In uz, this message translates to:
  /// **'Oluvchining ismini kiriting'**
  String get checkoutRecipientNameRequired;

  /// No description provided for @checkoutPickupReadyHint.
  ///
  /// In uz, this message translates to:
  /// **'Tayyor bo‘lgach xabar beramiz'**
  String get checkoutPickupReadyHint;

  /// No description provided for @checkoutPaymentType.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov turi'**
  String get checkoutPaymentType;

  /// No description provided for @checkoutOrderSummary.
  ///
  /// In uz, this message translates to:
  /// **'Sizning buyurtmangiz'**
  String get checkoutOrderSummary;

  /// No description provided for @checkoutPayOnReceive.
  ///
  /// In uz, this message translates to:
  /// **'Olinganda to‘lanadi'**
  String get checkoutPayOnReceive;

  /// No description provided for @checkoutPayOnReceiveCaption.
  ///
  /// In uz, this message translates to:
  /// **'Kuryerga yoki do‘konda naqd pul bilan'**
  String get checkoutPayOnReceiveCaption;

  /// No description provided for @checkoutPayOnlineCaption.
  ///
  /// In uz, this message translates to:
  /// **'Payme — UZCARD, HUMO, Visa, Mastercard'**
  String get checkoutPayOnlineCaption;

  /// No description provided for @checkoutPayWithPayme.
  ///
  /// In uz, this message translates to:
  /// **'Payme orqali to‘lash'**
  String get checkoutPayWithPayme;

  /// No description provided for @checkoutDeliveryFree.
  ///
  /// In uz, this message translates to:
  /// **'Bepul'**
  String get checkoutDeliveryFree;

  /// No description provided for @checkoutTotal.
  ///
  /// In uz, this message translates to:
  /// **'Jami'**
  String get checkoutTotal;

  /// No description provided for @checkoutMinimumTitle.
  ///
  /// In uz, this message translates to:
  /// **'Minimal buyurtma summasiga yetmadi'**
  String get checkoutMinimumTitle;

  /// No description provided for @cartContinueOrder.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani davom ettirish'**
  String get cartContinueOrder;

  /// No description provided for @cartSelectDeliveryAddress.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish manzilini tanlash'**
  String get cartSelectDeliveryAddress;

  /// No description provided for @cartMinimumRecommendations.
  ///
  /// In uz, this message translates to:
  /// **'Minimumni to‘ldirish uchun'**
  String get cartMinimumRecommendations;

  /// No description provided for @cartAllProducts.
  ///
  /// In uz, this message translates to:
  /// **'Barcha mahsulotlar'**
  String get cartAllProducts;

  /// No description provided for @cartUpdating.
  ///
  /// In uz, this message translates to:
  /// **'Hisob yangilanmoqda…'**
  String get cartUpdating;

  /// No description provided for @cartDeliveryUnknown.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish narxi manzil tanlangach hisoblanadi'**
  String get cartDeliveryUnknown;

  /// No description provided for @cartEdit.
  ///
  /// In uz, this message translates to:
  /// **'Savatni tahrirlash'**
  String get cartEdit;

  /// No description provided for @cartChoosePickup.
  ///
  /// In uz, this message translates to:
  /// **'Olib ketish filialini tanlang'**
  String get cartChoosePickup;

  /// No description provided for @cartOrderChanged.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma shartlari o‘zgardi. Savatni tekshiring.'**
  String get cartOrderChanged;

  /// No description provided for @cartStockUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Tanlangan miqdor hozircha mavjud emas. Miqdorni kamaytiring.'**
  String get cartStockUnavailable;

  /// No description provided for @cartStockAvailableOnly.
  ///
  /// In uz, this message translates to:
  /// **'Omborda faqat {count} ta qoldi'**
  String cartStockAvailableOnly(int count);

  /// No description provided for @cartWeightLimit.
  ///
  /// In uz, this message translates to:
  /// **'Bir buyurtmada ko‘pi bilan {kg} kg go‘sht olish mumkin'**
  String cartWeightLimit(String kg);

  /// No description provided for @cartQuantityLimit.
  ///
  /// In uz, this message translates to:
  /// **'Bitta mahsulotdan ko‘pi bilan {count} ta qo‘shish mumkin'**
  String cartQuantityLimit(int count);

  /// No description provided for @cartProductsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar'**
  String get cartProductsTitle;

  /// No description provided for @cartDeliveryNotAvailable.
  ///
  /// In uz, this message translates to:
  /// **'Bu manzilga yetkazib berib bo‘lmaydi'**
  String get cartDeliveryNotAvailable;

  /// No description provided for @cartRefreshError.
  ///
  /// In uz, this message translates to:
  /// **'Savatni yangilab bo‘lmadi. Qayta urinib ko‘ring.'**
  String get cartRefreshError;

  /// No description provided for @checkoutReviewTitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani tekshiring'**
  String get checkoutReviewTitle;

  /// No description provided for @checkoutProductsSummary.
  ///
  /// In uz, this message translates to:
  /// **'{count} ta mahsulot'**
  String checkoutProductsSummary(int count);

  /// No description provided for @checkoutEditCart.
  ///
  /// In uz, this message translates to:
  /// **'Savatni tahrirlash'**
  String get checkoutEditCart;

  /// No description provided for @checkoutCartChanged.
  ///
  /// In uz, this message translates to:
  /// **'Savat o‘zgardi. Tarkibi va summasini tekshirib, qayta tasdiqlang.'**
  String get checkoutCartChanged;

  /// No description provided for @checkoutReceiptOpen.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlarni ko‘rish'**
  String get checkoutReceiptOpen;

  /// No description provided for @deliveryAddressTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazib berish manzili'**
  String get deliveryAddressTitle;

  /// No description provided for @deliveryAddressSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma qayerga yetkazilsin?'**
  String get deliveryAddressSubtitle;

  /// No description provided for @deliveryAddressSavedHint.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma uchun saqlangan manzilni tanlang.'**
  String get deliveryAddressSavedHint;

  /// No description provided for @deliveryAddressConfirm.
  ///
  /// In uz, this message translates to:
  /// **'Tanlangan manzilga yetkazish'**
  String get deliveryAddressConfirm;

  /// No description provided for @deliveryAddressAdd.
  ///
  /// In uz, this message translates to:
  /// **'Yangi manzil qo‘shish'**
  String get deliveryAddressAdd;

  /// No description provided for @deliveryAddressAddOnMap.
  ///
  /// In uz, this message translates to:
  /// **'Xaritadan manzil qo‘shish'**
  String get deliveryAddressAddOnMap;

  /// No description provided for @deliveryAddressEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Bu buyurtma uchun yetkazish manzilini qo‘shing.'**
  String get deliveryAddressEmpty;

  /// No description provided for @deliveryAddressSave.
  ///
  /// In uz, this message translates to:
  /// **'Manzilni saqlash'**
  String get deliveryAddressSave;

  /// No description provided for @deliveryAddressChange.
  ///
  /// In uz, this message translates to:
  /// **'Manzilni o‘zgartirish'**
  String get deliveryAddressChange;

  /// No description provided for @deliveryAddressCalculating.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish narxi hisoblanmoqda…'**
  String get deliveryAddressCalculating;

  /// No description provided for @deliveryAddressGpsHint.
  ///
  /// In uz, this message translates to:
  /// **'GPS bo‘lmasa ham saqlangan manzilni tanlashingiz mumkin.'**
  String get deliveryAddressGpsHint;

  /// No description provided for @checkoutMinimumIncludesDelivery.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar va yetkazish narxi birga hisoblanadi.'**
  String get checkoutMinimumIncludesDelivery;

  /// No description provided for @checkoutMinimumNeedsAddress.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish narxini hisoblash uchun manzilni tanlang.'**
  String get checkoutMinimumNeedsAddress;

  /// No description provided for @addressCoverageLoading.
  ///
  /// In uz, this message translates to:
  /// **'Xarita ma’lumotlari yuklanmoqda…'**
  String get addressCoverageLoading;

  /// No description provided for @addressRadiusLimit.
  ///
  /// In uz, this message translates to:
  /// **'Nuqtani yashil doira ichida tanlang. Hududdan tashqaridagi manzilni tasdiqlab bo‘lmaydi.'**
  String get addressRadiusLimit;

  /// No description provided for @mapLocateMe.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuvim'**
  String get mapLocateMe;

  /// No description provided for @mapChooseHere.
  ///
  /// In uz, this message translates to:
  /// **'Shu joyni tanlash'**
  String get mapChooseHere;

  /// No description provided for @mapAddressDetails.
  ///
  /// In uz, this message translates to:
  /// **'Manzil tafsilotlari'**
  String get mapAddressDetails;

  /// No description provided for @mapMoveHint.
  ///
  /// In uz, this message translates to:
  /// **'Xaritani suring yoki kerakli joyni bosing'**
  String get mapMoveHint;

  /// No description provided for @promoTitle.
  ///
  /// In uz, this message translates to:
  /// **'Bepul yetkazishlarim'**
  String get promoTitle;

  /// No description provided for @promoGuest.
  ///
  /// In uz, this message translates to:
  /// **'Ilk {count} ta buyurtmada yetkazish bepul'**
  String promoGuest(int count);

  /// No description provided for @promoLeft.
  ///
  /// In uz, this message translates to:
  /// **'{limit} tadan {count} ta bepul yetkazish qoldi'**
  String promoLeft(int limit, int count);

  /// No description provided for @promoRules.
  ///
  /// In uz, this message translates to:
  /// **'Barcha do‘konlar uchun umumiy. Mahsulotlar pulli. Bir qurilmada faqat birinchi tasdiqlangan akkaunt uchun.'**
  String get promoRules;

  /// No description provided for @promoDiscount.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish chegirmasi'**
  String get promoDiscount;

  /// No description provided for @promoSaved.
  ///
  /// In uz, this message translates to:
  /// **'Tejaysiz: {amount} · Keyin qoladi: {count} ta'**
  String promoSaved(String amount, int count);

  /// No description provided for @promoChanged.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish narxi o‘zgardi. Jami summani qayta tekshiring.'**
  String get promoChanged;

  /// No description provided for @addressAddTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yangi manzil qo‘shish'**
  String get addressAddTitle;

  /// No description provided for @addressEditTitle.
  ///
  /// In uz, this message translates to:
  /// **'Manzilni tahrirlash'**
  String get addressEditTitle;

  /// No description provided for @addressSelectPoint.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish nuqtasini belgilang'**
  String get addressSelectPoint;

  /// No description provided for @addressMapHelp.
  ///
  /// In uz, this message translates to:
  /// **'Manzilni qanday tanlash mumkin?'**
  String get addressMapHelp;

  /// No description provided for @addressMapHelpBody.
  ///
  /// In uz, this message translates to:
  /// **'GPS tugmasini bosing yoki xaritani surib istalgan joydagi nuqtani belgilang. Uy yoki ishxonani tanlab, kuryer uchun kirish yo‘li va eshik kodini yozishingiz mumkin. Manzil faqat tasdiqlaganingizdan keyin saqlanadi. Yetkazish imkoniyati va narxi buyurtmani rasmiylashtirishda tekshiriladi.'**
  String get addressMapHelpBody;

  /// No description provided for @addressTypeHome.
  ///
  /// In uz, this message translates to:
  /// **'Uy'**
  String get addressTypeHome;

  /// No description provided for @addressTypeWork.
  ///
  /// In uz, this message translates to:
  /// **'Ishxona'**
  String get addressTypeWork;

  /// No description provided for @addressTypeOther.
  ///
  /// In uz, this message translates to:
  /// **'Boshqa'**
  String get addressTypeOther;

  /// No description provided for @addressTypeLabel.
  ///
  /// In uz, this message translates to:
  /// **'MANZIL TURI'**
  String get addressTypeLabel;

  /// No description provided for @addressCourierNote.
  ///
  /// In uz, this message translates to:
  /// **'Manzilga izoh (ixtiyoriy)'**
  String get addressCourierNote;

  /// No description provided for @addressCourierNoteHint.
  ///
  /// In uz, this message translates to:
  /// **'Masalan: do‘kon orqasidagi darvoza, domofon kodi 124'**
  String get addressCourierNoteHint;

  /// No description provided for @addressConfirmPoint.
  ///
  /// In uz, this message translates to:
  /// **'Ushbu manzilni tasdiqlash'**
  String get addressConfirmPoint;

  /// No description provided for @addressMapRetry.
  ///
  /// In uz, this message translates to:
  /// **'Xarita yuklanmadi. Qayta yuklash'**
  String get addressMapRetry;

  /// No description provided for @categoryAdDetails.
  ///
  /// In uz, this message translates to:
  /// **'Batafsil'**
  String get categoryAdDetails;

  /// No description provided for @categorySearchHint.
  ///
  /// In uz, this message translates to:
  /// **'Shu kategoriyadan mahsulot qidirish…'**
  String get categorySearchHint;

  /// No description provided for @categoryRecommendationsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Sizga tavsiya etamiz'**
  String get categoryRecommendationsTitle;

  /// No description provided for @categoryProductsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Kategoriya mahsulotlari'**
  String get categoryProductsTitle;

  /// No description provided for @categorySearchFallback.
  ///
  /// In uz, this message translates to:
  /// **'Bu kategoriyada topilmadi. Xozmakning boshqa kategoriyalaridagi natijalar:'**
  String get categorySearchFallback;

  /// No description provided for @appUpdateTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yangilanish mavjud'**
  String get appUpdateTitle;

  /// No description provided for @appUpdateBody.
  ///
  /// In uz, this message translates to:
  /// **'Ilovaning {version} versiyasi chiqdi. Yangi imkoniyatlar va yaxshilanishlardan foydalanish uchun yangilang.'**
  String appUpdateBody(String version);

  /// No description provided for @appUpdateDownload.
  ///
  /// In uz, this message translates to:
  /// **'Yuklab olish'**
  String get appUpdateDownload;

  /// No description provided for @appUpdateLater.
  ///
  /// In uz, this message translates to:
  /// **'Keyinroq'**
  String get appUpdateLater;

  /// No description provided for @appUpdateOpenFailed.
  ///
  /// In uz, this message translates to:
  /// **'Ilovalar do‘konini ochib bo‘lmadi. Qayta urinib ko‘ring yoki keyinroq yangilang.'**
  String get appUpdateOpenFailed;

  /// No description provided for @checkoutAddressActionHint.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma qayerga yetkazilishini tanlang'**
  String get checkoutAddressActionHint;

  /// No description provided for @checkoutReceiptTitle.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar cheki'**
  String get checkoutReceiptTitle;

  /// No description provided for @checkoutCartCount.
  ///
  /// In uz, this message translates to:
  /// **'{count} ta mahsulot'**
  String checkoutCartCount(int count);

  /// No description provided for @checkoutOptional.
  ///
  /// In uz, this message translates to:
  /// **'Ixtiyoriy'**
  String get checkoutOptional;

  /// No description provided for @checkoutPaymentHint.
  ///
  /// In uz, this message translates to:
  /// **'Qulay usulni tanlang'**
  String get checkoutPaymentHint;

  /// No description provided for @checkoutPayOnline.
  ///
  /// In uz, this message translates to:
  /// **'Onlayn to‘lov'**
  String get checkoutPayOnline;

  /// No description provided for @checkoutPayOnReceipt.
  ///
  /// In uz, this message translates to:
  /// **'Qabul qilganda'**
  String get checkoutPayOnReceipt;

  /// No description provided for @checkoutPayOnPickup.
  ///
  /// In uz, this message translates to:
  /// **'Olib ketganda'**
  String get checkoutPayOnPickup;

  /// No description provided for @checkoutNotePlaceholder.
  ///
  /// In uz, this message translates to:
  /// **'Masalan, eshik kodi yoki yetkazish bo‘yicha izoh...'**
  String get checkoutNotePlaceholder;

  /// No description provided for @checkoutNoteNoBell.
  ///
  /// In uz, this message translates to:
  /// **'Eshik qo‘ng‘irog‘ini chalmang'**
  String get checkoutNoteNoBell;

  /// No description provided for @checkoutNoteCall.
  ///
  /// In uz, this message translates to:
  /// **'Yetib kelganda qo‘ng‘iroq qiling'**
  String get checkoutNoteCall;

  /// No description provided for @checkoutNoteNoOnion.
  ///
  /// In uz, this message translates to:
  /// **'Piyozsiz bo‘lsin'**
  String get checkoutNoteNoOnion;

  /// No description provided for @checkoutNotePickupPlaceholder.
  ///
  /// In uz, this message translates to:
  /// **'Masalan, qachon olib ketishingiz yoki buyurtma bo‘yicha izoh...'**
  String get checkoutNotePickupPlaceholder;

  /// No description provided for @checkoutNoteCallWhenReady.
  ///
  /// In uz, this message translates to:
  /// **'Tayyor bo‘lganda qo‘ng‘iroq qiling'**
  String get checkoutNoteCallWhenReady;

  /// No description provided for @checkoutCostBreakdown.
  ///
  /// In uz, this message translates to:
  /// **'Hisob-kitob'**
  String get checkoutCostBreakdown;

  /// No description provided for @checkoutGrandTotal.
  ///
  /// In uz, this message translates to:
  /// **'Jami to‘lov'**
  String get checkoutGrandTotal;

  /// No description provided for @checkoutSelectedAddress.
  ///
  /// In uz, this message translates to:
  /// **'Tanlangan'**
  String get checkoutSelectedAddress;

  /// No description provided for @checkoutReviewHint.
  ///
  /// In uz, this message translates to:
  /// **'Tasdiqlashdan oldin manzil va buyurtmani tekshiring'**
  String get checkoutReviewHint;

  /// No description provided for @checkoutReviewHintPickup.
  ///
  /// In uz, this message translates to:
  /// **'Tasdiqlashdan oldin filial va buyurtmani tekshiring'**
  String get checkoutReviewHintPickup;

  /// No description provided for @checkoutHelpTitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma haqida'**
  String get checkoutHelpTitle;

  /// No description provided for @checkoutHelpBody.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish manzilini va to‘lov usulini tanlang. Yetkazish hududi xaritada ko‘rsatilgan. Buyurtma faqat manzil va yetkazish narxi tekshirilgach tasdiqlanadi. Olib ketishda mos filialni tanlang.'**
  String get checkoutHelpBody;

  /// No description provided for @catalogImagelessPull.
  ///
  /// In uz, this message translates to:
  /// **'Rasmsiz mahsulotlarni ko‘rish uchun yana yuqoriga torting'**
  String get catalogImagelessPull;

  /// No description provided for @catalogImagelessRelease.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘yib yuboring'**
  String get catalogImagelessRelease;

  /// No description provided for @catalogImagelessShow.
  ///
  /// In uz, this message translates to:
  /// **'Rasmsizlarni ko‘rsatish'**
  String get catalogImagelessShow;

  /// No description provided for @catalogUnavailableShow.
  ///
  /// In uz, this message translates to:
  /// **'Sotuvda yo‘q mahsulotlarni ko‘rsatish'**
  String get catalogUnavailableShow;

  /// No description provided for @addressLocationUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuvni aniqlab bo‘lmadi. GPS’ni tekshiring yoki xaritada nuqtani qo‘lda tanlang.'**
  String get addressLocationUnavailable;

  /// Ilova nomi
  ///
  /// In uz, this message translates to:
  /// **'Besh Kashtan'**
  String get appName;

  /// No description provided for @commonRetry.
  ///
  /// In uz, this message translates to:
  /// **'Qayta urinish'**
  String get commonRetry;

  /// No description provided for @commonFieldRequired.
  ///
  /// In uz, this message translates to:
  /// **'Bu maydonni to‘ldiring'**
  String get commonFieldRequired;

  /// No description provided for @commonCancel.
  ///
  /// In uz, this message translates to:
  /// **'Bekor qilish'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In uz, this message translates to:
  /// **'Saqlash'**
  String get commonSave;

  /// No description provided for @commonContinue.
  ///
  /// In uz, this message translates to:
  /// **'Davom etish'**
  String get commonContinue;

  /// No description provided for @commonClose.
  ///
  /// In uz, this message translates to:
  /// **'Yopish'**
  String get commonClose;

  /// No description provided for @commonSearch.
  ///
  /// In uz, this message translates to:
  /// **'Qidirish'**
  String get commonSearch;

  /// No description provided for @commonAll.
  ///
  /// In uz, this message translates to:
  /// **'Barchasi'**
  String get commonAll;

  /// No description provided for @commonLoading.
  ///
  /// In uz, this message translates to:
  /// **'Yuklanmoqda...'**
  String get commonLoading;

  /// No description provided for @commonLoadingSlow.
  ///
  /// In uz, this message translates to:
  /// **'Biroz ko‘proq vaqt ketyapti…'**
  String get commonLoadingSlow;

  /// No description provided for @commonEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha bo‘sh'**
  String get commonEmpty;

  /// No description provided for @commonYes.
  ///
  /// In uz, this message translates to:
  /// **'Ha'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In uz, this message translates to:
  /// **'Yo‘q'**
  String get commonNo;

  /// No description provided for @offlineBanner.
  ///
  /// In uz, this message translates to:
  /// **'Internet yo‘q'**
  String get offlineBanner;

  /// No description provided for @connectionServerUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Hozir ulanib bo‘lmadi'**
  String get connectionServerUnavailable;

  /// No description provided for @offlineStaleData.
  ///
  /// In uz, this message translates to:
  /// **'Saqlangan ma’lumotlar'**
  String get offlineStaleData;

  /// Tarmoq xatosi
  ///
  /// In uz, this message translates to:
  /// **'Internetga ulanib bo‘lmadi. Ulanishni tekshirib, qayta urinib ko‘ring.'**
  String get errorNetwork;

  /// No description provided for @errorNetworkSlow.
  ///
  /// In uz, this message translates to:
  /// **'Yuklash cho‘zilib ketdi. Internetni tekshirib, qayta urinib ko‘ring.'**
  String get errorNetworkSlow;

  /// No description provided for @errorServer.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha amalga oshirib bo‘lmadi. Birozdan so‘ng qayta urinib ko‘ring.'**
  String get errorServer;

  /// No description provided for @errorUnknown.
  ///
  /// In uz, this message translates to:
  /// **'Amalni bajarib bo‘lmadi. Qayta urinib ko‘ring.'**
  String get errorUnknown;

  /// No description provided for @errorSessionExpired.
  ///
  /// In uz, this message translates to:
  /// **'Davom etish uchun ilovaga qaytadan kiring.'**
  String get errorSessionExpired;

  /// No description provided for @errorThrottled.
  ///
  /// In uz, this message translates to:
  /// **'Juda ko‘p urinish. Biroz kuting.'**
  String get errorThrottled;

  /// No description provided for @errorNotFound.
  ///
  /// In uz, this message translates to:
  /// **'Topilmadi.'**
  String get errorNotFound;

  /// No description provided for @errorForbidden.
  ///
  /// In uz, this message translates to:
  /// **'Bu amalga ruxsat yo‘q.'**
  String get errorForbidden;

  /// No description provided for @authPhoneTitle.
  ///
  /// In uz, this message translates to:
  /// **'Telefon raqamingiz'**
  String get authPhoneTitle;

  /// No description provided for @authPhoneSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Kirish uchun raqamingizni kiriting'**
  String get authPhoneSubtitle;

  /// No description provided for @authRequiredTitle.
  ///
  /// In uz, this message translates to:
  /// **'Xush kelibsiz!'**
  String get authRequiredTitle;

  /// No description provided for @authRequiredSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Kirish usulini tanlang'**
  String get authRequiredSubtitle;

  /// No description provided for @authWhyNeeded.
  ///
  /// In uz, this message translates to:
  /// **'Raqamingiz buyurtmani yetkazish va siz bilan bog‘lanish uchun kerak.'**
  String get authWhyNeeded;

  /// No description provided for @authByPhone.
  ///
  /// In uz, this message translates to:
  /// **'Telefon raqami orqali kirish'**
  String get authByPhone;

  /// No description provided for @authOr.
  ///
  /// In uz, this message translates to:
  /// **'yoki'**
  String get authOr;

  /// No description provided for @authBotNumber.
  ///
  /// In uz, this message translates to:
  /// **'Botdan kod olish uchun raqamingizni kiriting'**
  String get authBotNumber;

  /// No description provided for @authPhoneHint.
  ///
  /// In uz, this message translates to:
  /// **'90 123 45 67'**
  String get authPhoneHint;

  /// No description provided for @authSendCode.
  ///
  /// In uz, this message translates to:
  /// **'Kod olish'**
  String get authSendCode;

  /// No description provided for @authOtpTitle.
  ///
  /// In uz, this message translates to:
  /// **'Tasdiqlash kodi'**
  String get authOtpTitle;

  /// No description provided for @authOtpSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'{phone} raqamiga yuborilgan 6 xonali kodni kiriting'**
  String authOtpSubtitle(String phone);

  /// No description provided for @authOtpResend.
  ///
  /// In uz, this message translates to:
  /// **'Kodni qayta yuborish'**
  String get authOtpResend;

  /// No description provided for @authOtpResendIn.
  ///
  /// In uz, this message translates to:
  /// **'Qayta yuborish {seconds} soniyadan keyin'**
  String authOtpResendIn(int seconds);

  /// No description provided for @authOtpExpiresIn.
  ///
  /// In uz, this message translates to:
  /// **'Kod {seconds} soniyadan keyin eskiradi'**
  String authOtpExpiresIn(int seconds);

  /// No description provided for @authConsentPrefix.
  ///
  /// In uz, this message translates to:
  /// **'Davom etish orqali siz '**
  String get authConsentPrefix;

  /// No description provided for @authConsentTerms.
  ///
  /// In uz, this message translates to:
  /// **'Foydalanish shartlari'**
  String get authConsentTerms;

  /// No description provided for @authConsentAnd.
  ///
  /// In uz, this message translates to:
  /// **' va '**
  String get authConsentAnd;

  /// No description provided for @authConsentPrivacy.
  ///
  /// In uz, this message translates to:
  /// **'Maxfiylik siyosati'**
  String get authConsentPrivacy;

  /// No description provided for @authConsentSuffix.
  ///
  /// In uz, this message translates to:
  /// **'ga rozilik bildirasiz.'**
  String get authConsentSuffix;

  /// No description provided for @authLogout.
  ///
  /// In uz, this message translates to:
  /// **'Chiqish'**
  String get authLogout;

  /// No description provided for @authErrorOtpCooldown.
  ///
  /// In uz, this message translates to:
  /// **'Kodni qayta yuborish uchun biroz kuting.'**
  String get authErrorOtpCooldown;

  /// No description provided for @authErrorOtpHourLimit.
  ///
  /// In uz, this message translates to:
  /// **'Bir soatda 9 martadan ko‘p kod so‘rab bo‘lmaydi.'**
  String get authErrorOtpHourLimit;

  /// No description provided for @authErrorOtpInvalid.
  ///
  /// In uz, this message translates to:
  /// **'Kod noto‘g‘ri. Qaytadan tekshiring.'**
  String get authErrorOtpInvalid;

  /// No description provided for @authErrorOtpExpired.
  ///
  /// In uz, this message translates to:
  /// **'Kod muddati tugadi. Yangi kod oling.'**
  String get authErrorOtpExpired;

  /// No description provided for @authErrorOtpAttempts.
  ///
  /// In uz, this message translates to:
  /// **'Urinishlar tugadi. Yangi kod oling.'**
  String get authErrorOtpAttempts;

  /// No description provided for @authErrorSmsFailed.
  ///
  /// In uz, this message translates to:
  /// **'SMS yuborilmadi. Birozdan so‘ng urinib ko‘ring.'**
  String get authErrorSmsFailed;

  /// No description provided for @authErrorInvalidPhone.
  ///
  /// In uz, this message translates to:
  /// **'Telefon raqam noto‘g‘ri.'**
  String get authErrorInvalidPhone;

  /// No description provided for @onboardingNameTitle.
  ///
  /// In uz, this message translates to:
  /// **'Ismingiz'**
  String get onboardingNameTitle;

  /// No description provided for @onboardingNameSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmalarda ko‘rsatiladi'**
  String get onboardingNameSubtitle;

  /// No description provided for @onboardingLocationTitle.
  ///
  /// In uz, this message translates to:
  /// **'Manzilingiz'**
  String get onboardingLocationTitle;

  /// No description provided for @onboardingLocationSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazib berish narxini hisoblash uchun kerak'**
  String get onboardingLocationSubtitle;

  /// No description provided for @storeGrocery.
  ///
  /// In uz, this message translates to:
  /// **'Oziq-ovqat'**
  String get storeGrocery;

  /// No description provided for @storeHousehold.
  ///
  /// In uz, this message translates to:
  /// **'Uy jihozlari'**
  String get storeHousehold;

  /// No description provided for @storeRestaurant.
  ///
  /// In uz, this message translates to:
  /// **'Restoran'**
  String get storeRestaurant;

  /// No description provided for @storeShashlik.
  ///
  /// In uz, this message translates to:
  /// **'Shashlik'**
  String get storeShashlik;

  /// No description provided for @storeMeat.
  ///
  /// In uz, this message translates to:
  /// **'Go‘sht mahsulotlari'**
  String get storeMeat;

  /// No description provided for @storeMeatAssortment.
  ///
  /// In uz, this message translates to:
  /// **'Mol, qo‘y va ot go‘shti, qazi'**
  String get storeMeatAssortment;

  /// No description provided for @meatShop.
  ///
  /// In uz, this message translates to:
  /// **'Go‘sht do‘koni'**
  String get meatShop;

  /// No description provided for @meatSearch.
  ///
  /// In uz, this message translates to:
  /// **'Go‘sht va qazi qidiring'**
  String get meatSearch;

  /// No description provided for @meatBeef.
  ///
  /// In uz, this message translates to:
  /// **'Mol'**
  String get meatBeef;

  /// No description provided for @meatLamb.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘y'**
  String get meatLamb;

  /// No description provided for @meatHorse.
  ///
  /// In uz, this message translates to:
  /// **'Ot'**
  String get meatHorse;

  /// No description provided for @meatLiver.
  ///
  /// In uz, this message translates to:
  /// **'Jigar'**
  String get meatLiver;

  /// No description provided for @meatOther.
  ///
  /// In uz, this message translates to:
  /// **'Boshqa'**
  String get meatOther;

  /// No description provided for @meatChooseWeight.
  ///
  /// In uz, this message translates to:
  /// **'Vazn tanlash'**
  String get meatChooseWeight;

  /// No description provided for @meatChooseCount.
  ///
  /// In uz, this message translates to:
  /// **'Miqdor tanlash'**
  String get meatChooseCount;

  /// No description provided for @meatWeight.
  ///
  /// In uz, this message translates to:
  /// **'Vazn'**
  String get meatWeight;

  /// No description provided for @meatGram.
  ///
  /// In uz, this message translates to:
  /// **'g'**
  String get meatGram;

  /// No description provided for @meatKg.
  ///
  /// In uz, this message translates to:
  /// **'kg'**
  String get meatKg;

  /// No description provided for @meatRemaining.
  ///
  /// In uz, this message translates to:
  /// **'Yana {kg} kg qo‘shish mumkin'**
  String meatRemaining(String kg);

  /// No description provided for @meatLimitReached.
  ///
  /// In uz, this message translates to:
  /// **'Vazn chegarasiga yetdingiz'**
  String get meatLimitReached;

  /// No description provided for @meatOrderWeight.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma vazni'**
  String get meatOrderWeight;

  /// No description provided for @meatOverLimit.
  ///
  /// In uz, this message translates to:
  /// **'Vaznni {kg} kg ga kamaytiring'**
  String meatOverLimit(String kg);

  /// No description provided for @meatProductLamb.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘y go‘shti'**
  String get meatProductLamb;

  /// No description provided for @meatProductBeef.
  ///
  /// In uz, this message translates to:
  /// **'Mol go‘shti'**
  String get meatProductBeef;

  /// No description provided for @meatProductHorse.
  ///
  /// In uz, this message translates to:
  /// **'Ot go‘shti'**
  String get meatProductHorse;

  /// No description provided for @meatProductQazi.
  ///
  /// In uz, this message translates to:
  /// **'Qazi'**
  String get meatProductQazi;

  /// No description provided for @meatProductBeefLiver.
  ///
  /// In uz, this message translates to:
  /// **'Mol jigar'**
  String get meatProductBeefLiver;

  /// No description provided for @meatProductLambLiver.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘y jigar'**
  String get meatProductLambLiver;

  /// No description provided for @shashlikSectionKebabs.
  ///
  /// In uz, this message translates to:
  /// **'Shashliklar'**
  String get shashlikSectionKebabs;

  /// No description provided for @shashlikSectionCharcoal.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘mir'**
  String get shashlikSectionCharcoal;

  /// No description provided for @shashlikSectionOther.
  ///
  /// In uz, this message translates to:
  /// **'Boshqa'**
  String get shashlikSectionOther;

  /// No description provided for @shashlikCharcoalNudgeTitle.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘mir ham kerakmi?'**
  String get shashlikCharcoalNudgeTitle;

  /// No description provided for @shashlikCharcoalNudgeBody.
  ///
  /// In uz, this message translates to:
  /// **'Shashlikni pishirish uchun ko‘mirni ham qo‘shib qo‘ying.'**
  String get shashlikCharcoalNudgeBody;

  /// No description provided for @shashlikCharcoalNudgeAction.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘mir tanlash'**
  String get shashlikCharcoalNudgeAction;

  /// No description provided for @shashlikFamilyBeefJazz.
  ///
  /// In uz, this message translates to:
  /// **'Mol jazz'**
  String get shashlikFamilyBeefJazz;

  /// No description provided for @shashlikFamilyLambJazz.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘y jazz'**
  String get shashlikFamilyLambJazz;

  /// No description provided for @shashlikFamilyChicken.
  ///
  /// In uz, this message translates to:
  /// **'Tovuq'**
  String get shashlikFamilyChicken;

  /// No description provided for @shashlikFamilyLiver.
  ///
  /// In uz, this message translates to:
  /// **'Jigar'**
  String get shashlikFamilyLiver;

  /// No description provided for @shashlikFamilyMince.
  ///
  /// In uz, this message translates to:
  /// **'Qiyma'**
  String get shashlikFamilyMince;

  /// No description provided for @shashlikOptionSkewered.
  ///
  /// In uz, this message translates to:
  /// **'Zixlangan'**
  String get shashlikOptionSkewered;

  /// No description provided for @shashlikOptionByKilo.
  ///
  /// In uz, this message translates to:
  /// **'Kilolik'**
  String get shashlikOptionByKilo;

  /// No description provided for @shashlikOptionMince.
  ///
  /// In uz, this message translates to:
  /// **'Qiyma'**
  String get shashlikOptionMince;

  /// No description provided for @shashlikOptionBreadMince.
  ///
  /// In uz, this message translates to:
  /// **'Non qiyma'**
  String get shashlikOptionBreadMince;

  /// No description provided for @shashlikOptionKiloMince.
  ///
  /// In uz, this message translates to:
  /// **'Kilolik qiyma'**
  String get shashlikOptionKiloMince;

  /// No description provided for @shashlikChooseProduct.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot turini va miqdorini tanlang'**
  String get shashlikChooseProduct;

  /// No description provided for @shashlikQuantity.
  ///
  /// In uz, this message translates to:
  /// **'Miqdor'**
  String get shashlikQuantity;

  /// No description provided for @shashlikQuantityHint.
  ///
  /// In uz, this message translates to:
  /// **'Miqdorni surib tanlang yoki raqamni bosib kiriting'**
  String get shashlikQuantityHint;

  /// No description provided for @shashlikQuantityInvalid.
  ///
  /// In uz, this message translates to:
  /// **'1 dan {max} gacha butun son kiriting'**
  String shashlikQuantityInvalid(int max);

  /// No description provided for @meatWeightLimitHint.
  ///
  /// In uz, this message translates to:
  /// **'Bir buyurtmada ko‘pi bilan {kg} kg'**
  String meatWeightLimitHint(String kg);

  /// No description provided for @shashlikAddToCart.
  ///
  /// In uz, this message translates to:
  /// **'Savatga qo‘shish'**
  String get shashlikAddToCart;

  /// No description provided for @shashlikPriceFrom.
  ///
  /// In uz, this message translates to:
  /// **'{price} dan'**
  String shashlikPriceFrom(String price);

  /// No description provided for @shashlikKilogramPrice.
  ///
  /// In uz, this message translates to:
  /// **'Kilogrammi {price}'**
  String shashlikKilogramPrice(String price);

  /// No description provided for @shashlikPieceQuantity.
  ///
  /// In uz, this message translates to:
  /// **'{count, plural, =1 {1 dona} other {{count} dona}}'**
  String shashlikPieceQuantity(int count);

  /// No description provided for @shashlikKilogramQuantity.
  ///
  /// In uz, this message translates to:
  /// **'{count, plural, =1 {1 kilogram} other {{count} kilogram}}'**
  String shashlikKilogramQuantity(int count);

  /// No description provided for @shashlikInCart.
  ///
  /// In uz, this message translates to:
  /// **'Savatda: {count} ta'**
  String shashlikInCart(int count);

  /// No description provided for @cartTitle.
  ///
  /// In uz, this message translates to:
  /// **'Savat'**
  String get cartTitle;

  /// No description provided for @cartEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Savat bo‘sh'**
  String get cartEmpty;

  /// No description provided for @cartEmptyNow.
  ///
  /// In uz, this message translates to:
  /// **'Savat hozircha bo‘sh'**
  String get cartEmptyNow;

  /// No description provided for @cartRecommendationsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Kerak bo‘lib qolishi mumkin'**
  String get cartRecommendationsTitle;

  /// No description provided for @mapAttributionTitle.
  ///
  /// In uz, this message translates to:
  /// **'Xarita manbalari'**
  String get mapAttributionTitle;

  /// No description provided for @checkoutDeliveryMinimum.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish uchun minimal buyurtma: {amount}'**
  String checkoutDeliveryMinimum(String amount);

  /// No description provided for @checkoutMinimumRemaining.
  ///
  /// In uz, this message translates to:
  /// **'Minimal buyurtmagacha yana {amount}'**
  String checkoutMinimumRemaining(String amount);

  /// No description provided for @checkoutMinimumReached.
  ///
  /// In uz, this message translates to:
  /// **'Minimal buyurtma summasi to‘plandi'**
  String get checkoutMinimumReached;

  /// No description provided for @checkoutAddProducts.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot qo‘shish'**
  String get checkoutAddProducts;

  /// No description provided for @cartEmptyStore.
  ///
  /// In uz, this message translates to:
  /// **'Savat bo‘sh'**
  String get cartEmptyStore;

  /// No description provided for @cartMainSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Har bir do‘kon alohida yetkazadi — buyurtmalar ham alohida beriladi'**
  String get cartMainSubtitle;

  /// No description provided for @cartItemsCount.
  ///
  /// In uz, this message translates to:
  /// **'{count} ta'**
  String cartItemsCount(int count);

  /// No description provided for @cartCheckout.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma berish'**
  String get cartCheckout;

  /// No description provided for @cartTotal.
  ///
  /// In uz, this message translates to:
  /// **'Jami'**
  String get cartTotal;

  /// No description provided for @cartSubtotal.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar'**
  String get cartSubtotal;

  /// No description provided for @cartDeliveryFee.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazib berish'**
  String get cartDeliveryFee;

  /// No description provided for @ordersTitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmalar'**
  String get ordersTitle;

  /// No description provided for @ordersEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha buyurtma yo‘q'**
  String get ordersEmpty;

  /// No description provided for @profileTitle.
  ///
  /// In uz, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @profilePrivacyPolicy.
  ///
  /// In uz, this message translates to:
  /// **'Maxfiylik siyosati'**
  String get profilePrivacyPolicy;

  /// No description provided for @profileAppVersion.
  ///
  /// In uz, this message translates to:
  /// **'Versiya {version}'**
  String profileAppVersion(String version);

  /// No description provided for @profileDeleteAccount.
  ///
  /// In uz, this message translates to:
  /// **'Hisobni o‘chirish'**
  String get profileDeleteAccount;

  /// No description provided for @profileDeleteAccountTitle.
  ///
  /// In uz, this message translates to:
  /// **'Hisobni butunlay o‘chirish'**
  String get profileDeleteAccountTitle;

  /// No description provided for @profileDeleteAccountWarning.
  ///
  /// In uz, this message translates to:
  /// **'Ismingiz, telefon raqamingiz, manzillaringiz, savatingiz, sevimlilaringiz va sharhlaringiz o‘chiriladi. Bu amalni qaytarib bo‘lmaydi. Tasdiqlash uchun telefoningizga SMS kod yuboramiz.'**
  String get profileDeleteAccountWarning;

  /// No description provided for @profileDeleteAccountSendCode.
  ///
  /// In uz, this message translates to:
  /// **'Kod yuborish'**
  String get profileDeleteAccountSendCode;

  /// No description provided for @profileDeleteAccountCodeHint.
  ///
  /// In uz, this message translates to:
  /// **'Telefoningizga yuborilgan kodni kiriting. Kod tasdiqlangach hisob darhol o‘chiriladi.'**
  String get profileDeleteAccountCodeHint;

  /// No description provided for @profileDeleteAccountConfirm.
  ///
  /// In uz, this message translates to:
  /// **'Butunlay o‘chirish'**
  String get profileDeleteAccountConfirm;

  /// No description provided for @profileLanguage.
  ///
  /// In uz, this message translates to:
  /// **'Til'**
  String get profileLanguage;

  /// No description provided for @profileAddresses.
  ///
  /// In uz, this message translates to:
  /// **'Manzillar'**
  String get profileAddresses;

  /// No description provided for @profileSectionAccount.
  ///
  /// In uz, this message translates to:
  /// **'Hisob'**
  String get profileSectionAccount;

  /// No description provided for @profileSectionHelp.
  ///
  /// In uz, this message translates to:
  /// **'Yordam'**
  String get profileSectionHelp;

  /// No description provided for @profileSectionLegal.
  ///
  /// In uz, this message translates to:
  /// **'Huquqiy ma’lumot'**
  String get profileSectionLegal;

  /// No description provided for @profileNotifications.
  ///
  /// In uz, this message translates to:
  /// **'Bildirishnomalar'**
  String get profileNotifications;

  /// No description provided for @profileSupport.
  ///
  /// In uz, this message translates to:
  /// **'Yordam'**
  String get profileSupport;

  /// No description provided for @languageUz.
  ///
  /// In uz, this message translates to:
  /// **'O‘zbekcha'**
  String get languageUz;

  /// No description provided for @languageUzCyrl.
  ///
  /// In uz, this message translates to:
  /// **'Ўзбекча'**
  String get languageUzCyrl;

  /// No description provided for @languageRu.
  ///
  /// In uz, this message translates to:
  /// **'Русский'**
  String get languageRu;

  /// No description provided for @devPlaygroundTitle.
  ///
  /// In uz, this message translates to:
  /// **'API tekshiruvi'**
  String get devPlaygroundTitle;

  /// No description provided for @devPlaygroundSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'GET /home/ javobi va til almashtirish'**
  String get devPlaygroundSubtitle;

  /// No description provided for @devFetch.
  ///
  /// In uz, this message translates to:
  /// **'So‘rov yuborish'**
  String get devFetch;

  /// No description provided for @devApiLang.
  ///
  /// In uz, this message translates to:
  /// **'Serverga yuborilgan lang'**
  String get devApiLang;

  /// No description provided for @devScript.
  ///
  /// In uz, this message translates to:
  /// **'Yozuv'**
  String get devScript;

  /// No description provided for @devResponseSize.
  ///
  /// In uz, this message translates to:
  /// **'Javob hajmi'**
  String get devResponseSize;

  /// No description provided for @devItemCount.
  ///
  /// In uz, this message translates to:
  /// **'{count, plural, =0{Element yo\'\'q} =1{1 element} other{{count} element}}'**
  String devItemCount(int count);

  /// No description provided for @errorThrottledSeconds.
  ///
  /// In uz, this message translates to:
  /// **'Juda ko‘p urinish. {seconds} soniyadan keyin urinib ko‘ring.'**
  String errorThrottledSeconds(int seconds);

  /// No description provided for @authChangeNumber.
  ///
  /// In uz, this message translates to:
  /// **'Raqamni o‘zgartirish'**
  String get authChangeNumber;

  /// No description provided for @authOtpHint.
  ///
  /// In uz, this message translates to:
  /// **'SMS’dagi 6 xonali kod'**
  String get authOtpHint;

  /// No description provided for @authOtpExpired.
  ///
  /// In uz, this message translates to:
  /// **'Kod muddati tugadi'**
  String get authOtpExpired;

  /// No description provided for @authPhoneInvalidOperator.
  ///
  /// In uz, this message translates to:
  /// **'Bunday operator kodi mavjud emas.'**
  String get authPhoneInvalidOperator;

  /// No description provided for @authTelegramContinue.
  ///
  /// In uz, this message translates to:
  /// **'Telegram orqali kod olish'**
  String get authTelegramContinue;

  /// No description provided for @authOtpTelegramFallback.
  ///
  /// In uz, this message translates to:
  /// **'SMS kelmadimi? Telegram orqali oling'**
  String get authOtpTelegramFallback;

  /// No description provided for @authOtpSubtitleTelegram.
  ///
  /// In uz, this message translates to:
  /// **'{phone} uchun kod Telegram’dagi Besh Kashtan botiga keladi: botda «Start» tugmasini bosing va kodni shu yerga kiriting.'**
  String authOtpSubtitleTelegram(String phone);

  /// No description provided for @authTelegramOpen.
  ///
  /// In uz, this message translates to:
  /// **'Telegram’ni ochish'**
  String get authTelegramOpen;

  /// No description provided for @authOtpPaste.
  ///
  /// In uz, this message translates to:
  /// **'Kodni qo‘yish'**
  String get authOtpPaste;

  /// No description provided for @authOtpPasteEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Nusxalangan 6 xonali kod topilmadi.'**
  String get authOtpPasteEmpty;

  /// No description provided for @authOtpViaSms.
  ///
  /// In uz, this message translates to:
  /// **'Kodni SMS orqali olish'**
  String get authOtpViaSms;

  /// No description provided for @authErrorTelegramUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Telegram orqali kirish hozir ishlamayapti. Kodni SMS orqali oling.'**
  String get authErrorTelegramUnavailable;

  /// No description provided for @authTelegramOpenFailed.
  ///
  /// In uz, this message translates to:
  /// **'Telegram ochilmadi. U o‘rnatilganini tekshiring yoki kodni SMS orqali oling.'**
  String get authTelegramOpenFailed;

  /// No description provided for @authTelegramLogin.
  ///
  /// In uz, this message translates to:
  /// **'Telegram orqali kirish'**
  String get authTelegramLogin;

  /// No description provided for @authOtpTelegramLogin.
  ///
  /// In uz, this message translates to:
  /// **'SMS kelmadimi? Telegram orqali kiring'**
  String get authOtpTelegramLogin;

  /// No description provided for @authTelegramLoginHint.
  ///
  /// In uz, this message translates to:
  /// **'Telegram’da kirishni tasdiqlang va raqamingizni ulashishga ruxsat bering.'**
  String get authTelegramLoginHint;

  /// No description provided for @authTelegramLoginCompleting.
  ///
  /// In uz, this message translates to:
  /// **'Kirilmoqda…'**
  String get authTelegramLoginCompleting;

  /// No description provided for @authTelegramLoginCancelled.
  ///
  /// In uz, this message translates to:
  /// **'Telegram’da kirish tasdiqlanmadi. Qaytadan urinib ko‘ring yoki SMS orqali kiring.'**
  String get authTelegramLoginCancelled;

  /// No description provided for @authErrorTelegramLoginExpired.
  ///
  /// In uz, this message translates to:
  /// **'Kirish muddati tugadi. «Telegram orqali kirish»ni qayta bosing.'**
  String get authErrorTelegramLoginExpired;

  /// No description provided for @authErrorTelegramLoginFailed.
  ///
  /// In uz, this message translates to:
  /// **'Telegram orqali kirib bo‘lmadi. Qaytadan urinib ko‘ring yoki SMS orqali kiring.'**
  String get authErrorTelegramLoginFailed;

  /// No description provided for @authErrorTelegramPhoneRequired.
  ///
  /// In uz, this message translates to:
  /// **'Telegram raqamingizni bermadi. Qaytadan urinib, raqamni ulashishga ruxsat bering yoki SMS orqali kiring.'**
  String get authErrorTelegramPhoneRequired;

  /// No description provided for @authErrorTelegramPhoneNotUz.
  ///
  /// In uz, this message translates to:
  /// **'Telegram’dagi raqamingiz O‘zbekiston raqami emas. SMS orqali kiring.'**
  String get authErrorTelegramPhoneNotUz;

  /// No description provided for @authErrorAccountBlocked.
  ///
  /// In uz, this message translates to:
  /// **'Bu hisob bloklangan. Qo‘llab-quvvatlash xizmatiga murojaat qiling.'**
  String get authErrorAccountBlocked;

  /// No description provided for @homeGreeting.
  ///
  /// In uz, this message translates to:
  /// **'Xush kelibsiz!'**
  String get homeGreeting;

  /// No description provided for @homePlaceholder.
  ///
  /// In uz, this message translates to:
  /// **'Bosh sahifa keyingi bosqichda quriladi.'**
  String get homePlaceholder;

  /// No description provided for @homeDeliverTitle.
  ///
  /// In uz, this message translates to:
  /// **'Uyingizga yetkazib beramiz'**
  String get homeDeliverTitle;

  /// No description provided for @homeAddressNotSelected.
  ///
  /// In uz, this message translates to:
  /// **'Manzil tanlanmagan'**
  String get homeAddressNotSelected;

  /// No description provided for @homeReturn.
  ///
  /// In uz, this message translates to:
  /// **'Bosh sahifaga qaytish'**
  String get homeReturn;

  /// No description provided for @homeMeatLabel.
  ///
  /// In uz, this message translates to:
  /// **'Go‘sht'**
  String get homeMeatLabel;

  /// No description provided for @homeSearchHint.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot yoki taom qidiring'**
  String get homeSearchHint;

  /// No description provided for @homeTrackOrder.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani kuzatish'**
  String get homeTrackOrder;

  /// No description provided for @homeStoresTitle.
  ///
  /// In uz, this message translates to:
  /// **'Do‘konlar'**
  String get homeStoresTitle;

  /// No description provided for @homePreparedGrill.
  ///
  /// In uz, this message translates to:
  /// **'Tayyor shashlik'**
  String get homePreparedGrill;

  /// No description provided for @homeHouseholdBrand.
  ///
  /// In uz, this message translates to:
  /// **'Xozmak'**
  String get homeHouseholdBrand;

  /// No description provided for @homeMarinadeCaption.
  ///
  /// In uz, this message translates to:
  /// **'Mangal uchun'**
  String get homeMarinadeCaption;

  /// No description provided for @homePreparedMeals.
  ///
  /// In uz, this message translates to:
  /// **'Tayyor taomlar'**
  String get homePreparedMeals;

  /// No description provided for @homeHouseholdDescription.
  ///
  /// In uz, this message translates to:
  /// **'Xozmak · Kundalik buyumlar'**
  String get homeHouseholdDescription;

  /// No description provided for @homeShashlikTitle.
  ///
  /// In uz, this message translates to:
  /// **'Shashlik marinovka'**
  String get homeShashlikTitle;

  /// No description provided for @homeShashlikDescription.
  ///
  /// In uz, this message translates to:
  /// **'Mangalda pishirishga tayyor'**
  String get homeShashlikDescription;

  /// No description provided for @homeOfiyatTitle.
  ///
  /// In uz, this message translates to:
  /// **'Ofiyat restorani'**
  String get homeOfiyatTitle;

  /// No description provided for @homeOfiyatSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Milliy taomlar'**
  String get homeOfiyatSubtitle;

  /// No description provided for @homeOfiyatOrderAction.
  ///
  /// In uz, this message translates to:
  /// **'Menyuni ochish'**
  String get homeOfiyatOrderAction;

  /// No description provided for @homeGrocerySubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Kundalik mahsulotlar'**
  String get homeGrocerySubtitle;

  /// No description provided for @homeHouseholdSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Uy-ro‘zg‘or mollari'**
  String get homeHouseholdSubtitle;

  /// No description provided for @homeShashlikSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Pishirishga tayyor'**
  String get homeShashlikSubtitle;

  /// No description provided for @homeMissingProductAction.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot topilmadimi?'**
  String get homeMissingProductAction;

  /// No description provided for @homeRequestText.
  ///
  /// In uz, this message translates to:
  /// **'Matn'**
  String get homeRequestText;

  /// No description provided for @homeRequestImage.
  ///
  /// In uz, this message translates to:
  /// **'Rasm'**
  String get homeRequestImage;

  /// No description provided for @homeRequestVoice.
  ///
  /// In uz, this message translates to:
  /// **'Ovoz'**
  String get homeRequestVoice;

  /// No description provided for @searchHint.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot qidiring'**
  String get searchHint;

  /// No description provided for @searchStartTyping.
  ///
  /// In uz, this message translates to:
  /// **'Qidirish uchun yozishni boshlang'**
  String get searchStartTyping;

  /// No description provided for @searchEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hech narsa topilmadi'**
  String get searchEmpty;

  /// No description provided for @searchResultsCount.
  ///
  /// In uz, this message translates to:
  /// **'Natijalar {count}'**
  String searchResultsCount(String count);

  /// No description provided for @searchMissingTitle.
  ///
  /// In uz, this message translates to:
  /// **'Qidirganingiz topilmadi?'**
  String get searchMissingTitle;

  /// No description provided for @searchMissingSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Kerakli mahsulotni so‘rang — matn, rasm yoki ovoz orqali'**
  String get searchMissingSubtitle;

  /// No description provided for @storeComingSoon.
  ///
  /// In uz, this message translates to:
  /// **'Bu bo‘lim keyingi bosqichda quriladi'**
  String get storeComingSoon;

  /// No description provided for @profileSheetTitle.
  ///
  /// In uz, this message translates to:
  /// **'Profil'**
  String get profileSheetTitle;

  /// No description provided for @profileUnnamed.
  ///
  /// In uz, this message translates to:
  /// **'Foydalanuvchi'**
  String get profileUnnamed;

  /// No description provided for @profileChooseStore.
  ///
  /// In uz, this message translates to:
  /// **'Do‘konni tanlang'**
  String get profileChooseStore;

  /// No description provided for @notificationsComingSoon.
  ///
  /// In uz, this message translates to:
  /// **'Bildirishnomalar tez orada'**
  String get notificationsComingSoon;

  /// No description provided for @commonDelete.
  ///
  /// In uz, this message translates to:
  /// **'O‘chirish'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In uz, this message translates to:
  /// **'Tahrirlash'**
  String get commonEdit;

  /// No description provided for @commonDone.
  ///
  /// In uz, this message translates to:
  /// **'Tayyor'**
  String get commonDone;

  /// No description provided for @commonAdd.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘shish'**
  String get commonAdd;

  /// No description provided for @navHome.
  ///
  /// In uz, this message translates to:
  /// **'Asosiy'**
  String get navHome;

  /// No description provided for @navVideos.
  ///
  /// In uz, this message translates to:
  /// **'Videolar'**
  String get navVideos;

  /// No description provided for @navProducts.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar'**
  String get navProducts;

  /// No description provided for @navFavorites.
  ///
  /// In uz, this message translates to:
  /// **'Sevimlilar'**
  String get navFavorites;

  /// No description provided for @navCart.
  ///
  /// In uz, this message translates to:
  /// **'Savat'**
  String get navCart;

  /// No description provided for @navOrders.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmalar'**
  String get navOrders;

  /// No description provided for @catalogTitle.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar'**
  String get catalogTitle;

  /// No description provided for @catalogProductVarietyCount.
  ///
  /// In uz, this message translates to:
  /// **'{count} xil mahsulot'**
  String catalogProductVarietyCount(int count);

  /// No description provided for @catalogAllProducts.
  ///
  /// In uz, this message translates to:
  /// **'Barcha mahsulotlar'**
  String get catalogAllProducts;

  /// No description provided for @catalogEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Bu do‘konda hozircha mahsulot yo‘q'**
  String get catalogEmpty;

  /// No description provided for @catalogSearchHint.
  ///
  /// In uz, this message translates to:
  /// **'Shu do‘kondan qidiring'**
  String get catalogSearchHint;

  /// No description provided for @catalogCategoryFilter.
  ///
  /// In uz, this message translates to:
  /// **'Kategoriyalar'**
  String get catalogCategoryFilter;

  /// No description provided for @householdSearchHint.
  ///
  /// In uz, this message translates to:
  /// **'Xozmakdan qidirish'**
  String get householdSearchHint;

  /// No description provided for @catalogSort.
  ///
  /// In uz, this message translates to:
  /// **'Saralash'**
  String get catalogSort;

  /// No description provided for @catalogStandard.
  ///
  /// In uz, this message translates to:
  /// **'Odatiy tartib'**
  String get catalogStandard;

  /// No description provided for @catalogCheapest.
  ///
  /// In uz, this message translates to:
  /// **'Avval arzonlari'**
  String get catalogCheapest;

  /// No description provided for @catalogExpensive.
  ///
  /// In uz, this message translates to:
  /// **'Avval qimmatlari'**
  String get catalogExpensive;

  /// No description provided for @catalogBestRated.
  ///
  /// In uz, this message translates to:
  /// **'Yuqori baholangan'**
  String get catalogBestRated;

  /// No description provided for @catalogPrice.
  ///
  /// In uz, this message translates to:
  /// **'Narx'**
  String get catalogPrice;

  /// No description provided for @catalogPriceMin.
  ///
  /// In uz, this message translates to:
  /// **'Eng kam'**
  String get catalogPriceMin;

  /// No description provided for @catalogPriceMax.
  ///
  /// In uz, this message translates to:
  /// **'Eng ko‘p'**
  String get catalogPriceMax;

  /// No description provided for @catalogInvalidRange.
  ///
  /// In uz, this message translates to:
  /// **'Eng kam narx eng yuqori narxdan oshmasligi kerak'**
  String get catalogInvalidRange;

  /// No description provided for @catalogReset.
  ///
  /// In uz, this message translates to:
  /// **'Filtrlarni tozalash'**
  String get catalogReset;

  /// No description provided for @catalogApply.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘llash'**
  String get catalogApply;

  /// No description provided for @catalogExplore.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘rish'**
  String get catalogExplore;

  /// No description provided for @householdCategorySearchHint.
  ///
  /// In uz, this message translates to:
  /// **'Kategoriya qidirish'**
  String get householdCategorySearchHint;

  /// No description provided for @householdSectionHomeTools.
  ///
  /// In uz, this message translates to:
  /// **'Uy, qurilish va ustachilik'**
  String get householdSectionHomeTools;

  /// No description provided for @householdSectionTechTransport.
  ///
  /// In uz, this message translates to:
  /// **'Texnika va transport'**
  String get householdSectionTechTransport;

  /// No description provided for @householdSectionKitchenLiving.
  ///
  /// In uz, this message translates to:
  /// **'Oshxona va ro‘zg‘or'**
  String get householdSectionKitchenLiving;

  /// No description provided for @householdSectionClothingCare.
  ///
  /// In uz, this message translates to:
  /// **'Kiyim va shaxsiy parvarish'**
  String get householdSectionClothingCare;

  /// No description provided for @householdSectionKidsHobbyOther.
  ///
  /// In uz, this message translates to:
  /// **'Bolalar, hobbi va boshqa'**
  String get householdSectionKidsHobbyOther;

  /// No description provided for @restaurantCartDishes.
  ///
  /// In uz, this message translates to:
  /// **'Taomlar'**
  String get restaurantCartDishes;

  /// No description provided for @restaurantPriceList.
  ///
  /// In uz, this message translates to:
  /// **'Narxlar'**
  String get restaurantPriceList;

  /// No description provided for @restaurantGrid.
  ///
  /// In uz, this message translates to:
  /// **'Kartalar'**
  String get restaurantGrid;

  /// No description provided for @restaurantOnlyAvailable.
  ///
  /// In uz, this message translates to:
  /// **'Faqat mavjud taomlar'**
  String get restaurantOnlyAvailable;

  /// No description provided for @restaurantRecent.
  ///
  /// In uz, this message translates to:
  /// **'Oxirgi qidiruvlar'**
  String get restaurantRecent;

  /// No description provided for @restaurantPair.
  ///
  /// In uz, this message translates to:
  /// **'Birga mazaliroq'**
  String get restaurantPair;

  /// No description provided for @restaurantSizeReset.
  ///
  /// In uz, this message translates to:
  /// **'O‘lcham o‘zgardi. Qo‘shimchalarni qayta tanlang.'**
  String get restaurantSizeReset;

  /// No description provided for @restaurantMore.
  ///
  /// In uz, this message translates to:
  /// **'Yana'**
  String get restaurantMore;

  /// No description provided for @restaurantClearHistory.
  ///
  /// In uz, this message translates to:
  /// **'Tozalash'**
  String get restaurantClearHistory;

  /// No description provided for @restaurantLess.
  ///
  /// In uz, this message translates to:
  /// **'Yig‘ish'**
  String get restaurantLess;

  /// No description provided for @restaurantPopularSearch.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘p tanlanadigan taomlar'**
  String get restaurantPopularSearch;

  /// No description provided for @restaurantMenuTab.
  ///
  /// In uz, this message translates to:
  /// **'Menyu'**
  String get restaurantMenuTab;

  /// No description provided for @restaurantCategories.
  ///
  /// In uz, this message translates to:
  /// **'Boshqa ovqatlar'**
  String get restaurantCategories;

  /// No description provided for @restaurantPullForCategories.
  ///
  /// In uz, this message translates to:
  /// **'Yuqoriga torting yoki bosing'**
  String get restaurantPullForCategories;

  /// No description provided for @restaurantRecommended.
  ///
  /// In uz, this message translates to:
  /// **'Tavsiya etamiz'**
  String get restaurantRecommended;

  /// No description provided for @restaurantOfiyatSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'milliy taomlari'**
  String get restaurantOfiyatSubtitle;

  /// No description provided for @restaurantCategoryOsh.
  ///
  /// In uz, this message translates to:
  /// **'Oshlar'**
  String get restaurantCategoryOsh;

  /// No description provided for @restaurantCategorySoup.
  ///
  /// In uz, this message translates to:
  /// **'Sho‘rvalar'**
  String get restaurantCategorySoup;

  /// No description provided for @restaurantCategoryMains.
  ///
  /// In uz, this message translates to:
  /// **'Asosiy taomlar'**
  String get restaurantCategoryMains;

  /// No description provided for @restaurantCategoryGrill.
  ///
  /// In uz, this message translates to:
  /// **'Shashliklar'**
  String get restaurantCategoryGrill;

  /// No description provided for @restaurantCategorySalad.
  ///
  /// In uz, this message translates to:
  /// **'Salatlar'**
  String get restaurantCategorySalad;

  /// No description provided for @restaurantCategoryBread.
  ///
  /// In uz, this message translates to:
  /// **'Non va somsa'**
  String get restaurantCategoryBread;

  /// No description provided for @restaurantCategoryDrinks.
  ///
  /// In uz, this message translates to:
  /// **'Ichimliklar'**
  String get restaurantCategoryDrinks;

  /// No description provided for @restaurantCategoryDesserts.
  ///
  /// In uz, this message translates to:
  /// **'Shirinliklar'**
  String get restaurantCategoryDesserts;

  /// No description provided for @restaurantGroupHalim.
  ///
  /// In uz, this message translates to:
  /// **'Halim'**
  String get restaurantGroupHalim;

  /// No description provided for @restaurantGroupBeshbarmoq.
  ///
  /// In uz, this message translates to:
  /// **'Beshbarmoq'**
  String get restaurantGroupBeshbarmoq;

  /// No description provided for @restaurantSearchHint.
  ///
  /// In uz, this message translates to:
  /// **'Taom qidirish'**
  String get restaurantSearchHint;

  /// No description provided for @restaurantBackToMenu.
  ///
  /// In uz, this message translates to:
  /// **'Menyuga qaytish'**
  String get restaurantBackToMenu;

  /// No description provided for @restaurantOtherDishes.
  ///
  /// In uz, this message translates to:
  /// **'Boshqa taomlar'**
  String get restaurantOtherDishes;

  /// No description provided for @restaurantChooseOne.
  ///
  /// In uz, this message translates to:
  /// **'Bittasini tanlang'**
  String get restaurantChooseOne;

  /// No description provided for @restaurantChooseUpTo.
  ///
  /// In uz, this message translates to:
  /// **'{count} tagacha tanlang'**
  String restaurantChooseUpTo(int count);

  /// No description provided for @restaurantMinimumOrder.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazib berish uchun minimal buyurtma: {amount}'**
  String restaurantMinimumOrder(String amount);

  /// No description provided for @restaurantPaymentCash.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov naqd pulda'**
  String get restaurantPaymentCash;

  /// No description provided for @restaurantLoginToOrder.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma berish uchun kiring'**
  String get restaurantLoginToOrder;

  /// No description provided for @catalogFeatured.
  ///
  /// In uz, this message translates to:
  /// **'Tavsiya etamiz'**
  String get catalogFeatured;

  /// No description provided for @catalogDiscounted.
  ///
  /// In uz, this message translates to:
  /// **'Chegirmalar'**
  String get catalogDiscounted;

  /// No description provided for @catalogPopular.
  ///
  /// In uz, this message translates to:
  /// **'Ommabop'**
  String get catalogPopular;

  /// No description provided for @catalogNew.
  ///
  /// In uz, this message translates to:
  /// **'Yangi mahsulotlar'**
  String get catalogNew;

  /// No description provided for @favoritesTitle.
  ///
  /// In uz, this message translates to:
  /// **'Sevimlilar'**
  String get favoritesTitle;

  /// No description provided for @favoritesEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Bu do‘konda sevimli mahsulot yo‘q'**
  String get favoritesEmpty;

  /// No description provided for @productUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Hozir xarid qilib bo‘lmaydi'**
  String get productUnavailable;

  /// No description provided for @productSoldOut.
  ///
  /// In uz, this message translates to:
  /// **'Tugadi'**
  String get productSoldOut;

  /// No description provided for @productSoldOutDetail.
  ///
  /// In uz, this message translates to:
  /// **'Bu taom hozircha tugagan.'**
  String get productSoldOutDetail;

  /// No description provided for @productOutOfStockDetail.
  ///
  /// In uz, this message translates to:
  /// **'Bu mahsulot omborda qolmagan.'**
  String get productOutOfStockDetail;

  /// No description provided for @productStockLeft.
  ///
  /// In uz, this message translates to:
  /// **'Qoldiq: {count} ta'**
  String productStockLeft(int count);

  /// No description provided for @productInStock.
  ///
  /// In uz, this message translates to:
  /// **'Omborda: {count} ta'**
  String productInStock(int count);

  /// No description provided for @paymeAwaitingPayment.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov kutilmoqda'**
  String get paymeAwaitingPayment;

  /// No description provided for @paymePaymentRefundPending.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma bekor qilindi. Pul qaytarilishi kutilmoqda.'**
  String get paymePaymentRefundPending;

  /// No description provided for @paymePaymentRefunded.
  ///
  /// In uz, this message translates to:
  /// **'Pul qaytarildi'**
  String get paymePaymentRefunded;

  /// No description provided for @paymePayButton.
  ///
  /// In uz, this message translates to:
  /// **'Payme orqali to‘lash'**
  String get paymePayButton;

  /// No description provided for @paymeCheckPayment.
  ///
  /// In uz, this message translates to:
  /// **'To‘lovni tekshirish'**
  String get paymeCheckPayment;

  /// No description provided for @paymeUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Payme orqali to‘lov xizmati vaqtincha mavjud emas'**
  String get paymeUnavailable;

  /// No description provided for @cartStoreConflict.
  ///
  /// In uz, this message translates to:
  /// **'Savatda boshqa do‘kon mahsulotlari bor. Avval savatni tozalang, keyin qayta qo‘shing.'**
  String get cartStoreConflict;

  /// No description provided for @paymePaymentPaid.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov amalga oshirildi'**
  String get paymePaymentPaid;

  /// No description provided for @paymePaymentPending.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov hali tasdiqlanmadi. Birozdan so‘ng qayta tekshiring'**
  String get paymePaymentPending;

  /// No description provided for @paymePaymentFailed.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov amalga oshmadi. Qayta urinib ko‘ring'**
  String get paymePaymentFailed;

  /// No description provided for @paymePaymentCancelled.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov bekor qilindi'**
  String get paymePaymentCancelled;

  /// No description provided for @paymeLinkOpenFailed.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov sahifasini ochib bo‘lmadi'**
  String get paymeLinkOpenFailed;

  /// No description provided for @productInReview.
  ///
  /// In uz, this message translates to:
  /// **'Tekshiruvda'**
  String get productInReview;

  /// No description provided for @productInReviewDetail.
  ///
  /// In uz, this message translates to:
  /// **'Bu mahsulot tekshiruvda. Hozircha sotib olib bo‘lmaydi.'**
  String get productInReviewDetail;

  /// No description provided for @reportProductButton.
  ///
  /// In uz, this message translates to:
  /// **'Xato mahsulot'**
  String get reportProductButton;

  /// No description provided for @reportProductConfirmTitle.
  ///
  /// In uz, this message translates to:
  /// **'Adminga yuborilsinmi?'**
  String get reportProductConfirmTitle;

  /// No description provided for @reportProductConfirmBody.
  ///
  /// In uz, this message translates to:
  /// **'Rasmi yoki kategoriyasi noto‘g‘ri mahsulot tekshiruvga yuboriladi va tuzatilguncha sotuvdan vaqtincha olinadi.'**
  String get reportProductConfirmBody;

  /// No description provided for @reportProductConfirmAction.
  ///
  /// In uz, this message translates to:
  /// **'Yuborish'**
  String get reportProductConfirmAction;

  /// No description provided for @reportProductSuccess.
  ///
  /// In uz, this message translates to:
  /// **'Yuborildi. Mahsulot tekshiruvga olindi.'**
  String get reportProductSuccess;

  /// No description provided for @productChooseOptions.
  ///
  /// In uz, this message translates to:
  /// **'Tanlash'**
  String get productChooseOptions;

  /// No description provided for @productAddToCart.
  ///
  /// In uz, this message translates to:
  /// **'Savatga qo‘shish'**
  String get productAddToCart;

  /// No description provided for @productBuy.
  ///
  /// In uz, this message translates to:
  /// **'Xarid qilish'**
  String get productBuy;

  /// No description provided for @productAddShort.
  ///
  /// In uz, this message translates to:
  /// **'Savatga'**
  String get productAddShort;

  /// No description provided for @productGoToCart.
  ///
  /// In uz, this message translates to:
  /// **'Savatga o‘tish'**
  String get productGoToCart;

  /// No description provided for @productAdded.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot savatga qo‘shildi'**
  String get productAdded;

  /// No description provided for @productAddedOpenCart.
  ///
  /// In uz, this message translates to:
  /// **'Savatga o‘tish'**
  String get productAddedOpenCart;

  /// No description provided for @productImageCount.
  ///
  /// In uz, this message translates to:
  /// **'{count} ta rasm'**
  String productImageCount(int count);

  /// No description provided for @productDescription.
  ///
  /// In uz, this message translates to:
  /// **'Tavsif'**
  String get productDescription;

  /// No description provided for @productRelated.
  ///
  /// In uz, this message translates to:
  /// **'O‘xshash mahsulotlar'**
  String get productRelated;

  /// No description provided for @productShare.
  ///
  /// In uz, this message translates to:
  /// **'Ulashish'**
  String get productShare;

  /// No description provided for @productShareNotFound.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot topilmadi yoki sotuvdan olingan.'**
  String get productShareNotFound;

  /// No description provided for @homeForYou.
  ///
  /// In uz, this message translates to:
  /// **'Siz uchun taomlar'**
  String get homeForYou;

  /// No description provided for @homeForYouSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Qiziqishlaringizga qarab tanladik'**
  String get homeForYouSubtitle;

  /// No description provided for @catalogSimilarTo.
  ///
  /// In uz, this message translates to:
  /// **'«{name}»ga o‘xshashlar'**
  String catalogSimilarTo(String name);

  /// No description provided for @productVariant.
  ///
  /// In uz, this message translates to:
  /// **'Variantni tanlang'**
  String get productVariant;

  /// No description provided for @productAddons.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘shimchalar'**
  String get productAddons;

  /// No description provided for @productRequired.
  ///
  /// In uz, this message translates to:
  /// **'Majburiy'**
  String get productRequired;

  /// No description provided for @productChooseMin.
  ///
  /// In uz, this message translates to:
  /// **'Kamida ko‘rsatilgan miqdorni tanlang'**
  String get productChooseMin;

  /// No description provided for @productChooseMax.
  ///
  /// In uz, this message translates to:
  /// **'Tanlash chegarasiga yetdingiz'**
  String get productChooseMax;

  /// No description provided for @productNote.
  ///
  /// In uz, this message translates to:
  /// **'Izoh'**
  String get productNote;

  /// No description provided for @productNoteHint.
  ///
  /// In uz, this message translates to:
  /// **'Masalan, piyozsiz'**
  String get productNoteHint;

  /// No description provided for @cartClear.
  ///
  /// In uz, this message translates to:
  /// **'Savatni tozalash'**
  String get cartClear;

  /// No description provided for @cartClearConfirm.
  ///
  /// In uz, this message translates to:
  /// **'Savatdagi barcha mahsulotlar o‘chirilsinmi?'**
  String get cartClearConfirm;

  /// No description provided for @cartEmptyHint.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar bo‘limidan savatga qo‘shing'**
  String get cartEmptyHint;

  /// No description provided for @cartVariant.
  ///
  /// In uz, this message translates to:
  /// **'Variant'**
  String get cartVariant;

  /// No description provided for @cartAddons.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘shimchalar'**
  String get cartAddons;

  /// No description provided for @cartIncreaseQuantity.
  ///
  /// In uz, this message translates to:
  /// **'Miqdorni oshirish'**
  String get cartIncreaseQuantity;

  /// No description provided for @cartDecreaseQuantity.
  ///
  /// In uz, this message translates to:
  /// **'Miqdorni kamaytirish'**
  String get cartDecreaseQuantity;

  /// No description provided for @checkoutTitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani rasmiylashtirish'**
  String get checkoutTitle;

  /// No description provided for @checkoutFulfillment.
  ///
  /// In uz, this message translates to:
  /// **'Qabul qilish usuli'**
  String get checkoutFulfillment;

  /// No description provided for @checkoutDelivery.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazib berish'**
  String get checkoutDelivery;

  /// No description provided for @checkoutPickup.
  ///
  /// In uz, this message translates to:
  /// **'Olib ketish'**
  String get checkoutPickup;

  /// No description provided for @checkoutAddress.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish manzili'**
  String get checkoutAddress;

  /// No description provided for @checkoutSelectAddress.
  ///
  /// In uz, this message translates to:
  /// **'Manzilni tanlang'**
  String get checkoutSelectAddress;

  /// No description provided for @checkoutAddAddress.
  ///
  /// In uz, this message translates to:
  /// **'Yangi manzil'**
  String get checkoutAddAddress;

  /// No description provided for @checkoutLocationPromptTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish joylashuvini tanlang'**
  String get checkoutLocationPromptTitle;

  /// No description provided for @checkoutLocationPromptHint.
  ///
  /// In uz, this message translates to:
  /// **'Har bir buyurtma uchun yangi joylashuv qo‘shing yoki saqlangan manzilni qayta tanlang.'**
  String get checkoutLocationPromptHint;

  /// No description provided for @checkoutAddNewLocation.
  ///
  /// In uz, this message translates to:
  /// **'Yangi joylashuv qo‘shish'**
  String get checkoutAddNewLocation;

  /// No description provided for @checkoutSavedLocations.
  ///
  /// In uz, this message translates to:
  /// **'Saqlangan manzillar'**
  String get checkoutSavedLocations;

  /// No description provided for @checkoutChooseOrChangeAddress.
  ///
  /// In uz, this message translates to:
  /// **'Manzilni tanlash yoki o‘zgartirish'**
  String get checkoutChooseOrChangeAddress;

  /// No description provided for @checkoutBranch.
  ///
  /// In uz, this message translates to:
  /// **'Olib ketish filiali'**
  String get checkoutBranch;

  /// No description provided for @checkoutSelectBranch.
  ///
  /// In uz, this message translates to:
  /// **'Filialni tanlang'**
  String get checkoutSelectBranch;

  /// No description provided for @checkoutMixedStorePickup.
  ///
  /// In uz, this message translates to:
  /// **'Savatdagi mahsulotlar turli jismoniy do‘konlardan. Olib ketish mavjud emas; yetkazib berishni tanlang yoki savatni ajrating.'**
  String get checkoutMixedStorePickup;

  /// No description provided for @checkoutEstimateUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Bu manzilga yetkazib berish mavjud emas'**
  String get checkoutEstimateUnavailable;

  /// No description provided for @checkoutDistance.
  ///
  /// In uz, this message translates to:
  /// **'Masofa'**
  String get checkoutDistance;

  /// No description provided for @checkoutPaymentMethod.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov usuli'**
  String get checkoutPaymentMethod;

  /// No description provided for @checkoutPayPayme.
  ///
  /// In uz, this message translates to:
  /// **'Payme'**
  String get checkoutPayPayme;

  /// No description provided for @checkoutPayCashCourier.
  ///
  /// In uz, this message translates to:
  /// **'Kuryerga naqd'**
  String get checkoutPayCashCourier;

  /// No description provided for @checkoutPayCashStore.
  ///
  /// In uz, this message translates to:
  /// **'Do‘konda naqd'**
  String get checkoutPayCashStore;

  /// No description provided for @checkoutNote.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmaga izoh'**
  String get checkoutNote;

  /// No description provided for @checkoutSubmit.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani tasdiqlash'**
  String get checkoutSubmit;

  /// No description provided for @checkoutEmptyCart.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma berish uchun savat bo‘sh'**
  String get checkoutEmptyCart;

  /// No description provided for @addressTitle.
  ///
  /// In uz, this message translates to:
  /// **'Manzil nomi'**
  String get addressTitle;

  /// No description provided for @addressTitleOptional.
  ///
  /// In uz, this message translates to:
  /// **'Manzil nomi (ixtiyoriy)'**
  String get addressTitleOptional;

  /// No description provided for @addressUnnamed.
  ///
  /// In uz, this message translates to:
  /// **'Xaritadagi manzil'**
  String get addressUnnamed;

  /// No description provided for @addressDistrict.
  ///
  /// In uz, this message translates to:
  /// **'Tuman'**
  String get addressDistrict;

  /// No description provided for @addressNeighborhood.
  ///
  /// In uz, this message translates to:
  /// **'Mahalla'**
  String get addressNeighborhood;

  /// No description provided for @addressStreet.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘cha'**
  String get addressStreet;

  /// No description provided for @addressHouse.
  ///
  /// In uz, this message translates to:
  /// **'Uy'**
  String get addressHouse;

  /// No description provided for @addressApartment.
  ///
  /// In uz, this message translates to:
  /// **'Xonadon'**
  String get addressApartment;

  /// No description provided for @addressLandmark.
  ///
  /// In uz, this message translates to:
  /// **'Mo‘ljal'**
  String get addressLandmark;

  /// No description provided for @addressSetDefault.
  ///
  /// In uz, this message translates to:
  /// **'Asosiy manzil qilish'**
  String get addressSetDefault;

  /// No description provided for @addressChooseOnMap.
  ///
  /// In uz, this message translates to:
  /// **'Xaritada nuqtani tanlang'**
  String get addressChooseOnMap;

  /// No description provided for @addressCurrentLocation.
  ///
  /// In uz, this message translates to:
  /// **'Men turgan joylashuvni aniqlash'**
  String get addressCurrentLocation;

  /// No description provided for @mapZoomIn.
  ///
  /// In uz, this message translates to:
  /// **'Xaritani kattalashtirish'**
  String get mapZoomIn;

  /// No description provided for @mapZoomOut.
  ///
  /// In uz, this message translates to:
  /// **'Xaritani kichiklashtirish'**
  String get mapZoomOut;

  /// No description provided for @addressLocationDenied.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuv ruxsati berilmadi. Nuqtani xaritada qo‘lda tanlang.'**
  String get addressLocationDenied;

  /// No description provided for @addressLocationRequired.
  ///
  /// In uz, this message translates to:
  /// **'Xaritada joylashuvni tanlang'**
  String get addressLocationRequired;

  /// No description provided for @addressesEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha manzil qo‘shilmagan'**
  String get addressesEmpty;

  /// No description provided for @addressDefaultLabel.
  ///
  /// In uz, this message translates to:
  /// **'Asosiy'**
  String get addressDefaultLabel;

  /// No description provided for @orderOverdueTitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma kechikyapti'**
  String get orderOverdueTitle;

  /// No description provided for @orderOverdueHint.
  ///
  /// In uz, this message translates to:
  /// **'Kechikish uchun uzr so‘raymiz. Savolingiz bo‘lsa, yordamga yozing.'**
  String get orderOverdueHint;

  /// No description provided for @orderCancelReason.
  ///
  /// In uz, this message translates to:
  /// **'Sabab: {reason}'**
  String orderCancelReason(String reason);

  /// No description provided for @cartDeliveryFeePending.
  ///
  /// In uz, this message translates to:
  /// **'Manzil tanlangach hisoblanadi'**
  String get cartDeliveryFeePending;

  /// No description provided for @storeOpenNow.
  ///
  /// In uz, this message translates to:
  /// **'Ochiq'**
  String get storeOpenNow;

  /// No description provided for @storeOpenUntil.
  ///
  /// In uz, this message translates to:
  /// **'Ochiq · {time} gacha'**
  String storeOpenUntil(String time);

  /// No description provided for @storeClosedNow.
  ///
  /// In uz, this message translates to:
  /// **'Hozir yopiq'**
  String get storeClosedNow;

  /// No description provided for @storeClosedOpensAt.
  ///
  /// In uz, this message translates to:
  /// **'Yopiq · {time} da ochiladi'**
  String storeClosedOpensAt(String time);

  /// No description provided for @storeClosedOpensTomorrow.
  ///
  /// In uz, this message translates to:
  /// **'Yopiq · ertaga {time} da ochiladi'**
  String storeClosedOpensTomorrow(String time);

  /// No description provided for @ordersToday.
  ///
  /// In uz, this message translates to:
  /// **'Faol va bugungi'**
  String get ordersToday;

  /// No description provided for @ordersHistory.
  ///
  /// In uz, this message translates to:
  /// **'Tarix'**
  String get ordersHistory;

  /// No description provided for @ordersTodayEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Faol buyurtmalar yo‘q'**
  String get ordersTodayEmpty;

  /// No description provided for @ordersHistoryEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmalar tarixi bo‘sh'**
  String get ordersHistoryEmpty;

  /// No description provided for @ordersCartWaiting.
  ///
  /// In uz, this message translates to:
  /// **'Savatda {count} ta mahsulot — buyurtma hali berilmagan'**
  String ordersCartWaiting(int count);

  /// No description provided for @ordersMoreProducts.
  ///
  /// In uz, this message translates to:
  /// **'+{count} ta mahsulot'**
  String ordersMoreProducts(int count);

  /// No description provided for @ordersLoadMore.
  ///
  /// In uz, this message translates to:
  /// **'Yana ko‘rsatish'**
  String get ordersLoadMore;

  /// No description provided for @ordersRecommendedTitle.
  ///
  /// In uz, this message translates to:
  /// **'Sizga yoqishi mumkin'**
  String get ordersRecommendedTitle;

  /// No description provided for @orderItems.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlar'**
  String get orderItems;

  /// No description provided for @orderAddress.
  ///
  /// In uz, this message translates to:
  /// **'Manzil'**
  String get orderAddress;

  /// No description provided for @orderPickupBranch.
  ///
  /// In uz, this message translates to:
  /// **'Olib ketish filiali'**
  String get orderPickupBranch;

  /// No description provided for @orderCourier.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer'**
  String get orderCourier;

  /// No description provided for @orderCancel.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani bekor qilish'**
  String get orderCancel;

  /// No description provided for @orderCancelConfirm.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmani bekor qilmoqchimisiz?'**
  String get orderCancelConfirm;

  /// No description provided for @orderCancelCallCourier.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer buyurtmangizni olib yo‘lga chiqdi. Bekor qilish uchun kuryerga qo‘ng‘iroq qiling.'**
  String get orderCancelCallCourier;

  /// No description provided for @orderCancelCallAction.
  ///
  /// In uz, this message translates to:
  /// **'Kuryerga qo‘ng‘iroq qilish'**
  String get orderCancelCallAction;

  /// No description provided for @orderCourierPhoneUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer telefon raqami hozircha mavjud emas.'**
  String get orderCourierPhoneUnavailable;

  /// No description provided for @unsupportedStoreTitle.
  ///
  /// In uz, this message translates to:
  /// **'Noma’lum do‘kon'**
  String get unsupportedStoreTitle;

  /// No description provided for @unsupportedStoreMessage.
  ///
  /// In uz, this message translates to:
  /// **'Bu do‘kon turi ilovada qo‘llab-quvvatlanmaydi.'**
  String get unsupportedStoreMessage;

  /// No description provided for @unsupportedStoreBack.
  ///
  /// In uz, this message translates to:
  /// **'Bosh sahifaga qaytish'**
  String get unsupportedStoreBack;

  /// No description provided for @routeNotFoundTitle.
  ///
  /// In uz, this message translates to:
  /// **'Sahifa topilmadi'**
  String get routeNotFoundTitle;

  /// No description provided for @routeNotFoundMessage.
  ///
  /// In uz, this message translates to:
  /// **'Bu havola eskirgan yoki ilovaning yangi versiyasini talab qiladi.'**
  String get routeNotFoundMessage;

  /// No description provided for @supportCenterTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yordam va murojaatlar'**
  String get supportCenterTitle;

  /// No description provided for @supportFormIntro.
  ///
  /// In uz, this message translates to:
  /// **'Kerakli mahsulotni topmadingizmi, taklifingiz yoki savolingiz bormi? Matn, rasm yoki ovoz orqali yuboring.'**
  String get supportFormIntro;

  /// No description provided for @supportMissingProductTitle.
  ///
  /// In uz, this message translates to:
  /// **'Topilmagan mahsulotni so‘rash'**
  String get supportMissingProductTitle;

  /// No description provided for @supportMissingProductSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Ilovada topilmagan mahsulotni bizga ayting'**
  String get supportMissingProductSubtitle;

  /// No description provided for @supportMissingProductHint.
  ///
  /// In uz, this message translates to:
  /// **'Qaysi mahsulot kerakligini batafsil yozing'**
  String get supportMissingProductHint;

  /// No description provided for @supportSuggestionTitle.
  ///
  /// In uz, this message translates to:
  /// **'Taklif yuborish'**
  String get supportSuggestionTitle;

  /// No description provided for @supportSuggestionHint.
  ///
  /// In uz, this message translates to:
  /// **'Ilovani yaxshilash bo‘yicha taklifingizni yozing'**
  String get supportSuggestionHint;

  /// No description provided for @supportHelpTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yordam so‘rash'**
  String get supportHelpTitle;

  /// No description provided for @supportHelpHint.
  ///
  /// In uz, this message translates to:
  /// **'Muammo yoki savolingizni yozing'**
  String get supportHelpHint;

  /// No description provided for @supportStoreLabel.
  ///
  /// In uz, this message translates to:
  /// **'Do‘kon'**
  String get supportStoreLabel;

  /// No description provided for @supportMessageLabel.
  ///
  /// In uz, this message translates to:
  /// **'Xabar'**
  String get supportMessageLabel;

  /// No description provided for @supportAddImage.
  ///
  /// In uz, this message translates to:
  /// **'Rasm qo‘shish'**
  String get supportAddImage;

  /// No description provided for @supportTakePhoto.
  ///
  /// In uz, this message translates to:
  /// **'Kameradan olish'**
  String get supportTakePhoto;

  /// No description provided for @supportChooseGallery.
  ///
  /// In uz, this message translates to:
  /// **'Galereyadan tanlash'**
  String get supportChooseGallery;

  /// No description provided for @supportRecordVoice.
  ///
  /// In uz, this message translates to:
  /// **'Ovoz yozish'**
  String get supportRecordVoice;

  /// No description provided for @supportStopRecording.
  ///
  /// In uz, this message translates to:
  /// **'To‘xtatish'**
  String get supportStopRecording;

  /// No description provided for @supportRecording.
  ///
  /// In uz, this message translates to:
  /// **'Ovoz yozilmoqda'**
  String get supportRecording;

  /// No description provided for @supportMicrophoneDenied.
  ///
  /// In uz, this message translates to:
  /// **'Mikrofonga ruxsat berilmadi. Matn yoki rasm yuborishingiz mumkin.'**
  String get supportMicrophoneDenied;

  /// No description provided for @supportRecordingFailed.
  ///
  /// In uz, this message translates to:
  /// **'Ovoz yozib bo‘lmadi. Qayta urinib ko‘ring.'**
  String get supportRecordingFailed;

  /// No description provided for @supportMediaReadFailed.
  ///
  /// In uz, this message translates to:
  /// **'Faylni o‘qib bo‘lmadi.'**
  String get supportMediaReadFailed;

  /// No description provided for @supportImageTooLarge.
  ///
  /// In uz, this message translates to:
  /// **'Rasm hajmi 8 MBdan oshmasligi kerak.'**
  String get supportImageTooLarge;

  /// No description provided for @supportVoiceTooLarge.
  ///
  /// In uz, this message translates to:
  /// **'Ovoz hajmi 10 MBdan oshmasligi kerak.'**
  String get supportVoiceTooLarge;

  /// No description provided for @supportAtLeastOne.
  ///
  /// In uz, this message translates to:
  /// **'Matn yoki rasm/ovozdan kamida bittasini yuboring.'**
  String get supportAtLeastOne;

  /// No description provided for @supportSelectStore.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot qaysi do‘kondan kerakligini tanlang.'**
  String get supportSelectStore;

  /// No description provided for @supportSend.
  ///
  /// In uz, this message translates to:
  /// **'Yuborish'**
  String get supportSend;

  /// No description provided for @supportSending.
  ///
  /// In uz, this message translates to:
  /// **'Yuborilmoqda...'**
  String get supportSending;

  /// No description provided for @supportSent.
  ///
  /// In uz, this message translates to:
  /// **'Murojaatingiz yuborildi'**
  String get supportSent;

  /// No description provided for @supportHistory.
  ///
  /// In uz, this message translates to:
  /// **'Murojaatlar tarixi'**
  String get supportHistory;

  /// No description provided for @supportHistoryEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha murojaat yubormagansiz'**
  String get supportHistoryEmpty;

  /// No description provided for @supportStatusOpen.
  ///
  /// In uz, this message translates to:
  /// **'Yangi'**
  String get supportStatusOpen;

  /// No description provided for @supportStatusInProgress.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘rib chiqilmoqda'**
  String get supportStatusInProgress;

  /// No description provided for @supportStatusClosed.
  ///
  /// In uz, this message translates to:
  /// **'Yakunlangan'**
  String get supportStatusClosed;

  /// No description provided for @supportContactMissing.
  ///
  /// In uz, this message translates to:
  /// **'Ism-familiya kiritilmagan'**
  String get supportContactMissing;

  /// No description provided for @supportContactNeededTitle.
  ///
  /// In uz, this message translates to:
  /// **'Kontakt ma’lumoti'**
  String get supportContactNeededTitle;

  /// No description provided for @supportContactNeededSubtitle.
  ///
  /// In uz, this message translates to:
  /// **'Admin siz bilan bog‘lanishi uchun ism va familiyangizni kiriting.'**
  String get supportContactNeededSubtitle;

  /// No description provided for @supportFirstName.
  ///
  /// In uz, this message translates to:
  /// **'Ism'**
  String get supportFirstName;

  /// No description provided for @supportLastName.
  ///
  /// In uz, this message translates to:
  /// **'Familiya'**
  String get supportLastName;

  /// No description provided for @supportRequestProductAction.
  ///
  /// In uz, this message translates to:
  /// **'Shu mahsulotni so‘rash'**
  String get supportRequestProductAction;

  /// No description provided for @supportRemoveAttachment.
  ///
  /// In uz, this message translates to:
  /// **'Biriktirmani o‘chirish'**
  String get supportRemoveAttachment;

  /// No description provided for @supportImageAttached.
  ///
  /// In uz, this message translates to:
  /// **'Rasm biriktirildi'**
  String get supportImageAttached;

  /// No description provided for @supportVoiceAttached.
  ///
  /// In uz, this message translates to:
  /// **'Ovoz biriktirildi'**
  String get supportVoiceAttached;

  /// No description provided for @supportOneAttachment.
  ///
  /// In uz, this message translates to:
  /// **'Ko‘pi bilan 1 ta'**
  String get supportOneAttachment;

  /// No description provided for @supportChooseStoreQuestion.
  ///
  /// In uz, this message translates to:
  /// **'Qaysi do‘kondan?'**
  String get supportChooseStoreQuestion;

  /// No description provided for @supportResponseHint.
  ///
  /// In uz, this message translates to:
  /// **'Operator murojaatingizni ko‘rib chiqadi'**
  String get supportResponseHint;

  /// No description provided for @videoFeedTitle.
  ///
  /// In uz, this message translates to:
  /// **'Video lenta'**
  String get videoFeedTitle;

  /// No description provided for @videoProductView.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotni ko‘rish'**
  String get videoProductView;

  /// No description provided for @videoCommentsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Izohlar'**
  String get videoCommentsTitle;

  /// No description provided for @videoCommentHint.
  ///
  /// In uz, this message translates to:
  /// **'Izoh yozing...'**
  String get videoCommentHint;

  /// No description provided for @videoCommentSend.
  ///
  /// In uz, this message translates to:
  /// **'Yuborish'**
  String get videoCommentSend;

  /// No description provided for @videoCommentsEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hali izoh yo‘q'**
  String get videoCommentsEmpty;

  /// No description provided for @videoLoadError.
  ///
  /// In uz, this message translates to:
  /// **'Videolarni yuklab bo‘lmadi.'**
  String get videoLoadError;

  /// No description provided for @videoLike.
  ///
  /// In uz, this message translates to:
  /// **'Yoqtirish'**
  String get videoLike;

  /// No description provided for @videoUnmute.
  ///
  /// In uz, this message translates to:
  /// **'Ovozni yoqish'**
  String get videoUnmute;

  /// No description provided for @videoMute.
  ///
  /// In uz, this message translates to:
  /// **'Ovozni o‘chirish'**
  String get videoMute;

  /// No description provided for @videoGoToStore.
  ///
  /// In uz, this message translates to:
  /// **'Do‘konga o‘tish'**
  String get videoGoToStore;

  /// No description provided for @videoProductsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Siz uchun mahsulotlar'**
  String get videoProductsTitle;

  /// No description provided for @videoSeeAllProducts.
  ///
  /// In uz, this message translates to:
  /// **'Barchasini ko‘rish'**
  String get videoSeeAllProducts;

  /// No description provided for @videoProductsLoadError.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulotlarni yuklab bo‘lmadi.'**
  String get videoProductsLoadError;

  /// No description provided for @videoYou.
  ///
  /// In uz, this message translates to:
  /// **'Siz'**
  String get videoYou;

  /// No description provided for @orderWaitingElapsed.
  ///
  /// In uz, this message translates to:
  /// **'Kutilmoqda: {elapsed}'**
  String orderWaitingElapsed(Object elapsed);

  /// No description provided for @orderStatusDelivering.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer yo‘lda'**
  String get orderStatusDelivering;

  /// No description provided for @orderStageAwaiting.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma tasdiqlanishi kutilmoqda'**
  String get orderStageAwaiting;

  /// No description provided for @orderStageAwaitingHint.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer buyurtmangizni ko‘rib chiqmoqda'**
  String get orderStageAwaitingHint;

  /// No description provided for @orderStagePreparing.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmangiz tayyorlanmoqda'**
  String get orderStagePreparing;

  /// No description provided for @orderStagePreparingHint.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer do‘konga yo‘l oldi'**
  String get orderStagePreparingHint;

  /// No description provided for @orderStageOnWay.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer siz tomon yo‘lga chiqdi'**
  String get orderStageOnWay;

  /// No description provided for @orderStageOnWayHint.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmangiz manzilingiz tomon kelmoqda'**
  String get orderStageOnWayHint;

  /// No description provided for @orderStageDelivered.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma yetkazildi'**
  String get orderStageDelivered;

  /// No description provided for @orderStageDeliveredHint.
  ///
  /// In uz, this message translates to:
  /// **'Xaridingiz uchun rahmat!'**
  String get orderStageDeliveredHint;

  /// No description provided for @orderDeliveryWindowTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazib beradigan vaqtimiz'**
  String get orderDeliveryWindowTitle;

  /// No description provided for @orderDeliveryWindowPending.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer tasdiqlagach aniqlanadi'**
  String get orderDeliveryWindowPending;

  /// No description provided for @orderDeliveredAt.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazildi · {time}'**
  String orderDeliveredAt(String time);

  /// No description provided for @orderSummaryTitle.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtma tafsilotlari'**
  String get orderSummaryTitle;

  /// No description provided for @orderSummaryProducts.
  ///
  /// In uz, this message translates to:
  /// **'{count} ta mahsulot'**
  String orderSummaryProducts(int count);

  /// No description provided for @orderDeliveryDetails.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish tafsilotlari'**
  String get orderDeliveryDetails;

  /// No description provided for @orderRecipientPhone.
  ///
  /// In uz, this message translates to:
  /// **'Oluvchining raqami'**
  String get orderRecipientPhone;

  /// No description provided for @orderPaymentMethodLabel.
  ///
  /// In uz, this message translates to:
  /// **'To‘lov usuli'**
  String get orderPaymentMethodLabel;

  /// No description provided for @orderPaymentCash.
  ///
  /// In uz, this message translates to:
  /// **'Naqd, kuryerga'**
  String get orderPaymentCash;

  /// No description provided for @orderPaymentPayme.
  ///
  /// In uz, this message translates to:
  /// **'Payme'**
  String get orderPaymentPayme;

  /// No description provided for @orderDeliveryFree.
  ///
  /// In uz, this message translates to:
  /// **'Bepul'**
  String get orderDeliveryFree;

  /// No description provided for @orderBackToOrder.
  ///
  /// In uz, this message translates to:
  /// **'Buyurtmaga qaytish'**
  String get orderBackToOrder;

  /// No description provided for @orderHelp.
  ///
  /// In uz, this message translates to:
  /// **'Yordam'**
  String get orderHelp;

  /// No description provided for @orderOpenMap.
  ///
  /// In uz, this message translates to:
  /// **'Xaritani kattalashtirish'**
  String get orderOpenMap;

  /// No description provided for @orderStatusAwaiting.
  ///
  /// In uz, this message translates to:
  /// **'Tasdiqlanishi kutilmoqda'**
  String get orderStatusAwaiting;

  /// No description provided for @orderStatusPreparing.
  ///
  /// In uz, this message translates to:
  /// **'Tayyorlanmoqda'**
  String get orderStatusPreparing;

  /// No description provided for @orderCourierRole.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer'**
  String get orderCourierRole;

  /// No description provided for @orderVehicleFoot.
  ///
  /// In uz, this message translates to:
  /// **'Piyoda'**
  String get orderVehicleFoot;

  /// No description provided for @orderVehicleBicycle.
  ///
  /// In uz, this message translates to:
  /// **'Velosiped'**
  String get orderVehicleBicycle;

  /// No description provided for @orderVehicleMotorcycle.
  ///
  /// In uz, this message translates to:
  /// **'Mototsikl'**
  String get orderVehicleMotorcycle;

  /// No description provided for @orderVehicleCar.
  ///
  /// In uz, this message translates to:
  /// **'Avtomobil'**
  String get orderVehicleCar;

  /// No description provided for @orderStatusDelivered.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazildi'**
  String get orderStatusDelivered;

  /// No description provided for @orderStatusCancelled.
  ///
  /// In uz, this message translates to:
  /// **'Bekor qilindi'**
  String get orderStatusCancelled;

  /// No description provided for @orderStatusProcessing.
  ///
  /// In uz, this message translates to:
  /// **'Jarayonda'**
  String get orderStatusProcessing;

  /// No description provided for @orderArrivesInMinutes.
  ///
  /// In uz, this message translates to:
  /// **'{minutes} daqiqa ichida'**
  String orderArrivesInMinutes(Object minutes);

  /// No description provided for @orderCallCourier.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘ng‘iroq qilish'**
  String get orderCallCourier;

  /// No description provided for @orderCopyPhone.
  ///
  /// In uz, this message translates to:
  /// **'Raqamni nusxalash'**
  String get orderCopyPhone;

  /// No description provided for @orderPhoneCopied.
  ///
  /// In uz, this message translates to:
  /// **'Telefon raqami nusxalandi'**
  String get orderPhoneCopied;

  /// No description provided for @orderLocationUpdated.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuv {seconds} soniya oldin yangilandi'**
  String orderLocationUpdated(Object seconds);

  /// No description provided for @orderLocationDelayed.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuv yangilanishi kechikmoqda'**
  String get orderLocationDelayed;

  /// No description provided for @orderLocationUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Kuryer joylashuvi vaqtincha mavjud emas'**
  String get orderLocationUnavailable;

  /// No description provided for @orderRouteUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Yo‘l ma’lumoti olinmadi. Kuryerning joriy nuqtasi ko‘rsatilmoqda.'**
  String get orderRouteUnavailable;

  /// No description provided for @orderMapEta.
  ///
  /// In uz, this message translates to:
  /// **'Xarita bo‘yicha: {minutes} daqiqa'**
  String orderMapEta(Object minutes);

  /// No description provided for @orderVehicle.
  ///
  /// In uz, this message translates to:
  /// **'Transport'**
  String get orderVehicle;

  /// No description provided for @notificationsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Bildirishnomalar'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha bildirishnoma yo‘q'**
  String get notificationsEmpty;

  /// No description provided for @notificationsReadAll.
  ///
  /// In uz, this message translates to:
  /// **'Barchasini o‘qish'**
  String get notificationsReadAll;

  /// No description provided for @notificationOpen.
  ///
  /// In uz, this message translates to:
  /// **'Ochish'**
  String get notificationOpen;

  /// No description provided for @productReviewsTitle.
  ///
  /// In uz, this message translates to:
  /// **'Baho va izohlar'**
  String get productReviewsTitle;

  /// No description provided for @productReviewsEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Hozircha izohlar yo‘q'**
  String get productReviewsEmpty;

  /// No description provided for @productReviewWrite.
  ///
  /// In uz, this message translates to:
  /// **'Baho va izoh yozish'**
  String get productReviewWrite;

  /// No description provided for @productReviewPurchasedOnly.
  ///
  /// In uz, this message translates to:
  /// **'Bu mahsulot yetkazilgandan keyin izoh yozishingiz mumkin'**
  String get productReviewPurchasedOnly;

  /// No description provided for @productReviewAlreadyWritten.
  ///
  /// In uz, this message translates to:
  /// **'Siz bu mahsulotga allaqachon izoh yozgansiz'**
  String get productReviewAlreadyWritten;

  /// No description provided for @productReviewCommentHint.
  ///
  /// In uz, this message translates to:
  /// **'Mahsulot haqidagi fikringiz'**
  String get productReviewCommentHint;

  /// No description provided for @productReviewSubmit.
  ///
  /// In uz, this message translates to:
  /// **'Yuborish'**
  String get productReviewSubmit;

  /// No description provided for @productPhotoZoom.
  ///
  /// In uz, this message translates to:
  /// **'Rasmni kattalashtirish'**
  String get productPhotoZoom;

  /// No description provided for @productReviewStarLabel.
  ///
  /// In uz, this message translates to:
  /// **'{count} yulduz'**
  String productReviewStarLabel(int count);

  /// No description provided for @productReviewSuccess.
  ///
  /// In uz, this message translates to:
  /// **'Baho va izohingiz yuborildi'**
  String get productReviewSuccess;

  /// No description provided for @orderDeliveryWithinOneDay.
  ///
  /// In uz, this message translates to:
  /// **'1 kun ichida yetkaziladi'**
  String get orderDeliveryWithinOneDay;

  /// No description provided for @orderDeliveryWithinTwoDays.
  ///
  /// In uz, this message translates to:
  /// **'2 kun ichida yetkaziladi'**
  String get orderDeliveryWithinTwoDays;

  /// No description provided for @ugcPolicyTitle.
  ///
  /// In uz, this message translates to:
  /// **'Hamjamiyat qoidalari'**
  String get ugcPolicyTitle;

  /// No description provided for @ugcPolicySummary.
  ///
  /// In uz, this message translates to:
  /// **'Izoh yozishdan oldin foydalanish shartlari va hamjamiyat qoidalariga rozilik bildiring. Haqorat, spam va nomaqbul kontent taqiqlanadi.'**
  String get ugcPolicySummary;

  /// No description provided for @ugcPolicyConsent.
  ///
  /// In uz, this message translates to:
  /// **'Foydalanish shartlari va hamjamiyat qoidalarini o‘qidim va qabul qilaman'**
  String get ugcPolicyConsent;

  /// No description provided for @ugcAccept.
  ///
  /// In uz, this message translates to:
  /// **'Qabul qilish'**
  String get ugcAccept;

  /// No description provided for @ugcTerms.
  ///
  /// In uz, this message translates to:
  /// **'Foydalanish shartlari'**
  String get ugcTerms;

  /// No description provided for @ugcCommunityGuidelines.
  ///
  /// In uz, this message translates to:
  /// **'Hamjamiyat qoidalari'**
  String get ugcCommunityGuidelines;

  /// No description provided for @ugcContentActions.
  ///
  /// In uz, this message translates to:
  /// **'Kontent amallari'**
  String get ugcContentActions;

  /// No description provided for @ugcReport.
  ///
  /// In uz, this message translates to:
  /// **'Shikoyat qilish'**
  String get ugcReport;

  /// No description provided for @ugcReportTitle.
  ///
  /// In uz, this message translates to:
  /// **'Shikoyat sababini tanlang'**
  String get ugcReportTitle;

  /// No description provided for @ugcReportSubmit.
  ///
  /// In uz, this message translates to:
  /// **'Shikoyatni yuborish'**
  String get ugcReportSubmit;

  /// No description provided for @ugcReportSent.
  ///
  /// In uz, this message translates to:
  /// **'Shikoyatingiz yuborildi'**
  String get ugcReportSent;

  /// No description provided for @ugcReportDetails.
  ///
  /// In uz, this message translates to:
  /// **'Qo‘shimcha ma’lumot (ixtiyoriy)'**
  String get ugcReportDetails;

  /// No description provided for @ugcReasonSpam.
  ///
  /// In uz, this message translates to:
  /// **'Spam'**
  String get ugcReasonSpam;

  /// No description provided for @ugcReasonAbuse.
  ///
  /// In uz, this message translates to:
  /// **'Haqorat yoki ta’qib'**
  String get ugcReasonAbuse;

  /// No description provided for @ugcReasonInappropriate.
  ///
  /// In uz, this message translates to:
  /// **'Nomaqbul kontent'**
  String get ugcReasonInappropriate;

  /// No description provided for @ugcReasonOther.
  ///
  /// In uz, this message translates to:
  /// **'Boshqa sabab'**
  String get ugcReasonOther;

  /// No description provided for @ugcBlockUser.
  ///
  /// In uz, this message translates to:
  /// **'Foydalanuvchini bloklash'**
  String get ugcBlockUser;

  /// No description provided for @ugcBlock.
  ///
  /// In uz, this message translates to:
  /// **'Bloklash'**
  String get ugcBlock;

  /// No description provided for @ugcUnblock.
  ///
  /// In uz, this message translates to:
  /// **'Blokdan chiqarish'**
  String get ugcUnblock;

  /// No description provided for @ugcUserBlocked.
  ///
  /// In uz, this message translates to:
  /// **'Foydalanuvchi bloklandi. Uning izohlari sizga ko‘rinmaydi.'**
  String get ugcUserBlocked;

  /// No description provided for @ugcBlockedUsers.
  ///
  /// In uz, this message translates to:
  /// **'Bloklangan foydalanuvchilar'**
  String get ugcBlockedUsers;

  /// No description provided for @ugcBlockedUsersEmpty.
  ///
  /// In uz, this message translates to:
  /// **'Bloklangan foydalanuvchilar yo‘q'**
  String get ugcBlockedUsersEmpty;

  /// No description provided for @ugcBlockConfirmation.
  ///
  /// In uz, this message translates to:
  /// **'{name} foydalanuvchisini bloklaysizmi? Uning ommaviy izoh va sharhlari sizga ko‘rinmaydi.'**
  String ugcBlockConfirmation(String name);

  /// No description provided for @checkoutDeliveryMapTitle.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish xaritasi'**
  String get checkoutDeliveryMapTitle;

  /// No description provided for @checkoutMapStore.
  ///
  /// In uz, this message translates to:
  /// **'Do‘kon'**
  String get checkoutMapStore;

  /// No description provided for @checkoutMapAddress.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish manzili'**
  String get checkoutMapAddress;

  /// No description provided for @checkoutMapYou.
  ///
  /// In uz, this message translates to:
  /// **'Siz turgan joy'**
  String get checkoutMapYou;

  /// No description provided for @checkoutMapFit.
  ///
  /// In uz, this message translates to:
  /// **'Hammasini ko‘rsatish'**
  String get checkoutMapFit;

  /// No description provided for @checkoutMapExpand.
  ///
  /// In uz, this message translates to:
  /// **'Kengaytirish'**
  String get checkoutMapExpand;

  /// No description provided for @checkoutMapLocating.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuv aniqlanmoqda'**
  String get checkoutMapLocating;

  /// No description provided for @checkoutMapGpsUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Telefon joylashuvini aniqlab bo‘lmadi. Manzilni qo‘lda tanlashingiz mumkin.'**
  String get checkoutMapGpsUnavailable;

  /// No description provided for @checkoutGpsDenied.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuv ruxsati berilmadi. Yetkazish manzilini qo‘lda tanlashingiz mumkin.'**
  String get checkoutGpsDenied;

  /// No description provided for @checkoutGpsDeniedForever.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuv ruxsatini telefon sozlamalaridan yoqing yoki manzilni qo‘lda tanlang.'**
  String get checkoutGpsDeniedForever;

  /// No description provided for @checkoutGpsDisabled.
  ///
  /// In uz, this message translates to:
  /// **'GPS o‘chiq. Uni yoqing yoki manzilni qo‘lda tanlang.'**
  String get checkoutGpsDisabled;

  /// No description provided for @checkoutGpsTimeout.
  ///
  /// In uz, this message translates to:
  /// **'GPS javobi kechikdi. Qayta urinib ko‘ring yoki manzilni qo‘lda tanlang.'**
  String get checkoutGpsTimeout;

  /// No description provided for @checkoutGpsStale.
  ///
  /// In uz, this message translates to:
  /// **'GPS nuqtasi eskirgan. Joylashuvni qayta aniqlang yoki manzilni qo‘lda tanlang.'**
  String get checkoutGpsStale;

  /// No description provided for @checkoutGpsApproximate.
  ///
  /// In uz, this message translates to:
  /// **'Joylashuv taxminiy. Telefoningizda aniq joylashuvni yoqing yoki GPS’ni qayta tekshiring.'**
  String get checkoutGpsApproximate;

  /// No description provided for @checkoutGpsSettings.
  ///
  /// In uz, this message translates to:
  /// **'Sozlamalarni ochish'**
  String get checkoutGpsSettings;

  /// No description provided for @checkoutMapTilesUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Xarita rasmlari yuklanmadi. Manzil belgilari ishlaydi.'**
  String get checkoutMapTilesUnavailable;

  /// No description provided for @checkoutMapCoverageUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Filialni xaritada ko‘rsatib bo‘lmadi. Saqlangan manzilni tanlashingiz mumkin.'**
  String get checkoutMapCoverageUnavailable;

  /// No description provided for @checkoutCoverageRadius.
  ///
  /// In uz, this message translates to:
  /// **'Yetkazish radiusi: {radius} km'**
  String checkoutCoverageRadius(String radius);

  /// No description provided for @checkoutOutsideRadius.
  ///
  /// In uz, this message translates to:
  /// **'Manzil yetkazib berish hududidan tashqarida (radius {radius} km). Boshqa manzilni tanlang.'**
  String checkoutOutsideRadius(String radius);

  /// No description provided for @checkoutPickupUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Bu do‘konda olib ketish mavjud emas. Yetkazib berishni tanlang.'**
  String get checkoutPickupUnavailable;

  /// No description provided for @checkoutTariffUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Bu manzil uchun yetkazish narxi hozircha aniqlanmadi.'**
  String get checkoutTariffUnavailable;

  /// No description provided for @checkoutMapPreviewHint.
  ///
  /// In uz, this message translates to:
  /// **'Bu filial hududi ko‘rinishi. Buyurtma uchun yetkazish manzilini tanlang.'**
  String get checkoutMapPreviewHint;

  /// No description provided for @cartUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Bu mahsulot hozir buyurtma uchun mavjud emas. Uni savatdan olib tashlang.'**
  String get cartUnavailable;

  /// No description provided for @cartVariantUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Tanlangan variant mavjud emas. Mahsulotni qayta tanlang.'**
  String get cartVariantUnavailable;

  /// No description provided for @cartAddonsUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Tanlangan qo‘shimchalar mavjud emas. Mahsulotni qayta tanlang.'**
  String get cartAddonsUnavailable;

  /// No description provided for @orderCancellationUnavailable.
  ///
  /// In uz, this message translates to:
  /// **'Bu buyurtmani endi bekor qilib bo‘lmaydi. Buyurtma holatini yangilang.'**
  String get orderCancellationUnavailable;

  /// No description provided for @errorValidation.
  ///
  /// In uz, this message translates to:
  /// **'Ma’lumotlarni tekshirib, qayta urinib ko‘ring.'**
  String get errorValidation;

  /// No description provided for @checkoutResumePending.
  ///
  /// In uz, this message translates to:
  /// **'Oldingi buyurtma natijasini tekshirish kerak. Davom eting.'**
  String get checkoutResumePending;

  /// No description provided for @catalogSwipeProducts.
  ///
  /// In uz, this message translates to:
  /// **'Yonga suring'**
  String get catalogSwipeProducts;

  /// No description provided for @storeSwitchTitle.
  ///
  /// In uz, this message translates to:
  /// **'Do‘konni almashtirish'**
  String get storeSwitchTitle;

  /// No description provided for @storeSwitchKeepsCart.
  ///
  /// In uz, this message translates to:
  /// **'Har bir do‘kondagi savatingiz va tanlovlaringiz saqlanadi.'**
  String get storeSwitchKeepsCart;

  /// No description provided for @addressPinnedOnMap.
  ///
  /// In uz, this message translates to:
  /// **'Xaritada belgilangan joy'**
  String get addressPinnedOnMap;

  /// No description provided for @addressDistanceFromStore.
  ///
  /// In uz, this message translates to:
  /// **'do‘kondan {distance}'**
  String addressDistanceFromStore(String distance);

  /// O'lchamli taom kartasi: eng arzon o'lcham narxi
  ///
  /// In uz, this message translates to:
  /// **'{price}dan'**
  String dishPriceFrom(String price);

  /// No description provided for @dishSizeCount.
  ///
  /// In uz, this message translates to:
  /// **'{count, plural, other {{count} o‘lcham}}'**
  String dishSizeCount(int count);

  /// No description provided for @dishSizeTitle.
  ///
  /// In uz, this message translates to:
  /// **'O‘lcham'**
  String get dishSizeTitle;

  /// No description provided for @dishServingGrams.
  ///
  /// In uz, this message translates to:
  /// **'≈ {grams} g'**
  String dishServingGrams(int grams);

  /// No description provided for @distanceKm.
  ///
  /// In uz, this message translates to:
  /// **'{value} km'**
  String distanceKm(String value);

  /// No description provided for @distanceMeters.
  ///
  /// In uz, this message translates to:
  /// **'{value} m'**
  String distanceMeters(int value);

  /// No description provided for @orderStageStorePreparingHint.
  ///
  /// In uz, this message translates to:
  /// **'Do‘kon buyurtmangizni yig‘moqda'**
  String get orderStageStorePreparingHint;

  /// Ilova ochilganda chiqadigan reklama kartasidagi tugma
  ///
  /// In uz, this message translates to:
  /// **'Xaridlarga'**
  String get launchStoryCta;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ru', 'uz'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'uz':
      {
        switch (locale.scriptCode) {
          case 'Cyrl':
            return AppLocalizationsUzCyrl();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ru':
      return AppLocalizationsRu();
    case 'uz':
      return AppLocalizationsUz();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
