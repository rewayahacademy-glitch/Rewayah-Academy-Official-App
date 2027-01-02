import 'package:flutter/material.dart';

import '../../core/accessibilite/signaler_manque.dart';
import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/salle_attente/ligne_absence_annoncee.dart';
import '../../core/salle_attente/ligne_enseignant_en_classe.dart';
import '../../core/salle_attente/ligne_remplacant_seance.dart';
import '../../core/tc_groupe/group_home_vm.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/emplacement_entree.dart';
import '../../core/tc_horloge/heure_double.dart';
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/video/pre_vol.dart' show seuleAvantSalleOuverte;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/skeleton.dart';
import '../acces_finance/bandeau_paiement_attendu.dart';
import '../cartes_eleve/carte_rendez_vous.dart';

/// La Session Card : le bloc dominant de l'Espace Classe.
///
/// Elle porte tout ce qui concerne le prochain rendez-vous, et **rien d'autre**
/// : la date, les deux horloges quand elles different, la duree, l'avis de
/// changement d'heure, le conseil d'appareil, puis **un seul emplacement
/// d'entree** (R4) calcule par [EmplacementEntree.pour].
///
/// - **aucun compte a rebours negatif** : en prolongation, « Temps prevu ecoule
/// » (R6) ;
/// - **aucune conversion de fuseau ici** : les heures arrivent deja rendues ;
/// - **aucune pastille de decompte en double, aucun bouton grise**.
class CarteSession extends StatefulWidget {
  /// Cree la Session Card.
  const CarteSession({
    required this.espace,
    required this.emplacement,
    super.key,
    this.onRejoindre,
    this.onReessayer,
    this.horsLigne = false,
    this.annulee = false,
    this.lectureEchouee = false,
    this.identite,
    this.actionHorsEntree,
    this.tutoiement = false,
    this.entreeRetiree = false,
    this.attenteEntree,
    this.seanceParServeur = false,
    this.refusEntree,
    this.numero,
    this.boutonEpingle = false,
    this.rendezVous,
  });

  /// Les accueils de l'eleve : l'heure en grand, puis ce qui se prepare. Nul :
  /// la carte de l'Espace Classe, inchangee.
  final RendezVousSeance? rendezVous;

  /// Vrai quand l'ecran porte « Rejoindre » lui-meme, epingle au-dessus de la
  /// barre du bas (telephone) : la carte garde la ligne d'etat, sans un second
  /// bouton.
  final bool boutonEpingle;

  /// Le rang de la seance dans la classe (« Seance 14 »), rendu par le serveur.
  /// Nul : la ligne n'est pas rendue.
  final int? numero;

  /// Vrai quand [onRejoindre] sait demander la seance au serveur (le
  /// concierge `seance_a_rejoindre`, B2.2 bis (b)) : une fenetre ouverte sans
  /// seance lisible garde alors son bouton, au lieu de la ligne « L'acces a
  /// la salle ne peut pas etre verifie ». Faux : rendu inchange.
  final bool seanceParServeur;

  /// La phrase dite sous le bouton apres un appui qui n'a pas pu entrer (le
  /// serveur n'a rendu aucune seance, ou l'a refusee). Le bouton reste
  /// actif : un nouvel appui redemande. Nulle : rien n'est dit.
  final String? refusEntree;

  /// L'entree ne peut pas encore aboutir alors que la fenetre est ouverte : «
  /// Rejoindre » reste present et actif, jamais grise ; l'appui dit cette
  /// phrase sous le bouton et l'annonce, sans entrer.
  final String? attenteEntree;

  /// Vrai quand l'acces de l'eleve connecte ferme ses seances : « Rejoindre »
  /// est retire de la carte, jamais grise, et l'hote dit pourquoi au-dessus
  /// (copie neutre). Les lignes d'etat (annulee, hors ligne, a venir) restent :
  /// seul le bouton part. [EmplacementEntree] n'est pas touche.
  final bool entreeRetiree;

  /// Vrai pour l'eleve mineur en Mode Accessibilite (MA4) : « Ton heure »,
  /// « Tu es dans la salle ». Faux partout ailleurs : un adulte, un tuteur ou
  /// un enseignant est vouvoye.
  final bool tutoiement;

  /// L'identite de la Classe posee au-dessus des heures ; nulle dans l'Espace
  /// Classe, qui la porte deja.
  final Widget? identite;

  /// Le bouton plein de la carte quand l'emplacement d'entree n'en est pas un
  /// (ligne d'etat, avec ou sans « Reessayer » secondaire) : jamais a cote de «
  /// Rejoindre » (R4). Accueil du Mode Accessibilite : « Voir ma classe », qui
  /// reste hors ligne : il mene aux seances deja lues, ou a l'erreur honnete
  /// avec « Reessayer ».
  final Widget? actionHorsEntree;

  /// L'Espace Groupe auquel elle appartient.
  final GroupHomeVM espace;

  /// L'emplacement d'entree (bouton « Rejoindre » ou ligne d'etat), calcule
  /// HORS de la carte par [emplacementPour] : par `entreeGroupeProvider` pour
  /// les ecrans de `LecteurGroupe`, sinon par l'ecran avec ses propres entrees.
  /// Obligatoire, sans repli : une carte ne calcule jamais seule son entree.
  /// `null` seulement sans horloge ni seance.
  final EmplacementEntree? emplacement;

  /// L'emplacement d'entree de [espace] : la seule fonction, pure, que
  /// lisent le provider, les ecrans et les tests. `null` sans horloge ou
  /// sans seance (la carte dit alors « aucune seance »).
  static EmplacementEntree? emplacementPour({
    required GroupHomeVM espace,
    bool horsLigne = false,
    bool annulee = false,
    bool lectureEchouee = false,
    bool seanceParServeur = false,
    bool tutoiement = false,
    bool enseignantEnClasse = false,
  }) {
    final SessionClockVM? horloge = espace.horloge;
    final OccurrenceSeance? occurrence = espace.identite.prochaineSeance;
    if (horloge == null || occurrence == null) return null;
    return EmplacementEntree.pour(
      role: roleEntree(espace.role),
      horloge: horloge,
      nomClasse: espace.identite.libelle,
      annulee: annulee,
      horsLigne: horsLigne,
      lectureEchouee: lectureEchouee,
      // Le tuteur n'entre pas : sa ligne d'etat ne depend pas de la seance
      // materialisee.
      accesInverifiable:
          espace.role != RoleEspaceGroupe.tuteur &&
          !seanceParServeur &&
          horloge.sessionId == null &&
          occurrence.sessionId == null,
      tutoiement: tutoiement,
      enseignantEnClasse: enseignantEnClasse,
    );
  }

  /// La seance dont l'eleve ou la famille veut savoir si l'enseignant est en
  /// classe : de l'ouverture de l'avant-salle a la fin. `null` sinon, et pour
  /// l'enseignant et la direction : rien n'est alors demande au serveur.
  static String? seanceASuivre(GroupHomeVM espace) {
    final SessionClockVM? horloge = espace.horloge;
    if (horloge == null || !espace.estCoteFamille) return null;
    return switch (horloge.phase) {
      PhaseSeance.salleOuverte ||
      PhaseSeance.attenteAvantT0 ||
      PhaseSeance.enCours ||
      PhaseSeance.prolongee =>
        horloge.sessionId ?? espace.identite.prochaineSeance?.sessionId,
      PhaseSeance.avantFenetre || PhaseSeance.terminee => null,
    };
  }

  /// Ce que fait « Rejoindre ». Nul tant que l'hote ne l'a pas branche :
  /// le bouton n'est alors pas rendu (jamais grise).
  final VoidCallback? onRejoindre;

  /// Relance la lecture quand l'emplacement propose « Reessayer ».
  final VoidCallback? onReessayer;

  /// Hors ligne : le texte de la spec et « Reessayer » occupent l'emplacement.
  final bool horsLigne;

  /// Seance annulee, selon le serveur.
  final bool annulee;

  /// L'horloge de seance n'a pas pu etre lue.
  final bool lectureEchouee;

  /// Le role de l'emplacement d'entree pour le role de l'Espace Groupe.
  static RoleEntree roleEntree(RoleEspaceGroupe role) => switch (role) {
    RoleEspaceGroupe.enseignant ||
    RoleEspaceGroupe.admin => RoleEntree.enseignant,
    RoleEspaceGroupe.eleve || RoleEspaceGroupe.tuteur => RoleEntree.eleve,
  };

  @override
  State<CarteSession> createState() => _CarteSessionState();
}

class _CarteSessionState extends State<CarteSession> {
  /// Le titre de la carte : il recoit le focus quand le bouton focalise laisse
  /// place a une ligne d'etat.
  final FocusNode _focusTitre = FocusNode(
    debugLabel: 'titre-carte-seance',
    skipTraversal: true,
  );

  @override
  void dispose() {
    _focusTitre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final GroupHomeVM espace = widget.espace;
    final SessionClockVM? horloge = espace.horloge;
    final OccurrenceSeance? occurrence = espace.identite.prochaineSeance;

    if (horloge == null || occurrence == null || widget.emplacement == null) {
      return LargeurLectureCarte(
        child: AppCard(
          dominante: true,
          child: EmptyState(
            message: LibellesGroupe.aucuneSeance,
            invitation: LibellesGroupe.aucuneSeanceDetail,
            icone: AppIcons.cours,
            registre: RegistreVide.subi,
          ),
        ),
      );
    }

    // Calcule hors de la carte (emplacementPour), jamais ici.
    final EmplacementEntree emplacement = widget.emplacement!;
    final TextTheme textes = Theme.of(context).textTheme;
    final bool retire = widget.entreeRetiree && emplacement.estBouton;

    return LargeurLectureCarte(
      child: _contenu(
        context,
        emplacement,
        horloge,
        occurrence,
        textes,
        retire: retire,
      ),
    );
  }

  Widget _contenu(
    BuildContext context,
    EmplacementEntree emplacement,
    SessionClockVM horloge,
    OccurrenceSeance occurrence,
    TextTheme textes, {
    required bool retire,
  }) {
    final GroupHomeVM espace = widget.espace;
    final RendezVousSeance? rendezVous = widget.rendezVous;
    final bool annulee = emplacement.etat == EtatEntree.annulee;
    // L'heure en grand dit deja quand : la ligne « Cours dans 4 min » ne la
    // redit pas. Les autres etats (hors ligne, fini, dans la salle) restent.
    final bool quandDit =
        rendezVous != null &&
        switch (emplacement.etat) {
          EtatEntree.aVenir ||
          EtatEntree.fenetreOuverte ||
          EtatEntree.enDirect ||
          EtatEntree.preparation => true,
          _ => false,
        };
    return AppCard(
      dominante: true,
      // Une seance annulee attenue la carte par sa surface, jamais par une
      // opacite.
      surface: emplacement.etat == EtatEntree.annulee
          ? surfaceCarteSeance(AppPalette.of(context), annulee: true)
          : null,
      entete: rendezVous != null
          ? null
          : Focus(
              focusNode: _focusTitre,
              child: Semantics(
                header: true,
                child: Text(
                  isolerDansInterface(
                    horloge.horlogeUtilisateur.dateLocaleRendue,
                    Directionality.of(context),
                  ),
                  key: const ValueKey<String>('carte-seance-titre'),
                  style: textes.titleMedium ?? const TextStyle(),
                ),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (widget.identite != null) ...<Widget>[widget.identite!, Ecart.vLg],
          if (rendezVous != null)
            EnTeteRendezVous(
              surtitre: rendezVous.surtitre,
              debutUtc: horloge.debutUtc,
              maintenantUtc: horloge.calculeeAUtc,
              heure: horloge.horlogeUtilisateur.heureLocaleRendue,
              date: horloge.horlogeUtilisateur.dateLocaleRendue,
              lieu: horloge.horlogeUtilisateur.libelleVille.isEmpty
                  ? t.tuteur.accueil.heureAppareil
                  : t.tuteur.accueil.heureDe(
                      deVille: deDevant(
                        horloge.horlogeUtilisateur.libelleVille,
                      ),
                    ),
              classe: horloge.horlogeContrepartie,
              // « Séance en direct » ou « C'est l'heure du cours », et le temps
              // restant ou « Temps prévu écoulé ».
              enCours: emplacement.etat == EtatEntree.enDirect
                  ? emplacement.detail
                  : null,
              annulee: annulee,
              finie: horloge.phase == PhaseSeance.terminee,
              focusNode: _focusTitre,
            )
          else
            HeuresSeance(
              groupeId: espace.identite.groupeId,
              horloge: horloge,
              duree: occurrence.duree,
              numero: widget.numero,
              tutoiement: widget.tutoiement,
              annulee: emplacement.etat == EtatEntree.annulee,
            ),
          // Le remplacant du jour, sous les heures. Quand la carte porte
          // l'identite ([identite], Mode Accessibilite), elle le nomme deja.
          if (widget.identite == null && emplacement.etat != EtatEntree.annulee)
            LigneRemplacantSeance(
              seanceId:
                  espace.identite.horloge?.sessionId ??
                  espace.identite.prochaineSeance?.sessionId,
            ),
          if (emplacement.etat != EtatEntree.annulee)
            LigneMonAbsenceAnnoncee(
              seanceId:
                  espace.identite.horloge?.sessionId ??
                  espace.identite.prochaineSeance?.sessionId,
            ),
          // Une seance annulee dit pourquoi. Le serveur ne rend pas encore le
          // motif : la ligne le dit, elle n'en invente pas.
          if (emplacement.etat == EtatEntree.annulee) ...<Widget>[
            Ecart.vMd,
            LigneRaisonSeance(raison: t.etat.motifNonCommunique),
          ],
          if (emplacement.avisDst != null) ...<Widget>[
            Ecart.vMd,
            NoticeChangementHeure(texte: emplacement.avisDst!),
          ],
          // Sur un accueil, le conseil ne sert plus le jour du cours.
          if (espace.afficheConseilAppareil &&
              (rendezVous == null ||
                  horloge.debutUtc.difference(horloge.calculeeAUtc) >
                      const Duration(days: 1))) ...<Widget>[
            Ecart.vMd,
            const _ConseilAppareil(),
          ],
          // Entrer en avance prouve qu'on etait pret ; cela ne credite aucune
          // minute de presence academique. On le dit plutot que de le laisser
          // deviner.
          if (horloge.phase == PhaseSeance.attenteAvantT0) ...<Widget>[
            Ecart.vMd,
            _TexteIsole(
              widget.tutoiement
                  ? t.accessibilite.tutoiement.attenteDetail
                  : LibellesGroupe.attenteAvantDebutDetail,
              style: AppPalette.of(context).inkMuted
                  .applyTo(textes.bodySmall ?? const TextStyle()),
            ),
          ],
          if (emplacement.etat != EtatEntree.annulee)
            LigneEnseignantEnClasse(
              seanceId: CarteSession.seanceASuivre(espace),
              entreePossible:
                  horloge.phase != PhaseSeance.salleOuverte ||
                  !seuleAvantSalleOuverte(horloge.restant),
              tutoie: widget.tutoiement,
            ),
          // Le bouton se pose 16 sous le contenu qu'il confirme (R20).
          if (!retire && !(quandDit && widget.boutonEpingle)) ...<Widget>[
            if (!quandDit || emplacement.estBouton) Ecart.vLg,
            EmplacementEntreeVue(
              emplacement: emplacement,
              // Le tuteur ne rejoint pas la classe de son enfant : il
              // l'observe. Son emplacement reste une ligne d'etat.
              sansBouton: espace.role == RoleEspaceGroupe.tuteur,
              partie: quandDit
                  ? PartieEntree.boutonAnnonce
                  : widget.boutonEpingle
                  ? PartieEntree.etat
                  : PartieEntree.tout,
              onEntrer: widget.onRejoindre,
              motifAttente: widget.attenteEntree,
              refus: widget.refusEntree,
              onReessayer: widget.onReessayer,
              focusRetour: _focusTitre,
            ),
          ],
          // Hors ligne aussi, sous « Reessayer » (qui relit le reseau) : Ma
          // classe montre les seances deja lues pendant la session, ou, sans
          // lecture prealable, son etat d'erreur avec « Reessayer ». Jamais une
          // impasse ; aucun cache neuf ici.
          if (widget.actionHorsEntree != null &&
              (!emplacement.estBouton || retire)) ...<Widget>[
            Ecart.vLg,
            widget.actionHorsEntree!,
          ],
          if (rendezVous != null && !annulee)
            LignesRendezVous(lignes: rendezVous.lignes),
        ],
      ),
    );
  }
}

/// Les heures de la seance : la sienne, celle de chaque interlocuteur quand
/// elle differe, la duree. Partageable avec l'Espace Classe enseignant.
///
/// L'heure locale se lit UNE fois. Le troisieme bloc, « En ce moment » (l'heure
/// courante de chacun), est retire : une carte de seance dit quand elle a lieu,
/// pas l'heure qu'il est.
class HeuresSeance extends StatelessWidget {
  /// Cree le bloc d'heures.
  const HeuresSeance({
    required this.groupeId,
    required this.horloge,
    required this.duree,
    super.key,
    this.tutoiement = false,
    this.annulee = false,
    this.numero,
  });

  /// Vrai quand la seance est annulee : les heures sont barrees.
  final bool annulee;

  /// Vrai pour l'eleve mineur en Mode Accessibilite : « Ton heure ».
  final bool tutoiement;

  /// La classe, dont on lit les interlocuteurs.
  final String groupeId;

  /// L'horloge, heures deja rendues.
  final SessionClockVM horloge;

  /// La duree de l'occurrence.
  final Duration duree;

  /// Le rang de la seance dans la classe ; nul : aucune ligne.
  final int? numero;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        HeureDouble(
          groupeId: groupeId,
          instantUtc: horloge.debutUtc,
          moi: horloge.horlogeUtilisateur,
          classe: horloge.horlogeContrepartie,
          tutoiement: tutoiement,
          annulee: annulee,
        ),
        Ecart.vSm,
        if (numero != null && numero! > 0) ...<Widget>[
          _LigneValeur(
            libelle: t.tc.groupe.carte.seanceLibelle,
            valeur: '$numero',
          ),
          Ecart.vSm,
        ],
        _LigneValeur(
          libelle: LibellesGroupe.dureeLibelle,
          valeur: LibellesGroupe.dureeSeule(duree),
        ),
      ],
    );
  }
}

/// L'avis de changement d'heure, sous les heures et au-dessus de
/// l'emplacement (revue UX n° 15). **Le widget ne calcule rien** : le texte
/// arrive resolu par [EmplacementEntree] depuis la notice du serveur.
class NoticeChangementHeure extends StatelessWidget {
  /// Cree l'avis.
  const NoticeChangementHeure({required this.texte, super.key});

  /// Le texte.
  final String texte;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(AppIcons.horloge.repos, size: AppSpacing.xl),
          Ecart.hSm,
          Expanded(
            child: _TexteIsole(
              texte,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ce qu'un [EmplacementEntreeVue] rend : la ligne d'etat et le bouton, ou l'un
/// des deux quand le bouton est epingle en bas de l'ecran.
enum PartieEntree {
  /// La ligne d'etat puis le bouton.
  tout,

  /// La ligne d'etat seule : le bouton est epingle ailleurs.
  etat,

  /// Le bouton seul (et ce qu'il repond), epingle.
  bouton,

  /// Le bouton et l'annonce des changements d'etat, sans la ligne : l'heure
  /// en grand la dit deja. Sans bouton, l'annonce seule.
  boutonAnnonce,
}

/// Ce que la carte d'un accueil d'eleve ajoute a la seance.
@immutable
class RendezVousSeance {
  /// Cree la presentation.
  const RendezVousSeance({
    required this.surtitre,
    this.lignes = const <LigneRendezVous>[],
  });

  /// « An-Nour · Sayyid Idris ».
  final String surtitre;

  /// Ce qui se prepare, dans l'ordre.
  final List<LigneRendezVous> lignes;
}

/// L'emplacement d'entree unique (R4) : une ligne d'etat ou un bouton, au meme
/// endroit, avec la hauteur du bouton (52) reservee dans tous les etats.
///
/// - La ligne d'etat est un texte avec son icone : ni focalisable, ni annoncee
/// comme desactivee. Jamais de bouton grise.
/// - Le bouton est trailing et a sa largeur naturelle des la tablette, en
/// pleine largeur sur mobile.
/// - Seuls les changements d'etat sont annonces
/// ([EmplacementEntree.annonceDepuis]) ; le decompte ne l'est pas.
///
/// Partageable avec l'Espace Classe enseignant : le libelle (« Rejoindre » ou «
/// Preparer l'entree ») vient de l'[EmplacementEntree].
class EmplacementEntreeVue extends StatefulWidget {
  /// Cree l'emplacement.
  const EmplacementEntreeVue({
    required this.emplacement,
    super.key,
    this.onEntrer,
    this.onReessayer,
    this.sansBouton = false,
    this.focusRetour,
    this.motifAttente,
    this.refus,
    this.affirmee = false,
    this.accompagnement,
    this.partie = PartieEntree.tout,
  });

  /// Le bouton en aplat violet, comme « Avant la classe » : la salle s'ouvre.
  final bool affirmee;

  /// Un geste discret : sous le bouton et centre sur telephone, au bord de
  /// debut de sa ligne sur ordinateur.
  final Widget? accompagnement;

  /// Ce que cet emplacement rend du bouton et de sa ligne d'etat.
  final PartieEntree partie;

  /// La phrase dite sous le bouton apres un appui qui n'a pas pu entrer
  /// (region live, encre d'alerte). Le bouton reste actif.
  final String? refus;

  /// Pose : l'appui sur le bouton n'entre pas, il dit cette phrase sous le
  /// bouton (region live) et l'annonce (BOUTONS-GRISES-1, jamais grise).
  final String? motifAttente;

  /// Recoit le focus quand le bouton focalise disparait (revue UX n° 13) ;
  /// en general le titre de la carte de seance.
  final FocusNode? focusRetour;

  /// Ce qu'il faut montrer.
  final EmplacementEntree emplacement;

  /// « Rejoindre » ou « Preparer l'entree ». Nul (rien de branche), le
  /// bouton n'est pas rendu : jamais un bouton grise.
  final VoidCallback? onEntrer;

  /// « Reessayer ». Nul, « Reessayer » n'est pas rendu.
  final VoidCallback? onReessayer;

  /// Vrai pour un role qui n'entre pas (tuteur) : le bouton devient la ligne.
  final bool sansBouton;

  /// La cle de la phrase de refus (tests).
  static const Key cleRefus = ValueKey<String>('emplacement-refus-entree');

  @override
  State<EmplacementEntreeVue> createState() => _EmplacementEntreeVueState();
}

class _EmplacementEntreeVueState extends State<EmplacementEntreeVue> {
  late String _annonce = widget.emplacement.annonce;
  bool _attenteDite = false;
  final FocusNode _focusBouton = FocusNode(
    debugLabel: 'emplacement-entree',
    skipTraversal: true,
  );

  @override
  void dispose() {
    _focusBouton.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(EmplacementEntreeVue ancien) {
    super.didUpdateWidget(ancien);
    final String? nouvelle = widget.emplacement.annonceDepuis(
      ancien.emplacement,
    );
    if (nouvelle != null) _annonce = nouvelle;
    if (widget.motifAttente == null) _attenteDite = false;
    // Le bouton focalise laisse place a une ligne d'etat : le focus revient
    // au titre de la carte. Le bouton qui apparait ne le prend jamais.
    final bool avaitBouton = ancien.emplacement.estBouton && !ancien.sansBouton;
    final bool aBouton = widget.emplacement.estBouton && !widget.sansBouton;
    final FocusNode? retour = widget.focusRetour;
    if (avaitBouton && !aBouton && _focusBouton.hasFocus && retour != null) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted && retour.context != null) retour.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final EmplacementEntree e = widget.emplacement;
    final bool mobile = AppGabarit.de(context) == Gabarit.mobile;
    final VoidCallback? entrer = widget.onEntrer;
    final String? motif = widget.motifAttente;
    final bool bouton = e.estBouton && !widget.sansBouton;
    final String? detail = e.detail;

    final List<Widget> contenu;
    if (widget.partie == PartieEntree.boutonAnnonce &&
        (!bouton || entrer == null)) {
      contenu = const <Widget>[];
    } else if (bouton && widget.partie == PartieEntree.etat) {
      // Le bouton est epingle ailleurs : seule la ligne d'etat reste ici.
      contenu = <Widget>[
        if (detail != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _LigneEtat(etat: e.etat, texte: detail),
          ),
      ];
    } else if (bouton && entrer == null) {
      // Rien de branche : pas de bouton grise. La hauteur du bouton reste
      // reservee, la ligne d'etat dit ce qui est connu.
      contenu = <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppPage.hauteurBouton),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: detail == null
                ? const SizedBox.shrink()
                : _LigneEtat(etat: e.etat, texte: detail),
          ),
        ),
      ];
    } else if (bouton && entrer != null) {
      final VoidCallback appui = motif == null
          ? entrer
          : () {
              setState(() => _attenteDite = true);
              signalerManque(context, motif);
            };
      final Widget action = Focus(
        focusNode: _focusBouton,
        child: ActionPrincipale(
          libelle: e.libelle,
          libelleSemantique: e.libelleLecteur,
          onPress: appui,
          niveau: e.essaiSeulement
              ? PaiementDabord.niveau(context)
              : NiveauAction.principale,
          pleineLargeur: mobile,
          affirmee: widget.affirmee,
        ),
      );
      final Widget? cote = widget.accompagnement;
      contenu = <Widget>[
        if (detail != null && widget.partie == PartieEntree.tout) ...<Widget>[
          // La largeur de ses mots, jamais celle de la carte.
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _LigneEtat(etat: e.etat, texte: detail),
          ),
          Ecart.vLg,
        ],
        if (mobile) ...<Widget>[
          action,
          if (cote != null) ...<Widget>[Ecart.vSm, Center(child: cote)],
        ] else if (cote == null)
          _EnFin(child: action)
        else
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: <Widget>[cote, action],
          ),
        if (_attenteDite && motif != null) ...<Widget>[
          Ecart.vSm,
          Semantics(
            liveRegion: true,
            child: Text(
              motif,
              key: const ValueKey<String>('emplacement-attente-entree'),
              style: AppPalette.of(context).inkMuted.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        if (widget.refus case final String refus
            when motif == null) ...<Widget>[
          Ecart.vSm,
          Semantics(
            liveRegion: true,
            child: Text(
              refus,
              key: EmplacementEntreeVue.cleRefus,
              style: AppPalette.of(context).inkAlert.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ];
    } else {
      contenu = <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppPage.hauteurBouton),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: _LigneEtat(
              etat: e.etat,
              texte: widget.sansBouton && detail != null ? detail : e.libelle,
            ),
          ),
        ),
        // 16 sous la phrase, comme tout bouton sous ce qu'il concerne (R20).
        if (e.reessayer && widget.onReessayer != null) Ecart.vLg,
        if (e.reessayer && widget.onReessayer != null)
          if (mobile)
            ActionPrincipale(
              libelle: t.classe.entree.reessayer,
              niveau: NiveauAction.secondaire,
              onPress: widget.onReessayer,
            )
          else
            _EnFin(
              child: ActionPrincipale(
                libelle: t.classe.entree.reessayer,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: widget.onReessayer,
              ),
            ),
        if (widget.accompagnement case final Widget cote) ...<Widget>[
          Ecart.vSm,
          Align(
            alignment: mobile
                ? Alignment.center
                : AlignmentDirectional.centerStart,
            child: cote,
          ),
        ],
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // La region live : le seul texte des changements d'etat. Le bouton
        // epingle ne la redit pas, la carte la porte deja.
        if (widget.partie != PartieEntree.bouton)
          Semantics(
            liveRegion: true,
            label: _annonce,
            child: const SizedBox.shrink(),
          ),
        ...contenu,
      ],
    );
  }
}

/// Une ligne d'etat : icone et texte, lus d'un bloc, jamais focalisable.
class _LigneEtat extends StatelessWidget {
  const _LigneEtat({required this.etat, required this.texte});

  final EtatEntree etat;
  final String texte;

  @override
  Widget build(BuildContext context) {
    // « En direct » et « Annulee » : le composant partage d'etat de seance,
    // avec le mot de l'emplacement.
    if (etat == EtatEntree.enDirect) {
      return PastilleEtatSeance(
        etat: EtatPastilleSeance.enDirect,
        libelle: texte,
      );
    }
    if (etat == EtatEntree.annulee) {
      return PastilleEtatSeance(
        etat: EtatPastilleSeance.annulee,
        libelle: texte,
      );
    }
    final TextTheme textes = Theme.of(context).textTheme;
    final AppIcon icone = switch (etat) {
      EtatEntree.aVenir || EtatEntree.attente => AppIcons.horloge,
      EtatEntree.fenetreOuverte ||
      EtatEntree.enDirect ||
      EtatEntree.preparation => AppIcons.cours,
      EtatEntree.terminee => AppIcons.succes,
      EtatEntree.annulee => AppIcons.annuler,
      EtatEntree.aucune => AppIcons.info,
      // Hors ligne se dit une fois : le « wifi barre » est celui du bandeau ;
      // la ligne dit l'attente de l'entree.
      EtatEntree.indisponible => AppIcons.attente,
    };
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icone.repos, size: AppSpacing.xxl),
          Ecart.hSm,
          Flexible(
            // Aucun mot coupe a 320 px texte x2.
            child: TexteSansCoupure(
              isolerDansInterface(texte, Directionality.of(context)),
              // Un decompte : chiffres tabulaires (revue phase 0, jetons D4).
              style: AppTypography.tabulaire(
                textes.titleMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Le squelette fidele a la carte de seance : date, heures, emplacement de
/// 52. Un seul noeud lu, les os exclus (revue UX n° 10).
class SqueletteCarteSession extends StatelessWidget {
  /// Cree le squelette.
  const SqueletteCarteSession({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: t.classe.entree.chargementSeance,
      child: const ExcludeSemantics(
        child: LargeurLectureCarte(
          child: AppCard(
            dominante: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Skeleton(hauteur: AppSpacing.xl),
                Ecart.vLg,
                Skeleton.texte(),
                Ecart.vLg,
                Skeleton(hauteur: AppPage.hauteurBouton),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un libelle et sa valeur, lus d'un bloc. En paire qui s'empile : a 320 de
/// large et a 200 % de texte, rien ne deborde (revue UX n° 14).
class _LigneValeur extends StatelessWidget {
  const _LigneValeur({required this.libelle, required this.valeur});

  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);

    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        // Comme les heures au-dessus (`HeureDouble`) : le libelle a la hauteur
        // de sa valeur. Le telephone ne change pas dans ce lot.
        crossAxisAlignment: AppGabarit.de(context) == Gabarit.mobile
            ? WrapCrossAlignment.start
            : WrapCrossAlignment.center,
        spacing: AppSpacing.md,
        children: <Widget>[
          _TexteIsole(
            libelle,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
          Text(
            valeur,
            // Une duree : chiffres tabulaires (revue phase 0, jetons D4).
            style: AppTypography.tabulaire(
              textes.titleSmall ?? const TextStyle(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Le conseil d'appareil, discret : une ligne, sans modale ni blocage.
class _ConseilAppareil extends StatelessWidget {
  const _ConseilAppareil();

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);

    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconTheme(
            data: IconThemeData(
              color: palette.inkMuted.applyTo(const TextStyle()).color,
              size: AppSpacing.xl,
            ),
            child: Icon(AppIcons.tabletteOuOrdinateur.repos),
          ),
          Ecart.hSm,
          Expanded(
            // COUPE-MOTS-3b : « ... pris en charge. », jamais « .Tablette »
            // dans l'interface arabe (libelle encore sans traduction).
            child: Text(
              isolerSiAutreSens(
                LibellesGroupe.conseilAppareil,
                Directionality.of(context),
              ),
              style: palette.inkMuted.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pose une action au bord de fin, a sa largeur naturelle.
///
/// Une `Row` et non un `Align` : `ActionPrincipale` est un `Container`
/// aligne, qui s'etire sur toute contrainte bornee ; la `Row` lui donne une
/// largeur libre, donc sa largeur naturelle (rectification 9).
class _EnFin extends StatelessWidget {
  const _EnFin({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // `Align` et non `Row` : une rangee donne une largeur sans borne a son
    // enfant, un libelle long (texte agrandi) deborderait de la carte. Ici le
    // bouton garde sa largeur naturelle, borne par celle de la carte (K-54).
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: IntrinsicWidth(child: child),
    );
  }
}

/// La carte de seance garde une largeur de lecture ([AppPage.largeurLecture]).
/// A 1440 px, etiree sur toute la largeur, la date et la duree s'ecartaient de
/// plus d'un metre d'ecran de leurs libelles ; bornee, elle reste au bord de
/// debut de la page.
class LargeurLectureCarte extends StatelessWidget {
  /// Borne [child] a la largeur de lecture.
  const LargeurLectureCarte({required this.child, super.key});

  /// La carte.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
        child: child,
      ),
    );
  }
}

/// Un texte de la carte isole par l'isolat partage FSI ... PDI
/// ([isolerDansInterface]) : en interface de droite a gauche, la ponctuation
/// d'un libelle francais reste a sa place.
class _TexteIsole extends StatelessWidget {
  const _TexteIsole(this.texte, {this.style});

  final String texte;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Text(
      isolerDansInterface(texte, Directionality.of(context)),
      style: style,
    );
  }
}
