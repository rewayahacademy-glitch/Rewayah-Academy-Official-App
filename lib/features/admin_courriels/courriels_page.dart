/// COURRIELS-1 : les e-mails sortants, cote direction.
///
/// Trois sections (`SelecteurSection`) :
///
///   * **Écrire** : un e-mail a la main (adresse, categorie, sujet, message en
///     texte simple). L'e-mail est mis en file ; l'ecran dit « Envoi dans la
///     minute » et **jamais « envoye »** : seul le statut `envoye` de la file
///     le dit. Une cle d'idempotence est tiree pour un contenu donne : un
///     double appui, ou un nouvel essai apres une reponse perdue, ne met
///     jamais deux e-mails en file ; elle change des que le contenu change.
///   * **Envois** : la file, vingt e-mails a la fois, filtree par statut. Une
///     ligne par e-mail (25/12/2026) ; la toucher l'ouvre, avec la relance d'un
///     e-mail non envoye ou annule.
///   * **Adresses d'envoi** : les categories et l'alias dont chacune part, en
///     lecture seule.
///
/// Le serveur decide de tout (droits, categories, adresses exclues, bornes) ;
/// l'ecran envoie et affiche. Etats de chaque section : chargement, contenu,
/// vide, erreur, hors ligne (et fonction indisponible tant que le serveur
/// n'est pas branche).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/calendrier/libelles_calendrier.dart' show jourEnMots;
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/capacites/port_courriels.dart';
import '../../core/capacites/port_langues_communication.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/dates_appareil.dart' show jourCourt;
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/bouton_outil.dart';
import '../../core/widgets/champ_date.dart' show horlogeFormulairesProvider;
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/liste_sous_detail.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../salle_seance/information_controle.dart' show coupuresAdresse;

/// Les categories et leurs alias, lus au serveur. Relus a chaque ouverture.
final courrielsCategoriesProvider =
    FutureProvider.autoDispose<List<CategorieCourriel>>(
      (Ref ref) => ref.watch(portCourrielsProvider).categories(),
      retry: (int _, Object _) => null,
    );

/// Une page de la file d'envoi, filtree par [StatutCourriel] (nul : tous).
final courrielsFileProvider = FutureProvider.autoDispose
    .family<
      PageCurseur<CourrielSortant>,
      ({StatutCourriel? statut, String? curseur})
    >(
      (Ref ref, ({StatutCourriel? statut, String? curseur}) page) => ref
          .watch(portCourrielsProvider)
          .page(statut: page.statut, curseur: page.curseur),
      retry: (int _, Object _) => null,
    );

/// Les sections de l'ecran.
enum SectionCourriels {
  /// Ecrire un e-mail.
  ecrire,

  /// La file d'envoi.
  file,

  /// Les adresses d'envoi.
  adresses,
}

/// Ce que dit la ligne au-dessus du formulaire apres un envoi.
enum RetourEnvoi {
  /// L'e-mail est en file : il part dans la minute.
  misEnFile,

  /// Le serveur refuse l'adresse.
  adresse,

  /// Le serveur refuse la categorie.
  categorie,

  /// Le serveur refuse le sujet.
  sujet,

  /// Le serveur refuse le message.
  corps,

  /// Le destinataire ne peut pas recevoir cet e-mail.
  destinataireExclu,

  /// Le serveur refuse cette personne.
  refus,

  /// La mise en file n'est pas confirmee.
  echec,

  /// Pas de reseau : rien n'est parti.
  horsLigne,
}

/// Ce que dit la ligne au-dessus de la file apres une relance.
enum RetourRelance {
  /// L'e-mail est remis en file.
  relance,

  /// L'e-mail n'est plus a relancer.
  introuvable,

  /// La relance n'est pas confirmee.
  echec,

  /// Le serveur refuse cette personne.
  refus,

  /// Pas de reseau : rien n'est parti.
  horsLigne,
}

/// L'ecran « E-mails ».
class CourrielsAdminPage extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  const CourrielsAdminPage({super.key, this.genererCle});

  /// Tire la cle d'idempotence (tests) ; par defaut un UUID v4.
  final String Function()? genererCle;

  /// Le choix de la section.
  static const Key sectionsKey = ValueKey<String>('courriels-sections');

  /// La phrase qui dit que chaque destinataire le recoit dans sa langue.
  static const Key traductionKey = ValueKey<String>('courriel-traduction');

  /// Le champ de l'adresse du destinataire.
  static const Key adresseKey = ValueKey<String>('courriel-adresse');

  /// Le choix de la categorie.
  static const Key categorieKey = ValueKey<String>('courriel-categorie');

  /// Le champ du sujet.
  static const Key sujetKey = ValueKey<String>('courriel-sujet');

  /// Le champ du message.
  static const Key corpsKey = ValueKey<String>('courriel-corps');

  /// Le geste « Envoyer l'e-mail ».
  static const Key envoyerKey = ValueKey<String>('courriel-envoyer');

  /// La ligne qui dit ce qu'est devenu le dernier envoi.
  static const Key retourKey = ValueKey<String>('courriel-retour');

  /// « Voir les envois », apres une mise en file.
  static const Key voirKey = ValueKey<String>('courriel-voir');

  /// La ligne qui dit ce qu'est devenue la derniere relance.
  static const Key retourRelanceKey = ValueKey<String>('courriel-relance');

  /// « Actualiser » la file.
  static const Key actualiserKey = ValueKey<String>('courriels-actualiser');

  /// Le filtre « statut » de la file.
  static Key filtreKey(StatutCourriel? s) =>
      ValueKey<String>('courriels-filtre-${s?.name ?? 'tous'}');

  /// La ligne de l'e-mail [id].
  static Key ligneKey(String id) => ValueKey<String>('courriel-$id');

  /// La langue de l'e-mail ouvert.
  static const Key langueKey = ValueKey<String>('courriel-langue');

  /// « Remettre en file » l'e-mail ouvert.
  static const Key reessayerKey = ValueKey<String>('courriel-reessayer');

  /// La carte de la categorie [code].
  static Key categorieCarteKey(String code) =>
      ValueKey<String>('courriel-categorie-$code');

  @override
  ConsumerState<CourrielsAdminPage> createState() => _CourrielsAdminPageState();
}

class _CourrielsAdminPageState extends ConsumerState<CourrielsAdminPage> {
  static final RegExp _adresseValide = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  SectionCourriels _section = SectionCourriels.ecrire;
  StatutCourriel? _filtre;

  final TextEditingController _adresse = TextEditingController();
  final TextEditingController _sujet = TextEditingController();
  final TextEditingController _corps = TextEditingController();
  String? _categorie;
  // Change a chaque envoi reussi : le choix de categorie repart a zero.
  int _remise = 0;
  bool _tente = false;
  bool _envoiEnCours = false;
  RetourEnvoi? _retour;

  /// L'e-mail ouvert ; `null` : la page.
  CourrielSortant? _ouvert;
  final PageApresGestes<PageCurseur<CourrielSortant>> _gestes =
      PageApresGestes<PageCurseur<CourrielSortant>>();
  bool _relanceEnCours = false;
  RetourRelance? _retourRelance;

  late String _cle = _nouvelleCle();

  String _nouvelleCle() => (widget.genererCle ?? () => const Uuid().v4())();

  bool get _horsLigne => ref.read(horsLigneProvider).value ?? false;

  @override
  void dispose() {
    _adresse.dispose();
    _sujet.dispose();
    _corps.dispose();
    super.dispose();
  }

  // --- Ecrire -------------------------------------------------------------

  /// Le contenu a change : c'est un autre e-mail, donc une autre cle. Sans
  /// cela, le serveur rendrait la premiere ligne et ignorerait la correction.
  void _contenuChange() => setState(() {
    _cle = _nouvelleCle();
    _retour = null;
  });

  bool get _adresseOk => _adresseValide.hasMatch(_adresse.text.trim());
  bool get _sujetOk {
    final int n = _sujet.text.trim().length;
    return n >= 1 && n <= 120;
  }

  bool get _corpsOk {
    final int n = _corps.text.trim().length;
    return n >= 1 && n <= 5000;
  }

  Future<void> _envoyer() async {
    // Le conteneur, pris avant l'attente, relit la liste meme si la page a ete
    // quittee (`ref` leverait une StateError).
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    if (_envoiEnCours) return;
    setState(() {
      _tente = true;
      _retour = null;
    });
    final String? categorie = _categorie;
    if (!_adresseOk || categorie == null || !_sujetOk || !_corpsOk) return;
    if (_horsLigne) {
      setState(() => _retour = RetourEnvoi.horsLigne);
      return;
    }
    // Pose avant tout `await` : un second appui n'envoie rien.
    setState(() => _envoiEnCours = true);
    RetourEnvoi retour;
    try {
      await ref
          .read(portCourrielsProvider)
          .envoyer(
            categorie: categorie,
            sujet: _sujet.text,
            corps: _corps.text,
            cle: _cle,
            adresse: _adresse.text,
          );
      retour = RetourEnvoi.misEnFile;
    } on CourrielInvalide catch (e) {
      retour = switch (e.champ) {
        ChampCourriel.adresse => RetourEnvoi.adresse,
        ChampCourriel.categorie => RetourEnvoi.categorie,
        ChampCourriel.sujet => RetourEnvoi.sujet,
        ChampCourriel.corps => RetourEnvoi.corps,
        ChampCourriel.destinataireExclu => RetourEnvoi.destinataireExclu,
        null => RetourEnvoi.echec,
      };
    } on PermissionInsuffisante {
      retour = RetourEnvoi.refus;
    } on Object {
      // La reponse a pu se perdre apres la mise en file : la file est relue,
      // et la meme cle rend la ligne deja creee si on recommence.
      retour = _horsLigne ? RetourEnvoi.horsLigne : RetourEnvoi.echec;
    }
    conteneur.invalidate(courrielsFileProvider);
    if (!mounted) return;
    setState(() {
      _envoiEnCours = false;
      _retour = retour;
      if (retour == RetourEnvoi.misEnFile) {
        _adresse.clear();
        _sujet.clear();
        _corps.clear();
        _categorie = null;
        _remise++;
        _tente = false;
        _cle = _nouvelleCle();
      }
    });
  }

  // --- Envois -------------------------------------------------------------

  void _ouvrir(CourrielSortant? c) => setState(() {
    _ouvert = c;
    _retourRelance = null;
  });

  Future<void> _relancer(CourrielSortant c) async {
    // Le conteneur, pris avant l'attente, relit la liste meme si la page a ete
    // quittee (`ref` leverait une StateError).
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    if (_relanceEnCours) return;
    if (_horsLigne) {
      setState(() => _retourRelance = RetourRelance.horsLigne);
      return;
    }
    setState(() {
      _relanceEnCours = true;
      _retourRelance = null;
    });
    RetourRelance retour;
    try {
      await ref.read(portCourrielsProvider).reessayer(c.id);
      retour = RetourRelance.relance;
    } on CourrielIntrouvable {
      retour = RetourRelance.introuvable;
    } on PermissionInsuffisante {
      retour = RetourRelance.refus;
    } on Object {
      retour = _horsLigne ? RetourRelance.horsLigne : RetourRelance.echec;
    }
    // Dans tous les cas la file est relue : une relance dont la reponse s'est
    // perdue doit y apparaitre.
    conteneur.invalidate(courrielsFileProvider);
    if (!mounted) return;
    setState(() {
      _relanceEnCours = false;
      _retourRelance = retour;
      if (retour == RetourRelance.relance) {
        final CourrielSortant enFile = c.remisEnFile();
        _ouvert = enFile;
        _gestes.confirmer(
          (PageCurseur<CourrielSortant> p) =>
              p.changee((CourrielSortant x) => x.id == c.id ? enFile : x),
        );
      }
    });
  }

  // --- Rendu --------------------------------------------------------------

  Widget _ligneRetour(Key cle, String message, {required bool bon}) {
    final AppPalette palette = AppPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Text(
          message,
          key: cle,
          style: (bon ? palette.inkStrong : palette.inkAlert).applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
      ),
    );
  }

  Widget _erreurChamp(String message) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Semantics(
        liveRegion: true,
        child: Text(
          message,
          style: palette.inkAlert.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
      ),
    );
  }

  Widget? _etatErreur(
    Object e,
    VoidCallback? reessayer, {
    required String cle,
    required String erreur,
    required String sansDonnees,
  }) {
    final a = t.courriels.admin;
    if (e is CapaciteIndisponible) {
      return EtatSysteme(
        key: ValueKey<String>('$cle-indisponible'),
        nature: NatureEtat.indisponible,
        titre: a.indisponibleTitre,
        phrase: a.indisponiblePhrase,
        dependance: e.dependance,
      );
    }
    if (e is PermissionInsuffisante) {
      return EtatSysteme(
        key: ValueKey<String>('$cle-refuse'),
        nature: NatureEtat.echecServeur,
        phrase: a.refuse,
      );
    }
    return _horsLigne
        ? EtatSansDonnees(
            key: ValueKey<String>('$cle-sans-donnees'),
            quoi: sansDonnees,
            onAction: reessayer,
          )
        : EtatSysteme(
            key: ValueKey<String>('$cle-erreur'),
            nature: NatureEtat.echecServeur,
            phrase: erreur,
            onAction: reessayer,
          );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(monHorlogeProvider);
    // Suit le reseau pour que l'etat « sans donnees » se redessine.
    ref.watch(horsLigneProvider);
    final CourrielSortant? ouvert = _ouvert;
    return PopScope(
      canPop: ouvert == null,
      onPopInvokedWithResult: (bool fait, Object? _) {
        if (!fait) _ouvrir(null);
      },
      child: ListeSousDetail(
        liste: _page(),
        detail: ouvert == null ? null : _detail(ouvert),
      ),
    );
  }

  Widget _page() {
    final a = t.courriels.admin;
    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.operations,
        chemin: Routes.adminOperationsCourriels,
      ),
      titre: a.titre,
      sousTitre: a.sousTitre,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SelecteurSection<SectionCourriels>(
                key: CourrielsAdminPage.sectionsKey,
                libelle: a.sections.libelle,
                valeur: _section,
                sections: <Segment<SectionCourriels>>[
                  Segment<SectionCourriels>(
                    valeur: SectionCourriels.ecrire,
                    libelle: a.sections.ecrire,
                  ),
                  Segment<SectionCourriels>(
                    valeur: SectionCourriels.file,
                    libelle: a.sections.file,
                  ),
                  Segment<SectionCourriels>(
                    valeur: SectionCourriels.adresses,
                    libelle: a.sections.adresses,
                  ),
                ],
                onChange: (SectionCourriels s) => setState(() => _section = s),
              ),
              Ecart.vXl,
              switch (_section) {
                SectionCourriels.ecrire => _sectionEcrire(),
                SectionCourriels.file => _sectionFile(),
                SectionCourriels.adresses => _sectionAdresses(),
              },
            ],
          ),
        ),
      ),
    );
  }

  // --- Section Ecrire -----------------------------------------------------

  String _messageEnvoi(RetourEnvoi r) {
    final e = t.courriels.admin.ecrire;
    return switch (r) {
      RetourEnvoi.misEnFile => e.retour.misEnFile,
      RetourEnvoi.adresse => e.champ.adresse,
      RetourEnvoi.categorie => e.champ.categorie,
      RetourEnvoi.sujet => e.champ.sujet,
      RetourEnvoi.corps => e.champ.corps,
      RetourEnvoi.destinataireExclu => e.champ.destinataireExclu,
      RetourEnvoi.refus => e.retour.refus,
      RetourEnvoi.echec => e.retour.echec,
      RetourEnvoi.horsLigne => e.retour.horsLigne,
    };
  }

  Widget _sectionEcrire() {
    final e = t.courriels.admin.ecrire;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<CategorieCourriel>> valeur = ref.watch(
      courrielsCategoriesProvider,
    );
    final RetourEnvoi? retour = _retour;
    return AppCard(
      entete: Semantics(
        header: true,
        child: Text(e.titre, style: textes.titleMedium),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(e.intro, style: textes.bodyMedium),
          Ecart.vSm,
          Text(
            e.traduction,
            key: CourrielsAdminPage.traductionKey,
            style: textes.bodyMedium,
          ),
          Ecart.vLg,
          ChampEtiquete(
            key: CourrielsAdminPage.adresseKey,
            libelle: e.adresse,
            aide: e.adresseAide,
            controller: _adresse,
            keyboardType: TextInputType.emailAddress,
            obligatoire: true,
            onChanged: (String _) => _contenuChange(),
          ),
          if (_tente && !_adresseOk) _erreurChamp(e.champ.adresse),
          Ecart.vLg,
          Text(e.categorie, style: textes.labelLarge),
          Ecart.vXs,
          Text(e.categorieAide, style: textes.bodySmall),
          Ecart.vSm,
          BlocAsynchrone<List<CategorieCourriel>>(
            key: const ValueKey<String>('courriel-categories-bloc'),
            valeur: valeur,
            squelette: const Skeleton.liste(lignes: 3),
            onReessayer: () => ref.invalidate(courrielsCategoriesProvider),
            vide: Text(
              e.pasDeCategorie,
              key: const ValueKey<String>('courriel-categories-vide'),
              style: textes.bodyMedium,
            ),
            estVide: (List<CategorieCourriel> l) =>
                !l.any((CategorieCourriel c) => c.active),
            erreurVersEtat: (Object err, VoidCallback? reessayer) =>
                _etatErreur(
                  err,
                  reessayer,
                  cle: 'courriel-categories',
                  erreur: e.erreurCategories,
                  sansDonnees: e.sansDonneesCategories,
                ),
            construire: (List<CategorieCourriel> lues) => ChoiceCardGroup(
              key: ValueKey<String>('categories-$_remise'),
              autoriserSaisieLibre: false,
              options: <OptionChoix>[
                for (final CategorieCourriel c in lues)
                  if (c.active)
                    OptionChoix(
                      cle: CourrielsAdminPage.categorieCarteKey(c.code),
                      valeur: c.code,
                      libelle: c.libelle,
                      description: e.partDe(
                        adresse: coupuresAdresse(c.expediteurAdresse),
                      ),
                      explication: c.essentielle ? null : e.desinscription,
                    ),
              ],
              onChange: (ReponseChoix r) {
                _categorie = r.valeurs.isEmpty ? null : r.valeurs.first;
                _contenuChange();
              },
            ),
          ),
          if (_tente && _categorie == null) _erreurChamp(e.champ.categorie),
          Ecart.vLg,
          ChampEtiquete(
            key: CourrielsAdminPage.sujetKey,
            libelle: e.sujet,
            aide: e.sujetAide,
            controller: _sujet,
            obligatoire: true,
            onChanged: (String _) => _contenuChange(),
          ),
          if (_tente && !_sujetOk) _erreurChamp(e.champ.sujet),
          Ecart.vLg,
          ChampEtiquete(
            key: CourrielsAdminPage.corpsKey,
            libelle: e.corps,
            aide: e.corpsAide,
            controller: _corps,
            maxLines: 8,
            obligatoire: true,
            onChanged: (String _) => _contenuChange(),
          ),
          if (_tente && !_corpsOk) _erreurChamp(e.champ.corps),
          Ecart.vLg,
          if (retour != null) ...<Widget>[
            _ligneRetour(
              CourrielsAdminPage.retourKey,
              _messageEnvoi(retour),
              bon: retour == RetourEnvoi.misEnFile,
            ),
            if (retour == RetourEnvoi.misEnFile) ...<Widget>[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  key: CourrielsAdminPage.voirKey,
                  libelle: e.retour.voir,
                  onPress: () =>
                      setState(() => _section = SectionCourriels.file),
                ),
              ),
              Ecart.vLg,
            ],
          ],
          ActionPrincipale(
            key: CourrielsAdminPage.envoyerKey,
            libelle: e.envoyer,
            enCours: _envoiEnCours,
            onPress: () => unawaited(_envoyer()),
          ),
        ],
      ),
    );
  }

  // --- Section Envois -----------------------------------------------------

  String _messageRelance(RetourRelance r) {
    final f = t.courriels.admin.file.retour;
    return switch (r) {
      RetourRelance.relance => f.relance,
      RetourRelance.introuvable => f.introuvable,
      RetourRelance.echec => f.echec,
      RetourRelance.refus => f.refus,
      RetourRelance.horsLigne => f.horsLigne,
    };
  }

  Widget _sectionFile() {
    final f = t.courriels.admin.file;
    final bool etroit = AppGabarit.de(context) == Gabarit.mobile;
    final DateTime maintenant = ref.watch(horlogeFormulairesProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        RangeeFiltres(
          replier: false,
          filtres: <Widget>[
            for (final (StatutCourriel? s, String libelle)
                in <(StatutCourriel?, String)>[
                  (null, f.filtre.tous),
                  (StatutCourriel.enAttente, f.filtre.enAttente),
                  (StatutCourriel.envoi, f.filtre.envoi),
                  (StatutCourriel.envoye, f.filtre.envoye),
                  (StatutCourriel.echec, f.filtre.echec),
                  (StatutCourriel.annule, f.filtre.annule),
                ])
              FilterPill(
                key: CourrielsAdminPage.filtreKey(s),
                libelle: libelle,
                retenue: _filtre == s,
                onPress: () => setState(() => _filtre = s),
              ),
          ],
        ),
        Ecart.vSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BoutonOutil(
            key: CourrielsAdminPage.actualiserKey,
            icone: AppIcons.reconnexion,
            libelle: f.actualiser,
            avecLibelle: true,
            onPress: () => ref.invalidate(courrielsFileProvider),
          ),
        ),
        Ecart.vLg,
        ListeParPages<PageCurseur<CourrielSortant>>(
          key: const ValueKey<String>('courriels-file'),
          lecture: (String? curseur) =>
              courrielsFileProvider((statut: _filtre, curseur: curseur)),
          filtre: _filtre,
          gestes: _gestes,
          squelette: const Skeleton.liste(lignes: 3),
          piedToujours: true,
          titreEchec: f.sansDonnees,
          vide: EmptyState(
            key: const ValueKey<String>('courriels-file-vide'),
            message: f.vide,
            icone: AppIcons.rienAAfficher,
            registre: RegistreVide.subi,
          ),
          etatEchec: (Object e, VoidCallback? reessayer) => _etatErreur(
            e,
            reessayer,
            cle: 'courriels-file',
            erreur: f.erreur,
            sansDonnees: f.sansDonnees,
          ),
          construire: (PageCurseur<CourrielSortant> page) => GroupeReglages(
            lignes: <LigneRubrique>[
              for (final CourrielSortant x in page.lignes)
                LigneRubrique(
                  cle: CourrielsAdminPage.ligneKey(x.id),
                  libelle: _objet(x),
                  legende: <String>[
                    isolerSens(x.destinataire),
                    _quandCourt(x.envoyeLe ?? x.creeLe, maintenant),
                  ].join(etroit ? '\n' : ' · '),
                  // Envoye est l'ordinaire : la date suffit. La pastille montre
                  // ce qui ne l'est pas encore, ou pas.
                  marque: x.statut == StatutCourriel.envoye
                      ? null
                      : _pastille(x.statut),
                  onPress: () => _ouvrir(x),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Ce que dit l'e-mail : son sujet ; pour un message automatique, qui n'en
  /// montre pas, sa categorie.
  String _objet(CourrielSortant x) => isolerSens(switch (x.sujet?.trim()) {
    final String sujet when sujet.isNotEmpty => sujet,
    _ => _categorieDe(x),
  });

  /// Le nom de la categorie, ou son code tant que le serveur ne l'a pas dit.
  String _categorieDe(CourrielSortant x) =>
      ref
          .watch(courrielsCategoriesProvider)
          .value
          ?.where((CategorieCourriel c) => c.code == x.categorie)
          .firstOrNull
          ?.libelle ??
      x.categorie;

  static Widget _pastille(StatutCourriel statut) {
    final s = t.courriels.admin.file.statut;
    final (String libelle, TonEtat ton) = switch (statut) {
      StatutCourriel.enAttente => (s.enAttente, TonEtat.neutre),
      StatutCourriel.envoi => (s.envoi, TonEtat.accent),
      StatutCourriel.envoye => (s.envoye, TonEtat.succes),
      StatutCourriel.echec => (s.echec, TonEtat.avertissement),
      StatutCourriel.annule => (s.annule, TonEtat.neutre),
    };
    return StatusPill(libelle: libelle, ton: ton);
  }

  /// L'e-mail ouvert : tout ce qu'on en sait, et la relance s'il n'est pas
  /// parti.
  Widget _detail(CourrielSortant x) {
    final f = t.courriels.admin.file;
    final RetourRelance? retour = _retourRelance;
    final DateTime? envoye = x.envoyeLe;
    final String erreur = x.derniereErreur?.trim() ?? '';
    final String langue =
        ref
            .watch(languesCommunicationProvider)
            .value
            ?.langues
            .where((LangueCommunication l) => l.code == x.langue)
            .firstOrNull
            ?.libelle ??
        x.langue;
    return PageShell(
      titre: _objet(x),
      onRetour: () => _ouvrir(null),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (retour != null)
                _ligneRetour(
                  CourrielsAdminPage.retourRelanceKey,
                  _messageRelance(retour),
                  bon: retour == RetourRelance.relance,
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _pastille(x.statut),
              ),
              Ecart.vLg,
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    LigneCleValeur(
                      cle: f.champs.destinataire,
                      valeur: isolerSens(x.destinataire),
                    ),
                    LigneCleValeur(
                      cle: f.champs.categorie,
                      valeur: isolerSens(_categorieDe(x)),
                    ),
                    LigneCleValeur(
                      key: CourrielsAdminPage.langueKey,
                      cle: f.champs.langue,
                      valeur: isolerSens(langue),
                    ),
                    LigneCleValeur(
                      cle: f.champs.origine,
                      valeur: switch (x.origine) {
                        OrigineCourriel.auto => f.origine.auto,
                        OrigineCourriel.manuel => f.origine.manuel,
                      },
                    ),
                    LigneCleValeur(
                      cle: f.champs.creeLe,
                      valeur: _quand(x.creeLe),
                    ),
                    if (envoye != null)
                      LigneCleValeur(
                        cle: f.champs.envoyeLe,
                        valeur: _quand(envoye),
                      ),
                    if (x.tentatives > 0)
                      LigneCleValeur(
                        cle: f.champs.tentatives,
                        valeur: '${x.tentatives}',
                        chiffres: true,
                      ),
                    if (erreur.isNotEmpty)
                      LigneCleValeur(
                        cle: f.champs.motifEchec,
                        valeur: isolerSens(erreur),
                      ),
                  ],
                ),
              ),
              if (x.statut.peutReessayer) ...<Widget>[
                Ecart.vLg,
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ActionPrincipale(
                    key: CourrielsAdminPage.reessayerKey,
                    libelle: f.reessayer,
                    pleineLargeur: false,
                    enCours: _relanceEnCours,
                    onPress: () => unawaited(_relancer(x)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --- Section Adresses d'envoi ------------------------------------------

  Widget _sectionAdresses() {
    final d = t.courriels.admin.adresses;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<CategorieCourriel>> valeur = ref.watch(
      courrielsCategoriesProvider,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(d.intro, style: textes.bodyMedium),
        Ecart.vLg,
        BlocAsynchrone<List<CategorieCourriel>>(
          key: const ValueKey<String>('courriels-adresses-bloc'),
          valeur: valeur,
          squelette: const Skeleton.liste(lignes: 3),
          onReessayer: () => ref.invalidate(courrielsCategoriesProvider),
          vide: EmptyState(
            key: const ValueKey<String>('courriels-adresses-vide'),
            message: d.vide,
            icone: AppIcons.rienAAfficher,
            registre: RegistreVide.subi,
          ),
          erreurVersEtat: (Object e, VoidCallback? reessayer) => _etatErreur(
            e,
            reessayer,
            cle: 'courriels-adresses',
            erreur: d.erreur,
            sansDonnees: d.sansDonnees,
          ),
          construire: (List<CategorieCourriel> lues) => PileCartes(
            key: const ValueKey<String>('courriels-adresses-contenu'),
            children: <Widget>[
              for (final CategorieCourriel c in lues)
                _CarteCategorie(categorie: c),
            ],
          ),
        ),
      ],
    );
  }
}

/// « Hier, 18:13 », « 23 déc., 18:13 » : dans la liste. L'annee seulement si ce
/// n'est pas celle-ci ; la date entiere est dans l'e-mail ouvert.
String _quandCourt(DateTime d, DateTime maintenant) =>
    t.commun.formats.jourHeure(
      jour: jourCourt(chezMoi(d), chezMoi(maintenant)),
      heure: heureChezMoi(d),
    );

/// « 23 octobre 2026 à 09:31 » : dans l'e-mail ouvert.
String _quand(DateTime d) => t.commun.formats.dateHeure(
  date: jourEnMots(chezMoi(d)),
  heure: heureChezMoi(d),
);

class _CarteCategorie extends StatelessWidget {
  const _CarteCategorie({required this.categorie});

  final CategorieCourriel categorie;

  @override
  Widget build(BuildContext context) {
    final d = t.courriels.admin.adresses;
    final CategorieCourriel c = categorie;
    final TextTheme textes = Theme.of(context).textTheme;
    return AppCard(
      key: CourrielsAdminPage.categorieCarteKey(c.code),
      entete: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.start,
        spacing: AppSpacing.sm,
        overflowSpacing: AppSpacing.sm,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(isolerSens(c.libelle), style: textes.titleMedium),
          ),
          StatusPill(
            libelle: c.active ? d.active : d.coupee,
            ton: c.active ? TonEtat.succes : TonEtat.neutre,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LigneCleValeur(
            cle: d.champs.expediteur,
            valeur: isolerSens(c.expediteurAdresse),
          ),
          Ecart.vSm,
          LigneCleValeur(
            cle: d.champs.nom,
            valeur: isolerSens(c.expediteurNom),
          ),
          Ecart.vSm,
          LigneCleValeur(
            cle: d.champs.reponses,
            valeur: isolerSens(c.repondreA),
          ),
          Ecart.vSm,
          LigneCleValeur(
            cle: d.champs.type,
            valeur: c.essentielle ? d.essentielle : d.facultative,
          ),
        ],
      ),
    );
  }
}
