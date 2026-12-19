import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/service_offres.dart';
import '../../core/router/fil_ariane.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/page_parcours.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../foyer/choix_age.dart';
import '../nos_enseignants/ligne_nos_enseignants.dart';
import 'brouillon_vitrine.dart';
import 'choisir_classe_page.dart';
import 'libelles_parcours.dart';
import 'libelles_vitrine.dart';

/// Le parcours de personnalisation, puis le choix d'un horaire vitrine.
///
/// **Une question par page, jamais un formulaire.** Le gabarit est celui de
/// l'inscription (`PageParcours`, ADR-013) et les cartes sont celles du produit
/// (`ChoiceCardGroup`) : ce parcours n'invente aucun composant.
///
/// **Ce que ce parcours ne demande jamais** : ni « quel horaire voulez-vous »,
/// ni champ libre pour un cours sur mesure, ni date de naissance, ni position
/// precise. Les horaires proposes sont ceux que l'academie publie, et
/// seulement eux.
///
/// **Ce qu'il ne promet jamais** : aucune place reservee, aucun enseignant,
/// aucun groupe. Le dernier ecran enregistre une preference et le dit avec ce
/// mot-la.
///
/// L'etape A de la mission -- « qui apprend » -- est resolue avant d'arriver
/// ici : on entre par la carte d'un apprenant precis, dont [eleveId] porte
/// l'identifiant. La reposer serait redemander une information connue.
class ParcoursOffresPage extends ConsumerStatefulWidget {
  /// Cree le parcours pour un apprenant.
  const ParcoursOffresPage({
    required this.eleveId,
    this.soi = false,
    super.key,
  });

  /// L'apprenant concerne.
  final String eleveId;

  /// Vrai quand l'apprenant est la personne connectee (un adulte qui
  /// s'inscrit lui-meme) : le parcours lui parle a la deuxieme personne.
  final bool soi;

  /// Le choix de l'age, pose seulement si la fiche n'a pas de tranche.
  static const Key ageKey = Key('parcours.age');

  /// Le recapitulatif d'un profil deja rempli (FOYER-PARCOURS, 07/11/2026).
  static const Key recapitulatifKey = Key('parcours.recapitulatif');

  /// La puce d'un age.
  static Key ageChoixKey(int age) => Key('parcours.age.$age');

  @override
  ConsumerState<ParcoursOffresPage> createState() => _ParcoursOffresPageState();
}

/// Les questions du parcours, dans l'ordre.
enum _Question { age, langue, lieu, niveau, objectif }

/// L'age choisi au repli (en annees), par apprenant, en memoire seulement :
/// au retour sur la question, la puce touchee reste retenue. Le serveur ne
/// recoit que la tranche qui en decoule (`cohortePourAge`).
final Provider<Map<String, int>> _agesParcoursProvider =
    Provider<Map<String, int>>((Ref ref) => <String, int>{});

class _ParcoursOffresPageState extends ConsumerState<ParcoursOffresPage> {
  bool _envoi = false;
  String? _erreur;

  /// Les reponses en cours, gardees hors de la page (retour sans perte).
  BrouillonParcours get _b => ref
      .read(brouillonsParcoursProvider)
      .putIfAbsent(widget.eleveId, BrouillonParcours.new);

  // Chaque reponse se lit « ce que la personne vient de toucher, sinon ce que
  // la fiche sait deja ». C'est ce qui permet de revenir corriger une seule
  // question sans devoir toutes les retaper.
  String? get _cohorte => _b.cohorte ?? _apprenant?.cohorteCode;
  String? get _langue => _b.langue ?? _apprenant?.langueCode;
  String? get _fuseau => _b.fuseau ?? _apprenant?.fuseauFoyer;
  NiveauDeclare? get _niveau => _b.niveau ?? _apprenant?.niveauDeclare;

  // Aucune branche codee cote client (mandat LA-4 : branches serveur
  // seulement). L'ancienne deduction « debut_lettres => apprendre_a_lire »
  // a ete retiree (REVUE LA-F) : 0043 ne rend aucune regle de branchement,
  // la question de l'objectif est donc posee a tous.
  ObjectifApprentissage? get _objectif => _b.objectif ?? _apprenant?.objectif;

  /// Le fuseau retenu, ou une suggestion d'apres l'horloge de l'appareil tant
  /// que la question n'est pas passee (jamais une valeur fixe : LA-F, constat
  /// honnetete, `parcours.offresRaison` promet l'heure locale).
  String get _fuseauVu =>
      _fuseau ??
      fuseauSuggere(
        fuseauConnu: _apprenant?.fuseauFoyer,
        decalageAppareil: DateTime.now().timeZoneOffset,
      )?.iana ??
      'Europe/Paris';

  ParcoursApprenant? get _apprenant => ref
      .watch(parcoursFoyerProvider)
      .value
      ?.where((ParcoursApprenant p) => p.eleveId == widget.eleveId)
      .firstOrNull;

  /// Les questions de cet apprenant ; le total « n sur N » se calcule sur
  /// cette liste.
  ///
  /// **L'age n'est demande qu'une fois** (DECISION-ENTREE-2026-10-17) : a
  /// l'ajout du profil, en annees. Le serveur en a deduit la tranche ; le
  /// parcours la reprend et ne repose pas la question. Elle ne revient, sous
  /// la meme forme (en annees), que si la fiche n'a pas encore de tranche.
  List<_Question> get _questions => <_Question>[
    for (final _Question q in _Question.values)
      if (q != _Question.age || _ageADemander) q,
  ];

  /// Vrai quand le serveur ne connait pas la tranche, ou quand la question a
  /// deja ete repondue ici (la liste ne change pas sous les pieds).
  bool get _ageADemander =>
      _b.cohorte != null || _apprenant?.cohorteCode == null;

  /// Retour : la premiere question quitte le questionnaire (le brouillon
  /// reste), les suivantes reviennent a la precedente.
  VoidCallback _retour(_Question q) => _numero(q) == 1 ? _quitter : _reculer;

  int get _total => _questions.length;

  int _numero(_Question q) => _questions.indexOf(q) + 1;

  void _avancer() => setState(() {
    _b.page = _pageCourante + 1;
    _erreur = null;
  });

  void _reculer() => setState(() {
    _b.page = _pageCourante - 1;
    _erreur = null;
  });

  /// Quitte le questionnaire sans rien perdre : le brouillon reste, et la
  /// prochaine visite reprend a la meme question.
  // NAV-FAMILLE-ENSEIGNANT : la page d'ou l'on est entre ; sinon l'Accueil.
  // H19-F (S1-05) : l'Accueil de son espace ; pour soi, celui de l'eleve
  // adulte, jamais celui de la famille.
  void _quitter() => retourBureau(
    context,
    repli: widget.soi ? Routes.eleveAdulte : Routes.tuteurAccueil,
  );

  /// Le bouton qui sort du parcours (H19-F, S1-05). H19-G (famille S3-01) :
  /// il ramene d'ou l'on vient, comme la fleche ([_quitter]) : l'Accueil,
  /// le Foyer, le profil d'un eleve, les demandes ; sans page d'avant (lien
  /// direct), l'accueil de son espace. Le libelle nomme cette page.
  ActionPrincipale _retourEspace({
    NiveauAction niveau = NiveauAction.principale,
  }) => ActionPrincipale(
    libelle: _libelleRetour(),
    niveau: niveau,
    onPress: _quitter,
  );

  /// Le nom de la page ou mene [_quitter] : celle d'avant dans la pile,
  /// sinon l'accueil de son espace.
  String _libelleRetour() {
    final String origine =
        positionDansLaPile(context)?.precedent ??
        (widget.soi ? Routes.eleveAdulte : Routes.tuteurAccueil);
    if (origine == Routes.tuteurAccueil || origine == Routes.eleveAdulte) {
      return t.parcours.retourAccueil;
    }
    if (origine == Routes.tuteurFoyer) return t.parcours.retourFoyer;
    if (origine.startsWith('${Routes.tuteurFoyer}/')) {
      final String? prenom = _apprenant?.prenom;
      if (prenom != null && prenom.isNotEmpty) {
        return t.parcours.retourProfil(dePrenom: deDevant(prenom));
      }
    }
    if (origine == Routes.tuteurDemandes ||
        origine.startsWith('${Routes.tuteurDemandes}/')) {
      return t.suiviFamille.retour;
    }
    return t.commun.retour;
  }

  /// FOYER-PARCOURS (07/11/2026) : apres un envoi reussi (horaire choisi ou
  /// demande enregistree), les reponses en cours sont effacees. La prochaine
  /// visite part de ce que le serveur sait (le recapitulatif), jamais de la
  /// derniere question ni de la question de l'age.
  void _oublierBrouillon() {
    ref.read(brouillonsParcoursProvider).remove(widget.eleveId);
    ref.read(_agesParcoursProvider).remove(widget.eleveId);
  }

  /// Vrai quand la page s'ouvre sur un profil deja rempli, sans reponse en
  /// cours : elle montre alors le recapitulatif et l'etat de la demande, avec
  /// « Modifier mes reponses », et non la question 1 ni la derniere page.
  bool get _recapitulatif {
    final ParcoursApprenant? p = _apprenant;
    final BrouillonParcours? brouillon = ref.read(
      brouillonsParcoursProvider,
    )[widget.eleveId];
    // Seulement quand une demande vit deja : « horaire a choisir » ouvre
    // directement les horaires, comme le promet « Voir les horaires » de
    // l'Accueil.
    // VT-STOCK-E : un parcours de la vitrine ouvert (jusqu'a « Demande
    // envoyee ») garde sa page ; le recapitulatif ne la remplace pas.
    final bool vitrineOuverte =
        ref.watch(brouillonsVitrineProvider)[widget.eleveId]?.pile.isNotEmpty ??
        false;
    return p != null &&
        p.profilRempli &&
        p.aUnePreference &&
        !vitrineOuverte &&
        (brouillon == null || brouillon.page == null);
  }

  /// VT-F : apres la derniere question, l'ecran « Choisir la classe »
  /// (`ChoisirClassePage`) prend la place de l'ancienne liste d'offres. On y
  /// arrive en depassant la derniere question, ou en ouvrant un profil rempli.
  bool get _surLaClasse {
    final int? page = _b.page;
    if (page != null) {
      return page >= _total;
    }
    return _apprenant?.profilRempli ?? false;
  }

  int get _pageCourante {
    final int? page = _b.page;
    if (page != null) {
      return page.clamp(0, _total - 1);
    }
    return 0;
  }

  /// Enregistre les reponses, puis passe aux horaires.
  ///
  /// L'ecriture a lieu ICI et non page par page : une fiche a moitie ecrite
  /// serait consideree « personnalisee » par `profilRempli` et ferait sauter
  /// l'accueil a l'etape suivante alors que la famille n'a rien fini.
  Future<void> _enregistrerProfil() async {
    final String? cohorte = _cohorte;
    final String? langue = _langue;
    final NiveauDeclare? niveau = _niveau;
    final ObjectifApprentissage? objectif = _objectif;
    if (cohorte == null ||
        langue == null ||
        niveau == null ||
        objectif == null) {
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(serviceOffresProvider)
          .enregistrerProfil(
            membreId: widget.eleveId,
            langueCode: langue,
            cohorteCode: cohorte,
            niveau: niveau,
            objectif: objectif,
            fuseau: _fuseauVu,
          );
      ref.invalidate(parcoursFoyerProvider);
      if (mounted) {
        _avancer();
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() => _erreur = _messagePanne(e));
      }
    } finally {
      if (mounted) {
        setState(() => _envoi = false);
      }
    }
  }

  String _messagePanne(Object e) => switch (classerPanneParcours(e)) {
    PanneParcours.indisponible => t.parcours.indisponibleTitre,
    PanneParcours.horsLigne => t.parcours.horsLigneDetail,
    PanneParcours.erreur => t.parcours.erreur,
  };

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<ParcoursApprenant>> foyer = ref.watch(
      parcoursFoyerProvider,
    );

    // Rien ne s'affiche avant de savoir de qui l'on parle : une question qui
    // dirait « Quel age a  ? » vaut moins qu'un squelette.
    if (!foyer.hasValue) {
      if (foyer.hasError) {
        return _pagePanne(classerPanneParcours(foyer.error!));
      }
      return PageShell(
        titre: t.parcours.chargement,
        onRetour: _quitter,
        child: const Skeleton.liste(lignes: 4),
      );
    }

    if (_apprenant == null) {
      // H19-F (S1-05) : pour soi, la phrase parle de son accueil d'eleve,
      // comme le bouton.
      return _EtatParcours(
        titre: widget.soi
            ? t.parcours.introuvableTitreSoi
            : t.parcours.introuvableTitre,
        detail: widget.soi
            ? t.parcours.introuvableDetailSoi
            : t.parcours.introuvableDetail,
        onRetour: _quitter,
        actions: <Widget>[_retourEspace()],
      );
    }

    if (_recapitulatif) {
      return _pageRecapitulatif(_apprenant!);
    }

    if (_surLaClasse) {
      return ChoisirClassePage(
        eleveId: widget.eleveId,
        soi: widget.soi,
        fuseau: _fuseauVu,
        prenom: _prenom,
        langue: _langue,
        // La tranche s'ecrit avec les textes de l'application, depuis le code
        // de la cohorte : jamais le nom francais du serveur.
        tranche: libelleTranche(_cohorte),
        onQuitter: _quitter,
        onChoisi: _oublierBrouillon,
      );
    }

    // Une cle par question : sans elle, Flutter reprend l'etat du groupe de
    // choix de la question voisine (meme type, meme place), et un retour
    // arriere montrait le lieu du foyer sans le cocher (robot de la pile,
    // 07/11/2026).
    final _Question question = _questions[_pageCourante];
    return KeyedSubtree(
      key: ValueKey<_Question>(question),
      child: switch (question) {
        _Question.age => _pageAge(),
        _Question.langue => _pageLangue(),
        _Question.lieu => _pageLieu(),
        _Question.niveau => _pageNiveau(),
        _Question.objectif => _pageObjectif(),
      },
    );
  }

  String get _prenom => _apprenant?.prenom ?? '';

  /// Le prenom de l'eleve en contexte, sur les questions qui ne le nomment
  /// pas : on sait toujours pour qui l'on repond.
  /// Un adulte qui s'inscrit pour lui-meme n'est pas nomme a la troisieme
  /// personne (R-04) : la raison se lit telle quelle.
  String _pour(String raison) => widget.soi
      ? raison
      : '${t.parcours.pourPrenom(prenom: _prenom)}\n$raison';

  // --- Etats sans questionnaire ---------------------------------------------

  Widget _pagePanne(PanneParcours panne) {
    void reessayer() => ref.invalidate(parcoursFoyerProvider);
    return switch (panne) {
      // Le backend du parcours n'existe pas encore sur ce serveur : rien a
      // reessayer, et rien de faux a montrer.
      PanneParcours.indisponible => _EtatParcours(
        titre: t.parcours.indisponibleTitre,
        detail: t.parcours.indisponibleDetail,
        onRetour: _quitter,
        actions: <Widget>[
          ActionPrincipale(
            libelle: t.parcours.retourAccueil,
            onPress: _quitter,
          ),
        ],
      ),
      PanneParcours.horsLigne => _EtatParcours(
        titre: t.parcours.horsLigneTitre,
        detail: t.parcours.horsLigneDetail,
        onRetour: _quitter,
        actions: <Widget>[
          ActionPrincipale(libelle: t.parcours.reessayer, onPress: reessayer),
        ],
      ),
      PanneParcours.erreur => _EtatParcours(
        titre: t.parcours.erreurChargement,
        detail: t.parcours.erreurChargementDetail,
        onRetour: _quitter,
        actions: <Widget>[
          ActionPrincipale(libelle: t.parcours.reessayer, onPress: reessayer),
        ],
      ),
    };
  }

  /// Fin d'admission pour cet eleve : ce qui est enregistre, ce qui reste
  /// selon le statut rendu par le serveur, puis la suite.
  /// Le recapitulatif d'un profil deja rempli : l'etat de la demande (la meme
  /// phrase que la carte de l'Accueil, `etapeParcours`), les reponses
  /// retenues, puis les gestes : l'horaire quand il reste a choisir,
  /// « Modifier mes reponses », le retour au Foyer.
  Widget _pageRecapitulatif(ParcoursApprenant p) {
    final EtapeParcours etape = etapeParcours(p);
    final int? minimum = ref
        .watch(reglesAcademieProvider)
        .value
        ?.minimumLancement;
    // Une demande vit : on peut encore changer d'horaire, sauf une fois la
    // classe confirmee.
    final String? horaire = switch (etape) {
      EtapeParcours.horaireAChoisir => t.parcours.voirHoraires,
      EtapeParcours.groupeConfirme || EtapeParcours.aPersonnaliser => null,
      _ => t.parcours.changerHoraire,
    };
    final TextTheme textes = Theme.of(context).textTheme;
    final NiveauDeclare? niveau = p.niveauDeclare;
    final ObjectifApprentissage? objectif = p.objectif;
    return _EtatParcours(
      cle: ParcoursOffresPage.recapitulatifKey,
      titre: titreEtape(etape),
      detail: detailEtape(
        etape,
        prenom: p.prenom,
        minimumLancement: minimum,
        soi: widget.soi,
      ),
      onRetour: _quitter,
      actions: <Widget>[
        if (niveau != null)
          Text(
            t.parcours.recapNiveau(niveau: libelleNiveau(niveau)),
            style: textes.bodyMedium,
          ),
        if (objectif != null) ...<Widget>[
          Ecart.vSm,
          Text(
            t.parcours.recapObjectif(objectif: libelleObjectif(objectif)),
            style: textes.bodyMedium,
          ),
        ],
        // NOS-ENSEIGNANTS-VISIBLE (directeur, 14/12/2026) : la liste des
        // enseignants, visible dans le suivi de la demande.
        const LienNosEnseignants(),
        Ecart.vXl,
        if (horaire != null) ...<Widget>[
          ActionPrincipale(
            libelle: horaire,
            // Page de lecture : aucun bouton plein (une seule action pleine
            // par ecran, zero en lecture ; socle plein-multiple inchange).
            niveau: NiveauAction.secondaire,
            // Les horaires : la derniere page du questionnaire.
            onPress: () => setState(() => _b.page = _total),
          ),
          Ecart.vMd,
        ],
        ActionPrincipale(
          libelle: t.parcours.modifier,
          niveau: NiveauAction.secondaire,
          onPress: () => setState(() => _b.page = 0),
        ),
        Ecart.vMd,
        _retourEspace(niveau: NiveauAction.secondaire),
      ],
    );
  }

  // --- 1. L'age, au repli seulement, et en annees ------------------------

  /// Posee seulement si la fiche n'a pas encore de tranche (voir
  /// [_questions]) : meme titre et memes puces qu'a l'ajout du profil
  /// (`ChoixAge`), jamais une tranche, jamais une date de naissance. La
  /// tranche envoyee au serveur se deduit de l'age (`cohortePourAge`).
  Widget _pageAge() {
    final AsyncValue<List<CohorteAge>> cohortes = ref.watch(
      cohortesAgeProvider,
    );
    final int? age = ref.read(_agesParcoursProvider)[widget.eleveId];
    final bool sansTranche =
        age != null &&
        cohortes.hasValue &&
        cohortePourAge(age, cohortes.requireValue) == null;

    void choisir(int choisi) => setState(() {
      ref.read(_agesParcoursProvider)[widget.eleveId] = choisi;
      _b.cohorte = cohortes.hasValue
          ? cohortePourAge(choisi, cohortes.requireValue)
          : null;
    });

    return PageParcours(
      numero: _numero(_Question.age),
      total: _total,
      minutesRestantes: 3,
      question: widget.soi
          ? t.parcours.ageQuestionSoi
          : t.parcours.ageQuestion(prenom: _prenom),
      explication: t.parcours.ageRaison,
      libelleAction: t.commun.continuer,
      onAction: _cohorte == null ? null : _avancer,
      // Premiere question : Retour quitte le questionnaire, le brouillon reste.
      onRetour: _quitter,
      enfant: cohortes.hasValue
          ? ChoixAge(
              key: ParcoursOffresPage.ageKey,
              choisi: age,
              aide: t.parcours.ageAide,
              clePuce: ParcoursOffresPage.ageChoixKey,
              erreur: sansTranche ? t.parcours.ageSansTranche : null,
              onChoisir: choisir,
            )
          : cohortes.hasError
          ? _Refus(message: _messagePanne(cohortes.error!))
          : const Skeleton.liste(lignes: 4),
    );
  }

  // --- 2. La langue du COURS, pas celle de l'interface ---------------------

  Widget _pageLangue() {
    final AsyncValue<List<LangueCours>> langues = ref.watch(
      languesCoursProvider,
    );

    return PageParcours(
      numero: _numero(_Question.langue),
      total: _total,
      minutesRestantes: 3,
      question: t.parcours.langueQuestion,
      explication: _pour(t.parcours.langueRaison),
      libelleAction: t.commun.continuer,
      onAction: _langue == null ? null : _avancer,
      onRetour: _retour(_Question.langue),
      enfant: langues.hasValue
          ? ChoiceCardGroup(
              autoriserSaisieLibre: false,
              valeurInitiale: _langue == null
                  ? null
                  : ReponseChoix(valeurs: <String>{_langue!}),
              options: <OptionChoix>[
                for (final LangueCours l in langues.requireValue)
                  // Le nom d'une langue est rendu par le serveur et non
                  // traduit : le poular s'ecrit « Pulaar » dans toutes les
                  // langues de l'interface.
                  OptionChoix(valeur: l.code, libelle: l.nom),
              ],
              onChange: (ReponseChoix r) => setState(
                () => _b.langue = r.valeurs.isEmpty ? null : r.valeurs.first,
              ),
            )
          : langues.hasError
          ? _Refus(message: _messagePanne(langues.error!))
          : const Skeleton.liste(lignes: 3),
    );
  }

  // --- 3. Le lieu, pour l'heure affichee et pour rien d'autre --------------

  Widget _pageLieu() {
    // LIEU PRE-SELECTIONNE (directeur, 07/11/2026) : ce que le foyer connait
    // deja (households.timezone, `fuseauFoyer`) est la valeur choisie, et
    // reste modifiable ; jamais une valeur devinee quand le foyer en a une.
    final String? duFoyer = _apprenant?.fuseauFoyer;
    final FuseauPropose? suggere = fuseauSuggere(
      fuseauConnu: duFoyer,
      decalageAppareil: DateTime.now().timeZoneOffset,
    );
    final String? retenu = _fuseau ?? suggere?.iana;
    // Un fuseau du foyer hors de la liste proposee reste choisi : il est
    // ajoute en tete, sous le nom de sa ville.
    final bool foyerHorsListe =
        duFoyer != null &&
        !fuseauxProposes.any((FuseauPropose f) => f.iana == duFoyer);

    return PageParcours(
      numero: _numero(_Question.lieu),
      total: _total,
      minutesRestantes: 2,
      question: t.parcours.lieuQuestion,
      explication: _pour(t.parcours.lieuRaison),
      libelleAction: t.commun.continuer,
      onAction: retenu == null
          ? null
          : () {
              setState(() => _b.fuseau = retenu);
              _avancer();
            },
      onRetour: _reculer,
      // « Propose d'apres l'heure de votre appareil » : seulement quand la
      // valeur est devinee, jamais quand elle vient du foyer.
      souscription: suggere != null && _b.fuseau == null && duFoyer == null
          ? Text(
              t.parcours.lieuSuggere,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            )
          : null,
      enfant: ChoiceCardGroup(
        // Pas de champ libre : personne n'a a taper « Africa/Conakry ».
        autoriserSaisieLibre: false,
        valeurInitiale: retenu == null
            ? null
            : ReponseChoix(valeurs: <String>{retenu}),
        options: <OptionChoix>[
          if (foyerHorsListe)
            // La fonction unique des villes de fuseau (FUSEAU-UNIQUE).
            OptionChoix(
              valeur: duFoyer,
              libelle: villeDuFuseauLibelle(duFoyer),
            ),
          for (final FuseauPropose f in fuseauxProposes)
            OptionChoix(valeur: f.iana, libelle: f.libelle),
        ],
        onChange: (ReponseChoix r) => setState(
          () => _b.fuseau = r.valeurs.isEmpty ? null : r.valeurs.first,
        ),
      ),
    );
  }

  // --- 4. Le niveau AUTO-DECLARE, jamais le niveau officiel ----------------

  Widget _pageNiveau() {
    return PageParcours(
      numero: _numero(_Question.niveau),
      total: _total,
      minutesRestantes: 2,
      question: widget.soi
          ? t.parcours.niveauQuestionSoi
          : t.parcours.niveauQuestion(prenom: _prenom),
      explication: t.parcours.niveauRaison,
      libelleAction: t.commun.continuer,
      onAction: _niveau == null ? null : _avancer,
      onRetour: _reculer,
      enfant: ChoiceCardGroup(
        autoriserSaisieLibre: false,
        valeurInitiale: _niveau == null
            ? null
            : ReponseChoix(valeurs: <String>{_niveau!.valeurSql}),
        options: <OptionChoix>[
          for (final NiveauDeclare n in NiveauDeclare.values)
            OptionChoix(valeur: n.valeurSql, libelle: libelleNiveau(n)),
        ],
        onChange: (ReponseChoix r) => setState(
          () => _b.niveau = NiveauDeclare.depuisSql(
            r.valeurs.isEmpty ? null : r.valeurs.first,
          ),
        ),
      ),
    );
  }

  // --- 5. L'objectif (branche non debutant seulement) ----------------------

  Widget _pageObjectif() {
    return PageParcours(
      numero: _numero(_Question.objectif),
      total: _total,
      minutesRestantes: 1,
      question: t.parcours.objectifQuestion,
      explication: _pour(t.parcours.objectifRaison),
      libelleAction: t.commun.continuer,
      // VT-STOCK-E : la question des moments de la journee a disparu (les
      // jours et l'heure du parcours de la vitrine la remplacent) ; la
      // derniere question enregistre le profil.
      onAction: _objectif == null
          ? null
          : () => unawaited(_enregistrerProfil()),
      onRetour: _reculer,
      enCours: _envoi,
      souscription: _erreur == null ? null : _Refus(message: _erreur!),
      enfant: ChoiceCardGroup(
        // « Je ne sais pas encore » est une reponse de la liste, pas un repli
        // en saisie libre : c'est une reponse legitime, et elle s'enregistre.
        autoriserSaisieLibre: false,
        valeurInitiale: _objectif == null
            ? null
            : ReponseChoix(valeurs: <String>{_objectif!.valeurSql}),
        options: <OptionChoix>[
          for (final ObjectifApprentissage o in ObjectifApprentissage.values)
            OptionChoix(valeur: o.valeurSql, libelle: libelleObjectif(o)),
        ],
        onChange: (ReponseChoix r) => setState(
          () => _b.objectif = ObjectifApprentissage.depuisSql(
            r.valeurs.isEmpty ? null : r.valeurs.first,
          ),
        ),
      ),
    );
  }
}

/// Un etat hors questionnaire (indisponible, hors ligne, erreur, profil
/// introuvable, fin) : un titre, une phrase, les actions, et toujours un
/// retour visible.
class _EtatParcours extends StatelessWidget {
  const _EtatParcours({
    required this.titre,
    required this.detail,
    required this.onRetour,
    required this.actions,
    this.cle,
  });

  final Key? cle;

  final String titre;
  final String detail;
  final VoidCallback onRetour;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    // ADULTE-FICHE (14/12/2026) : jamais une colonne de telephone etiree sur
    // ordinateur (directeur, 21/11/2026 ; garde de bureau B4 et B5) : la
    // colonne d'un formulaire, centree, pour les deux routes de cette page
    // (`/tuteur/parcours/:eleveId`, `/eleve/adulte/parcours`).
    return PageShell(
      key: cle,
      titre: titre,
      onRetour: onRetour,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppPage.largeurFormulaire,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                liveRegion: true,
                child: Text(detail, style: textes.bodyLarge),
              ),
              Ecart.vXl,
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// Un refus, ou une impasse, dit en une phrase sous le bouton.
class _Refus extends StatelessWidget {
  const _Refus({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: palette.inkAlert.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
    );
  }
}
