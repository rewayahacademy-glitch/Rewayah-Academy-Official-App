// V1-E-ELEVES-FAMILLES-B : le menu « Corriger le compte » et sa feuille
// (CONTRAT-V1 §3.1, K1 a K5 ; DECISIONS C5 : la correction des comptes est au
// super administrateur par defaut, deleguable).
//
// V1-FAMILLE-GESTES (29/11/2026) : UN menu ([MenuCorrections]) et UNE feuille
// ([FeuilleCorrection]) pour toute personne visee ([CibleCorrection]), depuis
// la carte d'une personne sur la page Famille comme depuis le dossier de
// l'eleve ; les gestes proposes viennent d'une seule regle
// ([gestesCorrection]) : K7 (le tuteur suit aussi des cours), « Retablir le
// profil d'eleve », le profil en double et son inverse s'y ajoutent.
//
// Chaque geste passe par la meme feuille, en trois temps : les champs du
// geste, puis ce qui va changer (`apercu_correction`, rien n'est ecrit), puis
// le motif et la confirmation. Le menu n'existe que pour qui a la capacite
// `comptes.corriger`, et jamais hors ligne ; le serveur reste la barriere.
//
// V1-GESTES-SUITE (29/11/2026) : un geste qui retire le profil d'eleve (K1, K2,
// profil en double, [dossierDisparait]) fait depuis le dossier ferme la
// feuille et mene a la page de la famille, qui dit la phrase de confirmation
// ([retourGesteProvider]) : l'ecran ne reste jamais sur un dossier mort. Une
// bourse fermee par le profil en double se lit a l'apercu.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/finance/explication_recharge.dart' show nomDuMois;
import '../../../core/finance/format_montant.dart';
import '../../../core/finance/montant.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/port_corrections_comptes.dart';
import '../../../core/gestion_eleves/port_eleves.dart';
import '../../../core/gestion_eleves/reponse_geste.dart';
import '../../../core/gestion_eleves/retour_geste.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/offres/offre_horaire.dart'
    show LangueCours, NiveauDeclare;
import '../../../core/offres/service_offres.dart' show languesCoursProvider;
import '../../../core/reseau/service_reseau.dart';
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/choice_card_group.dart';
import '../../../core/widgets/controle_segmente.dart';
import '../../../core/widgets/menu_actions.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import '../../parcours_offres/libelles_parcours.dart' show libelleNiveau;
import 'feuille_confirmation.dart' show messageDeRefus;
import 'fournisseurs_dossier.dart';

/// Les textes d'un geste de correction pour [c] (titre, phrase, cote de la
/// personne, entree du menu).
({String titre, String phrase, String cote, String menu}) textesCorrection(
  GesteCorrection g,
  CibleCorrection c,
) {
  final k = t.ge.comptes.gestes;
  ({String titre, String phrase, String cote, String menu}) de(
    String titre,
    String phrase,
    String cote,
  ) => (titre: titre, phrase: phrase, cote: cote, menu: titre);
  return switch (g) {
    GesteCorrection.changerEleveEnTuteur => de(
      k.k1.titre,
      k.k1.phrase,
      k.k1.cote,
    ),
    // K2 dit ce qu'il fait pour la personne : un tuteur qui apprend « ne suit
    // pas de cours », un adulte de role eleve perd son profil d'eleve.
    GesteCorrection.retirerProfilEleve when c.tuteur => de(
      k.k2Tuteur.titre,
      k.k2Tuteur.phrase,
      k.k2Tuteur.cote,
    ),
    GesteCorrection.retirerProfilEleve => de(
      k.k2.titre,
      k.k2.phrase,
      k.k2.cote,
    ),
    GesteCorrection.retablirProfilEleve => de(
      k.retablir.titre,
      k.retablir.phrase,
      k.retablir.cote,
    ),
    GesteCorrection.corrigerIdentite => de(k.k3.titre, k.k3.phrase, k.k3.cote),
    GesteCorrection.ajouterEnfant => de(k.k4a.titre, k.k4a.phrase, k.k4a.cote),
    GesteCorrection.rattacherEnfant => de(
      k.k4b.titre,
      k.k4b.phrase,
      k.k4b.cote,
    ),
    GesteCorrection.changerType => de(k.k5.titre, k.k5.phrase, k.k5.cote),
    GesteCorrection.ajouterProfilEleveAdulte => de(
      k.k7.titre,
      k.k7.phrase,
      k.k7.cote,
    ),
    GesteCorrection.retirerProfilDouble => (
      titre: k.double.titre,
      phrase: k.double.phrase,
      cote: k.double.cote,
      menu: k.double.menu,
    ),
    GesteCorrection.retablirProfilDouble => de(
      k.retablirDouble.titre,
      k.retablirDouble.phrase,
      k.retablirDouble.cote,
    ),
  };
}

/// Les gestes qui retirent quelque chose : rendus en ton alerte, en dernier.
bool _destructif(GesteCorrection g) =>
    g == GesteCorrection.retirerProfilEleve ||
    g == GesteCorrection.retirerProfilDouble;

/// Vrai si la personne connectee peut corriger les comptes, en ligne.
bool peutCorriger(WidgetRef ref) {
  final CapacitesDirection caps =
      ref.watch(capacitesDirectionProvider).value ?? CapacitesDirection.aucune;
  final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
  return caps.a(CapaciteDirection.comptesCorriger) && !horsLigne;
}

/// Le menu des corrections d'une personne : seulement les gestes qui
/// s'appliquent a elle ([gestesCorrection]). Rien sans la capacite
/// `comptes.corriger`, rien hors ligne, rien sans geste.
class MenuCorrections extends ConsumerWidget {
  /// Cree le menu.
  const MenuCorrections({
    required this.cible,
    required this.origine,
    this.etiquette = false,
    this.surFait,
    this.cleDeclencheur,
    super.key,
  });

  /// La cle posee sur le declencheur, quand il est rendu (tests) : absente,
  /// elle dit que le menu n'est pas montre.
  final Key? cleDeclencheur;

  /// La personne visee.
  final CibleCorrection cible;

  /// D'ou le menu est ouvert.
  final OrigineCorrection origine;

  /// Vrai : le declencheur dit « Corriger le compte » en toutes lettres (le
  /// dossier) ; faux : les trois points d'une carte (la page Famille).
  final bool etiquette;

  /// Appele apres un geste reussi (l'appelant recharge ce qu'il montre).
  final VoidCallback? surFait;

  /// Une entree du menu, par le nom SQL du geste.
  static Key cleGeste(GesteCorrection g) =>
      ValueKey<String>('dossier-geste-${g.nomSql}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!peutCorriger(ref)) return const SizedBox.shrink();
    final List<GesteCorrection> gestes = gestesCorrection(cible, origine);
    if (gestes.isEmpty) return const SizedBox.shrink();
    final String nom = '${cible.prenom} ${cible.nom}'.trim();
    return MenuActions(
      key: cleDeclencheur,
      etiquette: etiquette,
      points: !etiquette,
      libelle: etiquette ? t.ge.comptes.menu : t.ge.comptes.menuDe(nom: nom),
      actions: <EntreeAction>[
        for (final GesteCorrection g in gestes)
          EntreeAction(
            libelle: textesCorrection(g, cible).menu,
            destructif: _destructif(g),
            onChoix: () => FeuilleCorrection.ouvrir(
              context,
              geste: g,
              cible: cible,
              origine: origine,
              surFait: surFait,
            ),
          ),
      ],
    );
  }
}

/// La personne du dossier : ce que dit la fiche, et ce que dit d'elle l'arbre
/// de sa famille (role, profil retire), quand il est lu.
CibleCorrection cibleDuDossier(
  FicheEleveDirection fiche, {
  required String? foyerId,
  Famille? famille,
}) {
  final CibleCorrection? noeud = famille == null
      ? null
      : CibleCorrection.dansFamille(famille, fiche.id);
  return CibleCorrection(
    id: fiche.id,
    prenom: fiche.prenom ?? '',
    nom: fiche.nom ?? '',
    mineur: fiche.tranche != null
        ? fiche.tranche == 'enfant'
        : (noeud?.mineur ?? false),
    role: noeud?.role ?? (fiche.titulaire ? 'guardian' : null),
    apprend: noeud?.apprend ?? true,
    profilRetire: noeud?.profilRetire ?? false,
    titulaire: noeud?.titulaire ?? fiche.titulaire,
    foyerId: foyerId,
    autresEleves: noeud?.autresEleves ?? const <PersonneFamille>[],
  );
}

/// Le menu « Corriger le compte » du dossier de l'eleve : [MenuCorrections],
/// avec les regles de [gestesCorrection] pour le dossier.
class MenuCorrectionsDossier extends ConsumerWidget {
  /// Cree le menu.
  const MenuCorrectionsDossier({required this.fiche, super.key});

  /// La fiche de l'eleve.
  final FicheEleveDirection fiche;

  /// Le declencheur (tests).
  static const Key cle = ValueKey<String>('dossier-corriger');

  /// Une entree du menu, par le nom SQL du geste.
  static Key cleGeste(GesteCorrection g) => MenuCorrections.cleGeste(g);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? foyer =
        ref.watch(dossierEleveProvider(fiche.id)).value?.famille?.id ??
        fiche.foyerId;
    final Famille? famille = foyer == null
        ? null
        : ref.watch(familleDossierProvider(foyer)).value;
    return MenuCorrections(
      cleDeclencheur: cle,
      cible: cibleDuDossier(fiche, foyerId: foyer, famille: famille),
      origine: OrigineCorrection.dossier,
      etiquette: true,
    );
  }
}

enum _Etape { saisie, apercu, fait }

/// La feuille d'une correction : champs, apercu, motif, confirmation.
class FeuilleCorrection extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCorrection({
    required this.geste,
    required this.cible,
    this.origine = OrigineCorrection.famille,
    this.surFait,
    this.choixFamille,
    this.rechercheFamille,
    this.rechercheVisible,
    super.key,
  });

  /// FLUIDITE-2 (revue finale, point 5) : la recherche d'une famille, posee
  /// dans l'en-tete fixe de la feuille ([ouvrir]). Nulle : la feuille pose
  /// son propre champ en tete du rattachement.
  final RechercheFamille? rechercheFamille;

  /// FLUIDITE-2 : vrai tant que la feuille cherche une famille (la feuille
  /// garde alors toute sa hauteur) ; passe a faux quand la famille est
  /// choisie. Nul : la feuille n'en dit rien.
  final ValueNotifier<bool>? choixFamille;

  /// FLUIDITE-2 (arbitrage du pilote du 04/12/2026, point 3a) : vrai tant
  /// que la feuille est a l'etape de saisie ; le champ et « Rechercher »
  /// restent alors en tete, au-dessus de « Famille choisie », comme sur
  /// `main`. Faux a l'apercu et a la fin, ou `main` ne les montrait pas.
  final ValueNotifier<bool>? rechercheVisible;

  /// Le geste.
  final GesteCorrection geste;

  /// La personne visee.
  final CibleCorrection cible;

  /// D'ou la feuille est ouverte : depuis le dossier, un geste qui retire le
  /// profil d'eleve ([dossierDisparait]) mene a la page de la famille.
  final OrigineCorrection origine;

  /// Appele apres un geste reussi.
  final VoidCallback? surFait;

  /// Le bouton qui passe a l'apercu.
  static const Key cleContinuer = ValueKey<String>('correction-continuer');

  /// Le bouton de confirmation.
  static const Key cleConfirmer = ValueKey<String>('correction-confirmer');

  /// Le champ du motif.
  static const Key cleMotif = ValueKey<String>('correction-motif');

  /// L'apercu (tests).
  static const Key cleApercu = ValueKey<String>('correction-apercu');

  /// La phrase « correction faite ».
  static const Key cleFait = ValueKey<String>('correction-fait');

  /// L'erreur.
  static const Key cleErreur = ValueKey<String>('correction-erreur');

  /// Le choix d'une langue du cours (K7), par son code.
  static Key cleLangue(String code) =>
      ValueKey<String>('correction-langue-$code');

  /// Le choix du profil a garder (profil en double), par son identifiant.
  static Key cleGarde(String id) => ValueKey<String>('correction-garde-$id');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required GesteCorrection geste,
    required CibleCorrection cible,
    OrigineCorrection origine = OrigineCorrection.famille,
    VoidCallback? surFait,
  }) {
    // FLUIDITE-2 (revue du pilote, 04/12/2026) : seul le rattachement cherche
    // une famille. La recherche part sur « Rechercher » ou a la validation du
    // champ, jamais pendant la frappe ; ses resultats changent alors la
    // hauteur du contenu, et la feuille garde toute la sienne tant que la
    // liste des familles existe. La famille choisie, le reste (apercu,
    // confirmation) reprend la hauteur de son contenu, en douceur.
    // Arbitrage du pilote du 04/12/2026 (points 2 et 3a) : le champ et
    // « Rechercher », sur une ligne, sont seuls l'en-tete fixe de la feuille ;
    // la phrase d'explication et l'aide du champ sont dans le corps qui
    // defile. Le champ reste en tete pendant toute la saisie, famille choisie
    // comprise, comme sur `main`.
    final bool rattacher = geste == GesteCorrection.rattacherEnfant;
    final ValueNotifier<bool> choixFamille = ValueNotifier<bool>(rattacher);
    final ValueNotifier<bool> rechercheVisible = ValueNotifier<bool>(rattacher);
    final RechercheFamille? recherche = rattacher ? RechercheFamille() : null;
    return AppBottomSheet.ouvrir<void>(
      context,
      titre: textesCorrection(geste, cible).titre,
      libelleFermer: t.ge.comptes.etapes.fermer,
      hauteurPleineSi: choixFamille,
      enteteVisibleSi: rechercheVisible,
      // Revue adverse de 6d6bbd36 (point 3) : pas de `rechercheFixe`. Les
      // familles ne changent qu'avec « Rechercher » : la liste remonte en
      // haut a l'arrivee des resultats (`_chercher`), jamais a la frappe.
      enteteFixe: recherche == null
          ? null
          : (BuildContext _) => _ChampRechercheFamille(recherche: recherche),
      constructeur: (BuildContext _) => LibererAvecLaFeuille(
        objets: <ChangeNotifier>[choixFamille, rechercheVisible, ?recherche],
        child: FeuilleCorrection(
          geste: geste,
          cible: cible,
          origine: origine,
          surFait: surFait,
          choixFamille: choixFamille,
          rechercheFamille: recherche,
          rechercheVisible: rechercheVisible,
        ),
      ),
    );
  }

  @override
  ConsumerState<FeuilleCorrection> createState() => _EtatCorrection();
}

/// FLUIDITE-2 (revue finale, point 5) : la recherche d'une famille, partagee
/// entre l'en-tete fixe (le champ, « Rechercher ») et la feuille (qui
/// interroge le serveur et montre les familles).
class RechercheFamille extends ChangeNotifier {
  /// La saisie.
  final TextEditingController saisie = TextEditingController();

  bool _enCours = false;

  /// Vrai pendant la requete : « Rechercher » montre son attente.
  bool get enCours => _enCours;
  set enCours(bool valeur) {
    if (valeur == _enCours) return;
    _enCours = valeur;
    notifyListeners();
  }

  /// La recherche de la feuille ; posee par elle.
  VoidCallback? lancer;

  /// Appele a chaque frappe (efface l'erreur de la feuille).
  VoidCallback? surFrappe;

  @override
  void dispose() {
    saisie.dispose();
    super.dispose();
  }
}

/// Le champ de recherche d'une famille et son bouton « Rechercher ».
///
/// En-tete fixe de la feuille ([enLigne]) : le champ et son bouton, sans
/// aide (elle est dans le corps), sur une seule ligne quand la largeur le
/// permet (tablette, ordinateur) ; sinon (telephone, texte agrandi) le
/// bouton reste sous le champ, a la place que lui donne `main`. Hors de
/// l'en-tete : la disposition de `main`, le champ avec son aide, puis le
/// bouton dessous.
class _ChampRechercheFamille extends StatelessWidget {
  const _ChampRechercheFamille({required this.recherche, this.enLigne = true});

  final RechercheFamille recherche;

  /// Vrai : l'en-tete fixe de la feuille (sans aide, sur une ligne si la
  /// place le permet).
  final bool enLigne;

  /// La largeur sous laquelle le champ et le bouton ne tiennent plus sur
  /// une ligne (a l'echelle du texte) : le libelle du bouton est long
  /// (« Chercher une famille »), et le champ garde une largeur utile.
  static const double _largeurUneLigne = 480;

  @override
  Widget build(BuildContext context) {
    final k = t.ge.comptes.champs;
    final Widget champ = ChampEtiquete(
      key: cleRechercheFamille,
      libelle: k.rechercher,
      aide: enLigne ? null : k.rechercherAide,
      controller: recherche.saisie,
      onChanged: (String _) => recherche.surFrappe?.call(),
      onSubmitted: (String _) => recherche.lancer?.call(),
    );
    final Widget bouton = ListenableBuilder(
      listenable: recherche,
      builder: (BuildContext _, Widget? _) => ActionPrincipale(
        libelle: k.rechercher,
        niveau: NiveauAction.secondaire,
        pleineLargeur: false,
        enCours: recherche.enCours,
        onPress: () => recherche.lancer?.call(),
      ),
    );
    if (enLigne) {
      return LayoutBuilder(
        builder: (BuildContext contexte, BoxConstraints c) {
          final double echelle = MediaQuery.textScalerOf(contexte).scale(1);
          if (c.maxWidth >= _largeurUneLigne * (echelle < 1 ? 1 : echelle)) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(child: champ),
                Ecart.hMd,
                bouton,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              champ,
              Ecart.vSm,
              Align(alignment: AlignmentDirectional.centerStart, child: bouton),
            ],
          );
        },
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        champ,
        Ecart.vSm,
        Align(alignment: AlignmentDirectional.centerStart, child: bouton),
      ],
    );
  }
}

/// La cle du champ de recherche d'une famille (tests).
const Key cleRechercheFamille = ValueKey<String>(
  'correction-recherche-famille',
);

class _EtatCorrection extends ConsumerState<FeuilleCorrection> {
  final TextEditingController _prenom = TextEditingController();
  final TextEditingController _nom = TextEditingController();
  final TextEditingController _annee = TextEditingController();
  final TextEditingController _preuve = TextEditingController();
  final TextEditingController _motif = TextEditingController();
  late final RechercheFamille _rechercheFamille =
      widget.rechercheFamille ?? RechercheFamille();
  TextEditingController get _recherche => _rechercheFamille.saisie;

  /// Une cle par intention, creee a l'ouverture de la feuille (§4.1).
  final String _cle = const Uuid().v4();
  _Etape _etape = _Etape.saisie;
  String? _genre;
  TypeEleve _type = TypeEleve.mineur;
  LigneFamille? _famille;
  List<LigneFamille>? _resultats;
  bool _rechercheEchec = false;
  String? _langue;
  String? _niveau;
  String? _garde;
  Future<ApercuCorrection>? _apercu;
  bool _envoi = false;
  String? _erreur;
  ReponseGeste? _reponse;

  GesteCorrection get _g => widget.geste;
  CibleCorrection get _c => widget.cible;

  @override
  void initState() {
    super.initState();
    _rechercheFamille
      ..lancer = _chercher
      ..surFrappe = () {
        if (mounted && _erreur != null) setState(() => _erreur = null);
      };
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _prenom,
      _nom,
      _annee,
      _preuve,
      _motif,
    ]) {
      c.dispose();
    }
    _rechercheFamille
      ..lancer = null
      ..surFrappe = null;
    // Une recherche venue de l'en-tete fixe est liberee avec la feuille.
    if (widget.rechercheFamille == null) _rechercheFamille.dispose();
    super.dispose();
  }

  int? get _anneeSaisie => int.tryParse(_annee.text.trim());

  /// Les parametres de l'apercu : les noms du contrat, sans `p_`.
  Map<String, Object?> _parametres() => switch (_g) {
    GesteCorrection.corrigerIdentite => <String, Object?>{
      if (_prenom.text.trim().isNotEmpty) 'prenom': _prenom.text.trim(),
      if (_nom.text.trim().isNotEmpty) 'nom': _nom.text.trim(),
      'genre': ?_genre,
      'annee_naissance': ?_anneeSaisie,
    },
    GesteCorrection.ajouterEnfant => <String, Object?>{
      'foyer': _c.foyerId,
      'prenom': _prenom.text.trim(),
      if (_nom.text.trim().isNotEmpty) 'nom': _nom.text.trim(),
      'genre': _genre,
      'annee_naissance': _anneeSaisie,
    },
    GesteCorrection.rattacherEnfant => <String, Object?>{'foyer': _famille?.id},
    GesteCorrection.changerType => <String, Object?>{
      'type': _type.valeurSql,
      'annee_naissance': ?_anneeSaisie,
      'preuve': _preuve.text.trim(),
    },
    GesteCorrection.ajouterProfilEleveAdulte => <String, Object?>{
      'langue_cours': _langue,
      'niveau': ?_niveau,
    },
    GesteCorrection.retirerProfilDouble => <String, Object?>{'garde': _garde},
    _ => const <String, Object?>{},
  };

  /// Vrai si l'annee saisie est plausible ; une annee vide est permise
  /// quand [obligatoire] est faux.
  bool _anneeValide({required bool obligatoire}) {
    final String brut = _annee.text.trim();
    if (brut.isEmpty) return !obligatoire;
    final int? a = int.tryParse(brut);
    return a != null && a >= 1900 && a <= DateTime.now().year;
  }

  /// Le premier champ qui ne va pas, en une phrase ; nul si tout va.
  String? _verifier() {
    final k = t.ge.comptes.etapes;
    switch (_g) {
      case GesteCorrection.corrigerIdentite:
        final bool rien =
            _prenom.text.trim().isEmpty &&
            _nom.text.trim().isEmpty &&
            _genre == null &&
            _annee.text.trim().isEmpty;
        if (rien) {
          return phraseDuCode(t, 'rien_a_changer', const <String, Object?>{});
        }
        if (!_anneeValide(obligatoire: false)) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
      case GesteCorrection.ajouterEnfant:
        if (_prenom.text.trim().isEmpty ||
            _genre == null ||
            !_anneeValide(obligatoire: true)) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
        final int age = DateTime.now().year - _anneeSaisie!;
        if (age < 6 || age > 17) {
          return phraseDuCode(t, 'age_hors_bornes', const <String, Object?>{});
        }
      case GesteCorrection.rattacherEnfant:
        if (_famille == null) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
      case GesteCorrection.changerType:
        if (_preuve.text.trim().length < 3) return k.motifManque;
        // « obligatoire pour un adulte » (p_annee_naissance, migration COMPTES).
        if (!_anneeValide(obligatoire: _type == TypeEleve.autonome)) {
          return phraseDuCode(
            t,
            'parametre_invalide',
            const <String, Object?>{},
          );
        }
      case GesteCorrection.ajouterProfilEleveAdulte:
        if (_langue == null) return k.langueManque;
      case GesteCorrection.retirerProfilDouble:
        if (_garde == null) return k.gardeManque;
      default:
        break;
    }
    return null;
  }

  void _versApercu() {
    final String? e = _verifier();
    if (e != null) {
      setState(() => _erreur = e);
      return;
    }
    setState(() {
      _erreur = null;
      _etape = _Etape.apercu;
      widget.rechercheVisible?.value = false;
      // Pour K4 a, la lecture serveur prend le foyer a la place du profil
      // (`private.ge_comptes_verif_ajout(p_foyer, ...)`).
      _apercu = ref
          .read(portCorrectionsComptesProvider)
          .apercu(
            _g,
            _g == GesteCorrection.ajouterEnfant ? _c.foyerId! : _c.id,
            _parametres(),
          );
    });
  }

  Future<ReponseGeste> _appeler(String motif) {
    final PortCorrectionsComptes p = ref.read(portCorrectionsComptesProvider);
    return switch (_g) {
      GesteCorrection.changerEleveEnTuteur => p.changerEleveEnTuteur(
        _c.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.retirerProfilEleve => p.retirerProfilEleve(
        _c.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.retablirProfilEleve => p.retablirProfilEleve(
        _c.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.corrigerIdentite => p.corrigerIdentite(
        _c.id,
        prenom: _prenom.text.trim().isEmpty ? null : _prenom.text.trim(),
        nom: _nom.text.trim().isEmpty ? null : _nom.text.trim(),
        genre: _genre,
        anneeNaissance: _anneeSaisie,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.ajouterEnfant => p.ajouterEnfant(
        _c.foyerId!,
        prenom: _prenom.text.trim(),
        nom: _nom.text.trim().isEmpty ? null : _nom.text.trim(),
        genre: _genre!,
        anneeNaissance: _anneeSaisie!,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.rattacherEnfant => p.rattacherEnfant(
        _c.id,
        _famille!.id,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.changerType => p.changerType(
        _c.id,
        _type,
        anneeNaissance: _anneeSaisie,
        preuve: _preuve.text.trim(),
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.ajouterProfilEleveAdulte => p.ajouterProfilEleveAdulte(
        _c.id,
        langueCours: _langue!,
        niveau: _niveau,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.retirerProfilDouble => p.retirerProfilDouble(
        _c.id,
        _garde!,
        motif: motif,
        cle: _cle,
      ),
      GesteCorrection.retablirProfilDouble => p.retablirProfilDouble(
        _c.id,
        motif: motif,
        cle: _cle,
      ),
    };
  }

  Future<void> _confirmer() async {
    final String motif = _motif.text.trim();
    if (motif.length < 3) {
      setState(() => _erreur = t.ge.comptes.etapes.motifManque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final ReponseGeste r = await _appeler(motif);
      if (widget.origine == OrigineCorrection.dossier && dossierDisparait(_g)) {
        widget.surFait?.call();
        if (mounted) _versLaFamille(r);
        return;
      }
      ref
        ..invalidate(ficheEleveDirectionProvider(_c.id))
        ..invalidate(dossierEleveProvider(_c.id));
      if (_c.foyerId != null) {
        ref.invalidate(familleDossierProvider(_c.foyerId!));
      }
      widget.surFait?.call();
      if (mounted) {
        setState(() {
          _reponse = r;
          _etape = _Etape.fait;
          widget.rechercheVisible?.value = false;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _erreur = e is GesteRefuse || e is CapaciteManquante
              ? (e is CapaciteManquante
                    ? t.ge.comptes.etapes.droitManquant
                    : messageDeRefus(e))
              : t.ge.comptes.etapes.nonConfirme,
        );
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  /// La phrase de confirmation d'un geste fait.
  String _phraseFait(ReponseGeste? r) =>
      '${t.ge.comptes.etapes.faitTitre}. ${phraseDuCode(t, r?.code ?? 'fait', r?.params ?? const <String, Object?>{})}';

  /// Le dossier n'existe plus : la feuille se ferme et l'ecran va a la page de
  /// la famille, qui dit la phrase de confirmation et se relit (sans famille
  /// connue : la page Eleves). Les lectures du dossier sont relues apres le
  /// depart, pour que jamais « Cette fiche est introuvable » ne s'affiche.
  void _versLaFamille(ReponseGeste r) {
    final String? foyer = _c.foyerId;
    final String adresse = foyer == null
        ? RoutesGestionEleves.eleves
        : RoutesGestionEleves.famillePour(foyer);
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final GoRouter routeur = GoRouter.of(context);
    if (foyer != null) {
      conteneur
          .read(retourGesteProvider.notifier)
          .poser(RetourGeste(adresse: adresse, phrase: _phraseFait(r)));
    }
    Navigator.of(context).pop();
    routeur.go(adresse);
    conteneur
      ..invalidate(ficheEleveDirectionProvider(_c.id))
      ..invalidate(dossierEleveProvider(_c.id));
    if (foyer != null) conteneur.invalidate(familleDossierProvider(foyer));
  }

  Future<void> _chercher() async {
    final String q = _recherche.text.trim();
    if (q.length < 2) return;
    setState(() => _rechercheEchec = false);
    _rechercheFamille.enCours = true;
    try {
      final r = await ref
          .read(portFamillesProvider)
          .lister(VueFamilles.toutes, recherche: q, taille: 10);
      if (mounted) {
        setState(
          () => _resultats = <LigneFamille>[
            for (final LigneFamille f in r.lignes)
              if (f.id != _c.foyerId) f,
          ],
        );
        // De nouvelles familles : la liste repart de son debut.
        final ScrollPosition? liste = Scrollable.maybeOf(context)?.position;
        if (liste != null && liste.hasPixels) liste.jumpTo(0);
      }
    } on Object {
      if (mounted) setState(() => _rechercheEchec = true);
    } finally {
      if (mounted) _rechercheFamille.enCours = false;
    }
  }

  Widget _champsGenre({required bool inchange}) {
    final k = t.ge.comptes.champs;
    return ControleSegmente<String?>(
      segments: <Segment<String?>>[
        if (inchange) Segment<String?>(valeur: null, libelle: k.inchange),
        Segment<String?>(valeur: 'female', libelle: k.femme),
        Segment<String?>(valeur: 'male', libelle: k.homme),
      ],
      valeur: _genre,
      onChange: (String? v) => setState(() {
        _genre = v;
        _erreur = null;
      }),
    );
  }

  /// La langue du cours (K7) : les langues que l'inscription propose, lues du
  /// serveur ; une longue liste, en cartes compactes, sans carte « Autre ».
  Widget _choixLangue(BuildContext context) {
    final k = t.ge.comptes.champs;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<LangueCours>> langues = ref.watch(
      languesCoursProvider,
    );
    final Widget corps;
    if (langues.hasValue) {
      corps = ChoiceCardGroup(
        key: const ValueKey<String>('correction-langues'),
        compacte: true,
        autoriserSaisieLibre: false,
        options: <OptionChoix>[
          for (final LangueCours l in langues.value!)
            OptionChoix(
              valeur: l.code,
              libelle: l.nom,
              cle: FeuilleCorrection.cleLangue(l.code),
            ),
        ],
        onChange: (ReponseChoix r) => setState(() {
          _langue = r.valeurs.isEmpty ? null : r.valeurs.first;
          _erreur = null;
        }),
      );
    } else if (langues.hasError) {
      corps = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(k.languesErreur, style: textes.bodyMedium),
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              libelle: t.commun.reessayer,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () => ref.invalidate(languesCoursProvider),
            ),
          ),
        ],
      );
    } else {
      corps = const Skeleton.texte(lignes: 3);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.langueCours, style: textes.titleSmall),
        Text(
          k.langueAide,
          style: AppPalette.of(context).inkMuted
              .applyTo(textes.bodyMedium ?? const TextStyle()),
        ),
        Ecart.vSm,
        corps,
      ],
    );
  }

  /// Le niveau declare (K7), facultatif.
  Widget _choixNiveau(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(t.ge.comptes.champs.niveau, style: textes.titleSmall),
        Ecart.vSm,
        ChoiceCardGroup(
          key: const ValueKey<String>('correction-niveaux'),
          compacte: true,
          autoriserSaisieLibre: false,
          options: <OptionChoix>[
            for (final NiveauDeclare n in NiveauDeclare.values)
              OptionChoix(valeur: n.valeurSql, libelle: libelleNiveau(n)),
          ],
          onChange: (ReponseChoix r) => setState(
            () => _niveau = r.valeurs.isEmpty ? null : r.valeurs.first,
          ),
        ),
      ],
    );
  }

  /// Le profil a garder (profil en double) : les autres eleves de la famille.
  Widget _choixGarde(BuildContext context) {
    final k = t.ge.comptes.champs;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.garder, style: textes.titleSmall),
        Text(
          k.garderAide,
          style: AppPalette.of(context).inkMuted
              .applyTo(textes.bodyMedium ?? const TextStyle()),
        ),
        Ecart.vSm,
        ChoiceCardGroup(
          key: const ValueKey<String>('correction-gardes'),
          compacte: true,
          autoriserSaisieLibre: false,
          options: <OptionChoix>[
            for (final PersonneFamille p in _c.autresEleves)
              OptionChoix(
                valeur: p.id,
                libelle: isolerSens('${p.prenom} ${p.nom}'.trim()),
                cle: FeuilleCorrection.cleGarde(p.id),
              ),
          ],
          onChange: (ReponseChoix r) => setState(() {
            _garde = r.valeurs.isEmpty ? null : r.valeurs.first;
            _erreur = null;
          }),
        ),
      ],
    );
  }

  List<Widget> _saisie(BuildContext context) {
    final k = t.ge.comptes.champs;
    final TextTheme textes = Theme.of(context).textTheme;
    void efface(String _) => setState(() => _erreur = null);
    final Widget champAnnee = ChampEtiquete(
      libelle: k.anneeNaissance,
      aide: k.anneeAide,
      controller: _annee,
      keyboardType: TextInputType.number,
      onChanged: efface,
    );
    return switch (_g) {
      GesteCorrection.corrigerIdentite => <Widget>[
        Text(k.laisserVide, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          libelle: k.prenom,
          controller: _prenom,
          onChanged: efface,
        ),
        Ecart.vMd,
        ChampEtiquete(libelle: k.nom, controller: _nom, onChanged: efface),
        Ecart.vMd,
        _champsGenre(inchange: true),
        Ecart.vMd,
        champAnnee,
      ],
      GesteCorrection.ajouterEnfant => <Widget>[
        ChampEtiquete(
          libelle: k.prenom,
          controller: _prenom,
          onChanged: efface,
        ),
        Ecart.vMd,
        ChampEtiquete(libelle: k.nom, controller: _nom, onChanged: efface),
        Ecart.vMd,
        _champsGenre(inchange: false),
        Ecart.vMd,
        champAnnee,
      ],
      GesteCorrection.rattacherEnfant => <Widget>[
        if (widget.rechercheFamille == null) ...<Widget>[
          _ChampRechercheFamille(recherche: _rechercheFamille, enLigne: false),
          Ecart.vMd,
        ] else ...<Widget>[
          // L'aide du champ, sortie de l'en-tete fixe (arbitrage du pilote
          // du 04/12/2026, point 2), sous la phrase d'explication.
          Text(
            k.rechercherAide,
            key: const ValueKey<String>('correction-recherche-aide'),
            style: AppPalette.of(context).inkMuted
                .applyTo(textes.bodySmall ?? const TextStyle()),
          ),
          Ecart.vMd,
        ],
        if (_famille case final LigneFamille f)
          Text(
            k.choisie(nom: isolerSens(f.nom)),
            key: const ValueKey<String>('correction-famille-choisie'),
            style: textes.titleSmall,
          )
        else if (_rechercheEchec)
          Text(k.familleErreur, style: textes.bodyMedium)
        else if (_resultats != null && _resultats!.isEmpty)
          Text(k.aucuneFamille, style: textes.bodyMedium)
        else if (_resultats != null)
          CarteLignes(
            lignes: <Widget>[
              for (final LigneFamille f in _resultats!)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        '${isolerSens(f.nom)} · ${f.titulairePrenom}',
                        style: textes.titleSmall,
                      ),
                      ActionPrincipale(
                        key: ValueKey<String>('correction-famille-${f.id}'),
                        libelle: k.choisir,
                        niveau: NiveauAction.secondaire,
                        pleineLargeur: false,
                        onPress: () => setState(() {
                          _famille = f;
                          widget.choixFamille?.value = false;
                          _erreur = null;
                        }),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
      GesteCorrection.changerType => <Widget>[
        ControleSegmente<TypeEleve>(
          segments: <Segment<TypeEleve>>[
            Segment<TypeEleve>(valeur: TypeEleve.mineur, libelle: k.enfant),
            Segment<TypeEleve>(valeur: TypeEleve.autonome, libelle: k.adulte),
          ],
          valeur: _type,
          onChange: (TypeEleve v) => setState(() => _type = v),
        ),
        Ecart.vMd,
        champAnnee,
        Ecart.vMd,
        ChampEtiquete(
          libelle: k.preuve,
          aide: k.preuveAide,
          controller: _preuve,
          maxLines: 2,
          onChanged: efface,
        ),
      ],
      GesteCorrection.ajouterProfilEleveAdulte => <Widget>[
        _choixLangue(context),
        Ecart.vLg,
        _choixNiveau(context),
      ],
      GesteCorrection.retirerProfilDouble => <Widget>[_choixGarde(context)],
      _ => <Widget>[],
    };
  }

  /// Les lignes de ce qui va changer, lues des effets rendus par le serveur.
  List<String> _lignesEffets(ApercuCorrection a) {
    final k = t.ge.comptes.etapes;
    int? n(String cle) {
      final Object? v = a.effets[cle];
      return v is num ? v.toInt() : null;
    }

    final List<String> rangs = _mois(a.effets['rangARevoir']);
    final List<String> factures = <String>[
      for (final Object? f
          in (a.effets['factures'] as List?) ?? const <Object?>[])
        if (f is Map && f['mois'] is String && f['totalMineur'] is num)
          k.factureDetail(
            mois: nomDuMois(
              DateTime.parse(f['mois'] as String),
              avecAnnee: true,
            ),
            montant: formaterMontant(
              Montant(
                (f['totalMineur'] as num).toInt(),
                (f['devise'] as String?) ?? 'USD',
              ),
            ),
          ),
    ];
    return <String>[
      if (n('classesQuittees') case final int c when c > 0)
        k.classesQuittees(n: c),
      if (factures.isNotEmpty)
        ...factures
      else if (n('facturesAnnulees') case final int c when c > 0)
        k.facturesAnnulees(n: c),
      // V1-GESTES-SUITE : la bourse du double, que le profil garde porte aussi.
      if (n('boursesFermees') case final int c when c > 0) k.boursesFermees,
      if (n('seancesAVenirQuittees') case final int c when c > 0)
        k.seancesQuittees(n: c),
      if (n('pausesAnnulees') case final int c when c > 0)
        k.pausesAnnulees(n: c),
      if (n('facturesFuturesFinancees') case final int c when c > 0)
        k.facturesFinancees(n: c),
      if (a.effets['factureMoisCourant'] != null) k.factureMois,
      if (n('seancesConservees') case final int c when c > 0)
        k.seancesConservees(n: c),
      if (n('facturesRestentAnnulees') case final int c when c > 0)
        k.facturesRestentAnnulees(n: c),
      if (n('classesNonRetablies') case final int c when c > 0)
        k.classesNonRetablies(n: c),
      if (n('pausesNonRetablies') case final int c when c > 0)
        k.pausesNonRetablies(n: c),
      if (n('seancesAVenirHorsClasse') case final int c when c > 0)
        k.seancesHorsClasse(n: c),
      // Le rang de fratrie n'est pas recalcule : la direction revoit la remise.
      if (rangs.isNotEmpty) k.rangARevoir(mois: rangs.join(', ')),
    ];
  }

  /// Des mois rendus par le serveur (« 2026-11-01 »), en toutes lettres.
  static List<String> _mois(Object? liste) => <String>[
    for (final Object? m in (liste as List?) ?? const <Object?>[])
      if (m is String && DateTime.tryParse(m) != null)
        nomDuMois(DateTime.parse(m), avecAnnee: true),
  ];

  /// Ce que porte un profil en double qui ne peut pas etre retire.
  List<String> _lignesHistorique(Map<String, Object?> params) {
    final h = t.ge.comptes.etapes.historique;
    int n(String cle) {
      final Object? v = params[cle];
      return v is num ? v.toInt() : 0;
    }

    return <String>[
      if (n('facturesFinancees') > 0)
        h.facturesFinancees(n: n('facturesFinancees')),
      if (n('paiements') > 0) h.paiements(n: n('paiements')),
      if (n('paiementsEnCours') > 0)
        h.paiementsEnCours(n: n('paiementsEnCours')),
      if (n('portefeuille') > 0) h.portefeuille(n: n('portefeuille')),
      if (n('bourses') > 0) h.bourses(n: n('bourses')),
      if (n('evaluations') > 0) h.evaluations(n: n('evaluations')),
      if (n('souratesValidees') > 0)
        h.souratesValidees(n: n('souratesValidees')),
      if (n('resumes') > 0) h.resumes(n: n('resumes')),
      if (n('observations') > 0) h.observations(n: n('observations')),
      if (n('devoirs') > 0) h.devoirs(n: n('devoirs')),
      if (n('notes') > 0) h.notes(n: n('notes')),
      if (n('progression') > 1) h.progression(n: n('progression')),
      if (n('messages') > 0) h.messages(n: n('messages')),
    ];
  }

  Widget _apercuVue(BuildContext context, ApercuCorrection a) {
    final k = t.ge.comptes.etapes;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<String> lignes = _lignesEffets(a);
    // Ce qui empeche le retrait d'un double, ligne a ligne : ce que le profil
    // porte, ou les factures qui n'existent que sur lui (une vraie dette).
    final List<String> historique = switch (a.blocage?.code) {
      'historique_a_fusionner' => _lignesHistorique(a.blocage!.params),
      'facture_sans_equivalent' => <String>[
        for (final String m in _mois(a.blocage!.params['mois']))
          k.factureSansEquivalent(mois: m),
      ],
      _ => const <String>[],
    };
    return Column(
      key: FeuilleCorrection.cleApercu,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          k.apercuTitre,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        if (lignes.isEmpty)
          Text(k.aucunEffet, style: textes.bodyMedium)
        else
          for (final String l in lignes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(l, style: textes.bodyMedium),
            ),
        Ecart.vMd,
        Text(
          k.coteTitre,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(textesCorrection(_g, _c).cote, style: textes.bodyMedium),
        if (a.blocage case final BlocageCorrection bl) ...<Widget>[
          Ecart.vMd,
          BandeauAttention(
            titre: k.blocageTitre,
            message: phraseDuCode(t, bl.code, bl.params),
            ton: TonEtat.alerte,
          ),
          if (historique.isNotEmpty) ...<Widget>[
            Ecart.vMd,
            if (a.blocage!.code == 'historique_a_fusionner')
              Text(
                k.historique.titre,
                style: palette.inkStrong.applyTo(
                  textes.titleSmall ?? const TextStyle(),
                ),
              ),
            Ecart.vXs,
            for (final String l in historique)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(l, style: textes.bodyMedium),
              ),
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.comptes.etapes;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final Widget? erreur = _erreur == null
        ? null
        : Semantics(
            liveRegion: true,
            child: Text(
              _erreur!,
              key: FeuilleCorrection.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          );
    if (_etape == _Etape.fait) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _phraseFait(_reponse),
              key: FeuilleCorrection.cleFait,
              style: textes.bodyMedium,
            ),
          ),
          Ecart.vXl,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              libelle: k.fermer,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      );
    }
    if (_etape == _Etape.apercu) {
      return FutureBuilder<ApercuCorrection>(
        future: _apercu,
        builder: (BuildContext context, AsyncSnapshot<ApercuCorrection> s) {
          if (s.hasError) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(k.apercuErreur, style: textes.bodyMedium),
                Ecart.vLg,
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActionPrincipale(
                    libelle: k.retour,
                    niveau: NiveauAction.secondaire,
                    pleineLargeur: false,
                    onPress: () => setState(() {
                      _etape = _Etape.saisie;
                      widget.rechercheVisible?.value = true;
                    }),
                  ),
                ),
              ],
            );
          }
          final ApercuCorrection? a = s.data;
          if (a == null) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(k.apercuChargement, style: textes.bodyMedium),
                Ecart.vMd,
                const Skeleton.texte(lignes: 3),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _apercuVue(context, a),
              if (a.permis) ...<Widget>[
                Ecart.vLg,
                Text(
                  k.motifTitre,
                  style: palette.inkStrong.applyTo(
                    textes.titleSmall ?? const TextStyle(),
                  ),
                ),
                Ecart.vSm,
                ChampEtiquete(
                  cleChamp: FeuilleCorrection.cleMotif,
                  libelle: k.motifLibelle,
                  aide: k.motifAide,
                  controller: _motif,
                  maxLines: 2,
                  onChanged: (String _) => setState(() => _erreur = null),
                ),
              ],
              Ecart.vLg,
              ?erreur,
              if (erreur != null) Ecart.vMd,
              if (a.permis)
                ActionPrincipale(
                  key: FeuilleCorrection.cleConfirmer,
                  libelle: k.confirmer,
                  enCours: _envoi,
                  onPress: _confirmer,
                ),
              Ecart.vSm,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ActionPrincipale(
                  libelle: k.retour,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  onPress: () => setState(() {
                    _etape = _Etape.saisie;
                    widget.rechercheVisible?.value = true;
                    _erreur = null;
                  }),
                ),
              ),
            ],
          );
        },
      );
    }
    final bool sansChamp =
        _g == GesteCorrection.changerEleveEnTuteur ||
        _g == GesteCorrection.retirerProfilEleve ||
        _g == GesteCorrection.retablirProfilEleve ||
        _g == GesteCorrection.retablirProfilDouble;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // La phrase en tete du corps, toujours a la meme place (arbitrage du
        // pilote du 04/12/2026, point 2).
        Text(textesCorrection(_g, _c).phrase, style: textes.bodyMedium),
        if (!sansChamp) ...<Widget>[Ecart.vLg, ..._saisie(context)],
        Ecart.vLg,
        ?erreur,
        if (erreur != null) Ecart.vMd,
        ActionPrincipale(
          key: FeuilleCorrection.cleContinuer,
          libelle: k.continuer,
          niveau: NiveauAction.secondaire,
          onPress: _versApercu,
        ),
      ],
    );
  }
}
