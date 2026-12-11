// INSCRIPTION-FACEBOOK, revue du pilote (04/12/2026, point 2) : le navigateur
// d'une application (Facebook, Instagram) recharge ou ferme parfois l'onglet
// pendant que la personne lit son courriel. Sans trace, l'ecran revenait a la
// saisie de l'adresse : le champ du code avait disparu, et redemander un envoi
// rendait caduc le code deja recu. L'adresse et l'heure de l'envoi se gardent
// donc sur l'appareil (`memoire_appareil`, comme le questionnaire) pendant
// [dureeEnvoiGarde] ; l'ecran d'acces rouvre l'etat « envoye » avec le champ
// du code.
library;

import 'dart:convert';

import 'memoire_appareil.dart';

/// La clef de la memoire de l'appareil (ecran d'acces du questionnaire).
const String clefEnvoiQuestionnaire = 'rewayah.inscription.envoi';

/// La clef de `/connexion` et de la recuperation d'acces (INSCRIPTIONS-P2,
/// R-03) : meme garde, autre ecran, autre clef (un envoi du questionnaire ne
/// rouvre pas la connexion, et inversement).
const String clefEnvoiConnexion = 'rewayah.connexion.envoi';

/// Au-dela, l'envoi est oublie (le code du courriel n'est plus valable).
const Duration dureeEnvoiGarde = Duration(hours: 1);

/// Retient l'envoi du lien et du code a [courriel].
void retenirEnvoiQuestionnaire(
  String courriel, {
  DateTime? maintenant,
  String clef = clefEnvoiQuestionnaire,
}) => ecrireMemoireAppareil(
  clef,
  jsonEncode(<String, String>{
    'courriel': courriel.trim(),
    'depuis': (maintenant ?? DateTime.now()).toUtc().toIso8601String(),
  }),
);

/// L'adresse du dernier envoi, s'il date de moins de [dureeEnvoiGarde] ;
/// `null` sinon (l'envoi expire est oublie).
String? envoiQuestionnaireRetenu({
  DateTime? maintenant,
  String clef = clefEnvoiQuestionnaire,
}) {
  final String? brut = lireMemoireAppareil(clef);
  if (brut == null) return null;
  try {
    final Object? v = jsonDecode(brut);
    if (v is! Map) return null;
    final DateTime? depuis = DateTime.tryParse('${v['depuis']}');
    final Object? courriel = v['courriel'];
    if (depuis == null ||
        courriel is! String ||
        courriel.isEmpty ||
        (maintenant ?? DateTime.now()).difference(depuis) > dureeEnvoiGarde) {
      oublierEnvoiQuestionnaire(clef: clef);
      return null;
    }
    return courriel;
  } on Object {
    oublierEnvoiQuestionnaire(clef: clef);
    return null;
  }
}

/// Oublie l'envoi retenu.
void oublierEnvoiQuestionnaire({String clef = clefEnvoiQuestionnaire}) =>
    effacerMemoireAppareil(clef);

/// Oublie tout envoi retenu, questionnaire et connexion : la session est
/// ouverte, le code ou le lien a servi.
void oublierTousLesEnvois() {
  oublierEnvoiQuestionnaire();
  oublierEnvoiQuestionnaire(clef: clefEnvoiConnexion);
}
