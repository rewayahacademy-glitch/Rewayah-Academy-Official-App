// GESTION-ELEVES, V1-E-EQUIPE : la page « Contacts masques » (contrat §3.6,
// §4.4). Quand un enseignant ou un collaborateur ecrit a une famille et glisse
// un numero, une adresse ou un lien, le serveur le masque avant l'envoi, garde
// l'original a part et signale le message a la direction. Cette page liste ces
// signalements (a examiner, traites, tous), permet de lire l'original avec un
// motif (lecture tracee) et d'enregistrer une decision. Rien ne bloque la
// personne : c'est un regard de la direction, pas une sanction.
//
// L'ecran lit une capacite (`messages.signalements_contact`), jamais un role.
// Une seule barre de defilement : la page. Cinq etats : chargement
// (`Skeleton`), contenu, vide (une phrase par vue), erreur (« Reessayer »),
// hors ligne (bandeau de `PageShell` ; aucune commande).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_contacts_masques.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import 'feuilles_contacts_masques.dart';
import 'libelles_equipe_direction.dart';

/// La page « Contacts masques ».
class ContactsMasquesPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const ContactsMasquesPage({super.key});

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('contacts-masques-page');

  /// La cle du selecteur de vue.
  static const Key cleVues = ValueKey<String>('contacts-masques-vues');

  /// La cle de « Afficher la suite ».
  static const Key cleSuite = ValueKey<String>('contacts-masques-suite');

  @override
  ConsumerState<ContactsMasquesPage> createState() => _EtatContactsMasques();
}

class _EtatContactsMasques extends ConsumerState<ContactsMasquesPage> {
  VueSignalementsContact _vue = VueSignalementsContact.ouverts;
  String? _message;

  /// Les pages suivantes de la vue courante, et le curseur de la prochaine
  /// (`''` : plus de suite).
  List<SignalementContact> _suite = <SignalementContact>[];
  String? _curseurSuite;

  void _changerVue(VueSignalementsContact v) => setState(() {
    _vue = v;
    _suite = <SignalementContact>[];
    _curseurSuite = null;
    _message = null;
  });

  void _relire() {
    ref.invalidate(signalementsContactProvider(_vue));
    setState(() {
      _suite = <SignalementContact>[];
      _curseurSuite = null;
    });
  }

  Future<void> _chargerSuite(String curseur) async {
    final PortContactsMasques? port = ref.read(portContactsMasquesProvider);
    if (port == null) return;
    try {
      final PageCurseur<SignalementContact> p = await port.lister(
        _vue,
        curseur: curseur,
      );
      if (!mounted) return;
      setState(() {
        _suite = <SignalementContact>[..._suite, ...p.lignes];
        _curseurSuite = p.suivant ?? '';
      });
    } on Object {
      // La liste reste affichee ; « Afficher la suite » reste disponible.
      if (!mounted) return;
      ref.read(avisEphemereProvider.notifier).echec(t.commun.suiteEchec);
    }
  }

  Future<void> _lire(SignalementContact s) => AppBottomSheet.ouvrir<void>(
    context,
    titre: t.ge.antifuite.lire.titre,
    constructeur: (BuildContext contexte) => FeuilleLireSignalement(
      signalement: s,
      onFermer: () => Navigator.of(contexte).pop(),
    ),
  );

  Future<void> _traiter(SignalementContact s) async {
    final String? m = await AppBottomSheet.ouvrir<String>(
      context,
      titre: t.ge.antifuite.traiter.titre,
      constructeur: (BuildContext contexte) => FeuilleTraiterSignalement(
        signalement: s,
        onFini: (String m) => Navigator.of(contexte).pop(m),
        onAnnuler: () => Navigator.of(contexte).pop(),
      ),
    );
    if (!mounted) return;
    // Dans tous les cas la lecture est relue (D5 : « non confirme »).
    _relire();
    if (m != null) setState(() => _message = m);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CapacitesDirection> capacites = ref.watch(
      capacitesDirectionProvider,
    );
    return PageShell(
      key: ContactsMasquesPage.clePage,
      titre: t.ge.antifuite.titre,
      sousTitre: t.ge.antifuite.sousTitre,
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.equipe,
        chemin: RoutesGestionEleves.contactsMasques,
      ),
      listeBureau: true,
      // H19-G (direction S2-13) : la page d'ou l'on vient.
      onRetour: () => retourBureau(context, repli: RoutesGestionEleves.equipe),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: BlocAsynchrone<CapacitesDirection>(
          valeur: capacites,
          squelette: const Skeleton.texte(lignes: 4),
          onReessayer: () => ref.invalidate(capacitesDirectionProvider),
          construire: (CapacitesDirection c) =>
              c.a(CapaciteDirection.messagesSignalementsContact)
              ? _contenu()
              : EtatSysteme(
                  key: const ValueKey<String>('contacts-masques-droits'),
                  nature: NatureEtat.indisponible,
                  titre: t.ge.equipe.droits.titre,
                  phrase: t.ge.antifuite.droits,
                  libelleAction: t.commun.retour,
                  onAction: () => context.go(Routes.admin),
                ),
        ),
      ),
    );
  }

  Widget _contenu() {
    final AsyncValue<PageCurseur<SignalementContact>> premiere = ref.watch(
      signalementsContactProvider(_vue),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final v = t.ge.antifuite.vues;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SelecteurSection<VueSignalementsContact>(
            key: ContactsMasquesPage.cleVues,
            libelle: v.libelle,
            valeur: _vue,
            onChange: _changerVue,
            sections: <Segment<VueSignalementsContact>>[
              Segment<VueSignalementsContact>(
                valeur: VueSignalementsContact.ouverts,
                libelle: v.ouverts,
              ),
              Segment<VueSignalementsContact>(
                valeur: VueSignalementsContact.traites,
                libelle: v.traites,
              ),
              Segment<VueSignalementsContact>(
                valeur: VueSignalementsContact.tous,
                libelle: v.tous,
              ),
            ],
          ),
          if (_message != null) ...<Widget>[
            Ecart.vLg,
            BandeauAttention(
              key: const ValueKey<String>('contacts-masques-message'),
              titre: _message!,
              message: '',
              ton: TonEtat.succes,
            ),
          ],
          Ecart.vLg,
          BlocAsynchrone<PageCurseur<SignalementContact>>(
            valeur: premiere,
            squelette: const Skeleton.texte(lignes: 4),
            onReessayer: _relire,
            estVide: (PageCurseur<SignalementContact> p) =>
                p.lignes.isEmpty && _suite.isEmpty,
            vide: EmptyState(
              message: switch (_vue) {
                VueSignalementsContact.ouverts => t.ge.antifuite.vide.ouverts,
                VueSignalementsContact.traites => t.ge.antifuite.vide.traites,
                VueSignalementsContact.tous => t.ge.antifuite.vide.tous,
              },
              icone: AppIcons.dossiers,
            ),
            construire: (PageCurseur<SignalementContact> p) =>
                _liste(p, horsLigne),
          ),
        ],
      ),
    );
  }

  Widget _liste(PageCurseur<SignalementContact> p, bool horsLigne) {
    final List<SignalementContact> toutes = <SignalementContact>[
      ...p.lignes,
      ..._suite,
    ];
    final String? suivant = _curseurSuite ?? p.suivant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CarteLignes(
          lignes: <Widget>[
            for (final SignalementContact s in toutes) _ligne(s, horsLigne),
          ],
        ),
        if (suivant != null && suivant.isNotEmpty) ...<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: ContactsMasquesPage.cleSuite,
              libelle: t.ge.antifuite.suite,
              fleche: false,
              onPress: () => _chargerSuite(suivant),
            ),
          ),
        ],
      ],
    );
  }

  Widget _ligne(SignalementContact s, bool horsLigne) {
    final r = t.ge.antifuite.ligne;
    final String nom = s.auteur.isEmpty ? r.auteurInconnu : s.auteur;
    final String etat = s.decision == null
        ? r.nonTraite
        : libelleDecisionContact(s.decision!);
    return SettingRow(
      key: ValueKey<String>('contact-masque-${s.id}'),
      title: nom,
      description: <String>[
        <String>[for (final String t in s.types) libelleTypeContact(t)]
            .join(', '),
        r.nombre(n: s.nombre),
        if (s.creeLe != null) r.le(date: dateCourte(s.creeLe!)),
        etat,
      ].where((String x) => x.isNotEmpty).join(' · '),
      controle: horsLigne
          ? null
          : MenuActions(
              points: true,
              libelle: r.menu(nom: nom),
              actions: <EntreeAction>[
                EntreeAction(
                  libelle: t.ge.antifuite.lire.action,
                  onChoix: () => _lire(s),
                ),
                if (!s.traite)
                  EntreeAction(
                    libelle: t.ge.antifuite.traiter.action,
                    onChoix: () => _traiter(s),
                  ),
              ],
            ),
    );
  }
}
