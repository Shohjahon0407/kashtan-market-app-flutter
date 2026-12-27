package uz.beshkashtan.customer

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Base64
import android.util.Log
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import com.google.android.gms.auth.api.phone.SmsRetriever
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Status
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

private const val CHANNEL = "uz.beshkashtan.customer/sms_autofill"
private const val EVENTS = "uz.beshkashtan.customer/sms_autofill_events"
private const val TELEGRAM_LOGIN_EVENTS = "uz.beshkashtan.customer/telegram_login_events"
private const val TELEGRAM_LOGIN = "uz.beshkashtan.customer/telegram_login"
private const val PRODUCT_LINK_EVENTS = "uz.beshkashtan.customer/product_link_events"
private const val PRODUCT_LINK = "uz.beshkashtan.customer/product_link"
private const val PRODUCT_LINK_PREFS = "product_link"
private const val INSTALL_REFERRER_CHECKED = "install_referrer_checked"

/**
 * Boshqa plaginlar bilan to'qnashmasligi kerak (image_picker, geolocator...).
 * Yangi plagin qo'shilganda qiymatni tekshiring.
 */
private const val CONSENT_REQUEST = 0x5347

/**
 * SMS OTP autofill: SMS Retriever (0 tap, SMS'da app hash bo'lsa) va
 * SMS User Consent (1 tap, hash shart emas).
 *
 * Receiver MANIFESTDA emas, dinamik ro'yxatdan o'tadi: manifest receiver'i
 * jarayonni broadcast bilan uyg'otardi (Dart isolate hali yo'q) va backup
 * qoidalariga tegishga majbur qilardi. Dinamik ro'yxat esa aynan "OTP ekrani
 * ochiq" muddatiga bog'lanadi.
 *
 * Hech qanday SMS ruxsati talab qilinmaydi — xabarni Google Play Services
 * yetkazadi.
 */
class MainActivity : FlutterActivity() {

    private var events: EventChannel.EventSink? = null
    private val pending = mutableListOf<Map<String, String?>>()
    private var receiver: BroadcastReceiver? = null
    private var consentInFlight = false

    // «Telegram orqali kirish»: TelegramLoginRedirectActivity uzatgan havolalar.
    private var telegramLoginEvents: EventChannel.EventSink? = null
    private val pendingTelegramRedirects = mutableListOf<String>()

    // Ulashilgan mahsulot: ProductLinkActivity uzatgan mahsulot id’lari.
    private var productLinkEvents: EventChannel.EventSink? = null
    private val pendingProductLinks = mutableListOf<String>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Cold start: jarayon Telegram’da turganda o‘ldirilgan bo‘lishi mumkin.
        takeTelegramRedirect(intent)
        // Tizim o‘ldirgan ilova qayta tiklansa yoki oxirgi ilovalar ro‘yxatidan
        // ochilsa ESKI havola yana keladi — u allaqachon ko‘rsatilgan.
        val flags = intent?.flags ?: 0
        val fromHistory = (flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (savedInstanceState == null && !fromHistory) takeSharedProduct(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        takeTelegramRedirect(intent)
        takeSharedProduct(intent)
    }

    private fun takeSharedProduct(intent: Intent?) {
        val productId = intent?.getStringExtra(EXTRA_SHARED_PRODUCT_ID) ?: return
        // Oyna qayta yaratilganda o‘sha mahsulot ikkinchi marta ochilmasin.
        intent.removeExtra(EXTRA_SHARED_PRODUCT_ID)
        val sink = productLinkEvents
        if (sink == null) pendingProductLinks.add(productId) else sink.success(productId)
    }

    /**
     * Play Install Referrer satri (`share_product=<uuid>`), faqat BIR MARTA:
     * ilova ulashilgan havoladan o‘rnatilgan bo‘lsa, birinchi ochilishda shu
     * mahsulot ko‘rsatiladi. Play javob bergach (har qanday natija) qayta
     * so‘ralmaydi; xizmat vaqtincha yo‘q bo‘lsa keyingi ochilishda urinadi.
     */
    private fun takeInstallReferrer(result: MethodChannel.Result) {
        val prefs = getSharedPreferences(PRODUCT_LINK_PREFS, Context.MODE_PRIVATE)
        if (prefs.getBoolean(INSTALL_REFERRER_CHECKED, false)) {
            result.success(null)
            return
        }
        val client = runCatching { InstallReferrerClient.newBuilder(this).build() }.getOrNull()
        if (client == null) {
            result.success(null)
            return
        }
        var answered = false
        fun answer(value: String?, done: Boolean) {
            if (answered) return
            answered = true
            if (done) prefs.edit().putBoolean(INSTALL_REFERRER_CHECKED, true).apply()
            runCatching { client.endConnection() }
            result.success(value)
        }
        runCatching {
            client.startConnection(
                object : InstallReferrerStateListener {
                    override fun onInstallReferrerSetupFinished(responseCode: Int) {
                        when (responseCode) {
                            InstallReferrerClient.InstallReferrerResponse.OK -> answer(
                                runCatching { client.installReferrer.installReferrer }.getOrNull(),
                                done = true,
                            )
                            InstallReferrerClient.InstallReferrerResponse.SERVICE_UNAVAILABLE,
                            InstallReferrerClient.InstallReferrerResponse.SERVICE_DISCONNECTED,
                            -> answer(null, done = false)
                            // Play yo‘q/eski yoki ilova Play’dan o‘rnatilmagan.
                            else -> answer(null, done = true)
                        }
                    }

                    override fun onInstallReferrerServiceDisconnected() {
                        runOnUiThread { answer(null, done = false) }
                    }
                },
            )
        }.onFailure { answer(null, done = false) }
    }

    /**
     * Imzo sertifikatlarining SHA-256 lari (katta hex). Kalit almashtirilgan
     * (Play key rotation) ilovada tartib: asl kalit birinchi, joriysi oxirida.
     */
    private fun signingCertSha256s(): List<String> {
        val certs: List<ByteArray> =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager
                    .getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                    .signingInfo ?: return emptyList()
                val signers = if (info.hasMultipleSigners()) {
                    info.apkContentsSigners
                } else {
                    info.signingCertificateHistory
                }
                signers.map { it.toByteArray() }
            } else {
                @Suppress("DEPRECATION")
                packageManager
                    .getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
                    .signatures
                    ?.map { it.toByteArray() }
                    ?: emptyList()
            }
        return certs.map { cert ->
            MessageDigest.getInstance("SHA-256").digest(cert)
                .joinToString("") { "%02X".format(it) }
        }
    }

    private fun takeTelegramRedirect(intent: Intent?) {
        val uri = intent?.getStringExtra(EXTRA_TELEGRAM_LOGIN_REDIRECT) ?: return
        // Oyna qayta yaratilganda o‘sha havola ikkinchi marta yuborilmasin.
        intent.removeExtra(EXTRA_TELEGRAM_LOGIN_REDIRECT)
        val sink = telegramLoginEvents
        if (sink == null) pendingTelegramRedirects.add(uri) else sink.success(uri)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "uz.beshkashtan.customer/promotion")
            .setMethodCallHandler { call, result ->
                if (call.method != "device") result.notImplemented()
                else result.success(android.provider.Settings.Secure.getString(
                    contentResolver, android.provider.Settings.Secure.ANDROID_ID
                )?.let { "android:$it" })
            }

        MethodChannel(messenger, "uz.beshkashtan.customer/app_update")
            .setMethodCallHandler { call, result ->
                if (call.method != "openGooglePlay") {
                    result.notImplemented()
                } else {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW,
                            Uri.parse("market://details?id=uz.beshkashtan.customer"))
                            .setPackage("com.android.vending"))
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    } catch (_: SecurityException) {
                        result.success(false)
                    }
                }
            }

        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    startSession(call.argument<String>("mode") ?: "consent")
                    result.success(true)
                }
                "stop" -> {
                    stopSession()
                    result.success(null)
                }
                "debugAppHash" -> result.success(debugAppHash())
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, EVENTS).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    events = sink
                    // Dart obuna bo'lgunicha kelgan xabar yo'qolmasin
                    // (sekin engine start yoki hot restart).
                    pending.forEach { sink?.success(it) }
                    pending.clear()
                }

                override fun onCancel(arguments: Any?) {
                    events = null
                }
            },
        )

        // Telegram har imzo kaliti uchun alohida qaytish domeni beradi: server
        // ilovaning imzosi bo‘yicha mosini tanlaydi.
        MethodChannel(messenger, TELEGRAM_LOGIN).setMethodCallHandler { call, result ->
            if (call.method == "signingCerts") {
                result.success(runCatching { signingCertSha256s() }.getOrDefault(emptyList()))
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(messenger, PRODUCT_LINK).setMethodCallHandler { call, result ->
            if (call.method == "takeInstallReferrer") {
                takeInstallReferrer(result)
            } else {
                result.notImplemented()
            }
        }

        EventChannel(messenger, PRODUCT_LINK_EVENTS).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    productLinkEvents = sink
                    // Dart obuna bo‘lgunicha kelgan havola (cold start) yo‘qolmasin.
                    pendingProductLinks.forEach { sink?.success(it) }
                    pendingProductLinks.clear()
                }

                override fun onCancel(arguments: Any?) {
                    productLinkEvents = null
                }
            },
        )

        EventChannel(messenger, TELEGRAM_LOGIN_EVENTS).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    telegramLoginEvents = sink
                    // Dart obuna bo‘lgunicha kelgan havola (cold start) yo‘qolmasin.
                    pendingTelegramRedirects.forEach { sink?.success(it) }
                    pendingTelegramRedirects.clear()
                }

                override fun onCancel(arguments: Any?) {
                    telegramLoginEvents = null
                }
            },
        )
    }

    private fun startSession(mode: String) {
        // Idempotent: ilova fondan qaytganda qayta yoqilmaydi, aks holda
        // uchayotgan consent natijasi yo'qolardi.
        if (receiver != null) return

        val broadcastReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != SmsRetriever.SMS_RETRIEVED_ACTION) return
                val extras = intent.extras ?: return
                val status = smsStatus(extras) ?: return
                when (status.statusCode) {
                    CommonStatusCodes.SUCCESS -> {
                        // (a) SMS Retriever: matn darhol keladi — 0 tap.
                        val message = extras.getString(SmsRetriever.EXTRA_SMS_MESSAGE)
                        if (message != null) {
                            stopSession()
                            emit("message", message)
                            return
                        }
                        // (b) SMS User Consent: tizim oynasi uchun Intent.
                        val consent = consentIntent(extras) ?: return
                        if (consentInFlight) return
                        consentInFlight = true
                        runCatching {
                            startActivityForResult(consent, CONSENT_REQUEST)
                        }.onFailure {
                            consentInFlight = false
                            emit("error", "consent_intent_failed")
                        }
                    }

                    CommonStatusCodes.TIMEOUT -> {
                        // GMS listener'i 5 daqiqadan keyin o'zi to'xtaydi.
                        stopSession()
                        emit("timeout", null)
                    }
                }
            }
        }

        val filter = IntentFilter(SmsRetriever.SMS_RETRIEVED_ACTION)
        // Broadcast BOSHQA ilovadan (Play Services) keladi, shuning uchun
        // RECEIVER_EXPORTED shart. NOT_EXPORTED quriladi-yu hech qachon
        // xabar olmaydi — jim nosozlik. Xavfsizlikni SEND_PERMISSION beradi:
        // bu intent'ni faqat Play Services yubora oladi.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(
                broadcastReceiver,
                filter,
                SmsRetriever.SEND_PERMISSION,
                null,
                Context.RECEIVER_EXPORTED,
            )
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(broadcastReceiver, filter, SmsRetriever.SEND_PERMISSION, null)
        }
        receiver = broadcastReceiver

        val client = SmsRetriever.getClient(this)
        if (mode == "retriever" || mode == "both") {
            client.startSmsRetriever()
        }
        if (mode == "consent" || mode == "both") {
            client.startSmsUserConsent(null)
        }
    }

    private fun stopSession() {
        receiver?.let { runCatching { unregisterReceiver(it) } }
        receiver = null
    }

    private fun smsStatus(extras: Bundle): Status? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            extras.getParcelable(SmsRetriever.EXTRA_STATUS, Status::class.java)
        } else {
            @Suppress("DEPRECATION")
            extras.getParcelable(SmsRetriever.EXTRA_STATUS)
        }

    private fun consentIntent(extras: Bundle): Intent? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT)
        }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == CONSENT_REQUEST) {
            consentInFlight = false
            stopSession()
            if (resultCode == Activity.RESULT_OK) {
                val message = data?.getStringExtra(SmsRetriever.EXTRA_SMS_MESSAGE)
                if (message != null) emit("message", message)
                else emit("error", "empty_consent_result")
            } else {
                emit("denied", null)
            }
            return
        }
        // MAJBURIY: image_picker (rasm/ovoz), geolocator ruxsat oynasi va
        // url_launcher natijalari SHU YERDAN o'tadi — super chaqirilmasa
        // ular jimgina ishlamay qo'yadi.
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        stopSession()
        super.onDestroy()
    }

    private fun emit(type: String, value: String?) {
        val payload = mapOf("type" to type, "message" to value)
        val sink = events
        if (sink == null) pending.add(payload) else sink.success(payload)
    }

    /**
     * Faqat debug build: ishlayotgan ilovaning 11 belgilik app hash'i.
     *
     * Release'da `null` qaytaradi — hash imzo kalitiga bog'liq va uni
     * production uchun Play Console'dagi sertifikatdan (tool/app_hash.py)
     * olish kerak. `BuildConfig.DEBUG` bu loyihada mavjud emas (AGP 8+ da
     * buildConfig o'chirilgan), shuning uchun FLAG_DEBUGGABLE ishlatiladi.
     */
    private fun debugAppHash(): String? {
        val debuggable = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (!debuggable || Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return null
        return runCatching {
            val info = packageManager.getPackageInfo(
                packageName,
                PackageManager.GET_SIGNING_CERTIFICATES,
            )
            val signature = info.signingInfo!!.apkContentsSigners[0].toCharsString()
            val digest = MessageDigest.getInstance("SHA-256")
                .digest("$packageName $signature".toByteArray(Charsets.UTF_8))
            // DIQQAT: birinchi 9 BAYT (9 ta belgi emas), standart base64
            // alifbosi (URL-safe emas) — keyin 11 ta belgi.
            Base64.encodeToString(
                digest.copyOf(9),
                Base64.NO_PADDING or Base64.NO_WRAP,
            ).substring(0, 11).also { Log.d("SmsAutofill", "app hash = $it") }
        }.getOrNull()
    }
}
