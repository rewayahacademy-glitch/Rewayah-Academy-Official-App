// La page d'une fiche de personne sous l'habillage commun, et « Imprimer les
// fiches », qui ouvre la feuille « Exporter » commune.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/habillage_papier.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/lien_offre.dart' show sitePublicParDefaut;
import '../carte_membre/dessin_carte.dart' show StylesCarte;
import '../carte_membre/textes_carte.dart' show mentionCarte;
import '../exporter/exporter.dart';
import 'dessin_fiche.dart';
import 'lecture_fiches.dart';
import 'modele_fiche.dart';

export 'modele_fiche.dart' show TypeFiche;

/// Les fiches [type] des personnes [ids] : la feuille « Exporter ».
Future<void> imprimerFiches(
  BuildContext context,
  WidgetRef ref, {
  required TypeFiche type,
  required List<String> ids,
}) => ouvrirExporter(
  context,
  ref,
  sujet: switch (type) {
    TypeFiche.eleve => SujetExport.eleve,
    TypeFiche.enseignant => SujetExport.enseignant,
    TypeFiche.famille => SujetExport.famille,
    TypeFiche.equipe => SujetExport.equipe,
  },
  ids: ids,
);

/// L'habillage d'une fiche : son service, la signature, le site au QR.
EnveloppePapier enveloppeFiche(
  FichePersonne f, {
  required DateTime date,
  required String? signataire,
}) {
  final p = t.papiers;
  final String jour = dateDuPapier(date);
  final String delivre = signataire == null
      ? p.leDate(date: jour)
      : p.responsableLe(nom: signataire, date: jour);
  return EnveloppePapier(
    service: f.service.nom(t),
    titre: f.nom,
    etiquette: f.etiquette,
    signature: '${p.directionGenerale} · $delivre',
    mention: mentionCarte(t),
    site: Uri.parse(sitePublicParDefaut).host,
    // Une fiche n'a pas de code de verification : le QR mene au site et le
    // dit.
    lien: Uri.parse(sitePublicParDefaut),
    legendeQr: p.qrSite,
    arabe: t.$meta.locale == AppLocale.ar,
  );
}

/// La page d'une fiche.
Widget pageFiche(
  FichePersonne f, {
  required DateTime date,
  required String? signataire,
}) {
  final EnveloppePapier e = enveloppeFiche(
    f,
    date: date,
    signataire: signataire,
  );
  final StylesPapier s = StylesPapier(
    arabe: e.arabe,
    base: StylesCarte(arabe: e.arabe),
  );
  return PagePapier(
    enveloppe: e,
    styles: s,
    corps: CorpsFiche(fiche: f, styles: s),
  );
}
