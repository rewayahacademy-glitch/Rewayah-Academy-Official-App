// L'arbre d'une famille (DECISIONS-ARBITREES F5, directeur, 28/11/2026 : « une
// arborescence visuelle qui permet de visualiser les liens entre tuteur et
// enfants »).
//
// Le titulaire est la racine. Dessous, d'un trait : le second adulte, puis les
// enfants, puis les autres adultes. UNE PERSONNE, UNE CARTE (V1-FAMILLE-GESTES,
// directeur, 29/11/2026) : le profil d'eleve d'un adulte se lit DANS sa carte
// (« Apprend aussi », classe, phase, signaux), jamais dans une seconde carte
// sans nom sous la sienne. La carte d'une personne qui apprend ouvre son
// dossier d'eleve ; celle d'un adulte qui n'apprend pas n'ouvre rien (aucun
// controle qui ne mene nulle part) mais porte, comme toutes, son menu
// « Corriger » ([MenuCorrections]), pose a cote de la carte et non dedans :
// jamais un bouton dans un bouton. Les traits sont des bordures de
// `AppPalette`, jamais une couleur litterale.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/port_corrections_comptes.dart';
import '../../core/gestion_eleves/port_noms.dart';
import '../../core/i18n/identifiant_insecable.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_eleves/libelles_eleves.dart';
import '../admin_eleves/noms_a_verifier_ui.dart';
import '../admin_personnes/dossier/menu_corrections_dossier.dart'
    show MenuCorrections, peutCorriger;
import '../foyer/photo_eleve.dart';

/// Un noeud a dessiner, deja prepare.
class _Noeud {
  const _Noeud({
    required this.cle,
    required this.role,
    required this.prenom,
    required this.nom,
    required this.personneId,
    required this.cible,
    this.detail,
    this.phase,
    this.etat,
    this.situation = SituationEleve.inconnue,
    this.signaux = const <SignalEleve>[],
    this.etiquettes = const <String>[],
    this.lien,
    this.aVerifier,
    this.ouvrir,
    this.enfants = const <_Noeud>[],
  });

  final Key cle;
  final String role;
  final String prenom;
  final String nom;
  final String personneId;

  /// La personne, pour son menu « Corriger ».
  final CibleCorrection cible;
  final String? detail;
  final PhaseEleve? phase;

  /// La phrase d'etat du serveur (ligne 16 : la meme que la liste, le volet
  /// et le dossier).
  final EtatEleve? etat;

  /// La situation, le meme mot que la liste (LOT 3B).
  final SituationEleve situation;
  final List<SignalEleve> signaux;

  /// « Apprend aussi », « Profil d'eleve retire », une invitation.
  final List<String> etiquettes;

  /// « Lien avec le titulaire : niece » ; nul sans lien donne par la famille.
  final String? lien;

  /// Ce que `noms_a_verifier` dit de cette personne, quand son nom est a verifier.
  final LigneNomAVerifier? aVerifier;
  final VoidCallback? ouvrir;
  final List<_Noeud> enfants;
}

/// L'arbre d'une [Famille].
class ArbreFamille extends StatelessWidget {
  /// Cree l'arbre. [onOuvrirEleve] recoit l'identifiant du profil d'eleve.
  const ArbreFamille({
    required this.famille,
    required this.onOuvrirEleve,
    this.noms = const <String, LigneNomAVerifier>{},
    this.surCorrection,
    super.key,
  });

  /// La famille lue du serveur.
  final Famille famille;

  /// Ouvre le dossier d'un eleve.
  final void Function(String eleveId) onOuvrirEleve;

  /// Les noms a verifier, par profil : la pastille de la personne concernee.
  final Map<String, LigneNomAVerifier> noms;

  /// Appele apres une correction reussie (la page recharge la famille).
  final VoidCallback? surCorrection;

  /// La plus grande largeur d'une carte : au-dela, un grand ecran laisserait
  /// une carte de telephone etiree.
  static const double largeurCarte = 520;

  /// La cle de la carte d'une personne (son profil).
  static Key cleNoeud(String id) => ValueKey<String>('arbre-$id');

  /// La cle de la phrase d'etat d'une personne (ligne 16).
  static Key clePhrase(String id) => ValueKey<String>('arbre-phrase-$id');

  /// La cle du menu « Corriger » d'une personne.
  static Key cleMenu(String id) => ValueKey<String>('arbre-menu-$id');

  _Noeud _enfant(NoeudEnfant e) => _Noeud(
    cle: cleNoeud(e.id),
    role: t.ge.familles.page.roleEnfant,
    prenom: e.prenom,
    nom: e.nom,
    personneId: e.id,
    cible: CibleCorrection.enfant(e, famille),
    detail: _detail(<String?>[
      e.matricule,
      e.classe?.libelle,
      if (e.anneeNaissance != null)
        t.ge.personnes.ageAnnee(annee: '${e.anneeNaissance}'),
    ]),
    phase: e.phase,
    etat: e.etat,
    situation: e.situation,
    signaux: e.signaux,
    lien: phraseLien(e.lien),
    aVerifier: noms[e.id],
    ouvrir: () => onOuvrirEleve(e.id),
  );

  static String? _detail(List<String?> parties) {
    final List<String> p = <String>[for (final String? x in parties) ?x];
    return p.isEmpty ? null : p.join(' · ');
  }

  /// Un adulte : son profil d'eleve, s'il apprend, se lit dans sa carte.
  _Noeud _adulte(
    NoeudAdulte a, {
    required String role,
    required bool titulaire,
    bool apprendDitParLeRole = false,
    List<_Noeud> enfants = const <_Noeud>[],
  }) {
    final NoeudEnfant? fiche = a.eleve;
    final page = t.ge.familles.page;
    return _Noeud(
      cle: cleNoeud(a.id),
      role: role,
      prenom: a.prenom,
      nom: a.nom,
      personneId: a.id,
      cible: CibleCorrection.adulte(a, famille, titulaire: titulaire),
      detail: _detail(<String?>[a.matricule, fiche?.classe?.libelle]),
      phase: fiche?.phase,
      etat: fiche?.etat,
      situation: fiche?.situation ?? SituationEleve.inconnue,
      signaux: fiche?.signaux ?? const <SignalEleve>[],
      aVerifier: noms[a.id],
      etiquettes: <String>[
        if (a.apprend && !apprendDitParLeRole) page.apprend,
        if (!a.apprend && a.profilRetire) page.profilRetire,
        if (a.invitationStatut != null)
          page.invitation(statut: a.invitationStatut!),
      ],
      ouvrir: a.apprend && a.id.isNotEmpty
          ? () => onOuvrirEleve(fiche?.id ?? a.id)
          : null,
      enfants: enfants,
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = t.ge.familles.page;
    final _Noeud racine = _adulte(
      famille.titulaire,
      role: page.roleTitulaire,
      titulaire: true,
      enfants: <_Noeud>[
        if (famille.secondAdulte case final NoeudAdulte s)
          _adulte(s, role: page.roleSecondAdulte, titulaire: false),
        for (final NoeudEnfant e in famille.enfants) _enfant(e),
        for (final NoeudAdulte a in famille.autresAdultes)
          _adulte(
            a,
            // Un autre adulte qui n'apprend plus (profil retire) est un adulte
            // de la famille comme le second : le role le dit.
            role: a.apprend ? page.roleAutreAdulte : page.roleSecondAdulte,
            titulaire: false,
            apprendDitParLeRole: a.apprend,
          ),
      ],
    );
    return _Branches(noeud: racine, surCorrection: surCorrection);
  }
}

/// Un noeud et, dessous, ses enfants relies par un trait.
class _Branches extends StatelessWidget {
  const _Branches({required this.noeud, required this.surCorrection});

  final _Noeud noeud;
  final VoidCallback? surCorrection;

  @override
  Widget build(BuildContext context) {
    final int n = noeud.enfants.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _CarteNoeud(noeud: noeud, surCorrection: surCorrection),
        for (int i = 0; i < n; i++)
          _Trait(
            derniere: i == n - 1,
            child: _Branches(
              noeud: noeud.enfants[i],
              surCorrection: surCorrection,
            ),
          ),
      ],
    );
  }
}

/// Le trait vertical (continu, ou arrete au milieu pour la derniere branche)
/// et le petit trait horizontal qui mene a la carte.
class _Trait extends StatelessWidget {
  const _Trait({required this.child, required this.derniere});

  final Widget child;
  final bool derniere;

  static const double _epaisseur = 2;

  @override
  Widget build(BuildContext context) {
    // Sur un petit ecran, le retrait se reduit : chaque niveau garde de la
    // place pour le nom.
    final double retrait = MediaQuery.sizeOf(context).width < 600
        ? AppSpacing.xxl
        : AppSpacing.xxxl;
    final BorderSide trait = AppPalette.of(context).borderStrong
        .asBorderSide(width: _epaisseur);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: retrait,
            child: Stack(
              children: <Widget>[
                Align(
                  alignment: AlignmentDirectional.topStart,
                  child: FractionallySizedBox(
                    heightFactor: derniere ? 0.5 : 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: BorderDirectional(start: trait),
                      ),
                      child: const SizedBox(width: _epaisseur),
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: Border(top: trait)),
                    child: const SizedBox(
                      width: AppSpacing.xl,
                      height: _epaisseur,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// La carte d'une personne, et son menu « Corriger » superpose a son bord de
/// fin, hors de la cible de la carte.
class _CarteNoeud extends ConsumerWidget {
  const _CarteNoeud({required this.noeud, required this.surCorrection});

  final _Noeud noeud;
  final VoidCallback? surCorrection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Une invitation en cours n'a pas encore de compte : rien a corriger.
    final bool menu =
        noeud.personneId.isNotEmpty &&
        peutCorriger(ref) &&
        gestesCorrection(noeud.cible, OrigineCorrection.famille).isNotEmpty;
    final Widget carte = _carte(context, reserve: menu);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: ArbreFamille.largeurCarte),
        child: !menu
            ? carte
            : Stack(
                children: <Widget>[
                  carte,
                  PositionedDirectional(
                    end: AppSpacing.sm,
                    top: AppSpacing.sm,
                    child: MenuCorrections(
                      cleDeclencheur: ArbreFamille.cleMenu(noeud.personneId),
                      cible: noeud.cible,
                      origine: OrigineCorrection.famille,
                      surFait: surCorrection,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _carte(BuildContext context, {required bool reserve}) {
    final String nom = nomComplet(noeud.prenom, noeud.nom);
    final TextStyle discret = AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium!);
    // Le nom et le role en tete, a cote de la place du menu ; le detail (matricule,
    // classe, age), le lien et les pastilles dessous, sur toute la largeur de la
    // carte : a 320 en texte x2, un matricule insecable tient encore.
    return AppCard(
      key: noeud.cle,
      onPress: noeud.ouvrir,
      libelleSemantique: noeud.ouvrir == null
          ? null
          : t.ge.personnes.ouvrirPersonne(nom: nom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: AvatarNom.enLigne(
                  prenom: noeud.prenom,
                  avatar: PhotoEleve(
                    prenom: noeud.prenom,
                    cleAvatar: null,
                    personneId: noeud.personneId,
                    diametre: AppAvatar.petit,
                  ),
                  nom: nom,
                  role: noeud.role,
                  styleRole: discret,
                ),
              ),
              // La place du menu « Corriger », superpose a la carte.
              if (reserve)
                const SizedBox(width: AppSpacing.xxl + AppSpacing.sm),
            ],
          ),
          if (noeud.detail != null) ...<Widget>[
            Ecart.vXs,
            Text(
              enTeteArabe(identifiantInsecable(noeud.detail!)),
              style: discret,
            ),
          ],
          if (noeud.lien != null) Text(noeud.lien!, style: discret),
          if (noeud.phase != null ||
              noeud.signaux.isNotEmpty ||
              noeud.aVerifier != null ||
              noeud.etiquettes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  // Le meme mot que la liste, le volet et le dossier : la
                  // situation (verificateur de #951).
                  if (noeud.phase != null)
                    StatusPill(
                      libelle: libelleSituation(
                        situationOuPhase(noeud.situation, noeud.phase),
                      ),
                      ton: tonSituation(
                        situationOuPhase(noeud.situation, noeud.phase),
                      ),
                    ),
                  if (noeud.aVerifier != null)
                    PastilleNomAVerifier(ligne: noeud.aVerifier!),
                  for (final SignalEleve s in noeud.signaux)
                    StatusPill(libelle: libelleSignal(s), ton: tonSignal(s)),
                  for (final String e in noeud.etiquettes)
                    StatusPill(libelle: e, ton: TonEtat.accent),
                ],
              ),
            ),
          // Ligne 16 : la phrase d'etat du serveur, la meme que la ligne, le
          // volet et le dossier ; tue quand elle ne redirait que la pastille.
          if (noeud.phase != null)
            if (phraseSousPastille(
                  noeud.etat,
                  phase: noeud.phase,
                  classeAPart: true,
                )
                case final String phrase)
              Padding(
                key: ArbreFamille.clePhrase(noeud.personneId),
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(phrase, style: discret),
              ),
        ],
      ),
    );
  }
}
