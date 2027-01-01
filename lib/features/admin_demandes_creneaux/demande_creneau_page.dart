/// CY-E2 (03/12/2026) : une demande de creneau en entier, pour la direction
/// (`docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md`,
/// `docs/current/RESTE-A-FAIRE-2026-12-01.md` §1, points 2, 3, 5 et 6).
///
/// Directeur, 01/12/2026 : « quand je clique sur la notif [...] ça ne permet
/// pas de visualiser totalement ». La notification d'une seule demande et la
/// ligne de la liste ouvrent cette page ; elle remplace la feuille « Voir la
/// demande » de CY-E1, supprimee dans la meme PR (une page par chose).
///
/// Ce qu'elle montre, lu en UN appel (`demande_creneau_direction`, CY-S2) :
/// l'enfant (photo, age, genre, niveau, matricule), la famille (titulaire,
/// langue, fuseau, contact quand le droit l'ouvre), le creneau chez la
/// famille et a Paris, l'origine, la reponse a un autre creneau propose,
/// les demandes du meme creneau face au seuil, ce qui a deja ete fait, et les
/// gestes que le serveur permet. Les liens vers le dossier de l'eleve et la
/// page de la famille ne sont rendus que si le serveur les donne (droit
/// `eleves.voir`).
///
/// Le geste juste selon l'origine, decide par le serveur : « Inviter a
/// choisir dans la vitrine » pour une demande d'avant la vitrine ; jamais
/// « Creer la classe » pour une famille seule ; « Creer la classe avec ces
/// demandes » seulement quand le creneau a assez de demandes, de plusieurs
/// familles (`creer_possible`).
///
/// LOT 4 (directeur, 13/12/2026 ; CONTRAT-COMPORTEMENT-2026-12-13 §1) :
/// ouvrir une demande ne l'ecrit plus. « Prendre en charge » est le bouton
/// plein de la page tant qu'elle est a traiter ; l'etat se lit ensuite sur la
/// demande, en une phrase (qui, depuis quand), et l'avis en haut le redit
/// (§2). Si le serveur ne repond pas a temps : « Resultat inconnu », avec
/// « Verifier la demande ». Consigne 29 du directeur (03/12/2026) : la page ne
/// relit jamais seule ; elle relit une fois apres un geste.
///
/// Etats : chargement (`Skeleton`), contenu, introuvable (`EmptyState`),
/// erreur (« Reessayer »), droit manquant (`EtatSysteme`), hors ligne
/// (`EtatSansDonnees`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/texte_sans_coupure.dart'
    show nombresLiesAuMotSuivant;
import '../../core/candidature/port_candidatures_direction.dart'
    show capacitesCandidaturesProvider;
import '../../core/finance/format_montant.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/gestion_eleves/port_vitrine_direction.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours, NiveauDeclare;
import '../../core/offres/service_offres.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart' show Routes;
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/creneau_chez_moi.dart'
    show fuseauxDesCreneaux;
import '../../core/tc_horloge/mon_horloge.dart' show chezMoi;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart';
import '../admin_candidatures/adresse_candidatures.dart'
    show vueEntretiensPremier;
import '../admin_regroupements/apercu_vitrine_feuille.dart';
import '../foyer/photo_eleve.dart';
import '../parcours_offres/libelles_parcours.dart' show libelleNiveau;
import '../suivi_foyer/filtres_historique.dart' show heureMinute;
import 'demande_entiere.dart';
import 'dossier_creneau.dart' show phraseEnseignantsCreneau;
import 'feuille_contre_proposer.dart';
import 'feuille_creer_classe.dart';
import 'feuille_creer_individuel.dart';
import 'feuilles_demande.dart';
import 'libelles_demandes_creneaux.dart';
import 'routes_demandes_creneaux.dart';

/// Le geste mis en avant, le seul bouton plein de la page (K-56).
enum _GestePrincipal {
  prendre,
  creer,
  creerIndividuel,
  inviter,
  placer,
  proposer,
}

/// Le geste du serveur qui cree le cours individuel d'une demande.
const String _gesteIndividuel = 'creer_cours_individuel_depuis_demande';

/// La page d'une demande de creneau.
class DemandeCreneauPage extends ConsumerStatefulWidget {
  /// Cree la page de la demande [demandeId].
  const DemandeCreneauPage({required this.demandeId, super.key});

  /// L'identifiant de la demande (de creneau, ou d'avant la vitrine).
  final String demandeId;

  /// En deca, une seule colonne (la meme largeur que la page d'une famille).
  static const double largeurDeuxColonnes = 900;

  @override
  ConsumerState<DemandeCreneauPage> createState() => _EtatDemandePage();
}

class _EtatDemandePage extends ConsumerState<DemandeCreneauPage> {
  /// La cle d'idempotence de la prise en charge, gardee pour la page : un
  /// second toucher, ou « Verifier », ne peut pas la faire deux fois.
  final String _clePrise = const Uuid().v4();
  bool _priseEnCours = false;

  /// « Placer dans la classe choisie » attend le serveur (une inscription) :
  /// son bouton ou son lien montre l'anneau, et un second toucher n'envoie
  /// rien.
  bool _placementEnCours = false;

  /// Vrai quand la prise en charge n'a pas repondu a temps.
  bool _priseInconnue = false;

  /// Une relecture, apres un geste seulement (jamais en boucle).
  void _relire() {
    ref
      ..invalidate(demandeEntiereProvider(widget.demandeId))
      ..invalidate(nombreDemandesCreneauxATraiterProvider);
  }

  // H19-G (direction S2-1) : le retour commun.
  void _retourListe() => retourBureau(
    context,
    repli: '${RoutesDemandesCreneaux.liste}?vue=une_par_une',
  );

  void _apresGeste(String? retour) {
    if (retour == null || !mounted) return;
    ref.read(avisEphemereProvider.notifier).reussite(retour);
    _relire();
  }

  /// Un refus : le bouton revient a son etat ; l'avis en haut dit la cause et
  /// reste jusqu'a ce qu'on le ferme.
  void _apresEchec(Object e) {
    if (!mounted) return;
    ref.read(avisEphemereProvider.notifier).echec(messageEchec(e));
  }

  /// « Prendre en charge », par son bouton seulement.
  Future<void> _prendre(LigneDemandeCreneau l) async {
    if (_priseEnCours) return;
    setState(() {
      _priseEnCours = true;
      _priseInconnue = false;
    });
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .prendreEnCharge(l.id, cle: _clePrise);
      _apresGeste(t.cy.detail.prise);
    } on GesteRefuse catch (e) {
      _apresEchec(e);
    } on CapaciteManquante catch (e) {
      _apresEchec(e);
    } on Object {
      // Ni oui ni non : le resultat est inconnu, on le dit sur le bouton.
      if (mounted) setState(() => _priseInconnue = true);
    } finally {
      if (mounted) setState(() => _priseEnCours = false);
    }
  }

  /// « Verifier la demande » apres un resultat inconnu : une relecture.
  void _verifier() {
    setState(() => _priseInconnue = false);
    _relire();
  }

  Future<void> _placer(LigneDemandeCreneau l) async {
    if (_placementEnCours) return;
    setState(() => _placementEnCours = true);
    try {
      await ref
          .read(portVitrineDirectionProvider)
          .placer(l.id, motif: t.cy.placer.motif, cle: const Uuid().v4());
      _apresGeste(t.cy.placer.fait);
    } on Object catch (e) {
      _apresEchec(e);
    } finally {
      if (mounted) setState(() => _placementEnCours = false);
    }
  }

  /// L'etat d'une lecture en echec : droit manquant, hors ligne ; sinon
  /// l'echec par defaut du bloc (« Reessayer »).
  Widget? _erreur(Object erreur, VoidCallback? reessayer) {
    if (erreur is PostgrestException && erreur.code == '42501') {
      return EtatSysteme(
        key: const ValueKey<String>('cy-detail-droit'),
        nature: NatureEtat.accesRefuse,
        phrase: t.cy.droit,
      );
    }
    if (ref.read(horsLigneProvider).value ?? false) {
      return EtatSansDonnees(
        key: const ValueKey<String>('cy-detail-sans-donnees'),
        quoi: t.cy.detail.sansDonnees,
        onAction: reessayer,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<DemandeEntiere?> lue = ref.watch(
      demandeEntiereProvider(widget.demandeId),
    );
    final DemandeEntiere? d = lue.value;
    return PageShell(
      key: ValueKey<String>('cy-detail-page-${widget.demandeId}'),
      titre: d == null
          ? t.cy.titre
          : t.cy.detail.titre(dePrenom: deDevant(prenomEleve(d.ligne))),
      sousTitre: t.cy.detail.contexte,
      onRetour: _retourListe,
      child: BlocAsynchrone<DemandeEntiere?>(
        valeur: lue,
        squelette: const Skeleton.liste(lignes: 5),
        onReessayer: () =>
            ref.invalidate(demandeEntiereProvider(widget.demandeId)),
        erreurVersEtat: _erreur,
        construire: (DemandeEntiere? d) {
          if (d == null) {
            return EmptyState(
              key: const ValueKey<String>('cy-detail-introuvable'),
              message: t.cy.detail.introuvable,
              icone: AppIcons.rienAAfficher,
              // La direction peut agir : revenir a la liste des demandes.
              libelleAction: t.cy.detail.retour,
              onAction: _retourListe,
            );
          }
          return _contenu(d);
        },
      ),
    );
  }

  // --- La composition -------------------------------------------------------

  Widget _contenu(DemandeEntiere d) {
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final Widget creneau = _carteCreneau(d, lues);
    final Widget eleve = _carteEleve(d, lues);
    final Widget famille = _carteFamille(d, lues);
    final Widget? groupe = d.ligne.origine == OrigineDemande.demande
        ? _carteGroupe(d)
        : null;
    final Widget historique = _carteHistorique(d);
    final Widget gestes = _carteGestes(d);
    // Ordinateur : la demande a gauche, les gestes, l'eleve et la famille
    // dans le volet ; jamais une colonne de telephone etiree. Etroit : la
    // demande, puis l'eleve et la famille, puis les gestes en bas (K-56).
    return LayoutBuilder(
      key: ValueKey<String>('cy-detail-${d.ligne.id}'),
      builder: (BuildContext _, BoxConstraints c) {
        if (c.maxWidth < DemandeCreneauPage.largeurDeuxColonnes) {
          return PileCartes(
            children: <Widget>[
              creneau,
              eleve,
              famille,
              ?groupe,
              historique,
              gestes,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: PileCartes(
                children: <Widget>[creneau, ?groupe, historique],
              ),
            ),
            Ecart.hXl,
            SizedBox(
              width: AppPage.largeurVolet,
              child: PileCartes(children: <Widget>[gestes, eleve, famille]),
            ),
          ],
        );
      },
    );
  }

  TextStyle _muet(BuildContext c) =>
      AppPalette.of(c).inkMuted
          .applyTo(Theme.of(c).textTheme.bodyMedium ?? const TextStyle());

  // --- Le creneau demande ---------------------------------------------------

  Widget _carteCreneau(DemandeEntiere d, List<LangueCours> lues) {
    final LigneDemandeCreneau l = d.ligne;
    fuseauxDesCreneaux(ref, <String>[?l.fuseauFamille]);
    final k = t.cy.ligne;
    final String creneau = l.creneauParis.isEmpty && l.creneauFamille.isEmpty
        ? k.aucunCreneau
        : creneauDeuxHeures(l.creneauFamille, l.fuseauFamille, paris: l.creneauParis);
    return AppCard(
      key: const ValueKey<String>('cy-detail-creneau'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: t.cy.detail.creneau),
          Ecart.vSm,
          StatusPill(
            key: const ValueKey<String>('cy-detail-etat'),
            libelle: etatEnMots(l.etat),
            ton: switch (l.etat) {
              EtatCycle.aTraiter => TonEtat.avertissement,
              EtatCycle.placee => TonEtat.succes,
              _ => TonEtat.neutre,
            },
          ),
          Ecart.vSm,
          Text(
            phraseEtatDemande(l),
            key: const ValueKey<String>('cy-detail-phrase-etat'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (l.attenteDepassee) ...<Widget>[
            Ecart.vSm,
            // RESTES-CL R-07b : le delai prevu est passe : l'icone et la
            // phrase, jamais la couleur seule.
            Semantics(
              liveRegion: true,
              child: Row(
                key: const ValueKey<String>('cy-detail-attente-depassee'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Icon(
                      AppIcons.avertissement.repos,
                      size: AppSpacing.lg,
                      color: AppPalette.of(context).inkAlert
                          .asIconTheme()
                          .color,
                    ),
                  ),
                  Ecart.hXs,
                  Flexible(
                    child: Text(
                      LibellesGroupe.insecable(
                        k.attenteDepassee(heures: '${d.alerteHeures}'),
                      ),
                      style: AppPalette.of(context).inkAlert.applyTo(
                        Theme.of(context).textTheme.bodyMedium ??
                            const TextStyle(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Ecart.vMd,
          LigneCleValeur(cle: k.creneau, valeur: creneau),
          if (d.aLaMinute) ...<Widget>[
            Ecart.vXs,
            Text(
              t.cy.detail.aLaMinute,
              key: const ValueKey<String>('cy-detail-a-la-minute'),
              style: _muet(context),
            ),
            Ecart.vSm,
          ],
          LigneCleValeur(cle: k.origine, valeur: sourceEnMots(l)),
          LigneCleValeur(cle: k.public, valeur: publicEnMots(l.public)),
          LigneCleValeur(cle: k.langue, valeur: langueEnMots(l.langue, lues)),
          if (l.creeLe case final DateTime le)
            LigneCleValeur(
              cle: t.cy.detail.recueCle,
              valeur: '${dateCourte(le)} · ${heureMinute(chezMoi(le))}',
            ),
          if (l.attenteMinutes != null)
            LigneCleValeur(
              cle: k.attente,
              valeur: attenteEnMots(l.attenteMinutes),
            ),
          if (d.proposition.isNotEmpty) ...<Widget>[
            LigneCleValeur(
              key: const ValueKey<String>('cy-detail-proposition'),
              cle: t.cy.detail.proposition,
              valeur: creneauEnMots(d.proposition),
            ),
            if (l.contreReponse == 'acceptee')
              Text(k.reponseAcceptee, style: _muet(context))
            else if (l.contreReponse == 'refusee')
              Text(k.reponseRefusee, style: _muet(context))
            else if (l.contreEcheance case final DateTime fin)
              Text(
                k.echeance(date: dateDansPhrase(fin)),
                style: _muet(context),
              ),
          ],
          if (l.raison case final String r when r.trim().isNotEmpty)
            LigneCleValeur(cle: t.cy.detail.raison, valeur: r),
        ],
      ),
    );
  }

  // --- L'eleve --------------------------------------------------------------

  String? _genre(DemandeEntiere d) {
    final g = t.cy.detail.genres;
    final bool adulte = d.ligne.public.typePublic == 'adulte';
    return switch (d.genre) {
      'male' => adulte ? g.homme : g.garcon,
      'female' => adulte ? g.femme : g.fille,
      _ => null,
    };
  }

  Widget _carteEleve(DemandeEntiere d, List<LangueCours> lues) {
    final LigneDemandeCreneau l = d.ligne;
    final k = t.cy.detail;
    final String prenom = prenomEleve(l);
    final NiveauDeclare? niveau = NiveauDeclare.depuisSql(d.niveau);
    final String langue = langueEnMots(d.langueCours ?? l.langue, lues);
    final String? genre = _genre(d);
    final String tranche = publicEnMots(l.public);
    return AppCard(
      key: const ValueKey<String>('cy-detail-eleve'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.eleve),
          Ecart.vSm,
          // La photo n'est demandee que si le serveur dit qu'elle existe :
          // aucune lecture pour rien (consigne 29).
          AvatarNom.enLigne(
            prenom: prenom,
            nom: nomEleve(l),
            role: l.matricule == null ? null : enTeteArabe(l.matricule!),
            diametre: AppAvatar.moyen,
            avatar: d.photo && l.eleveId.isNotEmpty
                ? PhotoEleve(
                    prenom: prenom,
                    cleAvatar: null,
                    personneId: l.eleveId,
                    diametre: AppAvatar.moyen,
                  )
                : null,
          ),
          Ecart.vMd,
          if (d.age case final int age)
            LigneCleValeur(
              cle: k.ageCle,
              valeur: LibellesGroupe.insecable(k.age(n: age)),
            ),
          if (genre != null) LigneCleValeur(cle: k.genre, valeur: genre),
          if (tranche.isNotEmpty)
            LigneCleValeur(cle: k.tranche, valeur: tranche),
          if (niveau != null)
            LigneCleValeur(cle: k.niveau, valeur: libelleNiveau(niveau)),
          if (langue.isNotEmpty)
            LigneCleValeur(cle: k.langueCours, valeur: langue),
          if (d.dossierEleve case final String id) ...<Widget>[
            Ecart.vSm,
            LienFleche(
              key: const ValueKey<String>('cy-detail-dossier-eleve'),
              libelle: t.cy.actions.dossier,
              onPress: () => unawaited(
                GoRouter.of(context).push(RoutesGestionEleves.elevePour(id)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- La famille -----------------------------------------------------------

  Widget _carteFamille(DemandeEntiere d, List<LangueCours> lues) {
    final k = t.cy.detail;
    final TitulaireDemande? tit = d.titulaire;
    final String langue = langueEnMots(tit?.langue, lues);
    return AppCard(
      key: const ValueKey<String>('cy-detail-famille'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.famille),
          Ecart.vSm,
          if (d.ligne.titulaire case final String nom)
            LigneCleValeur(cle: k.titulaire, valeur: nom),
          if (langue.isNotEmpty)
            LigneCleValeur(cle: k.langueFamille, valeur: langue),
          if (d.fuseauFamille case final String f)
            LigneCleValeur(cle: k.fuseau, valeur: villeDuFuseauLibelle(f)),
          if (!d.contactPermis)
            Text(
              k.contactReserve,
              key: const ValueKey<String>('cy-detail-contact-reserve'),
              style: _muet(context),
            )
          else if (tit?.courriel == null && tit?.id == null)
            Text(k.contactAucun, style: _muet(context))
          else ...<Widget>[
            if (tit?.courriel case final String c)
              LigneCleValeur(cle: k.courriel, valeur: enTeteArabe(c)),
            // Le composant WhatsApp unique, avec ses gestes, numero connu ou
            // non.
            if (tit?.id case final String id)
              LigneWhatsappDirection(
                cible: (candidatureId: null, profilId: id),
                retrait: false,
              ),
          ],
          if (d.dossierFamille case final String id) ...<Widget>[
            Ecart.vSm,
            LienFleche(
              key: const ValueKey<String>('cy-detail-dossier-famille'),
              libelle: k.dossierFamille,
              onPress: () => unawaited(
                GoRouter.of(context).push(RoutesGestionEleves.famillePour(id)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- Les demandes du meme creneau -----------------------------------------

  /// Le cours individuel demande, a la place du creneau partage : ce que la
  /// famille a lu.
  Widget _carteIndividuel(DemandeEntiere d, CoursIndividuelDemande c) =>
      AppCard(
        key: const ValueKey<String>('cy-detail-individuel'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SectionHeader(titre: t.choixCours.individuel),
            Ecart.vSm,
            LigneCleValeur(
              cle: t.choixCours.recapSeances,
              valeur: t.choixCours.seances(
                n: c.seancesSemaine,
                minutes: c.dureeMinutes,
              ),
            ),
            LigneCleValeur(
              cle: t.cy.individuel.prixCours,
              valeur: t.choixCours.prixMois(prix: formaterMontant(c.prix)),
            ),
            LigneCleValeur(
              cle: t.cy.creneau.enseignants,
              valeur: phraseEnseignantsCreneau(
                d.enseignantsActifs,
                candidats: d.candidatsARecevoir,
              ),
            ),
            if (d.attendUnEntretien) const _LienEntretiensPremier(),
          ],
        ),
      );

  Widget _carteGroupe(DemandeEntiere d) {
    if (d.ligne.individuel case final CoursIndividuelDemande c) {
      return _carteIndividuel(d, c);
    }
    final k = t.cy.detail;
    final CreneauDuGroupe? g = d.groupe;
    return AppCard(
      key: const ValueKey<String>('cy-detail-groupe'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.groupe),
          Ecart.vSm,
          if (g == null)
            Text(k.sansGroupe, style: _muet(context))
          else ...<Widget>[
            LigneCleValeur(
              key: const ValueKey<String>('cy-detail-groupe-nb'),
              cle: t.cy.creneau.demandes,
              valeur:
                  // LOT1-A : chaque nombre reste avec son mot (« 2 familles »).
                  nombresLiesAuMotSuivant(
                    '${t.cy.creneau.nbSurSeuil(nb: '${g.nbDemandes}', seuil: '${g.seuil}')} · ${k.familles(n: g.familles)}',
                  ),
            ),
            LigneCleValeur(
              cle: t.cy.creneau.enseignants,
              // La meme phrase que la liste et le dossier du creneau.
              valeur: phraseEnseignantsCreneau(
                d.enseignantsActifs,
                candidats: d.candidatsARecevoir,
              ),
            ),
            if (d.attendUnEntretien) const _LienEntretiensPremier(),
            LigneCleValeur(
              cle: t.cy.creneau.places,
              valeur: '${d.placesRestantes}',
              chiffres: true,
            ),
            Ecart.vXs,
            Text(
              g.creerPossible && d.enseignantsActifs <= 0
                  ? t.cy.creneau.seuilAtteint
                  : g.creerPossible
                  ? k.creerPossible
                  : g.familles <= 1
                  ? k.uneFamille
                  : t.cy.creneau.enAttente,
              key: const ValueKey<String>('cy-detail-groupe-etat'),
              style: _muet(context),
            ),
            Ecart.vSm,
            for (final DemandeDuGroupe x in g.demandes)
              if (x.id == d.ligne.id)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(
                    k.cetteDemande(prenom: x.prenom ?? t.cy.ligne.sansNom),
                    key: ValueKey<String>('cy-detail-groupe-${x.id}'),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                )
              else
                LienFleche(
                  key: ValueKey<String>('cy-detail-groupe-${x.id}'),
                  libelle: x.creeLe == null
                      ? (x.prenom ?? t.cy.ligne.sansNom)
                      : t.cy.creneau.demandeDe(
                          prenom: x.prenom ?? t.cy.ligne.sansNom,
                          date: dateDansPhrase(x.creeLe!),
                        ),
                  onPress: () => unawaited(
                    GoRouter.of(context)
                        .push(RoutesDemandesCreneaux.demandePour(x.id)),
                  ),
                ),
            if (g.tronquees) Text(k.tronquees, style: _muet(context)),
          ],
        ],
      ),
    );
  }

  // --- Ce qui a deja ete fait -----------------------------------------------

  String _libelleGeste(String geste) {
    final h = t.cy.detail.hist;
    return switch (geste) {
      'envoyee' => h.envoyee,
      'prendre_en_charge' => h.prendreEnCharge,
      'contre_proposer' => h.contreProposer,
      'repondre_contre_proposition' => h.reponse,
      'fermer_demande' => h.fermer,
      'inviter_vitrine' => h.inviter,
      'placer_choix_classe' => h.placer,
      'creer_classe_depuis_demandes' => h.creerClasse,
      _gesteIndividuel => t.cy.individuel.fait,
      _ => h.autre,
    };
  }

  Widget _carteHistorique(DemandeEntiere d) {
    final k = t.cy.detail;
    final TextTheme textes = Theme.of(context).textTheme;
    return AppCard(
      key: const ValueKey<String>('cy-detail-historique'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.historique),
          for (final (int i, EvenementDemande e) in d.historique.indexed)
            Padding(
              key: ValueKey<String>('cy-detail-hist-$i'),
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(_libelleGeste(e.geste), style: textes.titleSmall),
                  Text(
                    <String>[
                      if (e.le case final DateTime le)
                        '${dateCourte(le)} · ${heureMinute(chezMoi(le))}',
                      if (e.parAgent)
                        k.histAgent
                      else if (e.par case final String par)
                        k.histPar(par: par),
                    ].join(' · '),
                    style: _muet(context),
                  ),
                  if (e.creneau.isNotEmpty)
                    Text(creneauEnMots(e.creneau), style: textes.bodyMedium),
                  if (e.reponse == 'acceptee')
                    Text(t.cy.ligne.reponseAcceptee, style: textes.bodyMedium)
                  else if (e.reponse == 'refusee')
                    Text(t.cy.ligne.reponseRefusee, style: textes.bodyMedium),
                  if (e.motif case final String m)
                    Text(m, style: textes.bodyMedium),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // --- Les gestes -----------------------------------------------------------

  /// Le geste mis en avant, d'apres ce que le serveur permet et l'origine.
  _GestePrincipal? _principal(DemandeEntiere d) {
    // Tant que personne ne la suit, le premier geste est de la prendre.
    if (d.ligne.etat == EtatCycle.aTraiter && d.peut('prendre_en_charge')) {
      return _GestePrincipal.prendre;
    }
    if (d.peut(_gesteIndividuel)) return _GestePrincipal.creerIndividuel;
    final CreneauDuGroupe? g = d.groupe;
    if (g != null &&
        g.creerPossible &&
        d.peut('creer_classe_depuis_demandes')) {
      return _GestePrincipal.creer;
    }
    if (d.ligne.origine == OrigineDemande.avantVitrine &&
        d.peut('inviter_vitrine')) {
      return _GestePrincipal.inviter;
    }
    if (d.peut('placer_choix_classe')) return _GestePrincipal.placer;
    if (d.peut('contre_proposer')) return _GestePrincipal.proposer;
    return null;
  }

  Widget _carteGestes(DemandeEntiere d) {
    final LigneDemandeCreneau l = d.ligne;
    final a = t.cy.actions;
    final _GestePrincipal? principal = _principal(d);

    Future<void> creer() async {
      final CreneauDuGroupe g = d.groupe!;
      _apresGeste(
        await ouvrirCreerClasse(
          context,
          groupe: g.versGroupe(
            l,
            enseignants: d.enseignantsDisponibles,
            actifs: d.enseignantsActifs,
            candidats: d.candidatsARecevoir,
            places: d.placesRestantes,
          ),
        ),
      );
    }

    Future<void> creerIndividuel() async =>
        _apresGeste(await ouvrirCreerIndividuel(context, ligne: l));
    Future<void> inviter() async => _apresGeste(
      await ouvrirGesteAMotif(
        context,
        ligne: l,
        geste: GesteAMotifDemande.inviter,
      ),
    );
    Future<void> proposer() async =>
        _apresGeste(await ouvrirContreProposer(context, ligne: l));

    // Les gestes secondaires : des liens avec fleche (K-56), dans l'ordre du
    // menu de la liste.
    final bool creerPermis =
        d.groupe != null &&
        d.groupe!.creerPossible &&
        d.peut('creer_classe_depuis_demandes');
    final List<Widget> liens = <Widget>[
      if (principal != _GestePrincipal.creerIndividuel &&
          d.peut(_gesteIndividuel))
        LienFleche(
          key: const ValueKey<String>('cy-detail-creer-individuel'),
          libelle: t.cy.individuel.creer,
          onPress: () => unawaited(creerIndividuel()),
        ),
      if (principal != _GestePrincipal.creer && creerPermis)
        LienFleche(
          key: const ValueKey<String>('cy-detail-creer'),
          libelle: t.cy.creneau.creer,
          onPress: () => unawaited(creer()),
        ),
      if (principal != _GestePrincipal.placer && d.peut('placer_choix_classe'))
        LienFleche(
          key: const ValueKey<String>('cy-detail-placer'),
          libelle: a.placer,
          enCours: _placementEnCours,
          onPress: () => unawaited(_placer(l)),
        ),
      if (principal != _GestePrincipal.proposer && d.peut('contre_proposer'))
        LienFleche(
          key: const ValueKey<String>('cy-detail-proposer'),
          libelle: a.proposer,
          onPress: () => unawaited(proposer()),
        ),
      if (principal != _GestePrincipal.inviter && d.peut('inviter_vitrine'))
        LienFleche(
          key: const ValueKey<String>('cy-detail-inviter'),
          libelle: a.inviter,
          onPress: () => unawaited(inviter()),
        ),
      if (l.eleveId.isNotEmpty)
        LienFleche(
          key: const ValueKey<String>('cy-detail-vitrine'),
          libelle: a.vitrine,
          onPress: () => unawaited(
            ApercuVitrineFeuille.ouvrir(
              context,
              eleveId: l.eleveId,
              prenom: prenomEleve(l),
            ),
          ),
        ),
    ];

    return AppCard(
      key: const ValueKey<String>('cy-detail-gestes'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: t.cy.detail.gestes),
          if (principal == null && liens.isEmpty && !d.peut('fermer_demande'))
            Text(t.cy.detail.aucunGeste, style: _muet(context)),
          // Au debut de la ligne, comme les autres liens de la page.
          for (final Widget lien in liens)
            Align(alignment: AlignmentDirectional.centerStart, child: lien),
          if (d.peut('fermer_demande')) ...<Widget>[
            Ecart.vSm,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                key: const ValueKey<String>('cy-detail-fermer'),
                libelle: a.fermer,
                niveau: NiveauAction.destructive,
                pleineLargeur: false,
                compacte: true,
                onPress: () async => _apresGeste(
                  await ouvrirGesteAMotif(
                    context,
                    ligne: l,
                    geste: GesteAMotifDemande.fermer,
                  ),
                ),
              ),
            ),
          ],
          if (_priseInconnue) ...<Widget>[
            Ecart.vMd,
            Semantics(
              liveRegion: true,
              child: Text(
                t.cy.detail.inconnu,
                key: const ValueKey<String>('cy-detail-inconnu'),
                style: AppPalette.of(context).inkAlert.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: const ValueKey<String>('cy-detail-verifier'),
                libelle: t.cy.detail.verifier,
                onPress: _verifier,
              ),
            ),
          ],
          if (principal != null) ...<Widget>[
            Ecart.vLg,
            // Le seul bouton plein de la page, en bas de sa carte, sur toute
            // sa largeur (K-56).
            ActionPrincipale(
              key: ValueKey<String>('cy-detail-principal-${principal.name}'),
              enCours: switch (principal) {
                _GestePrincipal.prendre => _priseEnCours,
                _GestePrincipal.placer => _placementEnCours,
                _ => false,
              },
              libelle: switch (principal) {
                _GestePrincipal.prendre => a.prendre,
                _GestePrincipal.creer => t.cy.creneau.creer,
                _GestePrincipal.creerIndividuel => t.cy.individuel.creer,
                _GestePrincipal.inviter => a.inviter,
                _GestePrincipal.placer => a.placer,
                _GestePrincipal.proposer => a.proposer,
              },
              onPress: () => unawaited(switch (principal) {
                _GestePrincipal.prendre => _prendre(l),
                _GestePrincipal.creer => creer(),
                _GestePrincipal.creerIndividuel => creerIndividuel(),
                _GestePrincipal.inviter => inviter(),
                _GestePrincipal.placer => _placer(l),
                _GestePrincipal.proposer => proposer(),
              }),
            ),
          ],
        ],
      ),
    );
  }
}

/// Seuls des candidats tiennent ce creneau : « Entretiens a faire en premier »
/// dit lequel recevoir.
class _LienEntretiensPremier extends ConsumerWidget {
  const _LienEntretiensPremier();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La capacite du serveur, celle de la page ou il mene ; pas lue, pas de
    // lien : il ouvrirait un refus.
    final bool peutLire =
        ref.watch(capacitesCandidaturesProvider).value?.peutLire ?? false;
    if (!peutLire) return const SizedBox.shrink();
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: LienFleche(
        key: const ValueKey<String>('cy-detail-entretiens-premier'),
        libelle: t.admin.candidatures.entretiensPremier.titre,
        onPress: () => unawaited(
          GoRouter.of(context).push(
            '${Routes.adminPersonnesCandidatures}?vue=$vueEntretiensPremier',
          ),
        ),
      ),
    );
  }
}
