/// CY-E1 (01/12/2026) : « Demandes de creneaux », la page de la direction qui
/// voit et traite toutes les demandes des familles
/// (`docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md` §2).
///
/// Deux vues des memes demandes, par `SelecteurSection` (ONGLETS-1) :
///   * **Par creneau** (la vue par defaut, le travail principal) : un groupe par
///     creneau compatible, son public, sa langue, l'heure de Paris et celle de
///     la famille, les demandes face au seuil, les enseignants possibles, les
///     places restantes, « Prete a ouvrir », et « Creer la classe avec ces
///     demandes ». Elle remplace « A ouvrir » (une page par chose) ;
///   * **Une par une** : toutes les demandes, les plus anciennes d'abord, filtres
///     en champs deroulants (etat, « Avant la vitrine » compris, langue,
///     public), attente en rouge passe le seuil (avec une icone : jamais la
///     couleur seule), qui l'a prise ; gestes : voir (une lecture, rien de
///     plus), dossier, prendre en charge (LOT 4 : un bouton, jamais a
///     l'ouverture), proposer un autre creneau, placer dans la classe choisie,
///     inviter a choisir dans la vitrine, fermer.
/// LOT 4 (13/12/2026, maquette B) : toucher un creneau ouvre son dossier a la
/// place de la liste (`DossierCreneau`) : ses eleves, ses enseignants
/// possibles, ce qui manque. Les retours passent par l'avis en haut
/// (CONTRAT-COMPORTEMENT §2) ; plus aucune phrase posee dans le contenu.
/// Elle remplace aussi l'ancienne page « Demandes et regles »
/// (`/admin/operations/demandes`) et la file « choix de classe » d'« A ouvrir ».
///
/// Rien n'est calcule ici : l'etat, l'attente, le seuil et les nombres viennent
/// du serveur (CY-S1). Les filtres de langue et de public trient les lignes deja
/// lues (le serveur ne filtre que l'etat) : la page le dit par ses compteurs.
///
/// Etats : chargement (`Skeleton`), contenu, vide (`EmptyState`), erreur
/// (`EtatSysteme`, « Reessayer »), droit manquant, hors ligne
/// (`EtatSansDonnees`), pages suivantes par curseur.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/gestion_eleves/port_vitrine_direction.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours;
import '../../core/offres/service_offres.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/etat_routeur_sur.dart' show adresseRouteurSur;
import '../../core/router/routes.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart'
    show fuseauxDesCreneaux;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart'
    show ecrireSurWhatsapp, entreeEcrireWhatsapp, whatsappDansLesListes;
import '../admin_regroupements/apercu_vitrine_feuille.dart';
import 'dossier_creneau.dart';
import 'feuille_contre_proposer.dart';
import 'feuille_creer_classe.dart';
import 'feuilles_demande.dart';
import 'libelles_demandes_creneaux.dart';
import 'routes_demandes_creneaux.dart';

/// Les deux vues de la page.
enum VueDemandes {
  /// Un groupe par creneau compatible.
  parCreneau,

  /// Une demande par ligne.
  uneParUne,
}

/// La page « Demandes de creneaux ».
class DemandesCreneauxPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const DemandesCreneauxPage({
    super.key,
    this.vueInitiale = VueDemandes.parCreneau,
  });

  /// La vue ouverte d'abord.
  final VueDemandes vueInitiale;

  @override
  ConsumerState<DemandesCreneauxPage> createState() =>
      _DemandesCreneauxPageEtat();
}

class _DemandesCreneauxPageEtat extends ConsumerState<DemandesCreneauxPage> {
  late VueDemandes _vue = widget.vueInitiale;

  FiltreEtatDemandes _etat = FiltreEtatDemandes.aTraiter;
  String? _langue;
  String? _public;

  // Les pages suivantes, apres la premiere (lue par le fournisseur).
  final List<LigneDemandeCreneau> _lignesSuite = <LigneDemandeCreneau>[];
  final List<GroupeCreneau> _groupesSuite = <GroupeCreneau>[];
  bool _suiteLue = false;
  String? _curseurSuite;
  bool _suiteEnCours = false;
  bool _suiteEchec = false;

  /// Le creneau ouvert a la place de la liste (sa cle), ou `null`.
  String? _creneauOuvert;

  /// Les demandes dont la prise en charge est en cours.
  final Set<String> _prisesEnCours = <String>{};

  /// Les demandes dont le placement attend le serveur.
  final Set<String> _placementsEnCours = <String>{};

  /// Les prises en charge dont le resultat est inconnu (delai depasse).
  final Set<String> _prisesInconnues = <String>{};

  /// CY-E2 : l'adresse deja appliquee (une notification regroupee ouvre la
  /// page filtree : `?vue=une_par_une&etat=a_traiter`).
  String? _requeteAppliquee;

  /// L'adresse de la page, ou `null` hors routeur (tests, galerie) ; jamais
  /// `GoRouterState.of` directement.
  Uri? _adresse() => adresseRouteurSur(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Uri? adresse = _adresse();
    if (adresse == null || adresse.query == _requeteAppliquee) return;
    _requeteAppliquee = adresse.query;
    final Map<String, String> q = adresse.queryParameters;
    final VueDemandes? vue = switch (q['vue']) {
      'une_par_une' => VueDemandes.uneParUne,
      'par_creneau' => VueDemandes.parCreneau,
      _ => null,
    };
    final FiltreEtatDemandes? etat = filtreDepuisAdresse(q['etat']);
    // « la classe peut ouvrir » ouvre son creneau.
    final String? creneau = cleCreneauDepuisAdresse(q['creneau']);
    if (vue == null && etat == null && creneau == null) return;
    _vue = creneau != null
        ? VueDemandes.parCreneau
        : vue ?? (etat == null ? _vue : VueDemandes.uneParUne);
    if (etat != null) _etat = etat;
    _creneauOuvert = creneau;
    _oublierSuite();
  }

  void _oublierSuite() {
    _lignesSuite.clear();
    _groupesSuite.clear();
    _suiteLue = false;
    _curseurSuite = null;
    _suiteEchec = false;
  }

  void _relire() {
    setState(_oublierSuite);
    ref
      ..invalidate(demandesCreneauxProvider)
      ..invalidate(groupesCreneauxProvider)
      ..invalidate(nombreCoursIndividuelsDemandesProvider)
      ..invalidate(nombreDemandesCreneauxATraiterProvider);
  }

  void _apresGeste(String? retour) {
    if (retour == null || !mounted) return;
    ref.read(avisEphemereProvider.notifier).reussite(retour);
    _relire();
  }

  /// Un geste a echoue : le bouton revient a son etat, l'avis en haut reste
  /// jusqu'a ce qu'on le ferme.
  void _apresEchec(Object e) {
    if (!mounted) return;
    ref.read(avisEphemereProvider.notifier).echec(messageEchec(e));
  }

  Future<void> _lireSuite(String curseur) async {
    setState(() {
      _suiteEnCours = true;
      _suiteEchec = false;
    });
    final PortDemandesCreneaux port = ref.read(portDemandesCreneauxProvider);
    try {
      if (_vue == VueDemandes.uneParUne) {
        final PageDemandesCreneaux p = await port.uneParUne(
          etat: _etat.sql,
          curseur: curseur,
        );
        if (!mounted) return;
        setState(() {
          _lignesSuite.addAll(p.lignes);
          _curseurSuite = p.curseurSuivant;
          _suiteLue = true;
        });
      } else {
        final PageGroupesCreneaux p = await port.parCreneau(curseur: curseur);
        if (!mounted) return;
        setState(() {
          _groupesSuite.addAll(p.groupes);
          _curseurSuite = p.curseurSuivant;
          _suiteLue = true;
        });
      }
    } on Object {
      if (mounted) setState(() => _suiteEchec = true);
    } finally {
      if (mounted) setState(() => _suiteEnCours = false);
    }
  }

  Widget _piedSuite(String? curseurPremiere) {
    final String? curseur = _suiteLue ? _curseurSuite : curseurPremiere;
    if (curseur == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_suiteEchec)
            Text(
              t.cy.suiteErreur,
              style: AppPalette.of(context).inkAlert.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          LienFleche(
            key: const ValueKey<String>('cy-suite'),
            libelle: _vue == VueDemandes.uneParUne
                ? t.cy.suite
                : t.cy.suiteCreneaux,
            enCours: _suiteEnCours,
            onPress: () {
              if (!_suiteEnCours) unawaited(_lireSuite(curseur));
            },
          ),
        ],
      ),
    );
  }

  /// L'etat d'une lecture en echec : droit manquant, hors ligne, serveur.
  Widget _erreur(Object erreur, bool horsLigne) {
    if (erreur is PostgrestException && erreur.code == '42501') {
      return EtatSysteme(
        key: const ValueKey<String>('cy-droit'),
        nature: NatureEtat.accesRefuse,
        phrase: t.cy.droit,
      );
    }
    return horsLigne
        ? EtatSansDonnees(
            key: const ValueKey<String>('cy-sans-donnees'),
            quoi: t.cy.sansDonnees,
            onAction: _relire,
          )
        : EtatSysteme(
            key: const ValueKey<String>('cy-erreur'),
            nature: NatureEtat.echecServeur,
            phrase: t.cy.erreur,
            onAction: _relire,
          );
  }

  @override
  Widget build(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool bureau = DataCollection.enTableau(context);
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];

    final AsyncValue<PageDemandesCreneaux>? file = _vue == VueDemandes.uneParUne
        ? ref.watch(demandesCreneauxProvider(_etat.sql))
        : null;
    final AsyncValue<PageGroupesCreneaux>? groupes =
        _vue == VueDemandes.parCreneau
        ? ref.watch(groupesCreneauxProvider)
        : null;

    // L'avis en haut se pose sous la vue et les filtres : il ne couvre aucun
    // controle de la page.
    final Widget controles = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SelecteurSection<VueDemandes>(
            key: const ValueKey<String>('cy-vues'),
            libelle: t.cy.vue,
            menuAuContenu: true,
            sections: <Segment<VueDemandes>>[
              Segment<VueDemandes>(
                valeur: VueDemandes.parCreneau,
                libelle: t.cy.parCreneau,
              ),
              Segment<VueDemandes>(
                valeur: VueDemandes.uneParUne,
                libelle: t.cy.uneParUne,
                compteur: file?.value?.compteurs['a_traiter'],
              ),
            ],
            valeur: _vue,
            onChange: (VueDemandes v) => setState(() {
              _vue = v;
              _creneauOuvert = null;
              _oublierSuite();
            }),
          ),
        ),
        // La vue par creneau ne montre que les classes a former.
        if (_vue == VueDemandes.parCreneau)
          if (ref.watch(nombreCoursIndividuelsDemandesProvider).value
              case final int n when n > 0) ...<Widget>[
            Ecart.vSm,
            LienFleche(
              key: const ValueKey<String>('cy-individuels'),
              libelle: t.cy.individuel.attendent(n: n),
              alignerEnDebut: true,
              onPress: () => setState(() {
                _vue = VueDemandes.uneParUne;
                _etat = FiltreEtatDemandes.individuelles;
                _creneauOuvert = null;
                _oublierSuite();
              }),
            ),
          ],
        if (_vue == VueDemandes.uneParUne &&
            (file?.hasValue ?? false)) ...<Widget>[
          Ecart.vLg,
          _filtres(file!.requireValue, lues),
        ],
      ],
    );
    final Widget tete = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[controles, Ecart.vLg],
    );

    final Widget corps = switch (_vue) {
      VueDemandes.parCreneau => _corpsCreneaux(groupes!, tete, horsLigne, lues),
      VueDemandes.uneParUne => _corpsFile(file!, tete, horsLigne, lues),
    };

    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.classes,
        chemin: Routes.adminOperationsDemandesCreneaux,
      ),
      titre: t.cy.titre,
      sousTitre: t.cy.contexte,
      teteAvecLaListe: true,
      listeBureau: bureau,
      defilante: false,
      child: ColonneCorps(children: <Widget>[Expanded(child: corps)]),
    );
  }

  // --- Les filtres de la vue une par une ------------------------------------

  Widget _filtres(PageDemandesCreneaux page, List<LangueCours> lues) {
    final k = t.cy.filtres;
    final Map<FiltreEtatDemandes, String> compteurs =
        <FiltreEtatDemandes, String>{
          FiltreEtatDemandes.aTraiter: 'a_traiter',
          FiltreEtatDemandes.avantVitrine: 'avant_vitrine',
          FiltreEtatDemandes.priseEnCharge: 'prise_en_charge',
          FiltreEtatDemandes.contreProposee: 'contre_proposee',
          FiltreEtatDemandes.vivantes: 'vivantes',
          FiltreEtatDemandes.individuelles: 'individuelles',
          FiltreEtatDemandes.placee: 'placee',
          FiltreEtatDemandes.fermee: 'fermee',
          FiltreEtatDemandes.toutes: 'toutes',
        };
    String libelleEtat(FiltreEtatDemandes f) {
      final int? n = page.compteurs[compteurs[f]];
      return n == null ? filtreEnMots(f) : '${filtreEnMots(f)} · $n';
    }

    final Set<String> langues = <String>{
      for (final LigneDemandeCreneau l in <LigneDemandeCreneau>[
        ...page.lignes,
        ..._lignesSuite,
      ])
        if (l.langue != null) l.langue!,
    };
    return RangeeFiltres(
      filtres: <Widget>[
        MenuFiltre<FiltreEtatDemandes>(
          key: const ValueKey<String>('cy-filtre-etat'),
          libelle: k.etat,
          valeur: _etat,
          entrees: <EntreeFiltre<FiltreEtatDemandes>>[
            for (final FiltreEtatDemandes f in FiltreEtatDemandes.values)
              EntreeFiltre<FiltreEtatDemandes>(
                valeur: f,
                libelle: libelleEtat(f),
              ),
          ],
          onChoix: (FiltreEtatDemandes? f) => setState(() {
            _etat = f ?? FiltreEtatDemandes.aTraiter;
            _oublierSuite();
          }),
        ),
        MenuFiltre<String>(
          key: const ValueKey<String>('cy-filtre-langue'),
          libelle: k.langue,
          valeur: _langue,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(valeur: null, libelle: k.toutesLangues),
            for (final String code in langues)
              EntreeFiltre<String>(
                valeur: code,
                libelle: langueEnMots(code, lues),
              ),
          ],
          onChoix: (String? code) => setState(() => _langue = code),
        ),
        MenuFiltre<String>(
          key: const ValueKey<String>('cy-filtre-public'),
          libelle: k.public,
          valeur: _public,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(valeur: null, libelle: k.tousPublics),
            EntreeFiltre<String>(valeur: 'enfant', libelle: k.enfants),
            EntreeFiltre<String>(valeur: 'adulte', libelle: k.adultes),
          ],
          onChoix: (String? p) => setState(() => _public = p),
        ),
      ],
    );
  }

  // --- Par creneau ----------------------------------------------------------

  Widget _corpsCreneaux(
    AsyncValue<PageGroupesCreneaux> lecture,
    Widget tete,
    bool horsLigne,
    List<LangueCours> lues,
  ) {
    if (lecture.hasValue) {
      final PageGroupesCreneaux page = lecture.requireValue;
      final List<GroupeCreneau> groupes = <GroupeCreneau>[
        ...page.groupes,
        ..._groupesSuite,
      ];
      if (groupes.isEmpty) {
        return _SansListe(
          tete: tete,
          child: EmptyState(
            key: const ValueKey<String>('cy-vide-creneaux'),
            message: t.cy.videCreneau,
            invitation: t.cy.videCreneauDetail,
            icone: AppIcons.creneaux,
          ),
        );
      }
      Future<void> creer(GroupeCreneau g) async =>
          _apresGeste(await ouvrirCreerClasse(context, groupe: g));
      // Le dossier du creneau a la place de la liste, dans la meme page ;
      // precedent et suivant enchainent sans revenir.
      final int i = _creneauOuvert == null
          ? -1
          : groupes.indexWhere((GroupeCreneau g) => g.cle == _creneauOuvert);
      if (i >= 0) {
        void aller(int j) => setState(() => _creneauOuvert = groupes[j].cle);
        return _SansListe(
          tete: tete,
          child: DossierCreneau(
            groupe: groupes[i],
            position: i + 1,
            total: groupes.length,
            lues: lues,
            onRetour: () => setState(() => _creneauOuvert = null),
            onPrecedent: i > 0 ? () => aller(i - 1) : null,
            onSuivant: i < groupes.length - 1 ? () => aller(i + 1) : null,
            onCreer: creer,
            onOuvrirDemande: (String id) => unawaited(_ouvrirId(id)),
          ),
        );
      }
      return _TableCreneaux(
        groupes: groupes,
        tete: tete,
        lues: lues,
        pied: _piedSuite(page.curseurSuivant),
        onCreer: creer,
        onVoir: (GroupeCreneau g) => setState(() => _creneauOuvert = g.cle),
      );
    }
    if (lecture.hasError) {
      return _SansListe(tete: tete, child: _erreur(lecture.error!, horsLigne));
    }
    return _SansListe(tete: tete, child: const Skeleton.tableDense(lignes: 6));
  }

  // --- Une par une ----------------------------------------------------------

  Widget _corpsFile(
    AsyncValue<PageDemandesCreneaux> lecture,
    Widget tete,
    bool horsLigne,
    List<LangueCours> lues,
  ) {
    if (lecture.hasValue) {
      final PageDemandesCreneaux page = lecture.requireValue;
      final List<LigneDemandeCreneau> toutes = <LigneDemandeCreneau>[
        ...page.lignes,
        ..._lignesSuite,
      ];
      final List<LigneDemandeCreneau> lignes = <LigneDemandeCreneau>[
        for (final LigneDemandeCreneau l in toutes)
          if ((_etat != FiltreEtatDemandes.avantVitrine ||
                  l.origine == OrigineDemande.avantVitrine) &&
              (_langue == null || l.langue == _langue) &&
              (_public == null || l.public.typePublic == _public))
            l,
      ];
      if (toutes.isEmpty) {
        return _SansListe(
          tete: tete,
          child: EmptyState(
            key: const ValueKey<String>('cy-vide'),
            message: t.cy.vide,
            invitation: t.cy.videDetail,
            icone: AppIcons.creneaux,
          ),
        );
      }
      if (lignes.isEmpty) {
        return _SansListe(
          tete: tete,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              EmptyState(
                key: const ValueKey<String>('cy-vide-filtre'),
                message: t.cy.videFiltre,
                invitation: t.cy.videFiltreDetail,
                registre: RegistreVide.subi,
                icone: AppIcons.rienAAfficher,
              ),
              _piedSuite(page.curseurSuivant),
            ],
          ),
        );
      }
      return _TableFile(
        lignes: lignes,
        tete: tete,
        lues: lues,
        alerteHeures: page.alerteHeures,
        pied: _piedSuite(page.curseurSuivant),
        onVoir: (LigneDemandeCreneau l) => unawaited(_ouvrir(l)),
        onGeste: _geste,
        // Capacite et reseau lus dans le build.
        whatsapp: whatsappDansLesListes(ref),
        inconnues: _prisesInconnues,
        envois: <String, String>{
          for (final String id in _placementsEnCours)
            id: t.cy.ligne.placementEnvoi,
          for (final String id in _prisesEnCours) id: t.cy.ligne.priseEnvoi,
        },
        onVerifier: (LigneDemandeCreneau l) {
          setState(() => _prisesInconnues.remove(l.id));
          _relire();
        },
      );
    }
    if (lecture.hasError) {
      return _SansListe(tete: tete, child: _erreur(lecture.error!, horsLigne));
    }
    return _SansListe(tete: tete, child: const Skeleton.tableDense(lignes: 6));
  }

  /// CY-E2 : la demande en entier, sur sa propre page (elle remplace la
  /// feuille de CY-E1). La page prend en charge une demande a traiter, une
  /// fois ; au retour, la liste relit une fois.
  Future<void> _ouvrir(LigneDemandeCreneau l) => _ouvrirId(l.id);

  Future<void> _ouvrirId(String id) async {
    await GoRouter.of(context).push(RoutesDemandesCreneaux.demandePour(id));
    if (mounted) _relire();
  }

  /// « Prendre en charge » est un geste, par son bouton ; ouvrir la demande ne
  /// la prend plus en charge. La ligne quitte « A traiter » et se retrouve dans
  /// « Prises en charge », avec qui et depuis quand.
  Future<void> _prendre(LigneDemandeCreneau l) async {
    if (_prisesEnCours.contains(l.id)) return;
    setState(() => _prisesEnCours.add(l.id));
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .prendreEnCharge(l.id, cle: const Uuid().v4());
      _apresGeste(t.cy.detail.prise);
    } on GesteRefuse catch (e) {
      _apresEchec(e);
    } on CapaciteManquante catch (e) {
      _apresEchec(e);
    } on Object {
      // Ni oui ni non (delai depasse) : comme le bouton de la page de la
      // demande, « Resultat inconnu » et « Verifier la demande » sur la ligne.
      if (mounted) setState(() => _prisesInconnues.add(l.id));
    } finally {
      if (mounted) setState(() => _prisesEnCours.remove(l.id));
    }
  }

  /// Un geste du menu d'une ligne.
  Future<void> _geste(LigneDemandeCreneau l, String geste) async {
    switch (geste) {
      case 'voir':
        await _ouvrir(l);
      case 'dossier':
        unawaited(
          GoRouter.of(context).push(Routes.adminPersonnesElevePour(l.eleveId)),
        );
      case 'vitrine':
        await ApercuVitrineFeuille.ouvrir(
          context,
          eleveId: l.eleveId,
          prenom: prenomEleve(l),
        );
      case 'prendre_en_charge':
        await _prendre(l);
      case 'whatsapp':
        await ecrireSurWhatsapp(ref, (
          candidatureId: null,
          profilId: l.eleveId,
        ));
      case 'contre_proposer':
        _apresGeste(await ouvrirContreProposer(context, ligne: l));
      case 'fermer_demande':
        _apresGeste(
          await ouvrirGesteAMotif(
            context,
            ligne: l,
            geste: GesteAMotifDemande.fermer,
          ),
        );
      case 'inviter_vitrine':
        _apresGeste(
          await ouvrirGesteAMotif(
            context,
            ligne: l,
            geste: GesteAMotifDemande.inviter,
          ),
        );
      case 'placer_choix_classe':
        // Une inscription attend le serveur ; la ligne le montre.
        if (_placementsEnCours.contains(l.id)) return;
        setState(() => _placementsEnCours.add(l.id));
        try {
          await ref
              .read(portVitrineDirectionProvider)
              .placer(l.id, motif: t.cy.placer.motif, cle: const Uuid().v4());
          _apresGeste(t.cy.placer.fait);
        } on Object catch (e) {
          _apresEchec(e);
        } finally {
          if (mounted) setState(() => _placementsEnCours.remove(l.id));
        }
    }
  }
}

/// Sans ligne, pas de liste pour prendre la tete : la page fait defiler sa
/// tete et ce corps ensemble (jamais un cadre de hauteur fixe).
class _SansListe extends StatelessWidget {
  const _SansListe({required this.tete, required this.child});

  final Widget tete;
  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[tete, child],
    ),
  );
}

/// Un texte attenue d'une cellule.
TextStyle _muet(BuildContext context) =>
    AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodySmall ?? const TextStyle());

// ---------------------------------------------------------------------------
// La table des creneaux
// ---------------------------------------------------------------------------

class _TableCreneaux extends ConsumerWidget {
  const _TableCreneaux({
    required this.groupes,
    required this.tete,
    required this.lues,
    required this.pied,
    required this.onCreer,
    required this.onVoir,
  });

  final List<GroupeCreneau> groupes;
  final Widget tete;
  final List<LangueCours> lues;
  final Widget pied;
  final Future<void> Function(GroupeCreneau g) onCreer;

  /// Ouvrir le dossier du creneau, a la place de la liste.
  final ValueChanged<GroupeCreneau> onVoir;

  /// Le creneau chez la famille, puis a La Mecque.
  static String _creneau(GroupeCreneau g) => creneauDeuxHeures(
    g.creneauFamille,
    g.fuseauFamille,
    paris: g.creneauParis,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    fuseauxDesCreneaux(ref, groupes.map((x) => x.fuseauFamille).nonNulls);
    final k = t.cy.creneau;
    return DataCollection<GroupeCreneau>(
      key: const ValueKey<String>('cy-table-creneaux'),
      prendTeteDePage: true,
      tete: tete,
      densiteTelephone: false,
      lignesCartes: true,
      lignes: groupes,
      cle: (GroupeCreneau g) => ValueKey<String>('cy-creneau-${g.cle}'),
      onSelectionner: onVoir,
      colonnes: <ColonneDonnees<GroupeCreneau>>[
        ColonneDonnees<GroupeCreneau>(
          titre: k.creneau,
          role: RoleColonne.identifiante,
          flex: 4,
          texte: _creneau,
          rendu: (BuildContext c, GroupeCreneau g) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, String ligne)
                  in _creneau(g).split('\n').indexed)
                TexteSansCoupure(
                  ligne,
                  style: i == 0
                      ? Theme.of(c).textTheme.titleSmall
                      : _muet(c),
                ),
              Ecart.vXs,
              StatusPill(
                key: ValueKey<String>('cy-creneau-etat-${g.cle}'),
                libelle: g.pretAvecActif
                    ? k.pret
                    : g.seuilAtteint
                    ? k.seuilAtteint
                    : k.enAttente,
                ton: g.pretAvecActif
                    ? TonEtat.succes
                    : g.seuilAtteint
                    ? TonEtat.avertissement
                    : TonEtat.neutre,
              ),
            ],
          ),
        ),
        ColonneDonnees<GroupeCreneau>(
          titre: k.public,
          flex: 2,
          texte: (GroupeCreneau g) => publicEnMots(g.public),
        ),
        ColonneDonnees<GroupeCreneau>(
          titre: k.langue,
          flex: 2,
          texte: (GroupeCreneau g) => langueEnMots(g.langue, lues),
        ),
        ColonneDonnees<GroupeCreneau>(
          titre: k.demandes,
          flex: 3,
          texte: (GroupeCreneau g) =>
              k.nbSurSeuil(nb: '${g.nbDemandes}', seuil: '${g.seuil}'),
          rendu: (BuildContext c, GroupeCreneau g) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteSansCoupure(
                k.nbSurSeuil(nb: '${g.nbDemandes}', seuil: '${g.seuil}'),
              ),
              for (final DemandeDuCreneau d in g.demandes)
                TexteSansCoupure(
                  d.creeLe == null
                      ? (d.prenom ?? t.cy.ligne.sansNom)
                      : k.demandeDe(
                          prenom: d.prenom ?? t.cy.ligne.sansNom,
                          date: dateDansPhrase(d.creeLe!),
                        ),
                  key: ValueKey<String>('cy-creneau-demande-${d.id}'),
                  style: _muet(c),
                ),
            ],
          ),
        ),
        ColonneDonnees<GroupeCreneau>(
          titre: k.enseignants,
          flex: 2,
          // La meme phrase que le dossier du creneau.
          texte: (GroupeCreneau g) => phraseEnseignantsCreneau(
            g.enseignantsActifs,
            candidats: g.candidatsARecevoir,
          ),
        ),
        ColonneDonnees<GroupeCreneau>(
          titre: k.places,
          flex: 2,
          tabulaire: true,
          texte: (GroupeCreneau g) => '${g.placesRestantes}',
        ),
        ColonneDonnees<GroupeCreneau>(
          titre: t.commun.listes.actions,
          flex: 4,
          action: true,
          // CY-E2 : seulement quand le serveur le permet (seuil atteint, au
          // moins deux familles) ; jamais pour une famille seule.
          texte: (GroupeCreneau g) => g.creerPossible ? k.creer : '',
          rendu: (BuildContext c, GroupeCreneau g) => !g.creerPossible
              ? const SizedBox.shrink()
              : ActionPrincipale(
                  key: ValueKey<String>('cy-creer-${g.cle}'),
                  libelle: k.creer,
                  libelleSemantique: k.creerPour(
                    creneau: creneauEnMots(
                      g.creneauFamille.isEmpty
                          ? g.creneauParis
                          : g.creneauFamille,
                    ),
                  ),
                  compacte: true,
                  pleineLargeur: false,
                  // K-56 : un seul bouton plein par ecran, jamais un par
                  // ligne.
                  niveau: NiveauAction.secondaire,
                  onPress: () => unawaited(onCreer(g)),
                ),
        ),
      ],
      piedCollant: pied,
    );
  }
}

// ---------------------------------------------------------------------------
// La table des demandes, une par une
// ---------------------------------------------------------------------------

class _TableFile extends ConsumerWidget {
  const _TableFile({
    required this.lignes,
    required this.tete,
    required this.lues,
    required this.alerteHeures,
    required this.pied,
    required this.onVoir,
    required this.onGeste,
    required this.inconnues,
    required this.onVerifier,
    this.envois = const <String, String>{},
    this.whatsapp = false,
  });

  /// Les demandes dont un geste (prise en charge, placement) attend le serveur,
  /// avec la phrase de ce geste. Leur ligne montre l'anneau dans la colonne «
  /// Prise en charge » et n'offre plus ces gestes : une seule demande part.
  final Map<String, String> envois;

  /// Vrai quand « Ecrire sur WhatsApp » se propose.
  final bool whatsapp;

  final List<LigneDemandeCreneau> lignes;
  final Set<String> inconnues;
  final ValueChanged<LigneDemandeCreneau> onVerifier;
  final int alerteHeures;
  final Widget tete;
  final List<LangueCours> lues;
  final Widget pied;
  final ValueChanged<LigneDemandeCreneau> onVoir;
  final Future<void> Function(LigneDemandeCreneau l, String geste) onGeste;

  /// La phrase d'etat de la demande, la meme que sur sa page.
  static String _etat(LigneDemandeCreneau l) => phraseEtatDemande(l);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    fuseauxDesCreneaux(ref, lignes.map((x) => x.fuseauFamille).nonNulls);
    final k = t.cy.ligne;
    final a = t.cy.actions;
    final AppPalette palette = AppPalette.of(context);
    return DataCollection<LigneDemandeCreneau>(
      key: const ValueKey<String>('cy-table-file'),
      prendTeteDePage: true,
      tete: tete,
      densiteTelephone: false,
      lignesCartes: true,
      lignes: lignes,
      cle: (LigneDemandeCreneau l) => ValueKey<String>('cy-demande-${l.id}'),
      onSelectionner: onVoir,
      colonnes: <ColonneDonnees<LigneDemandeCreneau>>[
        ColonneDonnees<LigneDemandeCreneau>(
          titre: k.eleve,
          role: RoleColonne.identifiante,
          flex: 3,
          texte: nomEleve,
          rendu: (BuildContext c, LigneDemandeCreneau l) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteSansCoupure(
                nomEleve(l),
                nomsComposesEntiers: true,
                style: Theme.of(c).textTheme.titleSmall,
              ),
              if (l.titulaire case final String f)
                TexteSansCoupure(f, style: _muet(c)),
            ],
          ),
        ),
        ColonneDonnees<LigneDemandeCreneau>(
          titre: k.public,
          flex: 2,
          texte: (LigneDemandeCreneau l) => publicEnMots(l.public),
        ),
        ColonneDonnees<LigneDemandeCreneau>(
          titre: k.langue,
          flex: 2,
          texte: (LigneDemandeCreneau l) => langueEnMots(l.langue, lues),
        ),
        ColonneDonnees<LigneDemandeCreneau>(
          titre: k.creneau,
          flex: 4,
          texte: (LigneDemandeCreneau l) =>
              l.creneauParis.isEmpty && l.creneauFamille.isEmpty
              ? k.aucunCreneau
              : creneauDeuxHeures(l.creneauFamille, l.fuseauFamille, paris: l.creneauParis),
        ),
        ColonneDonnees<LigneDemandeCreneau>(
          titre: k.origine,
          flex: 2,
          texte: sourceEnMots,
        ),
        ColonneDonnees<LigneDemandeCreneau>(
          titre: k.attente,
          flex: 2,
          texte: (LigneDemandeCreneau l) => attenteEnMots(l.attenteMinutes),
          rendu: (BuildContext c, LigneDemandeCreneau l) {
            final String attente = attenteEnMots(l.attenteMinutes);
            if (!l.attenteDepassee) return TexteSansCoupure(attente);
            // Passe le seuil : le rouge, l'icone et la phrase lue (jamais la
            // couleur seule).
            return Semantics(
              label: LibellesGroupe.insecable(
                k.attenteDepassee(heures: '$alerteHeures'),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Icon(
                      AppIcons.avertissement.repos,
                      size: AppSpacing.lg,
                      color: palette.inkAlert.asIconTheme().color,
                    ),
                  ),
                  Ecart.hXs,
                  Flexible(
                    child: TexteSansCoupure(
                      attente,
                      key: ValueKey<String>('cy-attente-depassee-${l.id}'),
                      style: palette.inkAlert.applyTo(
                        Theme.of(c).textTheme.bodyMedium ?? const TextStyle(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        ColonneDonnees<LigneDemandeCreneau>(
          titre: k.prisePar,
          flex: 3,
          texte: (LigneDemandeCreneau l) => inconnues.contains(l.id)
              ? '${_etat(l)} ${t.cy.detail.inconnu}'
              : _etat(l),
          rendu: (BuildContext c, LigneDemandeCreneau l) {
            if (envois[l.id] case final String envoi) {
              return Row(
                key: ValueKey<String>('cy-prise-attente-${l.id}'),
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox.square(
                    dimension: AppSpacing.lg,
                    child: AttenteVivante(encre: null, taille: AppSpacing.lg),
                  ),
                  Ecart.hXs,
                  Flexible(child: Text(envoi)),
                ],
              );
            }
            if (!inconnues.contains(l.id)) return Text(_etat(l));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(_etat(l)),
                Ecart.vXs,
                Semantics(
                  liveRegion: true,
                  child: Text(
                    t.cy.detail.inconnu,
                    key: ValueKey<String>('cy-inconnu-${l.id}'),
                    style: palette.inkAlert.applyTo(
                      Theme.of(c).textTheme.bodyMedium ?? const TextStyle(),
                    ),
                  ),
                ),
                LienFleche(
                  key: ValueKey<String>('cy-verifier-${l.id}'),
                  libelle: t.cy.detail.verifier,
                  alignerEnDebut: true,
                  onPress: () => onVerifier(l),
                ),
              ],
            );
          },
        ),
      ],
      actionsLigne: (BuildContext c, LigneDemandeCreneau l) => MenuActions(
        key: ValueKey<String>('cy-menu-${l.id}'),
        points: true,
        objet: nomEleve(l),
        actions: <EntreeAction>[
          EntreeAction(
            libelle: a.voir,
            icone: AppIcons.oeil,
            onChoix: () => unawaited(onGeste(l, 'voir')),
          ),
          if (l.eleveId.isNotEmpty)
            EntreeAction(
              libelle: a.dossier,
              icone: AppIcons.dossiers,
              onChoix: () => unawaited(onGeste(l, 'dossier')),
            ),
          if (l.etat == EtatCycle.aTraiter &&
              l.peut('prendre_en_charge') &&
              !envois.containsKey(l.id))
            EntreeAction(
              libelle: a.prendre,
              icone: AppIcons.personne,
              onChoix: () => unawaited(onGeste(l, 'prendre_en_charge')),
            ),
          if (l.peut('placer_choix_classe') && !envois.containsKey(l.id))
            EntreeAction(
              libelle: a.placer,
              icone: AppIcons.classes,
              onChoix: () => unawaited(onGeste(l, 'placer_choix_classe')),
            ),
          if (l.peut('contre_proposer'))
            EntreeAction(
              libelle: a.proposer,
              icone: AppIcons.calendrier,
              onChoix: () => unawaited(onGeste(l, 'contre_proposer')),
            ),
          if (l.peut('inviter_vitrine'))
            EntreeAction(
              libelle: a.inviter,
              icone: AppIcons.envoyerMessage,
              onChoix: () => unawaited(onGeste(l, 'inviter_vitrine')),
            ),
          if (l.eleveId.isNotEmpty)
            EntreeAction(
              libelle: a.vitrine,
              icone: AppIcons.creneaux,
              onChoix: () => unawaited(onGeste(l, 'vitrine')),
            ),
          // Apres les autres entrees, avant « Fermer » ; seulement pour une
          // demande qui a un eleve (la famille lue au toucher, jamais a
          // l'affichage).
          if (whatsapp && l.eleveId.isNotEmpty)
            entreeEcrireWhatsapp(() => unawaited(onGeste(l, 'whatsapp'))),
          if (l.peut('fermer_demande'))
            EntreeAction(
              libelle: a.fermer,
              icone: AppIcons.fermer,
              destructif: true,
              separateurAvant: true,
              onChoix: () => unawaited(onGeste(l, 'fermer_demande')),
            ),
        ],
      ),
      piedCollant: pied,
    );
  }
}

/// CY-E2 : le filtre d'etat lu dans l'adresse (`etat=a_traiter`), ou `null`.
/// « avant_vitrine » nomme le filtre des demandes d'avant la vitrine. Pure.
FiltreEtatDemandes? filtreDepuisAdresse(String? valeur) {
  if (valeur == null || valeur.isEmpty) return null;
  if (valeur == 'avant_vitrine') return FiltreEtatDemandes.avantVitrine;
  for (final FiltreEtatDemandes f in FiltreEtatDemandes.values) {
    if (f.sql == valeur) return f;
  }
  return null;
}

/// La cle d'un creneau lue dans l'adresse (`creneau=<md5>`, celle que porte la
/// notification « la classe peut ouvrir »), ou `null`. Pure.
String? cleCreneauDepuisAdresse(String? valeur) =>
    valeur != null && RegExp(r'^[0-9a-f]{32}$').hasMatch(valeur)
    ? valeur
    : null;
