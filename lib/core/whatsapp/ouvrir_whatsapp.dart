// OUVRIR-WHATSAPP (directeur, video du 14/12/2026, telephone Android, PWA) :
// la seule facon d'ouvrir une conversation WhatsApp dans l'application.
//
// Avant : `window.open('https://wa.me/<numero>')` partout. Sur Android, cela
// ouvre un onglet vide sur wa.me, qui redirige vers api.whatsapp.com, qui
// lance enfin l'application ; l'onglet vide reste derriere. Maintenant :
// - Android : une adresse `intent://send/?phone=<chiffres>` (schema
//   `whatsapp`), ouverte dans la fenetre courante, sans onglet. Aucun
//   paquet n'est impose : la personne garde le choix entre ses applications
//   WhatsApp. Si aucune n'est installee, le navigateur suit le repli
//   `S.browser_fallback_url`, `https://wa.me/<chiffres>`.
// - iOS et ordinateur : `https://wa.me/<chiffres>` dans un nouvel onglet,
//   comme avant.
// Si rien ne s'ouvre, le lien wa.me est copie.
//
// Ce que ce fichier ne maitrise pas : « Recherche en cours… » puis
// « Impossible de se connecter » sont affiches par WhatsApp lui-meme, quand
// il verifie le numero sur ses serveurs.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/agent_utilisateur.dart';
import '../fichiers/ouvrir_onglet.dart';
import '../recrutement/ouvreur_lien.dart' show copierLien;

/// Le systeme de l'appareil, lu dans l'agent utilisateur du navigateur.
enum SystemeAppareil {
  /// Android : l'application s'ouvre par une adresse `intent:`.
  android,

  /// iPhone, iPad, iPod.
  ios,

  /// Ordinateur, ou agent illisible.
  autre,
}

/// Le systeme lu dans [agent] (`navigator.userAgent`).
SystemeAppareil systemeDeLAgent(String? agent) {
  if (agent == null) {
    return SystemeAppareil.autre;
  }
  if (agent.contains('Android')) {
    return SystemeAppareil.android;
  }
  if (RegExp('iPhone|iPad|iPod').hasMatch(agent)) {
    return SystemeAppareil.ios;
  }
  return SystemeAppareil.autre;
}

/// Le systeme de cet appareil (surchargeable en test).
final Provider<SystemeAppareil> systemeAppareilProvider =
    Provider<SystemeAppareil>((Ref _) => systemeDeLAgent(agentUtilisateur()));

String _chiffres(String numero) => numero.replaceAll(RegExp('[^0-9]'), '');

/// Le lien web de la conversation avec [numero] : `https://wa.me/<chiffres>`,
/// sans le « + » ni rien qui ne soit un chiffre.
Uri lienWhatsapp(String numero) => Uri.https('wa.me', '/${_chiffres(numero)}');

/// Le lien qui ouvre la conversation avec [numero] sur [systeme] : sur
/// Android, l'adresse `intent:` avec wa.me en repli ; ailleurs, wa.me.
Uri lienOuvertureWhatsapp(String numero, SystemeAppareil systeme) {
  final Uri web = lienWhatsapp(numero);
  if (systeme != SystemeAppareil.android) {
    return web;
  }
  final String repli = Uri.encodeComponent(web.toString());
  return Uri.parse(
    'intent://send/?phone=${_chiffres(numero)}'
    '#Intent;scheme=whatsapp;S.browser_fallback_url=$repli;end',
  );
}

/// Ouvre la conversation WhatsApp avec un numero.
typedef OuvreurWhatsapp = Future<void> Function(String numero);

/// L'ouvreur unique d'une conversation WhatsApp : Android dans la fenetre
/// courante, ailleurs un nouvel onglet ; le lien wa.me copie si rien ne
/// s'ouvre.
final Provider<OuvreurWhatsapp> ouvreurWhatsappProvider =
    Provider<OuvreurWhatsapp>((Ref ref) {
      return (String numero) async {
        final SystemeAppareil systeme = ref.read(systemeAppareilProvider);
        final OuvreurOnglet ouvrir = systeme == SystemeAppareil.android
            ? ref.read(ouvreurFenetreProvider)
            : ref.read(ouvreurOngletProvider);
        if (!await ouvrir(lienOuvertureWhatsapp(numero, systeme))) {
          await copierLien(lienWhatsapp(numero));
        }
      };
    });
