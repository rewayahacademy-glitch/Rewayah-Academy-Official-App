// La page d'une fiche de personne sous l'habillage commun, et « Imprimer les
// fiches », qui ouvre la feuille « Exporter » commune.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/habillage_papier.dart';
import '../../core/documents/service_papier.dart';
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

/// L'habillage d'un papier dans la langue du moment : son service, la
/// signature, le site au QR.
(EnveloppePapier, StylesPapier) habillagePapier({
  required ServicePapier service,
  required String titre,
  required String etiquette,
  required DateTime date,
  required String? signataire,
}) {
  final p = t.papiers;
  final String jour = dateDuPapier(date);
  final String delivre = signataire == null
      ? p.leDate(date: jour)
      : p.responsableLe(nom: signataire, date: jour);
  final EnveloppePapier e = EnveloppePapier(
    service: service.nom(t),
    titre: titre,
    etiquette: etiquette,
    signature: service == ServicePapier.direction
        ? delivre
        : '${p.directionGenerale} · $delivre',
    mention: mentionCarte(t),
    site: Uri.parse(sitePublicParDefaut).host,
    // Ces papiers n'ont pas de code de verification : le QR mene au site et
    // le dit.
    lien: Uri.parse(sitePublicParDefaut),
    legendeQr: p.qrSite,
    arabe: t.$meta.locale == AppLocale.ar,
  );
  return (
    e,
    StylesPapier(
      arabe: e.arabe,
      base: StylesCarte(arabe: e.arabe),
    ),
  );
}

/// La page d'une fiche.
Widget pageFiche(
  FichePersonne f, {
  required DateTime date,
  required String? signataire,
}) {
  final (EnveloppePapier e, StylesPapier s) = habillagePapier(
    service: f.service,
    titre: f.nom,
    etiquette: f.etiquette,
    date: date,
    signataire: signataire,
  );
  return PagePapier(
    enveloppe: e,
    styles: s,
    corps: CorpsFiche(fiche: f, styles: s),
  );
}
