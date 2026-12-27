package uz.beshkashtan.customer

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/** `MainActivity` ga uzatiladigan ulashilgan mahsulot id’si (uuid satri). */
const val EXTRA_SHARED_PRODUCT_ID = "uz.beshkashtan.customer.SHARED_PRODUCT_ID"

private val SHARED_PRODUCT_PATH =
    Regex("^/p/([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})/?$")

/** `https://api.beshkashtan.uz/p/<uuid>` yo‘lidan mahsulot id’sini ajratadi. */
fun sharedProductIdFromPath(path: String?): String? =
    path?.let { SHARED_PRODUCT_PATH.find(it)?.groupValues?.get(1)?.lowercase() }

/**
 * Ulashilgan mahsulot havolasi — App Link: `https://api.beshkashtan.uz/p/<uuid>`
 * (assetlinks.json’ni backend joylaydi: `apps/common/product_share.py`).
 *
 * `TelegramLoginRedirectActivity` bilan bir xil sabab: `MainActivity`
 * `singleTop` + `taskAffinity=""`, havola unga to‘g‘ridan-to‘g‘ri ochilsa
 * chaqirgan ilova (Telegram, brauzer) vazifasi ichida IKKINCHI Flutter nusxasi
 * paydo bo‘lardi. Bu ko‘rinmas oyna id’ni olib, mavjud ilova oynasini oldinga
 * chiqaradi (jarayon o‘lgan bo‘lsa — qayta ochadi) va darhol yopiladi.
 */
class ProductLinkActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val main = Intent(this, MainActivity::class.java).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP,
        )
        val uri = intent?.data
        // Faqat aniq uuid shaklidagi yo‘l uzatiladi; boshqa har qanday havola
        // ilovani shunchaki ochadi.
        val productId = if (uri?.scheme == "https") sharedProductIdFromPath(uri.path) else null
        if (productId != null) main.putExtra(EXTRA_SHARED_PRODUCT_ID, productId)
        startActivity(main)
        finish()
    }
}
