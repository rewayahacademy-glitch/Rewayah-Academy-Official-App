// FICHE-ELEVE-DIRECTION (directeur, 22/11/2026 : « la direction doit avoir une
// fiche eleve complete, car les inscriptions commencent »).
//
// La fiche d'un eleve, ouverte depuis « Personnes » (onglet Eleves, et depuis
// la famille vers chacun de ses eleves) : identite, famille, reponses de
// l'inscription, classe et horaire, presences, progression, compte. Tout vient
// d'une seule lecture serveur (`fiche_eleve_direction`) : aucune donnee
// inventee, une donnee absente cache sa ligne ou le dit. Elle reutilise les
// composants de la fiche du tuteur (`SurfaceFiche`, `ColonnesFiche`,
// `PhotoEleve`) et les mots de l'inscription (`reponses_admission.dart`).
//
// Sur ordinateur, deux colonnes bornees en largeur (jamais une colonne de
// telephone etiree) ; la page defile en entier, une seule barre de
// defilement. Etats : chargement, contenu, vide (sections sans donnee),
// erreur, hors ligne, introuvable.
//
// V1-GESTES-SUITE (29/11/2026) : tant que la fiche n'est pas lue, ou si elle est
// introuvable, la page s'appelle « Dossier de l'eleve » (jamais « Identite ») ;
// l'etat introuvable ramene a la page Eleves (la page Personnes s'en va).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/fiche_eleve_direction.dart';
import '../../core/fiche_partage/fiche_partage.dart';
import '../../core/gestion_eleves/corrections_dossier.dart'
    show faitsCorrectionsProvider;
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe, isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/offres/offre_horaire.dart'
    show NiveauDeclare, ObjectifApprentissage;
import '../../core/presence/presence_finie.dart';
import '../../core/presence/service_presence.dart' show PresenceTemps;
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../absences_eleve/section_absences_eleve.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart';
import '../admin_admissions/reponses_admission.dart';
import '../candidature/onglet_dossier.dart' show Depliant;
import '../carte_membre/ligne_carte_membre.dart';
import '../documents_attestes/section_attestes.dart' show lienDuCertificat;
import '../exporter/exporter.dart';
import '../foyer/fiche_eleve_page.dart' show ColonnesFiche, SurfaceFiche;
import '../foyer/photo_eleve.dart';
import '../inscription/questionnaire/interludes_onboarding.dart'
    show libelleQuantite, nomLangue, nomSourate;
import '../inscription/questionnaire/onboarding_donnees.dart'
    show QuantiteMemorisee;
import '../parcours_offres/libelles_parcours.dart';
import '../suivi_foyer/filtres_historique.dart' show heureMinute;
import 'dossier/corrections_eleve_dossier.dart';
import 'dossier/ecrire_email_dossier.dart';
import 'dossier/menu_corrections_dossier.dart';
import 'dossier/section_journal_dossier.dart';
import 'dossier/section_notes_dossier.dart';
import 'dossier/section_placement_dossier.dart';
import 'dossier/section_signalements_dossier.dart';
import 'dossier/suppression_compte_dossier.dart';
import 'dossier/tete_dossier.dart';
import 'feuille_regles_eleve.dart';
import 'section_paiement_fiche.dart';

/// La fiche d'un eleve, lue par la direction (`/admin/personnes/eleves/:id`).
class FicheEleveDirectionPage extends ConsumerWidget {
  /// Cree la page.
  const FicheEleveDirectionPage({required this.eleveId, super.key});

  /// L'eleve demande par le chemin : une demande, jamais une autorisation (le
  /// serveur decide de ce qu'il rend).
  final String eleveId;

  /// La page.
  static const Key clePage = ValueKey<String>('fiche-eleve-direction');

  /// La carte d'en-tete.
  static const Key cleEntete = ValueKey<String>('fiche-eleve-entete');

  /// Une section, par son nom (`identite`, `admission`, `classe`, ...).
  static Key cleSection(String nom) => ValueKey<String>('fiche-eleve-$nom');

  /// Le plus large qu'une colonne de la fiche s'etire : au-dela, un grand
  /// ecran laisse des marges au lieu de laisser une colonne de telephone
  /// etiree.
  static const double largeurMax = 1120;

  // H19-G (direction S2-1) : le retour commun.
  void _retour(BuildContext context) =>
      retourBureau(context, repli: RoutesGestionEleves.eleves);

  void _relire(WidgetRef ref) =>
      ref.invalidate(ficheEleveDirectionProvider(eleveId));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<FicheEleveDirection?> lecture = ref.watch(
      ficheEleveDirectionProvider(eleveId),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final FicheEleveDirection? fiche = lecture.value;
    final String titre = fiche == null
        ? t.admin.ficheEleve.titre
        : (fiche.libelle.isEmpty ? isolerSens(fiche.matricule) : fiche.libelle);

    final Widget corps = sansDonneesHorsLigne(lecture, horsLigne: horsLigne)
        ? EtatSansDonnees(
            quoi: t.admin.ficheEleve.sansDonnees,
            onAction: () => _relire(ref),
          )
        : BlocAsynchrone<FicheEleveDirection?>(
            valeur: lecture,
            squelette: const Skeleton.texte(lignes: 8),
            onReessayer: () => _relire(ref),
            construire: (FicheEleveDirection? f) => f == null
                ? EtatSysteme(
                    nature: NatureEtat.introuvable,
                    portee: PorteeEtat.page,
                    titre: t.admin.ficheEleve.introuvable.titre,
                    phrase: t.admin.ficheEleve.introuvable.phrase,
                    libelleAction: t.admin.ficheEleve.introuvable.retour,
                    onAction: () => context.go(RoutesGestionEleves.eleves),
                  )
                : _Corps(fiche: f),
          );

    return PageShell(
      key: clePage,
      titre: titre,
      sousTitre: fiche == null ? null : isolerSens(fiche.matricule),
      onRetour: () => _retour(context),
      // « Exporter » sous le titre, toujours au meme endroit.
      entete: fiche == null
          ? null
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: BoutonExporter(
                sujet: SujetExport.eleve,
                id: eleveId,
                liens: lienDuCertificat(
                  context,
                  ref,
                  personneId: eleveId,
                  demandee: eleveId,
                ),
              ),
            ),
      child: corps,
    );
  }
}

/// Le corps : l'en-tete, puis deux colonnes (ordinateur) ou une pile.
class _Corps extends ConsumerWidget {
  const _Corps({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FicheEleveDirection f = fiche;
    final Widget principal = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SectionPlacementDossier(fiche: f),
        // L'identite et les reponses d'admission sont rangees sous « Details »,
        // ferme par defaut.
        _Details(fiche: f),
        Ecart.vXxl,
        // La version des magasins ne montre aucun montant.
        if (f.paiement case final PaiementFiche paiement
            when !VersionMagasin.active) ...<Widget>[
          SectionPaiementFiche(
            eleveId: f.id,
            prenom: f.prenom ?? '',
            nom: f.libelle.isEmpty ? isolerSens(f.matricule) : f.libelle,
            paiement: paiement,
            enfant: f.tranche == 'enfant',
          ),
          Ecart.vXxl,
        ],
        _SectionProgression(fiche: f),
        SectionSignalementsDossier(matricule: f.matricule, formatDate: _date),
        SectionAbsencesEleve(eleveId: f.id),
        SectionNotesDossier(eleveId: f.id, formatDate: _date),
        SectionJournalDossier(eleveId: f.id, formatDate: _dateHeure),
      ],
    );
    final Widget annexe = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _SectionFamille(fiche: f),
        Ecart.vXxl,
        _SectionClasse(fiche: f),
        // CY-E1 : les regles de l'eleve, sorties de l'ancienne page « Demandes
        // et regles », s'ouvrent ici.
        Ecart.vMd,
        LienFleche(
          key: const ValueKey<String>('fiche-eleve-regles'),
          libelle: t.cy.regles.lien,
          onPress: () => unawaited(
            AppBottomSheet.ouvrir<void>(
              context,
              titre: t.cy.regles.titre(
                dePrenom: deDevant(f.prenom ?? f.libelle),
              ),
              libelleFermer: t.cy.regles.fermer,
              constructeur: (BuildContext _) =>
                  FeuilleRegles(profilId: f.id, prenom: f.prenom ?? f.libelle),
            ),
          ),
        ),
        // Tous ses papiers (carte, fiche, certificat), sur une seule page.
        LienCarteMembre(
          personneId: f.id,
          onPress: () =>
              context.push(RoutesGestionEleves.carteMembrePour(f.id)),
        ),
        Ecart.vXxl,
        _SectionPresences(fiche: f),
        Ecart.vXxl,
        _SectionCompte(fiche: f),
      ],
    );
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: FicheEleveDirectionPage.largeurMax,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _Entete(fiche: f),
            Ecart.vLg,
            TeteDossier(fiche: f),
            Ecart.vXxl,
            ColonnesFiche(principal: principal, annexe: annexe),
          ],
        ),
      ),
    );
  }
}

/// La date et l'heure d'un geste du journal.
String _dateHeure(DateTime d) =>
    t.commun.formats.dateHeure(date: _date(d), heure: heureMinute(d));

String _date(DateTime d) =>
    enTeteArabe(
      t.commun.dates.jourDate(
        jour: t.commun.dates.jours[d.weekday - 1],
        numero: d.day,
        mois: t.commun.dates.mois[d.month - 1],
      ),
    ) +
    LibellesGroupe.insecable(' ${d.year}');

/// Une ligne cle / valeur d'une carte ; `null` ou vide : la ligne n'existe pas.
Widget? _ligne(String cle, String? valeur, {bool chiffres = false}) =>
    valeur == null || valeur.trim().isEmpty
    ? null
    : Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: LigneCleValeur(cle: cle, valeur: valeur, chiffres: chiffres),
      );

/// Une section : son titre, puis une seule carte a lignes fines.
class _Section extends StatelessWidget {
  const _Section({
    required this.nom,
    required this.titre,
    required this.lignes,
    this.vide,
    this.pied,
  });

  final String nom;
  final String titre;

  /// Les lignes ; les `null` sont ecartes.
  final List<Widget?> lignes;

  /// La phrase quand il n'y a aucune ligne.
  final String? vide;

  /// Ce qui suit la carte (un lien).
  final Widget? pied;

  @override
  Widget build(BuildContext context) {
    final List<Widget> visibles = <Widget>[for (final Widget? l in lignes) ?l];
    final TextTheme textes = Theme.of(context).textTheme;
    return KeyedSubtree(
      key: FicheEleveDirectionPage.cleSection(nom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: titre),
          Ecart.vSm,
          if (visibles.isEmpty)
            Text(
              vide ?? t.admissions.reponses.nonRenseigne,
              style: AppPalette.of(context).inkMuted
                  .applyTo(textes.bodyMedium ?? const TextStyle()),
            )
          else
            CarteLignes(lignes: visibles),
          if (pied case final Widget p) ...<Widget>[Ecart.vMd, p],
        ],
      ),
    );
  }
}

class _Entete extends StatelessWidget {
  const _Entete({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context) {
    final FicheEleveDirection f = fiche;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String prenom = f.prenom ?? '';
    final String nom = f.libelle.isEmpty ? isolerSens(f.matricule) : f.libelle;
    final String? tranche = _libelleTranche(f);
    final (String, TonEtat) etat = _etatCompte(f.etatCompte);
    return KeyedSubtree(
      key: FicheEleveDirectionPage.cleEntete,
      child: SurfaceFiche(
        child: Wrap(
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.lg,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            AvatarNom.enLigne(
              prenom: prenom,
              avatar: PhotoEleve(
                prenom: prenom,
                cleAvatar: null,
                personneId: f.id,
                diametre: AppAvatar.grand,
              ),
              nom: nom,
              role: tranche,
              diametre: AppAvatar.grand,
              ecart: AppSpacing.lg,
              styleNom: palette.inkStrong.applyTo(
                textes.titleLarge ?? const TextStyle(),
              ),
              styleRole: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            StatusPill(libelle: etat.$1, ton: etat.$2),
            MenuCorrectionsDossier(fiche: f),
            MenuSuppressionDossier(fiche: f),
            // La photo, corrigee avec un motif, et qui l'a changee, ecrit sur
            // l'objet.
            ChangerPhotoDossier(eleveId: f.id),
          ],
        ),
      ),
    );
  }
}

String? _libelleTranche(FicheEleveDirection f) {
  final int? age = f.admission?.age;
  return switch (f.tranche) {
    'enfant' =>
      age == null
          ? t.admin.comptes.trancheEnfant
          : LibellesGroupe.insecable(
              t.admin.ficheEleve.identite.ageEnfant(age: age),
            ),
    'adulte' => t.admin.comptes.trancheAdulte,
    _ => null,
  };
}

(String, TonEtat) _etatCompte(String etat) => switch (etat) {
  'active' => (t.admin.comptes.etatActif, TonEtat.succes),
  'pending_kyc' => (t.admin.comptes.etatEnAttente, TonEtat.avertissement),
  'provisional_active' => (t.admin.comptes.etatProvisoire, TonEtat.neutre),
  'disabled' => (t.admin.comptes.etatSuspendu, TonEtat.alerte),
  _ => (t.admin.comptes.etatInconnu, TonEtat.neutre),
};

/// « Details » : ferme par defaut ; un bouton qui porte son verbe l'ouvre («
/// Afficher les details ») ou le ferme. Ouvrir ne lit rien de plus : la fiche
/// est deja lue.
class _Details extends StatefulWidget {
  const _Details({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  bool _ouvert = false;

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.details;
    return KeyedSubtree(
      key: FicheEleveDirectionPage.cleSection('details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            expanded: _ouvert,
            child: SectionHeader(
              titre: k.titre,
              libelleAction: _ouvert ? k.masquer : k.afficher,
              onAction: () => setState(() => _ouvert = !_ouvert),
            ),
          ),
          Depliant(
            child: _ouvert
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _SectionIdentite(fiche: widget.fiche),
                      Ecart.vXxl,
                      _SectionAdmission(fiche: widget.fiche),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _SectionIdentite extends StatelessWidget {
  const _SectionIdentite({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context) {
    final FicheEleveDirection f = fiche;
    final k = t.admin.ficheEleve.identite;
    final bool masquee = f.prenom == null && f.nom == null;
    final bool adulte = f.tranche == 'adulte';
    return _Section(
      nom: 'identite',
      titre: k.titre,
      lignes: <Widget?>[
        _ligne(k.prenom, f.prenom),
        _ligne(k.nom, f.nom),
        _ligne(k.matricule, isolerSens(f.matricule), chiffres: true),
        _ligne(k.age, _libelleTranche(f)),
        _ligne(k.genre, libelleGenreReponse(f.genre, adulte: adulte)),
        _ligne(
          k.langueCours,
          f.langueCours == null
              ? null
              : libelleLangueDemandee(_codeLangue(f.langueCours!)),
        ),
        _ligne(k.langueCompte, _langueCompte(f.langueCommunication)),
        if (masquee)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(k.masquee),
          ),
      ],
      // La langue de cours, corrigee avec un motif.
      pied: CorrigerLangueDossier(fiche: f),
    );
  }
}

/// Les codes de langue de cours du profil (`francais`, `english`) sont ceux de
/// l'onboarding ; `libelleLangueDemandee` lit `fr` et `en` pour la demande.
String _codeLangue(String code) => switch (code) {
  'francais' => 'fr',
  'english' => 'en',
  _ => code,
};

String? _langueCompte(String? code) => switch (code) {
  'fr' => nomLangue('francais'),
  'en' => nomLangue('english'),
  'ar' => nomLangue('ar'),
  _ => null,
};

class _SectionAdmission extends StatelessWidget {
  const _SectionAdmission({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context) {
    final AdmissionFiche? a = fiche.admission;
    final r = t.admissions.reponses;
    final k = t.admin.ficheEleve.admission;
    if (a == null || a.vide) {
      return _Section(
        nom: 'admission',
        titre: k.titre,
        lignes: const <Widget?>[],
        vide: k.aucune,
      );
    }
    final NiveauDeclare? niveau = NiveauDeclare.depuisSql(a.niveau);
    final bool lit =
        a.niveau == 'lecture_courante' || a.niveau == 'memorisation_partielle';
    final QuantiteMemorisee? quantite = QuantiteMemorisee.depuisSql(a.memorise);
    final bool priere = a.objectif == 'priere_invocations';
    final ObjectifApprentissage? objectif = ObjectifApprentissage.depuisSql(
      a.objectif,
    );
    final List<String> moments = <String>[
      for (final String m in a.moments)
        if (libelleMomentReponse(m) case final String l) l,
    ];
    return _Section(
      nom: 'admission',
      titre: k.titre,
      lignes: <Widget?>[
        _ligne(r.niveau, niveau == null ? null : libelleNiveau(niveau)),
        if (lit)
          _ligne(r.lecture, libelleLectureReponse(a.riwaya, a.riwayaAutre)),
        _ligne(r.memorise, quantite == null ? null : libelleQuantite(quantite)),
        _ligne(
          r.juz,
          a.juz.isEmpty
              ? null
              : (<int>[...a.juz]..sort())
                    .map((int n) => t.onboarding.detail.juz(n: n))
                    .join(', '),
        ),
        _ligne(
          r.sourates,
          a.sourates.isEmpty ? null : a.sourates.map(nomSourate).join(', '),
        ),
        _ligne(
          r.objectif,
          priere
              ? t.onboarding.recap.objectifs.priere
              : (objectif == null ? null : libelleObjectif(objectif)),
        ),
        _ligne(r.moments, moments.isEmpty ? null : moments.join(', ')),
        _ligne(r.langue, libelleLangueDemandee(a.langue)),
        _ligne(r.langueSecours, libelleLangueDemandee(a.langueSecours)),
        if (a.langueAutre case final String autre when autre.isNotEmpty)
          _ligne(r.langueAutre, isolerSens(autre)),
        _ligne(r.source, libelleSourceReponse(a.source)),
      ],
    );
  }
}

class _SectionProgression extends ConsumerWidget {
  const _SectionProgression({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ProgressionFiche? p = fiche.progression;
    // Sans classe, la fiche ne porte pas de progression, mais l'etape posee a
    // la main existe : elle est lue ici, et la section ne dit jamais « aucune
    // etape » quand il y en a une.
    final String? etapeSansClasse = p == null
        ? ref.watch(faitsCorrectionsProvider(fiche.id)).value?.etapeEnCours
        : null;
    final k = t.admin.ficheEleve.progression;
    final String? rythme = switch (p?.rythme) {
      'dans_les_temps' => k.dansLesTemps,
      'au_dela_du_prevu' => k.auDelaDuPrevu,
      'date_limite_depassee' => t.suiviPedagogique.dateLimiteDepassee,
      _ => null,
    };
    return _Section(
      nom: 'progression',
      titre: k.titre,
      // L'eleve en classe n'est jamais dit « dans aucune classe ».
      vide: fiche.classes.isEmpty ? k.aucune : k.aucuneEnClasse,
      // L'etape definie a la main, dans le programme publie.
      pied: DefinirEtapeDossier(eleveId: fiche.id),
      lignes: p == null
          ? <Widget?>[_ligne(k.etape, etapeSansClasse)]
          : <Widget?>[
              _ligne(k.etape, p.etape),
              _ligne(k.depuis, p.depuis == null ? null : _date(p.depuis!)),
              _ligne(
                k.dateLimite,
                p.dateLimite == null ? null : _date(p.dateLimite!),
              ),
              _ligne(k.rythme, rythme),
            ],
    );
  }
}

class _SectionFamille extends StatelessWidget {
  const _SectionFamille({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context) {
    final TuteurFiche? tu = fiche.tuteur;
    final k = t.admin.ficheEleve.famille;
    if (tu == null) {
      return _Section(
        nom: 'famille',
        titre: k.titre,
        lignes: const <Widget?>[],
        vide: k.sansTuteur,
      );
    }
    return _Section(
      nom: 'famille',
      titre: k.titre,
      lignes: <Widget?>[
        _ligne(k.tuteur, tu.libelle.isEmpty ? k.tuteurMasque : tu.libelle),
        _ligne(
          k.courriel,
          tu.courriel == null ? null : isolerSens(tu.courriel!),
        ),
        _ligne(
          k.telephone,
          tu.telephone == null ? null : isolerSens(tu.telephone!),
          chiffres: true,
        ),
        LigneWhatsappDirection(
          cible: (candidatureId: null, profilId: tu.id),
          // « Ecrire avec un modele » pour cet eleve.
          eleveId: fiche.id,
        ),
      ],
      pied: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          // La famille elle-meme, par son identifiant, jamais la liste des
          // familles.
          if (fiche.foyerId case final String foyer)
            ActionPrincipale(
              libelle: k.ouvrir,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () =>
                  context.push(RoutesGestionEleves.famillePour(foyer)),
            ),
          LienEcrireEmail(foyerId: fiche.foyerId, nomFamille: tu.nom ?? ''),
        ],
      ),
    );
  }
}

class _SectionClasse extends ConsumerWidget {
  const _SectionClasse({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<ClasseFiche> classes = fiche.classes;
    final k = t.admin.ficheEleve.classe;
    // L'heure de la personne d'abord, « Heure de La Mecque » en second, jamais
    // l'heure enregistree brute.
    final Map<String, FuseauVu?> fuseaux = fuseauxDesCreneaux(
      ref,
      classes.map((ClasseFiche c) => c.fuseau),
    );
    final List<Widget?> lignes = <Widget?>[];
    for (final ClasseFiche c in classes) {
      lignes
        ..add(_ligne(k.titre, c.libelle))
        ..add(
          _ligne(
            k.enseignant,
            c.enseignantId == null
                ? k.sansEnseignant
                : (c.enseignant.isEmpty ? null : c.enseignant),
          ),
        );
      for (final CreneauFiche cr in c.creneaux) {
        lignes.add(
          _ligne(
            k.horaire,
            libelleCreneauLu(fuseaux, (
              jour: cr.jour.clamp(1, 7),
              heure: cr.heure,
              fuseau: c.fuseau,
            ), minute: cr.minute),
            chiffres: true,
          ),
        );
      }
      if (c.depuis != null) {
        lignes.add(_ligne(k.depuis, _date(c.depuis!)));
      }
    }
    return _Section(
      nom: 'classe',
      titre: classes.length > 1 ? k.titrePlusieurs : k.titre,
      lignes: lignes,
      vide: k.aucune,
    );
  }
}

class _SectionPresences extends StatelessWidget {
  const _SectionPresences({required this.fiche});

  final FicheEleveDirection fiche;

  /// La meme phrase que l'Historique de la famille.
  static String _phrase(SeanceFiche s) {
    if (s.nonTenue) return t.historique.etat.nonTenu;
    return <String>[
      phrasePresenceFinie(
            s.mesure ?? _depuisEtat(s.etat),
            retardMinutes: s.retardMinutes,
            minutesConnectees: s.minutesConnectees,
            corrigePar: s.corrigePar,
          ) ??
          t.presence.inconnu,
      ?phraseCorrection(s.corrigePar),
    ].join(' · ');
  }

  /// Un serveur plus ancien ne rend que l'etat de la salle.
  static PresenceTemps _depuisEtat(String etat) =>
      switch (FichePartage.presenceDepuis(etat)) {
        PresenceFiche.presente ||
        PresenceFiche.enRetard => PresenceTemps.presente,
        PresenceFiche.partielle => PresenceTemps.partielle,
        PresenceFiche.absente => PresenceTemps.absente,
        PresenceFiche.excusee => PresenceTemps.excusee,
        null => PresenceTemps.inconnue,
      };

  @override
  Widget build(BuildContext context) {
    final PresencesFiche p = fiche.presences;
    final k = t.admin.ficheEleve.presences;
    if (p.total == 0 && p.dernieres.isEmpty) {
      return _Section(
        nom: 'presences',
        titre: k.titre,
        lignes: const <Widget?>[],
        vide: k.aucune,
      );
    }
    return _Section(
      nom: 'presences',
      titre: k.titre,
      lignes: <Widget?>[
        _ligne(k.seances, '${p.total}', chiffres: true),
        _ligne(k.presents, '${p.presents}', chiffres: true),
        _ligne(k.retards, '${p.retards}', chiffres: true),
        if (p.partiels case final int n)
          _ligne(t.historique.seance.presencePartielle, '$n', chiffres: true),
        _ligne(k.absents, '${p.absents}', chiffres: true),
        _ligne(k.excuses, '${p.excuses}', chiffres: true),
        for (final SeanceFiche s in p.dernieres)
          _ligne(_date(s.debut), _phrase(s)),
      ],
    );
  }
}

class _SectionCompte extends StatelessWidget {
  const _SectionCompte({required this.fiche});

  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context) {
    final FicheEleveDirection f = fiche;
    final k = t.admin.ficheEleve.compte;
    return _Section(
      nom: 'compte',
      titre: k.titre,
      lignes: <Widget?>[
        _ligne(k.etat, _etatCompte(f.etatCompte).$1),
        _ligne(k.inscritLe, f.inscritLe == null ? null : _date(f.inscritLe!)),
        _ligne(
          k.accesJusquAu,
          f.accesJusquAu == null ? null : _date(f.accesJusquAu!),
        ),
      ],
    );
  }
}
