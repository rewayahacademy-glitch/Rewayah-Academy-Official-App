/// Puis H21 : « Ma bio et ma fiche », dans le Compte de l'enseignant.
///
/// En premier, sa bio : celle qu'il a ecrite, ou, s'il n'en a pas, le texte de
/// l'academie (`texteAcademie`, le meme que sa fiche montre), avec la phrase «
/// Écrite par l'académie à partir de vos réponses » (K-57 : deduit, puis
/// saisi). Enregistrer sans toucher a ce texte ne l'ecrit pas : la fiche
/// continue de dire qu'il vient de l'academie. Le serveur refuse une bio qui
/// contient un telephone, un courriel ou un lien (`BioRefusee`) ; l'ecran dit
/// pourquoi, rien n'est ecrit. « Voir ma fiche » ouvre sa fiche publique, telle
/// que les familles la lisent, quand elle existe.
///
/// Plus bas, sans changement d'effet : montrer aussi le pays de residence et la
/// bio sur la carte du suivi des familles. DRAPEAUX : le pays d'origine n'est
/// plus demande ni affiche ; celui deja saisi reste au serveur, renvoye tel
/// quel a l'enregistrement (aucune donnee effacee). Le choix est vrai par
/// defaut pour tous ; tant qu'il n'est pas confirme, l'ecran le dit
/// (`nonConfirme`).
///
/// Pays : choisis dans la liste des pays (`ChampRecherche` et `SettingRow`,
/// comme les coordonnees de versement), jamais saisis. Etats : chargement,
/// contenu, erreur (« Reessayer »), enregistrement en cours, enregistre, echec
/// (K-59), bio refusee.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/pays_iso.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/texte_tout_lire.dart';
import '../../core/widgets/zone_saisie.dart';
import '../consentements/texte_observation.dart' show CaseAccordTexte;
import '../nos_enseignants/libelles_nos_enseignants.dart' show texteAcademie;
import '../nos_enseignants/port_nos_enseignants.dart';
import '../nos_enseignants/routes_nos_enseignants.dart';

/// Ce que la page lit : le reglage, et la fiche de l'enseignant (d'ou le
/// texte de l'academie), `null` quand elle n'a pas pu etre lue.
@immutable
class _Lu {
  const _Lu(this.presentation, this.fiche);

  final PresentationAuxFamilles presentation;
  final FicheEnseignantVitrine? fiche;
}

/// Le reglage et la fiche de l'enseignant [id]. Une fiche illisible ne bloque
/// pas la page : la bio reste modifiable, sans texte de l'academie.
final FutureProviderFamily<_Lu, String?> _luProvider = FutureProvider
    .autoDispose
    .family<_Lu, String?>((Ref ref, String? id) async {
      final Future<FicheEnseignantVitrine?> fiche = id == null
          ? Future<FicheEnseignantVitrine?>.value()
          : ref.watch(ficheVitrineProvider(id).future);
      final PresentationAuxFamilles presentation = await ref.watch(
        presentationEnseignantProvider.future,
      );
      FicheEnseignantVitrine? lue;
      try {
        lue = await fiche;
      } on Object {
        lue = null;
      }
      return _Lu(presentation, lue);
    });

/// Le texte sans ses marques d'isolement (U+2066 a U+2069) : invisibles a
/// l'ecran, elles n'ont rien a faire dans un champ que l'on modifie.
String _sansIsolats(String texte) =>
    texte.replaceAll(RegExp('[\u2066-\u2069]'), '');

/// La page de la bio et du reglage de l'enseignant.
class PresentationFamillesPage extends ConsumerWidget {
  /// Cree la page.
  const PresentationFamillesPage({super.key});

  /// La cle du lien « Voir ma fiche ».
  static const Key cleVoirFiche = ValueKey<String>('presentation-voir-fiche');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = t.suiviAttente.presentation;
    final String? id = ref.watch(sessionProvider).profileId;
    return PageShell(
      titre: f.titre,
      onRetour: () => retourBureau(context, repli: Routes.enseignantProfil),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppPage.largeurFormulaire,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Regle 7 : quelques lignes, puis « Lire la suite ».
              TexteToutLire.resume(
                f.phrase,
                suite: f.phraseSuite,
                style: AppPalette.of(context).inkMuted.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
              Ecart.vXl,
              BlocAsynchrone<_Lu>(
                key: const ValueKey<String>('presentation-bloc'),
                valeur: ref.watch(_luProvider(id)),
                squelette: const Skeleton.liste(lignes: 3),
                onReessayer: () {
                  ref.invalidate(presentationEnseignantProvider);
                  if (id != null) ref.invalidate(ficheVitrineProvider(id));
                },
                titreEchec: f.erreur,
                construire: (_Lu lu) => _Formulaire(
                  initial: lu.presentation,
                  fiche: lu.fiche,
                  id: id,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Formulaire extends ConsumerStatefulWidget {
  const _Formulaire({required this.initial, required this.fiche, this.id});

  final PresentationAuxFamilles initial;
  final FicheEnseignantVitrine? fiche;
  final String? id;

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireEtat();
}

class _FormulaireEtat extends ConsumerState<_Formulaire> {
  late bool _montre = widget.initial.montre;
  // Le pays d'origine n'est plus demande : celui deja saisi est renvoye tel
  // quel, jamais efface par cet ecran.
  late final String? _origine = widget.initial.paysOrigine;
  late String? _residence = widget.initial.paysResidence;
  // Le texte de l'academie, ecrit a partir des reponses ; `null` sans fiche.
  late final String? _academie = switch (widget.fiche) {
    final FicheEnseignantVitrine fiche => _sansIsolats(texteAcademie(fiche)),
    null => null,
  };
  // Vrai quand l'enseignant a ecrit sa bio (elle est au serveur).
  late bool _bioEcrite = (widget.initial.mot ?? '').trim().isNotEmpty;
  late final TextEditingController _bio = TextEditingController(
    text: _bioEcrite ? widget.initial.mot : (_academie ?? ''),
  );
  bool _enCours = false;
  bool? _reussi;
  String? _erreurBio;

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  /// Vrai quand le champ porte encore le texte de l'academie, sans bio
  /// ecrite : l'enregistrer ne l'ecrit pas.
  bool get _texteDeLAcademie =>
      !_bioEcrite && _academie != null && _bio.text.trim() == _academie.trim();

  Future<void> _choisirPays() async {
    final String? code = await choisirUnPays(
      context,
      titre: t.suiviAttente.presentation.choisirPays,
      libelleEffacer: t.suiviAttente.presentation.effacerPays,
    );
    if (code == null || !mounted) return;
    setState(() {
      // Le code vide (« Ne pas renseigner ») efface le pays.
      _residence = code.isEmpty ? null : code;
      _reussi = null;
    });
  }

  Future<void> _enregistrer() async {
    final PortPresentationEnseignant? port = ref.read(
      portPresentationEnseignantProvider,
    );
    if (port == null || _enCours) return;
    final String texte = _bio.text.trim();
    if (texte.length > longueurMaxMotPresentation) {
      setState(() {
        _erreurBio = t.suiviAttente.presentation.bioTropLongue;
        _reussi = null;
      });
      return;
    }
    // Le texte de l'academie laisse tel quel n'est pas ecrit : la fiche
    // continue de dire qu'il vient de l'academie (H21, decision 3).
    final String? mot = texte.isEmpty || _texteDeLAcademie ? null : texte;
    setState(() {
      _enCours = true;
      _reussi = null;
      _erreurBio = null;
    });
    try {
      await port.regler(
        montre: _montre,
        paysOrigine: _origine,
        paysResidence: _residence,
        mot: mot,
      );
      _bioEcrite = mot != null;
      ref.invalidate(presentationEnseignantProvider);
      if (widget.id case final String id) {
        ref.invalidate(ficheVitrineProvider(id));
      }
      if (mounted) setState(() => _reussi = true);
    } on BioRefusee {
      if (mounted) {
        setState(() => _erreurBio = t.suiviAttente.presentation.bioRefusee);
      }
    } on Object {
      if (mounted) setState(() => _reussi = false);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final f = t.suiviAttente.presentation;
    String pays(String? code) =>
        code == null ? f.nonRenseigne : nomDuPays(code);
    final String? id = widget.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ZoneSaisie(
          cleChamp: const ValueKey<String>('presentation-bio'),
          controleur: _bio,
          libelle: f.bio,
          explication: _texteDeLAcademie ? f.bioAcademie : f.bioAide,
          erreur: _erreurBio,
          minLignes: 4,
          maxLignes: 8,
          onChanged: (String _) => setState(() {
            _reussi = null;
            _erreurBio = null;
          }),
        ),
        // « Voir ma fiche » : seulement quand la fiche existe (un lien qui
        // menerait a « n'est plus presentee » n'est pas rendu).
        if (widget.fiche != null && id != null) ...<Widget>[
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: PresentationFamillesPage.cleVoirFiche,
              libelle: f.voirFiche,
              alignerEnDebut: true,
              onPress: () => unawaited(
                GoRouter.of(context).push(
                  RoutesNosEnseignants.fichePour(
                    RoutesNosEnseignants.liste,
                    id,
                  ),
                ),
              ),
            ),
          ),
        ],
        Ecart.vXl,
        if (!widget.initial.confirme) ...<Widget>[
          TexteSansCoupure(
            f.nonConfirme,
            key: const ValueKey<String>('presentation-non-confirme'),
            style: palette.inkWarning.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vLg,
        ],
        CaseAccordTexte(
          key: const ValueKey<String>('presentation-montrer'),
          libelle: f.montrer,
          cochee: _montre,
          onChanged: _enCours
              ? null
              : (bool v) => setState(() {
                  _montre = v;
                  _reussi = null;
                }),
        ),
        if (_montre) ...<Widget>[
          Ecart.vLg,
          CarteLignes(
            lignes: <Widget>[
              SettingRow(
                key: const ValueKey<String>('presentation-residence'),
                title: f.paysResidence,
                value: pays(_residence),
                onPress: () => unawaited(_choisirPays()),
              ),
            ],
          ),
        ],
        if (_reussi != null) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              _reussi! ? f.enregistre : f.erreur,
              key: const ValueKey<String>('presentation-retour'),
              style: (_reussi! ? palette.inkSuccess : palette.inkAlert).applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        Ecart.vLg,
        ActionPrincipale(
          key: const ValueKey<String>('presentation-enregistrer'),
          libelle: f.enregistrer,
          pleineLargeur: false,
          enCours: _enCours,
          onPress: () => unawaited(_enregistrer()),
        ),
      ],
    );
  }
}

/// Ouvre la liste des pays : le code choisi, une chaine vide pour effacer, ou
/// `null` quand la feuille se referme sans choix. La recherche reste en haut, la
/// feuille garde sa hauteur.
Future<String?> choisirUnPays(
  BuildContext context, {
  required String titre,
  required String libelleEffacer,
}) {
  final f = t.avis.form.pays;
  final TextEditingController recherche = TextEditingController();
  return AppBottomSheet.ouvrir<String>(
    context,
    titre: titre,
    hauteurPleine: true,
    rechercheFixe: recherche,
    enteteFixe: (BuildContext _) => LibererAvecLaFeuille(
      objets: <ChangeNotifier>[recherche],
      child: ChampRecherche(
        controleur: recherche,
        libelle: f.rechercheLibelle,
        aide: f.rechercheAide,
      ),
    ),
    constructeur: (BuildContext contexte) => _ListePays(
      recherche: recherche,
      libelleEffacer: libelleEffacer,
      onChoix: (String c) => Navigator.of(contexte).pop(c),
    ),
  );
}

/// La liste des pays, filtree par la recherche de l'en-tete fixe : meme forme
/// que les coordonnees de versement et le formulaire d'avis. Le premier choix
/// efface le pays.
class _ListePays extends StatelessWidget {
  const _ListePays({
    required this.recherche,
    required this.libelleEffacer,
    required this.onChoix,
  });

  final TextEditingController recherche;
  final String libelleEffacer;
  final ValueChanged<String> onChoix;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: recherche,
    builder: (BuildContext context, Widget? _) {
      final f = t.avis.form.pays;
      final List<PaysIso> pays = chercherPays(recherche.text);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CarteLignes(
            lignes: <Widget>[
              if (recherche.text.trim().isEmpty)
                SettingRow(
                  key: const ValueKey<String>('presentation-pays-aucun'),
                  title: libelleEffacer,
                  onPress: () => onChoix(''),
                ),
              for (final PaysIso p in pays)
                SettingRow(
                  key: ValueKey<String>('presentation-pays-${p.code}'),
                  title: p.nom,
                  onPress: () => onChoix(p.code),
                ),
            ],
          ),
          if (pays.isEmpty) ...<Widget>[
            Ecart.vMd,
            Text(f.aucun, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      );
    },
  );
}
