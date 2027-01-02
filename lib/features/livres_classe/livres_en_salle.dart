// Les livres de classe dans la salle : l'enseignant les partage comme le Coran
// (directeur, 23/12/2026 : « pour que l'enseignant puisse les partager en
// classe comme le Moussaf actuel dans l'application »).
//
// Aucun second circuit : un livre est un `SupportDeSalle` de plus. Il voyage
// par le meme message, se tourne, se pointe et s'annote comme les autres, et sa
// page est retenue par Classe au meme endroit (`reprise_support.dart`).

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show AsyncNotifierProviderFamily, FutureProviderFamily;

import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/capacites/port_enseignants_classe.dart' show GenreClasse;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/catalogue_classe.g.dart'
    show PlanDAvant, pagesDAvant;
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/livres_classe/place_livre.dart'
    show
        EditionsDAvant,
        EndroitLivre,
        dansLePlanDuJour,
        pageDAvant,
        partieNommee,
        planDAvant;
import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_bibliotheque/library_resource.dart' show TypeRessource;
import '../salle_seance/actions_seance.dart' show GesteDocument;
import '../salle_seance/lecteur_support.dart' show SupportDeSalle;
import 'acces_livres_classe.dart';
import 'libelles_livre_classe.dart';
import 'memoire_livres_classe.dart';
import 'page_livre_classe.dart';

/// Un livre de classe dans la salle, tel que [reglage] le montre. Son numero de
/// page est celui qui est ecrit en bas ; une partie pas encore ouverte se saute.
class SupportLivreClasse extends SupportDeSalle {
  /// Cree le support de [livre].
  SupportLivreClasse(this.livre, this.reglage)
    : plan = reglage.plan(livre),
      super(
        id: livre.ressourceId,
        version: versionDe(livre, reglage),
        titre: titreLivreClasse(livre),
        pages: reglage.plan(livre).dernier,
        largeurPage: 1000,
        hauteurPage: 1700,
        // La couverture dessinee se reconnait a l'identifiant du document.
        couverture: const CouvertureRessource(type: TypeRessource.lecon),
        page: (BuildContext _, int numero) => PageLivreClasse(
          key: ValueKey<String>('${livre.name}-${reglage.garde}-$numero'),
          livre: livre,
          reglage: reglage,
          numero: numero,
        ),
      );

  /// Le livre.
  final LivreClasse livre;

  /// La taille des mots, les dessins, la lecture.
  final ReglageLivre reglage;

  /// Ses pages.
  final PlanLivre plan;

  /// Ce que l'eleve doit avoir pour voir la meme page : la taille, les dessins,
  /// et le debut de l'empreinte de chaque fichier. Une application plus
  /// ancienne, qui n'a pas ces pages, le dit au lieu d'en montrer d'autres.
  static String versionDe(LivreClasse livre, ReglageLivre r) => <String>[
    r.age.name,
    if (livre.dessine) r.femme ? 'f' : 'h',
    if (livre.dessine && r.lecture) 'lecture',
    r
        .plan(livre)
        .ouverts
        .map((VoletLivre v) => v.etat.ressource!.empreinte.substring(0, 4))
        .join(),
  ].join('-');

  /// Le reglage que dit une [version] ; ce qu'elle ne dit pas vient de [sinon].
  static ReglageLivre reglageDe(String version, {required ReglageLivre sinon}) {
    final List<String> p = version.split('-');
    final bool dessine = p.contains('f') || p.contains('h');
    return ReglageLivre(
      age: AgeLivre.depuis(p.first) ?? sinon.age,
      femme: dessine ? p.contains('f') : sinon.femme,
      lecture: dessine ? p.contains('lecture') : sinon.lecture,
    );
  }

  /// La version a retenir pour la Classe avec la page [page] : l'endroit la
  /// suit, pour le retrouver le jour ou le livre aura d'autres pages. Un livre
  /// pas encore lu ne dit que sa version ; un livre dessine aussi : ses pages
  /// sont les memes dans tout reglage, et son endroit (le moment) en compte
  /// plusieurs.
  Future<String> versionRetenue(
    int page,
    Future<LivreLu> Function(String fichier) lire,
  ) async {
    if (livre.dessine) return version;
    final VoletLivre volet = plan.voletDe(page);
    try {
      final LieuLivre l = (await lire(volet.fichier))
          .page(reglage.version(livre), page - volet.etat.premier + 1)
          .lieu;
      return '$version@${volet.partie.name}.${l.chapitre}.${l.debut}.${l.fin}';
    } on Object {
      return version;
    }
  }

  /// Vrai quand la page retenue avec [garde] porte le meme numero ici.
  bool memesPages(String garde) => garde.split('@').first == version;

  /// Le numero, ici, de la page [page] retenue avec [garde] ; `null` quand il
  /// faut lire le livre pour le dire. Un livre dessine a les memes pages dans
  /// tout reglage ; quand son plan a change depuis, il dit ou est passee chacune
  /// ([pageDAvant]) : la version finit par le debut de l'empreinte.
  int? pageRetenue(
    String garde,
    int page, {
    EditionsDAvant editions = pagesDAvant,
  }) {
    if (memesPages(garde)) return page;
    if (!livre.dessine) return null;
    return borner(
      pageDAvant(
            livre.parties.single,
            garde.split('-').last,
            page,
            editions: editions,
          ) ??
          page,
    );
  }

  /// L'endroit retenu avec une page ([versionRetenue]) ; `null` s'il n'y est
  /// pas. Retenu dans l'ancien plan d'« Apprendre a lire », il rend la lecon
  /// qui enseigne aujourd'hui la meme chose.
  static EndroitLivre? endroitDe(String garde) {
    final List<String> p = garde.split('@').last.split('.');
    final List<int> n = <int>[
      for (final String x in p.skip(1)) ?int.tryParse(x),
    ];
    if (n.length != 3) return null;
    final LieuLivre lieu = LieuLivre(n[0], n[1], n[2]);
    final PlanDAvant? plan = _planDAvant(garde);
    final EndroitLivre? la = plan == null
        ? null
        : dansLePlanDuJour(plan, p.first, lieu);
    if (la != null) return la;
    final PartieLivre? partie = partieNommee(p.first);
    return partie == null ? null : (partie: partie, lieu: lieu);
  }

  /// L'ancien plan d'ou vient [garde] : sa version finit par le debut de
  /// l'empreinte de chacun de ses fichiers ([versionDe]) ; `null` : elle est
  /// d'aujourd'hui.
  static PlanDAvant? _planDAvant(String garde) {
    final String debuts = garde.split('@').first.split('-').last;
    return planDAvant(<String>[
      for (int i = 0; i + 4 <= debuts.length; i += 4)
        debuts.substring(i, i + 4),
    ]);
  }

  @override
  int borner(int numero) => plan.borner(numero);

  @override
  int? avant(int numero) => plan.avant(numero);

  @override
  int? apres(int numero) => plan.apres(numero);
}

/// Tout ce qu'un appareil sait montrer dans la salle : chaque livre, dans chaque
/// taille et avec chaque dessin. L'eleve voit ce que l'enseignant partage ; le
/// droit de partager reste celui du serveur.
List<SupportDeSalle> tousLesLivresDeSalle() => <SupportDeSalle>[
  for (final LivreClasse livre in LivreClasse.values)
    for (final AgeLivre age in AgeLivre.values)
      for (final bool femme in livre.dessine ? _ouiNon : _non)
        for (final bool lecture in livre.dessine ? _ouiNon : _non)
          SupportLivreClasse(
            livre,
            ReglageLivre(age: age, femme: femme, lecture: lecture),
          ),
];

const List<bool> _non = <bool>[false];
const List<bool> _ouiNon = <bool>[false, true];

/// Comment les livres s'ouvrent d'abord dans une Classe : de grands mots pour
/// des enfants, plus petits pour des adultes, avec la lecture et le sens ; les
/// dessins d'une fille ou d'une femme dans une classe de filles ou de femmes.
ReglageLivre reglageDeLaClasse({TypePublicGroupe? type, GenreClasse? genre}) =>
    ReglageLivre(
      age: type == TypePublicGroupe.adulte
          ? AgeLivre.adultes
          : AgeLivre.enfants,
      femme: genre == GenreClasse.femmes,
      lecture: type == TypePublicGroupe.adulte,
    );

/// Le reglage que l'enseignant a choisi pour la Classe [classe] : garde sur cet
/// appareil, il vaut pour tous les livres ; `null` tant qu'il n'a rien choisi.
class ReglageDeClasse extends AsyncNotifier<ReglageLivre?> {
  /// Cree le reglage de la Classe [classe].
  ReglageDeClasse(this.classe);

  /// La Classe (ou la seance, quand la Classe n'est pas connue).
  final String classe;

  @override
  Future<ReglageLivre?> build() =>
      ref.watch(memoireLivresClasseProvider).reglageDeClasse(classe);

  /// Le choix de l'enseignant : il vaut tout de suite, et la prochaine fois.
  void choisir(ReglageLivre reglage) {
    state = AsyncData<ReglageLivre?>(reglage);
    unawaited(
      ref
          .read(memoireLivresClasseProvider)
          .garderReglageDeClasse(classe, reglage),
    );
  }
}

/// Voir [ReglageDeClasse].
final AsyncNotifierProviderFamily<ReglageDeClasse, ReglageLivre?, String>
reglageDeClasseProvider =
    AsyncNotifierProvider.family<ReglageDeClasse, ReglageLivre?, String>(
      ReglageDeClasse.new,
    );

/// Comment [livre] s'ouvre dans une Classe : comme il est [montre] en ce moment,
/// sinon comme l'enseignant l'a [choisi], sinon comme il s'etait ouvert la
/// [derniere] fois (un remplacant retrouve la taille de la Classe), sinon comme
/// au [depart].
ReglageLivre reglageDuLivre(
  LivreClasse livre, {
  required ReglageLivre depart,
  SupportDeSalle? montre,
  ReglageLivre? choisi,
  String? derniere,
}) {
  if (montre is SupportLivreClasse && montre.livre == livre) {
    return montre.reglage;
  }
  if (choisi != null) return choisi;
  return derniere == null
      ? depart
      : SupportLivreClasse.reglageDe(derniere, sinon: depart);
}

/// La cle de « Taille des mots » dans la salle.
const Key cleTailleLivre = ValueKey<String>('livre-salle-taille');

/// La cle de « A dire » dans la salle.
const Key cleADireLivre = ValueKey<String>('livre-salle-a-dire');

/// La cle de « Montrer le jeu » dans la salle.
const Key cleJouerLivre = ValueKey<String>('livre-salle-jouer');

/// Les gestes propres au livre ouvert, dans la salle de l'enseignant : la taille
/// des mots, ce qu'il a a dire (la classe ne voit pas cette feuille), et le jeu de
/// la page, qu'il montre a la classe.
List<GesteDocument> gestesDuLivre(
  SupportLivreClasse ouvert, {
  required VoidCallback onTaille,
  required VoidCallback? onADire,
  VoidCallback? onJouer,
}) => <GesteDocument>[
  if (onJouer != null)
    (
      cle: cleJouerLivre,
      icone: AppIcons.reciter,
      libelle: t.livresClasse.montrerLeJeu,
      onPress: onJouer,
    ),
  (
    cle: cleTailleLivre,
    icone: AppIcons.ajusterEcran,
    libelle: ouvert.livre.dessine
        ? t.livresClasse.tailleEtDessins
        : t.livresClasse.tailleDesMots,
    onPress: onTaille,
  ),
  if (onADire != null)
    (
      cle: cleADireLivre,
      icone: AppIcons.bulle,
      libelle: t.livresClasse.aDire,
      onPress: onADire,
    ),
];

/// Les livres que le serveur ouvre a la personne connectee, dans l'ordre. Sans
/// reponse du serveur, ceux qu'il lui avait deja ouverts sur cet appareil. Un
/// autre compte, ou une autre salle, les redemande.
final FutureProvider<List<LivreClasse>> livresOuvertsProvider =
    FutureProvider.autoDispose<List<LivreClasse>>((Ref ref) async {
      final MemoireLivresClasse memoire = ref.watch(
        memoireLivresClasseProvider,
      );
      final List<bool> ouverts = await Future.wait(<Future<bool>>[
        for (final LivreClasse livre in LivreClasse.values)
          ref
              .watch(accesLivreClasseProvider(livre).future)
              .catchError((Object _) => memoire.dejaOuvert(livre)),
      ]);
      return <LivreClasse>[
        for (final LivreClasse livre in LivreClasse.values)
          if (ouverts[livre.index]) livre,
      ];
    }, retry: (int _, Object _) => null);

/// La page de [livre] qui montre, dans le reglage [vers], le meme endroit que la
/// page [page] dans le reglage [de] : la meme lecon et la meme ligne, jamais le
/// meme numero. [lire] rend un fichier du livre.
Future<int> pageAuMemeEndroit(
  LivreClasse livre, {
  required ReglageLivre de,
  required ReglageLivre vers,
  required int page,
  required Future<LivreLu> Function(String fichier) lire,
}) async {
  final PlanLivre avant = de.plan(livre);
  final PlanLivre apres = vers.plan(livre);
  final int ici = avant.borner(page);
  if (livre.dessine || de.age == vers.age) return apres.borner(ici);
  final VoletLivre volet = avant.voletDe(ici);
  final LieuLivre lieu = (await lire(volet.fichier))
      .page(de.version(livre), ici - volet.etat.premier + 1)
      .lieu;
  return pageDuLieu(livre, vers, (partie: volet.partie, lieu: lieu), lire);
}

/// La page de [livre], dans [reglage], qui montre [endroit].
Future<int> pageDuLieu(
  LivreClasse livre,
  ReglageLivre reglage,
  EndroitLivre endroit,
  Future<LivreLu> Function(String fichier) lire,
) async {
  final VoletLivre volet = reglage
      .plan(livre)
      .ouverts
      .firstWhere((VoletLivre v) => v.partie == endroit.partie);
  return volet.etat.premier +
      (await lire(volet.fichier)).pageDe(endroit.lieu, reglage.version(livre)) -
      1;
}

/// Une page retenue pour une Classe, dans la version ou elle a ete montree, et
/// le reglage ou le livre s'ouvre maintenant.
typedef RetenueLivre = ({
  LivreClasse livre,
  String version,
  int page,
  ReglageLivre reglage,
});

/// La page ou rouvrir un livre dont la taille, ou la mise en page, a change
/// depuis : le meme endroit. `null` : retenue sans son endroit, dans des pages
/// que l'application n'a plus, elle ne dit pas ou l'on en etait, et son numero
/// ouvrirait une autre lecon (pilote, 25/12/2026 : l'ancienne page 41 des lettres
/// ouvrait la lecon 15).
final FutureProviderFamily<int?, RetenueLivre> pageRetenueLivreProvider =
    FutureProvider.family<int?, RetenueLivre>((Ref ref, RetenueLivre r) async {
      Future<LivreLu> lire(String fichier) =>
          ref.watch(livreLuProvider(fichier).future);
      final EndroitLivre? endroit = SupportLivreClasse.endroitDe(r.version);
      if (endroit != null) return pageDuLieu(r.livre, r.reglage, endroit, lire);
      final ReglageLivre de = SupportLivreClasse.reglageDe(
        r.version,
        sinon: r.reglage,
      );
      final bool encoreLa =
          SupportLivreClasse.versionDe(r.livre, de) ==
          r.version.split('@').first;
      return r.livre.dessine || encoreLa
          ? pageAuMemeEndroit(
              r.livre,
              de: de,
              vers: r.reglage,
              page: r.page,
              lire: lire,
            )
          : null;
    }, retry: (int _, Object _) => null);
