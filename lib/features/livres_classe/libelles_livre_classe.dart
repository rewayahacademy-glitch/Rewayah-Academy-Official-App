import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';

/// Les mots des livres de classe, ecrits une fois pour le lecteur et la salle.

/// Le titre d'un livre.
String titreLivreClasse(LivreClasse livre) => switch (livre) {
  LivreClasse.coran => t.livresClasse.titres.coran,
  LivreClasse.apprendre => t.livresClasse.titres.apprendre,
  LivreClasse.ablutions => t.livresClasse.titres.ablutions,
  LivreClasse.priere => t.livresClasse.titres.priere,
  LivreClasse.invocations => t.livresClasse.titres.invocations,
};

/// Le nom d'une partie d'« Apprendre a lire » ; `null` pour un livre d'un seul
/// tenant : il n'a que son titre.
String? nomDuVolet(PartieLivre partie) => switch (partie) {
  PartieLivre.lettres => t.livresClasse.parties.lettres,
  PartieLivre.voyelles => t.livresClasse.parties.voyelles,
  PartieLivre.lecture => t.livresClasse.parties.lecture,
  PartieLivre.coran ||
  PartieLivre.ablutions ||
  PartieLivre.priere ||
  PartieLivre.invocations => null,
};

/// Le nom d'une taille.
String nomDeLaTaille(AgeLivre age) => switch (age) {
  AgeLivre.enfants => t.livresClasse.tailles.enfants,
  AgeLivre.adolescents => t.livresClasse.tailles.adolescents,
  AgeLivre.adultes => t.livresClasse.tailles.adultes,
};

/// La page des vingt-huit lettres ensemble, qui ouvre « Apprendre a lire » : un
/// tableau, sans lignes numerotees.
const String codeAlphabet = 'A';

/// Le nom d'une seance d'un livre de lecture : « Lecon 3 », « Revision 2 »,
/// « Regle », et « Tout l'alphabet » pour la premiere page.
String nomDeLaSeance(String code) {
  final String numero = code.substring(1);
  return switch (code[0]) {
    'L' => t.livresClasse.lecon(numero: numero),
    'R' => t.livresClasse.revision(numero: numero),
    'A' => t.livresClasse.toutAlphabet,
    _ => t.livresClasse.regle,
  };
}

/// Le nom d'une sourate, tel que le corpus de l'application l'ecrit ; sans
/// lui, son numero.
String nomDeLaSourate(WidgetRef ref, int numero) =>
    ref
        .watch(souratesProvider)
        .value
        ?.where((Sourate s) => s.numero == numero)
        .firstOrNull
        ?.nomTranslittere ??
    t.livresClasse.sourate(numero: numero);

/// Ou l'on est, en mots : la sourate et ses versets, la lecon et ses lignes,
/// ou le moment. Jamais « page 9 » a quelqu'un qui cherche sa lecon : la page
/// change avec la taille, la ligne non.
String lieuDeLaPage(
  WidgetRef ref,
  PartieLivre partie,
  LivreLu livre,
  String version,
  PageLue page,
) {
  final String lieu = _lieu(ref, livre, version, page);
  final String? volet = nomDuVolet(partie);
  return volet == null || lieu.isEmpty
      ? lieu
      : t.livresClasse.dansLaPartie(partie: volet, lieu: lieu);
}

String _lieu(WidgetRef ref, LivreLu livre, String version, PageLue page) {
  final LieuLivre l = page.lieu;
  final List<ChapitreLivre> table = livre.chapitres(version);
  if (livre.coran) {
    final String sourate = nomDeLaSourate(ref, l.chapitre);
    return l.debut == l.fin
        ? t.livresClasse.verset(sourate: sourate, numero: l.debut)
        : t.livresClasse.versets(sourate: sourate, debut: l.debut, fin: l.fin);
  }
  if (table.isEmpty) return '';
  final ChapitreLivre? ici = l.debut > 0
      ? table.elementAtOrNull(l.chapitre - 1)
      : table.elementAtOrNull(l.chapitre);
  final String? code = ici?.code;
  if (code == null) return ici?.titre ?? '';
  final String nom = nomDeLaSeance(code);
  if (code == codeAlphabet) return nom;
  return l.debut == l.fin
      ? t.livresClasse.ligne(partie: nom, numero: l.debut)
      : t.livresClasse.lignes(partie: nom, debut: l.debut, fin: l.fin);
}
