package com.rewayahacademy.rewayah_academy

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.net.URISyntaxException
import java.util.TimeZone

/// Ce que le navigateur faisait pour l'application web, et que l'application
/// installee demande au telephone : ouvrir un lien (WhatsApp compris), garder
/// l'ecran allume pendant un cours, partager une image, dire le fuseau horaire.
/// Le pendant en Dart : `lib/core/telephone/telephone_android.dart`.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL)
            .setMethodCallHandler { appel, reponse ->
                when (appel.method) {
                    "ouvrir" -> reponse.success(ouvrir(appel.arguments as? String))
                    "garderAllume" -> {
                        garderAllume(appel.arguments as? Boolean ?: false)
                        reponse.success(null)
                    }
                    "fuseau" -> reponse.success(TimeZone.getDefault().id)
                    "partager" -> reponse.success(
                        partager(
                            appel.argument<ByteArray>("png"),
                            appel.argument<String>("nom"),
                            appel.argument<String>("texte"),
                        ),
                    )
                    else -> reponse.notImplemented()
                }
            }
    }

    private fun ouvrir(adresse: String?): Boolean {
        if (adresse == null) return false
        return if (adresse.startsWith("intent:")) {
            ouvrirWhatsapp(adresse)
        } else {
            ouvrirPage(Uri.parse(adresse))
        }
    }

    /// L'adresse `intent:` que Chrome comprend deja sur l'application web : la
    /// meme, lue ici. WhatsApp seulement, jamais une autre application.
    private fun ouvrirWhatsapp(adresse: String): Boolean {
        val lu = try {
            Intent.parseUri(adresse, Intent.URI_INTENT_SCHEME)
        } catch (_: URISyntaxException) {
            return false
        }
        if (lu.scheme != "whatsapp") return false
        // Une intention neuve : ni composant, ni drapeau, ni donnee cachee.
        val whatsapp = Intent(Intent.ACTION_VIEW, lu.data)
            .addCategory(Intent.CATEGORY_BROWSABLE)
            .setPackage(lu.`package`)
        if (lancer(whatsapp)) return true
        val repli = lu.getStringExtra("browser_fallback_url") ?: return false
        return ouvrirPage(Uri.parse(repli))
    }

    private fun ouvrirPage(page: Uri): Boolean {
        if (page.scheme?.lowercase() !in SCHEMAS) return false
        val intention = Intent(Intent.ACTION_VIEW, page)
            .addCategory(Intent.CATEGORY_BROWSABLE)
        // Un lien de l'academie vers un ecran : dans l'application, pas dans
        // le navigateur (le routeur en ferme deja les pages d'argent).
        if (page.host == HOTE && page.encodedFragment?.startsWith("/") == true) {
            intention.setPackage(packageName)
            return lancer(intention, ailleurs = false)
        }
        return lancer(intention)
    }

    private fun lancer(intention: Intent, ailleurs: Boolean = true): Boolean = try {
        if (ailleurs) intention.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intention)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    private fun garderAllume(allume: Boolean) {
        if (allume) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    /// Le menu de partage du telephone, avec l'image et son texte. L'image vit
    /// dans le cache, une seule a la fois, lisible par l'application choisie.
    private fun partager(png: ByteArray?, nom: String?, texte: String?): Boolean {
        if (png == null || nom.isNullOrBlank()) return false
        val image = try {
            val dossier = File(cacheDir, "partage")
            dossier.deleteRecursively()
            dossier.mkdirs()
            File(dossier, File(nom).name).apply { writeBytes(png) }
        } catch (_: IOException) {
            return false
        }
        val adresse = FileProvider.getUriForFile(this, "$packageName.partage", image)
        val envoi = Intent(Intent.ACTION_SEND)
            .setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, adresse)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        if (!texte.isNullOrEmpty()) envoi.putExtra(Intent.EXTRA_TEXT, texte)
        envoi.clipData = ClipData.newUri(contentResolver, nom, adresse)
        return lancer(Intent.createChooser(envoi, null), ailleurs = false)
    }

    private companion object {
        const val CANAL = "com.rewayahacademy.app/telephone"
        const val HOTE = "app.rewayahacademy.com"
        val SCHEMAS = setOf("https", "http", "mailto", "tel")
    }
}
