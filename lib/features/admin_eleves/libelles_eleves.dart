// Les mots et les tons des phases, des signaux et des etats de famille, et la
// marque de famille. Un seul endroit pour les pages Eleves, Familles et
// Famille.
//
// La situation d'un eleve, sa phrase d'etat et sa ligne d'identite, ici aussi :
// un seul endroit pour la ligne de la liste, le volet d'apercu, le dossier et
// la page Famille (ligne 16 : la meme phrase partout). La phrase se compose de
// ce que le serveur ecrit (`private.ge_etat_eleve`) : l'ecran ne devine aucune
// date.

import 'package:flutter/material.dart';

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/i18n/pays_iso.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/format_cours.dart' show ChoixCours;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/accent_profil.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/status_pill.dart';
import '../inscription/questionnaire/interludes_onboarding.dart' show nomLangue;
import '../suivi_foyer/filtres_historique.dart' show dateCourte;

/// Le mot d'une phase.
String libellePhase(PhaseEleve p) => switch (p) {
  PhaseEleve.accepteSansClasse => t.ge.eleves.phase.accepteSansClasse,
  PhaseEleve.enClasse => t.ge.eleves.phase.enClasse,
  PhaseEleve.enPause => t.ge.eleves.phase.enPause,
  PhaseEleve.suspendu => t.ge.eleves.phase.suspendu,
  PhaseEleve.parti => t.ge.eleves.phase.parti,
  PhaseEleve.inconnue => t.ge.eleves.signal.inconnu,
};

/// Le mot d'un signal.
String libelleSignal(SignalEleve s) => switch (s) {
  SignalEleve.paiementRetard => t.ge.eleves.signal.paiementRetard,
  SignalEleve.photoManquante => t.ge.eleves.signal.photoManquante,
  SignalEleve.dossierIncomplet => t.ge.eleves.signal.dossierIncomplet,
  SignalEleve.signalementOuvert => t.ge.eleves.signal.signalementOuvert,
  SignalEleve.demandeFamille => t.ge.eleves.signal.demandeFamille,
  SignalEleve.departPrevu => t.ge.eleves.signal.departPrevu,
  SignalEleve.accesEchu => t.ge.eleves.signal.accesEchu,
  SignalEleve.absencesRepetees => t.ge.eleves.signal.absencesRepetees,
  SignalEleve.seanceARattraper => t.ge.eleves.signal.seanceARattraper,
  SignalEleve.evaluationAFaire => t.ge.eleves.signal.evaluationAFaire,
  SignalEleve.etapeAConfirmer => t.ge.eleves.signal.etapeAConfirmer,
  SignalEleve.transfertConseille => t.ge.eleves.signal.transfertConseille,
  _ => t.ge.eleves.signal.inconnu,
};

/// Le ton d'un signal : jamais le vert (un signal demande un regard).
TonEtat tonSignal(SignalEleve s) => switch (s) {
  SignalEleve.paiementRetard || SignalEleve.signalementOuvert => TonEtat.alerte,
  _ => TonEtat.avertissement,
};

/// Le mot de l'etat d'une famille.
String libelleEtatFamille(EtatFamille e) => switch (e) {
  EtatFamille.demandeEnvoyee => t.ge.familles.etat.demandeEnvoyee,
  EtatFamille.aCompleter => t.ge.familles.etat.aCompleter,
  EtatFamille.active => t.ge.familles.etat.active,
  EtatFamille.activeSignal => t.ge.familles.etat.activeSignal,
  EtatFamille.partie => t.ge.familles.etat.partie,
  EtatFamille.refusee => t.ge.familles.etat.refusee,
  EtatFamille.inscriptionInterrompue =>
    t.ge.familles.etat.inscriptionInterrompue,
  EtatFamille.inconnu => t.ge.eleves.signal.inconnu,
};

/// Le ton de l'etat d'une famille.
TonEtat tonEtatFamille(EtatFamille e) => switch (e) {
  EtatFamille.active => TonEtat.succes,
  EtatFamille.activeSignal || EtatFamille.aCompleter => TonEtat.avertissement,
  EtatFamille.demandeEnvoyee => TonEtat.accent,
  EtatFamille.partie ||
  EtatFamille.refusee ||
  EtatFamille.inconnu => TonEtat.neutre,
  EtatFamille.inscriptionInterrompue => TonEtat.avertissement,
};

/// « Prenom Nom », sans espace en trop.
String nomComplet(String prenom, String nom) => '$prenom $nom'.trim();

/// La marque de famille posee sur une ligne : nom court, nombre de membres,
/// teinte stable. **Le nom et le nombre disent tout, la teinte n'aide qu'a
/// reconnaitre les freres et soeurs** (jamais la couleur seule). Un toucher
/// ouvre la famille ; sans [onOuvrir], la marque est une simple etiquette.
class MarqueFamilleChip extends StatelessWidget {
  /// Cree la marque.
  const MarqueFamilleChip({required this.marque, super.key, this.onOuvrir});

  /// La marque lue du serveur.
  final MarqueFamille marque;

  /// Ouvre la page Famille.
  final VoidCallback? onOuvrir;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    // Une teinte douce parmi les six accents de profil (la couleur aide a
    // reconnaitre les freres et soeurs, le nom et le nombre disent tout).
    final AppColorPair teinte = palette.accentProfil(
      AccentProfil.values[marque.couleur % AccentProfil.values.length],
    );
    final TextStyle style = teinte.applyTo(
      Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
    );
    final Widget corps = DecoratedBox(
      decoration: teinte.decoration(borderRadius: AppRadius.arrondiFull),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          enTeteArabe(
            t.ge.eleves.marque(nom: marque.nom, n: '${marque.membres}'),
          ),
          style: style,
          textAlign: TextAlign.center,
        ),
      ),
    );
    final VoidCallback? ouvrir = onOuvrir;
    if (ouvrir == null) return corps;
    return Pressable(
      onPress: ouvrir,
      respecterCibleTactile: false,
      libelleSemantique: t.ge.eleves.marqueLue(
        nom: marque.nom,
        n: '${marque.membres}',
      ),
      child: Center(widthFactor: 1, child: corps),
    );
  }
}

/// Le mot d'une situation (l'onglet de la liste, la pastille de la ligne).
String libelleSituation(SituationEleve s) => switch (s) {
  SituationEleve.aPlacer => t.ge.eleves.vue.aPlacer,
  SituationEleve.demandes => t.ge.eleves.vue.demandes,
  SituationEleve.bloques => t.ge.eleves.vue.suspendus,
  SituationEleve.enClasse => t.ge.eleves.vue.enClasse,
  SituationEleve.enPause => t.ge.eleves.vue.enPause,
  SituationEleve.partis => t.ge.eleves.vue.partis,
  SituationEleve.inconnue => t.ge.eleves.signal.inconnu,
};

/// Le ton d'une situation : une personne a placer ou bloquee demande un geste.
TonEtat tonSituation(SituationEleve s) => switch (s) {
  SituationEleve.aPlacer => TonEtat.avertissement,
  SituationEleve.demandes => TonEtat.accent,
  SituationEleve.bloques => TonEtat.alerte,
  SituationEleve.enClasse => TonEtat.succes,
  SituationEleve.enPause ||
  SituationEleve.partis ||
  SituationEleve.inconnue => TonEtat.neutre,
};

/// La situation d'une ligne : celle du serveur, sinon celle de la phase
/// (un serveur plus ancien ne l'ecrit pas encore).
SituationEleve situationDe(LigneEleve e) =>
    situationOuPhase(e.situation, e.phase);

/// La situation lue du serveur ; un serveur plus ancien ne l'ecrit pas : la
/// phase seule (sans classe vaut « A placer »). Le meme mot dans la liste, le
/// volet, le dossier et la famille.
SituationEleve situationOuPhase(SituationEleve situation, PhaseEleve? phase) {
  if (situation != SituationEleve.inconnue) return situation;
  return switch (phase ?? PhaseEleve.inconnue) {
    PhaseEleve.accepteSansClasse => SituationEleve.aPlacer,
    PhaseEleve.enClasse => SituationEleve.enClasse,
    PhaseEleve.enPause => SituationEleve.enPause,
    PhaseEleve.suspendu => SituationEleve.bloques,
    PhaseEleve.parti => SituationEleve.partis,
    PhaseEleve.inconnue => SituationEleve.inconnue,
  };
}

/// La phrase d'etat d'un eleve, la meme partout (ligne 16) : qui, quoi,
/// depuis quand. [etat] vient du serveur ; sans lui, la phase seule.
///
/// [classeAPart] : la classe est deja ecrite a cote (colonne « Classe » de
/// la liste) ; la phrase ne la repete pas.
String phraseEtat(
  EtatEleve? etat, {
  PhaseEleve? phase,
  String? classe,
  bool classeAPart = false,
}) {
  final k = t.ge.eleves.etat;
  final PhaseEleve p = etat?.phase ?? phase ?? PhaseEleve.inconnue;
  final DateTime? depuis = etat?.depuis;
  final String? classeDite = etat?.classe ?? classe;
  final String base = switch (p) {
    PhaseEleve.accepteSansClasse =>
      depuis == null
          ? k.sansClasse
          : k.sansClasseDepuis(date: dateInsecable(depuis)),
    PhaseEleve.enClasse when classeAPart =>
      depuis == null
          ? k.enClasseSansNom
          : k.enClasseDepuisSansNom(date: dateInsecable(depuis)),
    PhaseEleve.enClasse =>
      classeDite == null
          ? k.enClasseSansNom
          : depuis == null
          ? k.enClasse(classe: classeDite)
          : k.enClasseDepuis(classe: classeDite, date: dateInsecable(depuis)),
    PhaseEleve.enPause => switch ((depuis, etat?.jusqua)) {
      (final DateTime d, final DateTime f) => k.enPauseDu(
        debut: dateInsecable(d),
        fin: dateInsecable(f),
      ),
      (_, final DateTime f) => k.enPauseJusqua(fin: dateInsecable(f)),
      _ => k.enPause,
    },
    PhaseEleve.suspendu =>
      depuis == null ? k.bloque : k.bloqueDepuis(date: dateInsecable(depuis)),
    PhaseEleve.parti =>
      depuis == null ? k.parti : k.partiLe(date: dateInsecable(depuis)),
    PhaseEleve.inconnue => t.ge.eleves.signal.inconnu,
  };
  final DateTime? prevu = etat?.departPrevu;
  if (prevu == null) return base;
  return k.avecDepart(etat: base, date: dateInsecable(prevu));
}

/// La phrase d'etat d'une ligne de la liste, la classe ecrite a cote.
String? phraseEtatLigne(LigneEleve e) => phraseSousPastille(
  e.etat,
  phase: e.phase,
  classe: e.classe?.libelle,
  classeAPart: e.classe != null,
);

/// La phrase d'etat posee sous la pastille de la situation : rien quand
/// elle ne redirait que ce que la pastille dit deja (« En pause » sous « En
/// pause ou vacances », « Sans classe » sous « A placer » : verificateur de
/// #951, une seule information). Elle parle quand elle ajoute une date, un
/// depart prevu ou le nom de la classe.
String? phraseSousPastille(
  EtatEleve? etat, {
  PhaseEleve? phase,
  String? classe,
  bool classeAPart = false,
}) {
  final PhaseEleve p = etat?.phase ?? phase ?? PhaseEleve.inconnue;
  final bool date =
      etat?.depuis != null || etat?.jusqua != null || etat?.departPrevu != null;
  final bool classeDite =
      p == PhaseEleve.enClasse &&
      !classeAPart &&
      (etat?.classe ?? classe) != null;
  if (!date && !classeDite) return null;
  return phraseEtat(
    etat,
    phase: phase,
    classe: classe,
    classeAPart: classeAPart,
  );
}

/// Le nom d'une langue de cours en toutes lettres, ou `null` pour un code que
/// l'application ne sait pas nommer (ligne 11 : jamais un code a l'ecran).
String? nomLangueConnu(String? code) {
  if (code == null || code.isEmpty) return null;
  final String nom = nomLangue(code);
  return nom == code ? null : nom;
}

/// Le pays du fuseau en toutes lettres, sans drapeau.
String? paysEnLettres(String? fuseau) {
  final String? code = paysDuFuseau(fuseau);
  return code == null ? null : nomDuPays(code);
}

/// L'age a partir de l'annee de naissance, dit « environ » : le jour de
/// naissance n'est pas connu.
String? ageApproche(int? anneeNaissance, {DateTime? maintenant}) {
  if (anneeNaissance == null) return null;
  final int n = (maintenant ?? DateTime.now()).year - anneeNaissance;
  if (n < 1 || n > 120) return null;
  return LibellesGroupe.insecable(t.ge.eleves.identite.age(n: n));
}

/// La ligne d'identite (ligne 9) : age, langue, pays. La situation a sa
/// pastille a cote. Un morceau inconnu est tu, jamais remplace par un code.
String ligneIdentite(LigneEleve e, {DateTime? maintenant}) => <String?>[
  ageApproche(e.anneeNaissance, maintenant: maintenant) ??
      (e.mineur ? t.ge.eleves.enfant : t.ge.eleves.adulte),
  nomLangueConnu(e.langue),
  if (!e.fuseauAConfirmer) paysEnLettres(e.fuseau),
].whereType<String>().join(' · ');

/// Le choix du cours, en une phrase, la meme partout : « A choisi : en classe ».
String phraseChoixCours(ChoixCours choix) => switch (choix) {
  ChoixCours.classe => t.choixCours.direction.classe,
  ChoixCours.individuel => t.choixCours.direction.individuel,
  ChoixCours.aucun => t.choixCours.direction.aucun,
};

/// La phrase du choix d'un eleve : tue quand il est deja dans une classe, quand
/// il est parti, ou quand le serveur ne la dit pas.
String? choixAMontrer(ChoixCours? choix, PhaseEleve phase) =>
    choix == null || phase == PhaseEleve.enClasse || phase == PhaseEleve.parti
    ? null
    : phraseChoixCours(choix);

/// Une date courte qui ne se coupe jamais (« 10 sept. 2026 » ne laisse pas
/// « 2026 » seul a la ligne : verificateur de #951, 1280).
String dateInsecable(DateTime d) => dateCourte(d).replaceAll(' ', '\u00A0');

/// La raison d'une relance qui n'est pas partie.
String raisonRelance(String code) => switch (code) {
  'deja_relance' => t.ge.eleves.relance.raison.dejaRelance,
  'famille_injoignable' => t.ge.eleves.relance.raison.familleInjoignable,
  'pas_a_placer' => t.ge.eleves.relance.raison.pasAPlacer,
  'aucun_horaire_ouvert' => t.ge.eleves.relance.raison.aucunHoraireOuvert,
  _ => t.ge.eleves.relance.raison.introuvable,
};

/// L'avis d'une relance « Envoyer les horaires » : combien de familles sont
/// prevenues, et pourquoi les autres ne le sont pas (une raison une fois).
String phraseRelance(ReponseGeste r) {
  final int faites = (r.donnees['relances'] as num?)?.toInt() ?? 0;
  final List<String> codes = <String>[
    for (final Object? x in (r.donnees['refus'] as List?) ?? const <Object?>[])
      if (x is Map && x['code'] is String) x['code'] as String,
  ];
  final String raisons = <String>{
    for (final String c in codes) raisonRelance(c),
  }.join(', ');
  final k = t.ge.eleves.relance;
  if (faites == 0) return k.aucune(raisons: raisons);
  // Le nombre de familles qui ont recu la relance (deux freres : une famille) ;
  // un serveur plus ancien ne le dit pas : le nombre d'eleves.
  final int familles = (r.donnees['familles'] as num?)?.toInt() ?? faites;
  final String fait = k.fait(n: '$familles');
  return codes.isEmpty
      ? fait
      : '$fait ${k.nonEnvoyes(n: '${codes.length}', raisons: raisons)}';
}
