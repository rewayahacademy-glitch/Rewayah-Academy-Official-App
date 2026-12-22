// Mes Classes (ENS-09, EN-3) : la deuxieme destination de la coquille
// enseignant (E10). Une ligne par Classe, dans une seule carte groupee
// (K-42 point 4), triee comme le demande le doc 04 §12.2. Aucun filtre, aucun
// « + Nouvelle classe » (E18) : le tri suffit, et l'enseignant ne cree rien
// d'administratif.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/controle/service_controle.dart' show graceApresFin;
import '../../core/domain/enums.dart';
import '../../core/enseignant/cta_seance.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/planning/service_planning.dart' show Creneau;
import '../../core/point_seance/port_point_seance.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/rejoindre_classe.dart';
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/port_horloge_seance.dart'
    show depassementClasseProvider;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/pre_vol.dart' show seuilOuvertureSalle;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/point_rappel.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider;
import '../accueil_famille/bascule_serveur.dart'
    show heureServeurParAncre, serveurAuMoment;
import '../admin_groupes/genre_classe_libelles.dart' show libellePublicClasse;
import '../attente_classe/entree_presentation_classes.dart';
import '../com_messages/entree_messages_contexte.dart';
import '../journee/journee_page.dart'
    show entrerEnSalle, maintenantJourneeProvider, sansPointAEcrire;
import '../suivi_eleve/entree_bibliotheque.dart';

/// Ce que `mes_groupes_v` ne porte pas encore d'une Classe : son niveau, sa
/// langue, et le fait que l'enseignant l'assure en remplacement.
///
/// **Aucune source serveur a ce jour** (backend reporte a BR-1) : la
/// demonstration surcharge [detailsClassesProvider]. Sans detail, la ligne
/// n'affiche simplement pas ces mots ; rien n'est invente (DESIGN-GOV §1).
@immutable
class DetailClasse {
  /// Cree le detail.
  const DetailClasse({
    this.niveau,
    this.langue,
    this.remplacement = false,
    this.etapeOrdre,
    this.etapeNom,
  });

  /// Le niveau de la Classe, s'il est connu.
  final int? niveau;

  /// La langue d'enseignement, lisible.
  final String? langue;

  /// L'ordre de l'etape du programme de la Classe (version publiee), ou
  /// `null` : etape inconnue, rien n'est affiche a sa place.
  final int? etapeOrdre;

  /// Le nom de l'etape, rendu par le serveur ; `null` avec [etapeOrdre].
  final String? etapeNom;

  /// Vrai quand l'enseignant assure cette Classe en remplacement. Un
  /// remplacement modifie une seance, jamais le titulaire (E1).
  final bool remplacement;
}

/// Les details des Classes, par identifiant de groupe. Vide tant que la
/// source n'est pas branchee (BR-1).
final Provider<Map<String, DetailClasse>> detailsClassesProvider =
    Provider<Map<String, DetailClasse>>(
      (Ref _) => const <String, DetailClasse>{},
    );

/// La vue des Classes : en cartes ou en lignes (maquette `classes.html` et
/// `classes-liste.html`). Memoire de session, jamais persistee.
enum VueClasses {
  /// Une carte par Classe.
  grille,

  /// Une ligne par Classe, dans une carte groupee.
  liste,
}

/// Le choix de vue de la session.
class VueClassesChoisie extends Notifier<VueClasses> {
  @override
  VueClasses build() => VueClasses.grille;

  /// Retient [vue] pour la session.
  void choisir(VueClasses vue) => state = vue;
}

/// La vue choisie, la grille par defaut.
final NotifierProvider<VueClassesChoisie, VueClasses> vueClassesProvider =
    NotifierProvider<VueClassesChoisie, VueClasses>(VueClassesChoisie.new);

/// Une Classe telle que la liste la montre.
@immutable
class ClasseListee {
  /// Cree la ligne.
  const ClasseListee({
    required this.groupe,
    this.seance,
    this.detail = const DetailClasse(),
    this.cahierAValider = false,
    this.pointAEcrire = false,
  });

  /// Le groupe, tel que `mes_groupes_v` le rend.
  final GroupeEnseignant groupe;

  /// La seance en cours ou la prochaine, ou nulle.
  final SeanceEnseignant? seance;

  /// Le debut de [seance], ou nul.
  DateTime? get prochaine => seance?.debut;

  /// Niveau, langue, remplacement.
  final DetailClasse detail;

  /// Vrai quand un cahier de seance de cette Classe n'est pas valide (K-45).
  final bool cahierAValider;

  /// Vrai quand une seance de cette Classe attend son point de fin de seance.
  final bool pointAEcrire;

  /// Vrai quand il reste quelque chose a ecrire apres un cours.
  bool get aCompleter => pointAEcrire || cahierAValider;
}

/// Compose les lignes et les trie selon le doc 04 §12.2 :
/// 1. la Classe dont la seance est la plus proche, puis les suivantes dans
///    l'ordre de leur prochaine seance ;
/// 2. les autres Classes actives, sans prochaine seance, par nom.
///
/// `mes_groupes_v` ne rend que les groupes actifs de l'enseignant : une Classe
/// sans prochaine seance y reste donc pertinente. Quand le serveur fournira un
/// ordre metier, il remplacera celui-ci.
List<ClasseListee> classesTriees({
  required List<GroupeEnseignant> groupes,
  required List<SeanceEnseignant> seances,
  required List<CahierEnRetard> cahiers,
  required Map<String, DetailClasse> details,
  required DateTime maintenant,
  List<PointAFaire> points = const <PointAFaire>[],
}) {
  final Map<String, SeanceEnseignant> prochaines = <String, SeanceEnseignant>{};
  for (final SeanceEnseignant s in seances) {
    final String? id = s.groupeId;
    if (id == null) continue;
    final bool aVenir =
        (s.statut == StatutSeance.planifiee ||
            s.statut == StatutSeance.enCours) &&
        s.fin.isAfter(maintenant);
    if (!aVenir) continue;
    final SeanceEnseignant? deja = prochaines[id];
    if (deja == null || s.debut.isBefore(deja.debut)) prochaines[id] = s;
  }
  // Une seance dont le point est attendu n'attend pas aussi son cahier.
  final Set<String?> aValider = <String?>{
    for (final CahierEnRetard c in sansPointAEcrire(cahiers, points))
      c.groupeId,
  };
  final Set<String?> aPointer = <String?>{
    for (final PointAFaire p in points) p.groupeId,
  };

  final List<ClasseListee> lignes = <ClasseListee>[
    for (final GroupeEnseignant g in groupes)
      ClasseListee(
        groupe: g,
        seance: prochaines[g.id],
        detail: details[g.id] ?? const DetailClasse(),
        cahierAValider: aValider.contains(g.id),
        pointAEcrire: aPointer.contains(g.id),
      ),
  ];
  lignes.sort((ClasseListee a, ClasseListee b) {
    final DateTime? pa = a.prochaine;
    final DateTime? pb = b.prochaine;
    if (pa != null && pb != null) return pa.compareTo(pb);
    if (pa != null) return -1;
    if (pb != null) return 1;
    return a.groupe.libelle.compareTo(b.groupe.libelle);
  });
  return lignes;
}

/// `ENS-09` : les Classes de l'enseignant.
class MesClassesPage extends ConsumerWidget {
  /// Cree la page.
  const MesClassesPage({super.key, this.onOuvrirClasse, this.ouvrable});

  /// Ce que fait une ligne pressee. Par defaut, l'Espace Classe (`ENS-07`) ;
  /// la demonstration le remplace pour rester dans ses donnees.
  final void Function(String groupeId)? onOuvrirClasse;

  /// Vrai pour une Classe qui s'ouvre ; par defaut, toutes. La demonstration
  /// n'ouvre que celle dont elle a les donnees (E3) : une ligne sans
  /// destination n'a ni chevron ni appui.
  final bool Function(String groupeId)? ouvrable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // HEURES-PROFIL H1 (12/11/2026) : la page ecoute le fuseau du profil ;
    // quand il arrive apres son premier rendu, ses heures se redessinent.
    ref.watch(monHorlogeProvider);
    final AsyncValue<List<GroupeEnseignant>> groupes = ref.watch(
      groupesEnseignantProvider,
    );
    final VueClasses vue = ref.watch(vueClassesProvider);

    final Widget corps;
    if (groupes.hasError && !groupes.hasValue) {
      corps = EmptyState(
        message: t.enseignant.classes.erreur,
        icone: AppIcons.avertissement,
        libelleAction: t.commun.reessayer,
        onAction: () => ref.invalidate(groupesEnseignantProvider),
      );
    } else if (!groupes.hasValue) {
      // Le squelette prend la forme de la liste : une carte groupee de trois
      // lignes. Un seul noeud lu.
      corps = Semantics(
        label: t.enseignant.classes.chargement,
        child: const ExcludeSemantics(child: Skeleton.liste(lignes: 3)),
      );
    } else if (groupes.requireValue.isEmpty) {
      corps = EmptyState(
        message: t.enseignant.classes.vide,
        invitation: t.enseignant.classes.videDetail,
        icone: AppIcons.classes,
        registre: RegistreVide.subi,
      );
    } else {
      // Seances et cahiers sont des precisions : s'ils manquent, la liste
      // reste lisible, sans prochaine seance ni point de rappel.
      final List<SeanceEnseignant> seances =
          ref.watch(seancesEnseignantProvider).value ??
          const <SeanceEnseignant>[];
      final List<CahierEnRetard> cahiers =
          ref.watch(cahiersEnRetardProvider).value ?? const <CahierEnRetard>[];
      final List<PointAFaire> points =
          ref.watch(pointsAFaireProvider).value ?? const <PointAFaire>[];
      final Map<String, DetailClasse> details = ref.watch(
        detailsClassesProvider,
      );
      final void Function(String) ouvrir =
          onOuvrirClasse ??
          // `push` : le retour de l'Espace Classe se referme sur Mes classes
          // (R1).
          (String id) => GoRouter.of(context).push(Routes.groupePour(id));
      VoidCallback? appui(ClasseListee l) =>
          (ouvrable?.call(l.groupe.id) ?? true)
          ? () => ouvrir(l.groupe.id)
          : null;
      // Mes classes (directeur, 30/10/2026) : l'ordre se recalcule a chaque
      // bascule (ouverture a T-20, debut, fin) et a chaque minute, sans
      // recharger.
      // C1-FENETRE (revue du pilote, 04/12/2026, point 1) : T-5 a l'heure du
      // serveur, lue dans l'ancre (une seule lecture par session).
      final AncreServeur? ancre = ref.watch(ancreServeurMesureeProvider).value;
      corps = CadenceSeance(
        lire: ref.watch(maintenantJourneeProvider),
        instants: <DateTime>[
          for (final SeanceEnseignant s in seances)
            ...basculesSeance(
              s.debut,
              s.fin,
              grace: ref.watch(depassementClasseProvider(s.groupeId)),
            ),
        ],
        entreesServeur: <DateTime>[
          for (final SeanceEnseignant s in seances) entreeSeance(s.debut),
        ],
        heureServeur: heureServeurParAncre(ancre),
        constructeur: (DateTime maintenant) {
          final List<ClasseListee> lignes = classesTriees(
            groupes: groupes.requireValue,
            seances: seances,
            cahiers: cahiers,
            details: details,
            maintenant: maintenant,
            points: points,
          );
          bool enDirectDe(ClasseListee l, DateTime m) =>
              _cta(
                l,
                m,
                (String? g) => ref.read(depassementClasseProvider(g)),
              )?.enDirect ??
              false;
          // La Classe en cours ou la plus proche, seule mise en avant ; les
          // autres suivent dans l'ordre de leur prochaine seance.
          final ClasseListee? une =
              lignes.isNotEmpty && lignes.first.seance != null
              ? lignes.first
              : null;
          final List<ClasseListee> autres = une == null
              ? lignes
              : lignes.sublist(1);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (une != null && vue == VueClasses.liste)
                ClasseALaUne(
                  key: const ValueKey<String>('classes-a-la-une'),
                  classe: une,
                  maintenant: maintenant,
                  ancre: ancre,
                  onOuvrir: appui(une),
                ),
              if (une != null && vue == VueClasses.liste && autres.isNotEmpty)
                Ecart.vSection,
              if (autres.isNotEmpty ||
                  (une != null && vue == VueClasses.grille))
                vue == VueClasses.liste
                    ? _CarteLignes(
                        lignes: <Widget>[
                          for (final ClasseListee l in autres)
                            _LigneClasse(
                              classe: l,
                              maintenant: maintenant,
                              onOuvrir: appui(l),
                              enDirect: enDirectDe(l, maintenant),
                            ),
                        ],
                      )
                    : _GrilleClasses(
                        cartes: <Widget>[
                          // La Classe a la une : la meme carte, en premier.
                          if (une != null)
                            ClasseALaUne(
                              key: const ValueKey<String>('classes-a-la-une'),
                              classe: une,
                              maintenant: maintenant,
                              ancre: ancre,
                              onOuvrir: appui(une),
                            ),
                          for (final ClasseListee l in autres)
                            _CarteClasse(
                              classe: l,
                              maintenant: maintenant,
                              onOuvrir: appui(l),
                              enDirect: enDirectDe(l, maintenant),
                            ),
                        ],
                      ),
            ],
          );
        },
      );
    }

    // L11 (maquette `enseignant/classes.html`, 11/12/2026) : sur ordinateur,
    // les Classes a gauche et, a droite, « Commun a toutes vos classes » (la
    // Bibliotheque, la presentation aux familles, l'entree des Messages) ;
    // sur telephone, la Bibliotheque en tete, puis les Classes, puis le reste,
    // dans l'ordre d'avant. Aucune entree n'est retiree, aucune n'est doublee.
    final Widget bibliotheque = EntreeBibliothequeMaClasse(
      legende: t.tc.bibliotheque.detail.entreeDetailEnseignant,
    );
    // SUIVI-ATTENTE (S5) : « Me presenter aux familles », pour les classes
    // recentes ; silencieux sinon. COM-F : l'entree generale des Messages,
    // vide tant que la voie COM-MSG ne la remplit pas.
    final List<GroupeEnseignant>? lues = groupes.hasValue
        ? groupes.requireValue
        : null;
    final bool avecListe = lues != null && lues.isNotEmpty;
    // « 4 classes · 18 eleves » : seulement quand les Classes sont lues.
    final String? resume = !avecListe
        ? null
        : t.enseignant.classes.resume(
            classes: t.enseignant.classes.nombreClasses(nombre: lues.length),
            eleves: t.enseignant.classes.eleves(
              nombre: lues.fold<int>(
                0,
                (int somme, GroupeEnseignant g) => somme + g.nbMembres,
              ),
            ),
          );
    // Maquette : la bascule est petite, sur la ligne du titre a droite
    // (ordinateur) ; au telephone, a droite du sous-titre.
    final bool etroit = MediaQuery.sizeOf(context).width < 600;
    final Widget bascule = _BasculeVue(
      vue: vue,
      onChange: ref.read(vueClassesProvider.notifier).choisir,
      compacte: etroit,
    );
    return PageShell(
      titre: t.enseignant.classes.titre,
      actionsEntete: <Widget>[if (avecListe && !etroit) bascule],
      sousTitre: etroit ? null : resume,
      ligneSousTitre: avecListe && etroit
          ? _LigneResume(resume: resume!, bascule: bascule)
          : null,
      child: LayoutBuilder(
        builder: (BuildContext contexte, BoxConstraints contraintes) {
          final double facteur = math.max(
            1,
            MediaQuery.textScalerOf(contexte).scale(1),
          );
          if (contraintes.maxWidth / facteur >= seuilColonnes) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: corps),
                Ecart.hXxl,
                SizedBox(
                  width: largeurCommun * facteur,
                  child: Column(
                    key: const ValueKey<String>('classes-commun'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SectionHeader(titre: t.enseignant.classes.commun),
                      Ecart.vSm,
                      bibliotheque,
                      const EntreePresentationClasses(ecartAvant: Ecart.vXl),
                      const EntreeMessagesContexte(ecartAvant: Ecart.vXl),
                    ],
                  ),
                ),
              ],
            );
          }
          return Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppPage.largeurReglages,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  bibliotheque,
                  corps,
                  const EntreePresentationClasses(ecartAvant: Ecart.vSection),
                  const EntreeMessagesContexte(ecartAvant: Ecart.vSection),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// La largeur utile, a texte 100 %, a partir de laquelle « Commun a toutes
  /// vos classes » se pose a droite des Classes.
  static const double seuilColonnes = 880;

  /// La largeur de la colonne « Commun » sur ordinateur (maquette : 360).
  static const double largeurCommun = 360;
}

/// Les Classes en cartes : deux colonnes quand la place le permet (320 de
/// large au moins par carte, texte agrandi compris), une seule sinon. Aucune
/// hauteur fixe : chaque rangee prend la hauteur de ses cartes.
class _GrilleClasses extends StatelessWidget {
  const _GrilleClasses({required this.cartes});

  final List<Widget> cartes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext contexte, BoxConstraints contraintes) {
      final double facteur = math.max(
        1,
        MediaQuery.textScalerOf(contexte).scale(1),
      );
      final int colonnes =
          contraintes.maxWidth / facteur >= 2 * 320 + AppSpacing.lg ? 2 : 1;
      final List<Widget> rangees = <Widget>[];
      for (int i = 0; i < cartes.length; i += colonnes) {
        rangees.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int j = 0; j < colonnes; j++) ...<Widget>[
                  if (j > 0) Ecart.hLg,
                  Expanded(
                    child: i + j < cartes.length
                        ? cartes[i + j]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final (int i, Widget r) in rangees.indexed) ...<Widget>[
            if (i > 0) Ecart.vLg,
            r,
          ],
        ],
      );
    },
  );
}

/// L'etat du bouton d'une Classe a [maintenant] (CTA-FIN-1, `ctaSeance`) :
/// le seuil d'ouverture est [seuilOuvertureSalle], la source unique.
CtaSeance? _cta(
  ClasseListee l,
  DateTime maintenant,
  Duration Function(String? groupeId) graceDe,
) {
  final SeanceEnseignant? s = l.seance;
  return s == null
      ? null
      : ctaDeSeance(
          s,
          maintenant,
          fenetreAcces: seuilOuvertureSalle,
          graceApresFin: graceApresFin,
          graceDe: graceDe,
        );
}

/// « 3 élèves ».
String _effectif(ClasseListee l) => l.groupe.nbMembres == 1
    ? t.enseignant.classes.eleveUn
    : t.enseignant.classes.eleves(nombre: l.groupe.nbMembres);

/// « Etape 2 · Lire avec les voyelles », ou `null` quand le serveur ne dit
/// pas l'etape (programme non publie, Classe sans etape) : rien n'est
/// affiche a sa place, pas de « Etape ? ».
String? _etape(ClasseListee l) {
  final int? ordre = l.detail.etapeOrdre;
  final String? nom = l.detail.etapeNom;
  if (ordre == null || nom == null || nom.trim().isEmpty) return null;
  return isolerSens(t.enseignant.classes.etape(n: ordre, nom: nom));
}

/// La teinte d'identite d'une Classe : stable (FNV-1a sur son identifiant),
/// prise parmi les teintes d'identite pastel (les plus douces, en clair comme en
/// sombre).
/// Public : le dossier de la Classe (`FicheGroupePage`) porte la meme teinte.
AppColorPair teinteClasse(AppPalette palette, String cle) {
  final List<AppColorPair> douces = <AppColorPair>[
    for (final AppColorPair c in palette.teintesIdentite)
      // Meme douceur que le lilas et le peche : clair 0,88 et plus ; sombre
      // 0,2 au plus.
      if (palette.estSombre
          ? HSLColor.fromColor(c.background).lightness <= 0.2
          : HSLColor.fromColor(c.background).lightness >= 0.88)
        c,
  ];
  final List<AppColorPair> source = douces.isEmpty
      ? palette.teintesIdentite
      : douces;
  int h = 0x811c9dc5;
  for (final int u in cle.codeUnits) {
    h = ((h ^ u) * 0x01000193) & 0xFFFFFFFF;
  }
  return source[h % source.length];
}

/// Les initiales d'un nom de Classe : « An-Nour » donne « AN ».
String _monogramme(String libelle) {
  final List<String> mots = libelle
      .split(RegExp(r'[\s\-‐-―]+'))
      .where((String m) => m.isNotEmpty)
      .toList();
  if (mots.isEmpty) return '';
  final List<String> lettres = mots.length == 1
      ? mots.first.characters.take(2).toList()
      : <String>[for (final String m in mots.take(2)) m.characters.first];
  return lettres.join().toUpperCase();
}

/// Pour qui est la Classe : « Enfants » ou « Adultes », ou, quand le serveur
/// dit son genre (P6-AGE-GENRE-CLASSE), « Filles », « Hommes », « Enfants ·
/// Mixte ». Le serveur ne porte aucune tranche d'age : elle n'est pas dite.
String _public(ClasseListee l) =>
    libellePublicClasse(l.groupe.type, l.groupe.genre) ??
    (l.groupe.type == TypePublicGroupe.adulte
        ? t.enseignant.classes.publicAdultes
        : t.enseignant.classes.publicEnfants);

/// « Aujourd'hui 19:00 », « Demain 17:00 » ou « jeudi 18:00 », a l'heure du
/// profil ; `null` sans prochaine seance.
String? _quandCourt(ClasseListee l, DateTime maintenant) {
  final DateTime? p = l.prochaine;
  if (p == null) return null;
  final DateTime murale = chezMoi(p);
  final DateTime jour = chezMoi(maintenant);
  final String heure = heureDeLAppareil(murale);
  final DateTime auj = DateTime(jour.year, jour.month, jour.day);
  final int ecart = DateTime(
    murale.year,
    murale.month,
    murale.day,
  ).difference(auj).inDays;
  return enTeteArabe(
    ecart == 0
        ? t.enseignant.classes.quandAujourdhui(heure: heure)
        : ecart == 1
        ? t.enseignant.classes.quandDemain(heure: heure)
        : t.enseignant.classes.quandJour(
            jour: t.disponibilites.joursLongs[murale.weekday - 1],
            heure: heure,
          ),
  );
}

/// « Lun · Mer · Sam · 19:00 » : les jours distincts des seances deja lues,
/// a defaut le seul jour du creneau de la Classe.
String _joursEtHeure(ClasseListee l, List<SeanceEnseignant> seances) {
  final List<SeanceEnseignant> siennes = <SeanceEnseignant>[
    for (final SeanceEnseignant s in seances)
      if (s.groupeId == l.groupe.id && s.statut != StatutSeance.annulee) s,
  ];
  final Set<int> jours = <int>{};
  String heure;
  if (siennes.isEmpty) {
    final Creneau c = l.groupe.creneau;
    jours.add(c.jour.clamp(1, 7));
    heure = heureDeLAppareil(DateTime(2000, 1, 1, c.heure, c.minute));
  } else {
    for (final SeanceEnseignant s in siennes) {
      jours.add(chezMoi(s.debut).weekday);
    }
    heure = heureDeLAppareil(chezMoi(l.seance?.debut ?? siennes.first.debut));
  }
  final List<int> tries = jours.toList()..sort();
  return enTeteArabe(
    t.enseignant.classes.joursEtHeure(
      jours: tries
          .map((int j) => t.enseignant.classes.joursCourts[j - 1])
          .join(' · '),
      heure: heure,
    ),
  );
}

/// La tuile carree arrondie portant les initiales de la Classe, dans la
/// couleur de la Classe (derivee de son identifiant, stable).
class _Monogramme extends StatelessWidget {
  const _Monogramme({required this.classe, required this.fond});

  final ClasseListee classe;
  final AppColorPair fond;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair teinte = teinteClasse(palette, classe.groupe.id);
    return ExcludeSemantics(
      // Une tuile carree d'au moins un avatar ; elle grandit avec le texte
      // agrandi, jamais d'initiales coupees.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fond.background,
          borderRadius: AppRadius.arrondiSm,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppAvatar.moyen,
            minHeight: AppAvatar.moyen,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                _monogramme(classe.groupe.libelle),
                softWrap: false,
                style:
                    (Theme.of(context).textTheme.titleMedium ??
                            const TextStyle())
                        .copyWith(color: teinte.onBackground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La pastille de la prochaine seance, ou « En direct ».
class _PastilleQuand extends StatelessWidget {
  const _PastilleQuand({
    required this.classe,
    required this.maintenant,
    required this.enDirect,
  });

  final ClasseListee classe;
  final DateTime maintenant;
  final bool enDirect;

  @override
  Widget build(BuildContext context) {
    if (enDirect) {
      return const PastilleEtatSeance(etat: EtatPastilleSeance.enDirect);
    }
    final String? court = _quandCourt(classe, maintenant);
    final DateTime? p = classe.prochaine;
    final bool aujourdhui =
        p != null &&
        chezMoi(p).day == chezMoi(maintenant).day &&
        p.difference(maintenant).inHours < 24;
    return StatusPill(
      libelle: court ?? t.enseignant.classes.sansProchaine,
      ton: aujourdhui ? TonEtat.succes : TonEtat.neutre,
    );
  }
}

/// Jusqu'a quatre avatars d'eleves puis « 5 eleves » ; pendant le
/// chargement (ou sans lecture), le nombre seul.
class _EleveursClasse extends ConsumerWidget {
  const _EleveursClasse({required this.classe});

  final ClasseListee classe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final List<MembreSeance> membres =
        ref.watch(membresGroupeEnseignantProvider(classe.groupe.id)).value ??
        const <MembreSeance>[];
    final TextStyle doux = palette.inkMuted.applyTo(
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    );
    final List<MembreSeance> vus = <MembreSeance>[
      for (final MembreSeance m in membres)
        if ((m.prenom ?? '').trim().isNotEmpty) m,
    ].take(4).toList();
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final MembreSeance m in vus)
          // Le cercle seul (jamais la photo d'un eleve a l'enseignant : pas
          // d'identifiant de personne), par le composant du core.
          ExcludeSemantics(
            child: AvatarNom.vertical(
              prenom: m.prenom!.trim(),
              diametre: AppAvatar.petit,
              afficherNom: false,
            ),
          ),
        // COUPE-MOTS-2 : chaque ligne dans un isolat a sens detecte.
        Text(isolerSens(_effectif(classe)), style: doux),
      ],
    );
  }
}

/// Une Classe, une carte (L11, maquette `enseignant/classes.html`) : un
/// bandeau teinte (monogramme et prochaine seance), « Classe » et son nom, son
/// public, ses jours, ses eleves et son etape ; en pied, « Ouvrir la classe »
/// ou le point de fin de seance a faire. Toute la carte ouvre la Classe ; sans
/// destination (E3), ni chevron ni appui.
class _CarteClasse extends ConsumerWidget {
  const _CarteClasse({
    required this.classe,
    required this.maintenant,
    required this.enDirect,
    this.onOuvrir,
    this.pied,
  });

  final ClasseListee classe;
  final DateTime maintenant;
  final bool enDirect;
  final VoidCallback? onOuvrir;

  /// Le bouton plein de la classe a la une (« Rejoindre la salle »), a la
  /// place de « Ouvrir la classe » quand il s'affiche.
  final Widget? pied;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final String? etape = _etape(classe);
    final List<SeanceEnseignant> seances =
        ref.watch(seancesEnseignantProvider).value ??
        const <SeanceEnseignant>[];
    final AppColorPair teinte = teinteClasse(palette, classe.groupe.id);
    return AppCard(
      onPress: onOuvrir,
      lien: onOuvrir != null,
      marge: 0,
      child: ClipRRect(
        borderRadius: AppRadius.arrondiMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Bandeau teinte pleine largeur, jamais une barre sur un seul cote.
            ColoredBox(
              color: teinte.background,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: <Widget>[
                    _Monogramme(classe: classe, fond: palette.surfaceRaised),
                    Ecart.hSm,
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: _PastilleQuand(
                          classe: classe,
                          maintenant: maintenant,
                          enDirect: enDirect,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // Lecon 8 : « An-Nour » ne se coupe jamais a son tiret.
                  TexteSansCoupure(
                    t.enseignant.classes.titreClasse(
                      nom: classe.groupe.libelle,
                    ),
                    nomsComposesEntiers: true,
                    style: textes.titleMedium,
                  ),
                  Ecart.vXs,
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(isolerSens(_public(classe)), style: doux),
                      if (classe.detail.remplacement)
                        StatusPill(
                          libelle: t.enseignant.classes.remplacement,
                          ton: TonEtat.accent,
                        ),
                    ],
                  ),
                  Ecart.vSm,
                  Text(_joursEtHeure(classe, seances), style: doux),
                  Ecart.vSm,
                  _EleveursClasse(classe: classe),
                  if (etape != null) ...<Widget>[
                    Ecart.vSm,
                    Text(etape, style: doux),
                  ],
                  if (classe.aCompleter ||
                      onOuvrir != null ||
                      pied != null) ...<Widget>[
                    Ecart.vMd,
                    const FiletCarte(),
                    Ecart.vMd,
                    if (classe.aCompleter)
                      _ResteAEcrire(point: classe.pointAEcrire),
                    if (classe.aCompleter && pied != null) Ecart.vMd,
                    if (pied != null)
                      pied!
                    else if (!classe.aCompleter)
                      _OuvrirClasse(style: textes.labelLarge),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// « Ouvrir la classe » et son chevron.
class _OuvrirClasse extends StatelessWidget {
  const _OuvrirClasse({this.style});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            t.enseignant.classes.ouvrirClasse,
            style: palette.inkAccent.applyTo(style ?? const TextStyle()),
          ),
        ),
        Icon(AppIcons.chevron.repos, size: AppSpacing.lg),
      ],
    );
  }
}

/// Une carte groupee : les lignes de la vue Liste, separees par un filet.
class _CarteLignes extends StatelessWidget {
  const _CarteLignes({required this.lignes});

  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => AppCard(
    marge: 0,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, Widget l) in lignes.indexed) ...<Widget>[
          if (i > 0) const FiletCarte(),
          l,
        ],
      ],
    ),
  );
}

/// Une ligne de la vue Liste : monogramme, « Classe » et son nom et son public,
/// la prochaine seance et ses jours, l'effectif ; les memes donnees que la
/// carte.
class _LigneClasse extends ConsumerWidget {
  const _LigneClasse({
    required this.classe,
    required this.maintenant,
    required this.enDirect,
    this.onOuvrir,
  });

  final ClasseListee classe;
  final DateTime maintenant;
  final bool enDirect;
  final VoidCallback? onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final List<SeanceEnseignant> seances =
        ref.watch(seancesEnseignantProvider).value ??
        const <SeanceEnseignant>[];
    final AppColorPair teinte = teinteClasse(palette, classe.groupe.id);
    return Pressable.selon(
      onPress: onOuvrir,
      constructeur: (BuildContext contexte, EtatPression etat) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _Monogramme(classe: classe, fond: teinte),
            Ecart.hMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TexteSansCoupure(
                    t.enseignant.classes.titreClasse(
                      nom: classe.groupe.libelle,
                    ),
                    nomsComposesEntiers: true,
                    style: textes.titleSmall,
                  ),
                  Text(isolerSens(_public(classe)), style: doux),
                  Ecart.vXs,
                  if (enDirect)
                    const PastilleEtatSeance(etat: EtatPastilleSeance.enDirect)
                  else
                    Text(
                      _quandCourt(classe, maintenant) ??
                          t.enseignant.classes.sansProchaine,
                      style: textes.bodyMedium,
                    ),
                  Text(_joursEtHeure(classe, seances), style: doux),
                  Text(isolerSens(_effectif(classe)), style: doux),
                  if (classe.aCompleter ||
                      classe.detail.remplacement) ...<Widget>[
                    Ecart.vXs,
                    MarquesClasse(
                      cahierAValider: classe.cahierAValider,
                      pointAEcrire: classe.pointAEcrire,
                      remplacement: classe.detail.remplacement,
                    ),
                  ],
                ],
              ),
            ),
            if (onOuvrir != null)
              Icon(AppIcons.chevron.repos, size: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}

/// Le resume « 4 classes · 18 eleves » et, a sa droite, la bascule ; sous le
/// resume quand le texte est tres agrandi.
class _LigneResume extends StatelessWidget {
  const _LigneResume({required this.resume, required this.bascule});

  final String resume;
  final Widget bascule;

  @override
  Widget build(BuildContext context) {
    final Text texte = Text(
      resume,
      style: AppPalette.of(context).inkMuted
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    );
    if (MediaQuery.textScalerOf(context).scale(1) >= 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[texte, Ecart.vSm, bascule],
      );
    }
    return Row(
      children: <Widget>[
        Expanded(child: texte),
        Ecart.hSm,
        bascule,
      ],
    );
  }
}

/// La bascule Grille / Liste.
class _BasculeVue extends StatelessWidget {
  const _BasculeVue({
    required this.vue,
    required this.onChange,
    required this.compacte,
  });

  /// Au telephone : les deux icones seules.
  final bool compacte;

  final VueClasses vue;
  final ValueChanged<VueClasses> onChange;

  @override
  Widget build(BuildContext context) {
    // Texte tres agrandi : les mots ne tiennent plus, les icones restent.
    final bool icones =
        compacte || MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return ConstrainedBox(
      // Petite, compacte : sur la ligne du titre, a son bord de fin.
      constraints: BoxConstraints(maxWidth: icones ? 112 : 240),
      child: ControleSegmente<VueClasses>(
        dense: true,
        iconesSeules: icones,
        valeur: vue,
        onChange: onChange,
        segments: <Segment<VueClasses>>[
          Segment<VueClasses>(
            valeur: VueClasses.grille,
            libelle: t.enseignant.classes.vueGrille,
            icone: icones ? AppIcons.grille : null,
          ),
          Segment<VueClasses>(
            valeur: VueClasses.liste,
            libelle: t.enseignant.classes.vueListe,
            icone: icones ? AppIcons.liste : null,
          ),
        ],
      ),
    );
  }
}

/// La Classe en cours ou la plus proche, en tete et mise en avant : une
/// carte a elle (K-55, separee de la liste par un ecart), avec « Rejoindre la
/// salle » seulement quand la salle est ouverte (CTA-FIN-1). C'est le seul
/// bouton plein de l'ecran (K-56) ; avant l'ouverture, la carte n'en a pas.
class ClasseALaUne extends ConsumerWidget {
  /// Cree la carte.
  const ClasseALaUne({
    required this.classe,
    required this.maintenant,
    super.key,
    this.onOuvrir,
    this.ancre,
  });

  /// La Classe.
  final ClasseListee classe;

  /// L'heure de l'ecran.
  final DateTime maintenant;

  /// L'ecart « serveur moins appareil » mesure par l'ancre, ou `null` : sans
  /// lui, le bouton dit « Essayer » jusqu'au debut (C1-FENETRE, point 1).
  final AncreServeur? ancre;

  /// Ouvre la Classe ; `null` pour une Classe sans destination.
  final VoidCallback? onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CtaSeance? brut = _cta(
      classe,
      maintenant,
      (String? g) => ref.watch(depassementClasseProvider(g)),
    );
    final SeanceEnseignant? s0 = classe.seance;
    final CtaSeance? cta = brut == null || s0 == null
        ? brut
        : ctaSelonServeur(
            brut,
            debut: s0.debut,
            maintenantAppareil: maintenant,
            maintenantServeur: serveurAuMoment(ancre, maintenant),
          );
    final bool enDirect = cta?.enDirect ?? false;
    final SeanceEnseignant? seance = classe.seance;
    final String groupeId = classe.groupe.id;
    final bool rejoindre =
        cta?.etat == EtatCtaSeance.rejoindre && seance != null;
    // C1-FENETRE (revue du pilote, 04/12/2026, point 2) : de T-20 a T-5, le
    // bouton dit ce qu'il fait ; « Rejoindre la salle » a T-5.
    final bool essai = cta?.essaiSeulement ?? false;
    return _CarteClasse(
      classe: classe,
      maintenant: maintenant,
      enDirect: enDirect,
      onOuvrir: onOuvrir,
      pied: rejoindre
          ? ActionPrincipale(
              key: const ValueKey<String>('classes-rejoindre'),
              libelle: essai
                  ? t.avantSalle.essayerBouton
                  : t.enseignant.journee.rejoindreSalle,
              libelleSemantique: essai
                  ? t.avantSalle.essayerLecteur(classe: classe.groupe.libelle)
                  : t.enseignant.journee.rejoindreSalleLecteur(
                      classe: classe.groupe.libelle,
                    ),
              pleineLargeur: true,
              onPress: () {
                final GoRouter routeur = GoRouter.of(context);
                // Le cours du moment sans seance en base : le concierge la
                // cree, puis l'enseignant entre avec elle (30/10/2026).
                unawaited(
                  rejoindreClasse(
                    context,
                    groupeId: groupeId,
                    sessionId: seance.aCreer ? null : seance.id,
                    entrer: (String id) => entrerEnSalle(routeur, id, groupeId),
                  ),
                );
              },
            )
          : null,
    );
  }
}

/// Les marques d'une ligne de Mes Classes : le rappel « Cahier de
/// transmission a valider » et la pastille « Remplacement ». Public pour que
/// la galerie montre le composant reel (revue COUPE-MOTS-1-R, m7).
class MarquesClasse extends StatelessWidget {
  /// Cree les marques ; au moins l'une des deux est vraie.
  const MarquesClasse({
    required this.cahierAValider,
    required this.remplacement,
    super.key,
    this.pointAEcrire = false,
    this.enDirect = false,
  });

  /// Une seance de la Classe attend son point de fin de seance.
  final bool pointAEcrire;

  /// La seance de la Classe se tient (« En direct », ON-AIR-1).
  final bool enDirect;

  /// Un cahier de la Classe attend sa validation (K-45).
  final bool cahierAValider;

  /// La Classe est assuree en remplacement.
  final bool remplacement;

  @override
  Widget build(BuildContext context) => Wrap(
    // Wrap, jamais Row : le mot « Cahier de transmission a valider »
    // (LIB-CAHIER-1) passe a la ligne et la pastille passe sous lui, au lieu
    // de deborder a 320 px ou a 200 % (lecon 8, K-41.6). La borne vient de
    // `LigneRubrique`, qui mesure sa ligne (CORR-SUITE-2) : plus de largeur
    // fixe de 200, qui repliait la marque meme a 1280 px.
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.xs,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: <Widget>[
      if (enDirect) const PastilleEtatSeance(etat: EtatPastilleSeance.enDirect),
      if (pointAEcrire || cahierAValider) _ResteAEcrire(point: pointAEcrire),
      if (remplacement)
        StatusPill(
          libelle: t.enseignant.classes.remplacement,
          ton: TonEtat.accent,
        ),
    ],
  );
}

/// Ce qui reste a ecrire apres un cours (K-45) : le point de fin de seance, ou
/// le cahier d'une seance qui n'attend pas de point. La pastille **et** le mot,
/// jamais la couleur seule (WCAG 1.4.1). Au ton calme, sans alarme. Lu une
/// seule fois, par sa phrase complete.
class _ResteAEcrire extends StatelessWidget {
  const _ResteAEcrire({required this.point});

  final bool point;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String phrase = point
        ? t.enseignant.classes.rappelPoint
        : t.enseignant.classes.rappelCahier;
    return Semantics(
      key: ValueKey<String>(
        point ? 'classes-point-a-ecrire' : 'classes-cahier-a-valider',
      ),
      label: phrase,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PointRappel(libelle: phrase),
          Ecart.hXs,
          // Entre les mots, jamais dans « transmission » (lecon 8).
          Flexible(
            child: TexteSansCoupure(
              point
                  ? t.enseignant.classes.pointAFaire
                  : t.enseignant.classes.cahierAValider,
              style: palette.inkMuted.applyTo(
                textes.labelMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
