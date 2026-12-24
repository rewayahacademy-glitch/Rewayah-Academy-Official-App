// Les phrases d'un versement a un enseignant : son etat (qui, quoi, depuis
// quand), un premier virement du meme mois, un refus du serveur. La meme phrase
// sur la ligne, dans le detail et dans « A valider ».

import '../../../../core/capacites/port_versement_ordres.dart';
import '../../../../core/finance/format_montant.dart';
import '../../../../core/i18n/dates_appareil.dart' show dateHeureDuGeste;
import '../../../../core/i18n/strings.g.dart';
import '../../../../core/widgets/comptable/ligne_activite.dart'
    show dateComptable;
import '../../../paiements_recus/etat_coordonnees.dart' show libelleMoisPaie;

/// « Prenom Nom · matricule ».
String nomEtMatricule(String nom, String? matricule) =>
    matricule == null ? nom : '$nom · $matricule';

/// Le nom du prestataire, ou « un autre prestataire » si cette version ne le
/// connait pas.
String nomPrestataire(VoieVersement? voie) =>
    voie?.nom ?? t.admin.finance.versements.autrePrestataire;

/// « Par Verto, pour novembre 2026 ».
String prestataireEtMois(OrdreVersement o) =>
    t.admin.finance.versements.parPour(
      prestataire: nomPrestataire(o.voie),
      mois: libelleMoisPaie(o.mois),
    );

String _qui(EtapeVersement? e) =>
    e == null || e.par.isEmpty ? t.admin.finance.versements.quelquun : e.par;

String _jour(DateTime? d) => d == null ? '' : dateComptable(d);

/// Ou en est ce versement, en une phrase : qui, quoi, depuis quand.
String phraseEtatVersement(OrdreVersement o) {
  final e = t.admin.finance.versements.etat;
  // Un prestataire inconnu de cette version : rien ne se fait d'ici.
  if (o.voie == null) return e.inconnu;
  return switch (o.etat) {
    EtatOrdreVersement.aValider => e.aValider(
      par: _qui(o.prepare),
      date: _jour(o.prepare.le),
    ),
    EtatOrdreVersement.valide => e.valide(
      par: _qui(o.decide),
      date: _jour(o.decide?.le),
    ),
    EtatOrdreVersement.aConfirmer => _commence(o),
    EtatOrdreVersement.parti => e.parti(
      date: _jour(o.verseLe),
      par: _qui(o.note),
    ),
    EtatOrdreVersement.retourne => e.retourne(
      par: _qui(o.retour),
      date: _jour(o.retour?.le),
    ),
    EtatOrdreVersement.refuse => e.refuse(
      par: _qui(o.decide),
      date: _jour(o.decide?.le),
    ),
    EtatOrdreVersement.annule => e.annule(
      par: _qui(o.annule),
      date: _jour(o.annule?.le),
    ),
    EtatOrdreVersement.inconnu => e.inconnu,
  };
}

String _commence(OrdreVersement o) {
  final e = t.admin.finance.versements.etat;
  final EtapeVersement? c = o.commence;
  // L'heure compte : deux personnes peuvent s'y mettre le meme jour.
  final String date = c == null ? '' : dateHeureDuGeste(c.le);
  return o.commenceParMoi
      ? e.aConfirmerMoi(date: date)
      : e.aConfirmer(par: _qui(c), date: date);
}

/// Le motif ecrit avec l'etat affiche (refus, annulation, retour), ou nul.
String? motifEtatVersement(OrdreVersement o) => switch (o.etat) {
  EtatOrdreVersement.retourne => o.retour?.motif,
  EtatOrdreVersement.refuse => o.decide?.motif,
  EtatOrdreVersement.annule => o.annule?.motif,
  _ => null,
};

/// Le premier virement du meme mois : son titre, puis qui, quoi, quand et ce
/// qu'il faut verifier.
({String titre, String message}) phrasePrecedent(PrecedentVersement p) {
  final x = t.admin.finance.versements.precedent;
  final String montant = formaterMontant(p.montant);
  final String prestataire = nomPrestataire(p.voie);
  final String par = _qui(p.etape);
  final String date = _jour(p.etape.le);
  return p.revenu
      ? (
          titre: x.revenuTitre,
          message:
              '${x.revenu(montant: montant, prestataire: prestataire, par: par, date: date)} '
              '${x.revenuVerifier}',
        )
      : (
          titre: x.annuleTitre,
          message:
              '${x.annule(montant: montant, prestataire: prestataire, par: par, date: date)} '
              '${x.annuleVerifier}',
        );
}

/// Un refus du serveur, en mots : la cause, puis quoi faire. [voie] : celle du
/// geste, quand la phrase en depend. [avantVirement] faux : l'argent est
/// peut-etre deja parti, on ne dit pas d'en preparer un autre.
String phraseRefusVersement(
  String cle, {
  VoieVersement? voie,
  bool avantVirement = true,
}) {
  final r = t.admin.finance.versements.refus;
  final String puis = avantVirement ? ' ${r.preparerAutre}' : '';
  return switch (cle) {
    'versement_voie_eteinte' =>
      voie == null ? r.aucuneVoie : r.voieEteinte(prestataire: voie.nom),
    'versement_plafond_absent' => r.plafondAbsent,
    'versement_plafond_unitaire' => r.plafondUnitaire,
    'versement_plafond_jour' => r.plafondJour,
    'versement_mois_non_clos' => r.moisNonClos,
    RefusVersement.ordreEnCours => r.ordreEnCours,
    'versement_autre_voie' => r.autreVoie,
    RefusVersement.dejaDansWise => r.dejaDansWise,
    'versement_autre_devise' => r.autreDevise,
    'versement_rien_a_verser' => r.rienAVerser,
    'versement_devise_inattendue' => r.deviseInattendue,
    'versement_attente_point' => r.attentePoint,
    'versement_beneficiaire_absent' =>
      voie == VoieVersement.pawapay
          ? r.compteAbsentPawapay(prestataire: voie!.nom)
          : r.compteAbsent,
    'versement_beneficiaire_incomplet' => r.compteIncomplet,
    'versement_beneficiaire_a_valider' => r.compteAValider,
    'versement_montant_change' => '${r.montantChange}$puis',
    'versement_beneficiaire_change' => '${r.compteChange}$puis',
    RefusVersement.dejaPris => r.dejaPris,
    RefusVersement.dejaParti => r.dejaParti,
    'versement_sans_validation' => r.sansValidation,
    'versement_etat_interdit' => r.etatChange,
    RefusVersement.referenceInvalide => r.reference,
    'versement_date_invalide' => r.date,
    'versement_pas_parti' => r.pasParti,
    RefusVersement.motifInvalide => r.motif,
    'versement_ordre_non_annulable' => r.nonAnnulable,
    'versement_depasse_reste' => r.depasseReste,
    RefusVersement.doubleVerification => r.doubleVerification,
    RefusVersement.nonAutorise => r.nonAutorise,
    RefusVersement.introuvable => r.introuvable,
    // Une cle d'une base plus recente : rien n'a change, et rien n'est invente.
    _ => r.general,
  };
}
