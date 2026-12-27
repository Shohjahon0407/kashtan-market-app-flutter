package uz.beshkashtan.customer

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/** `MainActivity` ga uzatiladigan qaytish havolasi (to‘liq URL satri). */
const val EXTRA_TELEGRAM_LOGIN_REDIRECT = "uz.beshkashtan.customer.TELEGRAM_LOGIN_REDIRECT"

/**
 * «Telegram orqali kirish» (OpenID Connect) qaytish havolasi — App Link:
 * `https://app<id>-login.tg.dev/tglogin?code=...` (BotFather → Native Login;
 * har imzo kalitiga alohida domen — ro‘yxati manifestda).
 *
 * Havola `MainActivity` ga to‘g‘ridan-to‘g‘ri ochilmaydi: u `singleTop` va
 * `taskAffinity=""`, Telegram vazifasi ichida IKKINCHI Flutter nusxasi ochilib
 * qolardi. Bu ko‘rinmas oyna havolani olib, mavjud ilova oynasini oldinga
 * chiqaradi (jarayon o‘lgan bo‘lsa — qayta ochadi) va darhol yopiladi.
 */
class TelegramLoginRedirectActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val main = Intent(this, MainActivity::class.java).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP,
        )
        val uri = intent?.data
        // Hostni manifest filtri cheklaydi; aniq (explicit) intent bilan kelgan
        // begona yo‘l esa Dart’ga yetmaydi. Dart tomoni ham havolani server
        // bergan `redirect_uri` bilan solishtiradi.
        if (uri != null && uri.scheme == "https" && uri.path == "/tglogin") {
            main.putExtra(EXTRA_TELEGRAM_LOGIN_REDIRECT, uri.toString())
        }
        startActivity(main)
        finish()
    }
}
