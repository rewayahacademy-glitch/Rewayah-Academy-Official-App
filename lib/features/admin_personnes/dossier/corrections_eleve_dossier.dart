// LOT 5A (14/12/2026, lignes 47 et 48 de l'inventaire) : trois corrections du
// dossier d'un eleve, chacune un bouton qui porte son verbe, une feuille avec
// un motif (FeuilleConfirmation), et sa verite ecrite sur l'objet (« Photo
// changee par X, le ... ») lue au serveur (`faits_corrections_eleve`) :
//
// - « Changer la photo » (comptes.corriger) : le fichier part dans le dossier
//   de l'eleve seulement (depot ouvert dix minutes par le serveur), puis la
//   cle est posee ;
// - « Corriger la langue de cours » (comptes.corriger) : une langue du
//   catalogue ;
// - « Definir l'etape » (evaluation.evaluer) : une etape du programme PUBLIE,
//   jamais une etape inventee. Sans programme publie, aucun bouton : la
//   phrase le dit.
//
// Aucun geste hors ligne. Un retour : l'avis en haut (`avisEphemereProvider`),
// la feuille dit le refus du serveur. Regarder le dossier n'ecrit rien.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/admin/service_programme.dart' show NiveauProgramme;
import '../../../core/appairage/service_avatar.dart';
import '../../../core/fraicheur/avis_ephemere.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/corrections_dossier.dart';
import '../../../core/gestion_eleves/reponse_geste.dart'
    show CapaciteManquante, GesteRefuse, ReponseGeste;
import '../../../core/i18n/dates_appareil.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/offres/offre_horaire.dart' show LangueCours;
import '../../../core/offres/service_offres.dart' show languesCoursProvider;
import '../../../core/photos/photo_personne.dart';
import '../../../core/reseau/etat_sans_donnees.dart' show lectureHorsLigne;
import '../../../core/reseau/service_reseau.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/selecteur_niveau_programme.dart';
import '../../../core/widgets/skeleton.dart';
import 'feuille_confirmation.dart';
import 'menu_corrections_dossier.dart' show peutCorriger;

/// La phrase ecrite sur l'objet pour [fait], par [phrase] (`faitPar`).
String? phraseFait(
  FaitCorrection? fait,
  String Function({required Object par, required Object le}) phrase,
) {
  if (fait == null) return null;
  return phrase(
    par: isolerSens(fait.par),
    le: fait.le == null ? '' : dateHeureDuGeste(fait.le!),
  );
}

/// Relit tout ce qu'une correction change sur le dossier.
void _relireDossier(WidgetRef ref, String eleveId) {
  ref
    ..invalidate(ficheEleveDirectionProvider(eleveId))
    ..invalidate(faitsCorrectionsProvider(eleveId));
}

/// La phrase d'une correction faite, en petit, sous ce qu'elle a change ;
/// rien tant qu'elle n'est pas lue ou s'il n'y a rien a dire.
class PhraseCorrection extends ConsumerWidget {
  /// Cree la phrase.
  const PhraseCorrection({
    required this.eleveId,
    required this.choisir,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// La phrase de la correction voulue, d'apres les faits.
  final String? Function(FaitsCorrections) choisir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FaitsCorrections? faits = ref
        .watch(faitsCorrectionsProvider(eleveId))
        .value;
    final String? phrase = faits == null ? null : choisir(faits);
    if (phrase == null) return const SizedBox.shrink();
    final TextTheme textes = Theme.of(context).textTheme;
    return Text(
      phrase,
      style: AppPalette.of(context).inkMuted
          .applyTo(textes.bodySmall ?? const TextStyle()),
    );
  }
}

// --- La photo ---------------------------------------------------------------

/// La feuille « Changer la photo » de [eleveId] (LOT 5A), ouverte directement
/// par tout bouton qui porte ce verbe : l'en-tete du dossier, « Ce qui
/// manque » du dossier et du volet (MANQUES-GESTES, 14/12/2026 : un bouton
/// photo n'ouvre plus le dossier). [ajout] : l'eleve n'a pas encore de photo,
/// la feuille dit « Ajouter » ; le geste serveur est le meme.
Future<void> ouvrirChangerPhoto(
  BuildContext context,
  WidgetRef ref,
  String eleveId, {
  bool ajout = false,
}) async {
  final k = t.ge.eleves.dossier.corrections.photo;
  final _Choix<PhotoEnfant> choix = _Choix<PhotoEnfant>();
  String? clePhoto;
  final String fait0 = ajout ? k.ajoutFait : k.fait;
  final bool? fait = await FeuilleConfirmation.ouvrir(
    context,
    titre: ajout ? k.ajouterTitre : k.titre,
    phrase: k.phrase,
    libelleAction: ajout ? k.ajouter : k.action,
    fait: fait0,
    details: <Widget>[_ChoixPhoto(choix: choix)],
    onConfirmer: (String motif, String cle) async {
      final PhotoEnfant? photo = choix.valeur;
      if (photo == null) throw RefusLocal(k.aucune);
      final PortCorrectionsDossier? port = ref.read(
        portCorrectionsDossierProvider,
      );
      if (port == null) throw const CapaciteManquante();
      // Le fichier ne part qu'une fois : un nouvel essai apres un refus du
      // serveur repose la meme cle.
      if (clePhoto == null || choix.change) {
        await port.preparerPhoto(eleveId);
        try {
          clePhoto = await ref
              .read(serviceAvatarProvider)
              .televerser(eleveId: eleveId, photo: photo);
          choix.change = false;
        } on Object {
          throw RefusLocal(k.envoiEchec);
        }
      }
      await port.poserPhoto(eleveId, clePhoto!, motif: motif, cle: cle);
    },
  );
  ref
    ..invalidate(photoPersonneProvider(eleveId))
    ..invalidate(avatarUrlProvider);
  _relireDossier(ref, eleveId);
  if (fait ?? false) {
    ref.read(avisEphemereProvider.notifier).reussite(fait0);
  }
}

/// « Changer la photo », puis la phrase « Photo changee par ... ».
class ChangerPhotoDossier extends ConsumerWidget {
  /// Cree le lien.
  const ChangerPhotoDossier({required this.eleveId, super.key});

  /// L'eleve.
  final String eleveId;

  /// Le lien (tests).
  static const Key cle = ValueKey<String>('dossier-changer-photo');

  /// La phrase ecrite sur l'objet (tests).
  static const Key clePhrase = ValueKey<String>('dossier-photo-phrase');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.eleves.dossier.corrections.photo;
    final bool peut = peutCorriger(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (peut)
          LienFleche(
            key: cle,
            libelle: k.changer,
            fleche: false,
            alignerEnDebut: true,
            onPress: () => ouvrirChangerPhoto(context, ref, eleveId),
          ),
        PhraseCorrection(
          key: clePhrase,
          eleveId: eleveId,
          choisir: (FaitsCorrections f) => phraseFait(f.photo, k.faitPar),
        ),
      ],
    );
  }
}

/// Une valeur choisie dans les details d'une feuille, lue par son geste.
class _Choix<T> {
  T? valeur;

  /// Vrai si la valeur a change depuis le dernier envoi.
  bool change = false;
}

class _ChoixPhoto extends ConsumerStatefulWidget {
  const _ChoixPhoto({required this.choix});

  final _Choix<PhotoEnfant> choix;

  @override
  ConsumerState<_ChoixPhoto> createState() => _EtatChoixPhoto();
}

class _EtatChoixPhoto extends ConsumerState<_ChoixPhoto> {
  String? _refus;

  Future<void> _choisir() async {
    final k = t.ge.eleves.dossier.corrections.photo;
    setState(() => _refus = null);
    try {
      final PhotoEnfant? photo = await ref
          .read(selecteurPhotoProvider)
          .choisirPhoto();
      if (photo == null || !mounted) return;
      if (photo.octets.lengthInBytes > ServiceAvatar.tailleMaximaleOctets) {
        setState(
          () => _refus = t.ficheEleve.informations.tropLourde(
            taille: '${ServiceAvatar.tailleMaximaleOctets ~/ (1024 * 1024)}',
          ),
        );
        return;
      }
      setState(() {
        widget.choix
          ..valeur = photo
          ..change = true;
      });
    } on Object {
      if (mounted) setState(() => _refus = k.envoiEchec);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.corrections.photo;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ActionPrincipale(
          key: const ValueKey<String>('dossier-photo-choisir'),
          libelle: k.choisir,
          niveau: NiveauAction.secondaire,
          pleineLargeur: false,
          onPress: _choisir,
        ),
        if (widget.choix.valeur != null) ...<Widget>[
          Ecart.vSm,
          Text(k.choisie, style: textes.bodyMedium),
        ],
        if (_refus case final String r) ...<Widget>[
          Ecart.vSm,
          Text(
            r,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}

// --- La langue de cours -----------------------------------------------------

/// « Corriger la langue de cours », puis la phrase de la derniere correction.
class CorrigerLangueDossier extends ConsumerWidget {
  /// Cree le lien.
  const CorrigerLangueDossier({required this.fiche, super.key});

  /// Le dossier.
  final FicheEleveDirection fiche;

  /// Le lien (tests).
  static const Key cle = ValueKey<String>('dossier-corriger-langue');

  /// La phrase ecrite sur l'objet (tests).
  static const Key clePhrase = ValueKey<String>('dossier-langue-phrase');

  Future<void> _ouvrir(BuildContext context, WidgetRef ref) async {
    final k = t.ge.eleves.dossier.corrections.langue;
    final _Choix<String> choix = _Choix<String>();
    final bool? fait = await FeuilleConfirmation.ouvrir(
      context,
      titre: k.titre,
      phrase: k.phrase,
      libelleAction: k.action,
      fait: k.fait,
      details: <Widget>[
        _ChoixLangue(choix: choix, actuelle: fiche.langueCours),
      ],
      onConfirmer: (String motif, String cle) async {
        final String? langue = choix.valeur;
        if (langue == null) throw RefusLocal(k.aucune);
        await (ref.read(portCorrectionsDossierProvider) ??
                (throw const CapaciteManquante()))
            .corrigerLangue(fiche.id, langue, motif: motif, cle: cle);
      },
    );
    _relireDossier(ref, fiche.id);
    if (fait ?? false) {
      ref.read(avisEphemereProvider.notifier).reussite(k.fait);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.eleves.dossier.corrections.langue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        PhraseCorrection(
          key: clePhrase,
          eleveId: fiche.id,
          choisir: (FaitsCorrections f) => phraseFait(f.langue, k.faitPar),
        ),
        if (peutCorriger(ref))
          LienFleche(
            key: cle,
            libelle: k.corriger,
            fleche: false,
            alignerEnDebut: true,
            onPress: () => _ouvrir(context, ref),
          ),
      ],
    );
  }
}

class _ChoixLangue extends ConsumerStatefulWidget {
  const _ChoixLangue({required this.choix, this.actuelle});

  final _Choix<String> choix;
  final String? actuelle;

  @override
  ConsumerState<_ChoixLangue> createState() => _EtatChoixLangue();
}

class _EtatChoixLangue extends ConsumerState<_ChoixLangue> {
  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.corrections.langue;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<LangueCours>> lecture = ref.watch(
      languesCoursProvider,
    );
    final List<LangueCours>? langues = lecture.value;
    if (lecture.hasError && langues == null) {
      return Text(k.lectureEchec, style: textes.bodyMedium);
    }
    if (langues == null) return const Skeleton.texte(lignes: 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.choix, style: textes.bodySmall),
        Ecart.vSm,
        // Choix de formulaire, pas un filtre : la valeur du geste.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (final LangueCours l in langues)
              if (l.actif && l.code != widget.actuelle)
                FilterPill(
                  key: ValueKey<String>('dossier-langue-${l.code}'),
                  libelle: l.nom,
                  retenue: widget.choix.valeur == l.code,
                  onPress: () => setState(() => widget.choix.valeur = l.code),
                ),
          ],
        ),
      ],
    );
  }
}

// --- L'etape ----------------------------------------------------------------

/// « Definir l'etape » (programme publie seulement), puis la phrase de la
/// derniere decision a la main.
class DefinirEtapeDossier extends ConsumerWidget {
  /// Cree l'action.
  const DefinirEtapeDossier({required this.eleveId, super.key});

  /// L'eleve.
  final String eleveId;

  /// Le bouton (tests).
  static const Key cle = ValueKey<String>('dossier-definir-etape');

  /// La phrase ecrite sur l'objet (tests).
  static const Key clePhrase = ValueKey<String>('dossier-etape-phrase');

  /// La phrase « aucun programme publie » (tests).
  static const Key cleSansProgramme = ValueKey<String>(
    'dossier-etape-sans-programme',
  );

  Future<void> _ouvrir(
    BuildContext context,
    WidgetRef ref,
    List<NiveauProgramme> etapes,
  ) async {
    final k = t.ge.eleves.dossier.corrections.etape;
    final _Choix<String> choix = _Choix<String>();
    final bool? fait = await FeuilleConfirmation.ouvrir(
      context,
      titre: k.titre,
      phrase: k.phrase,
      libelleAction: k.action,
      fait: k.fait,
      details: <Widget>[_ChoixEtape(choix: choix, etapes: etapes)],
      onConfirmer: (String motif, String cle) async {
        final String? niveau = choix.valeur;
        if (niveau == null) throw RefusLocal(k.aucune);
        await (ref.read(portCorrectionsDossierProvider) ??
                (throw const CapaciteManquante()))
            .definirEtape(eleveId, niveau, motif: motif, cle: cle);
      },
    );
    _relireDossier(ref, eleveId);
    if (fait ?? false) {
      ref.read(avisEphemereProvider.notifier).reussite(k.fait);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.eleves.dossier.corrections.etape;
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool capacite = caps.a(CapaciteDirection.evaluationEvaluer);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(textes.bodySmall ?? const TextStyle());
    final Widget phrase = PhraseCorrection(
      key: clePhrase,
      eleveId: eleveId,
      choisir: (FaitsCorrections f) => f.nomEtape == null
          ? phraseFait(f.etape, k.faitPar)
          : phraseFait(
              f.etape,
              ({required Object par, required Object le}) =>
                  k.faitParNom(nom: isolerSens(f.nomEtape!), par: par, le: le),
            ),
    );
    if (!capacite || horsLigne) return phrase;
    final AsyncValue<List<NiveauProgramme>> lecture = ref.watch(
      etapesPublieesProvider,
    );
    final List<NiveauProgramme>? etapes = lecture.value;
    final Widget action;
    if (etapes == null) {
      action = lecture.hasError
          ? Text(k.lectureEchec, style: muet)
          : const SizedBox.shrink();
    } else if (etapes.isEmpty) {
      // Le bouton ne ment pas : sans programme publie, il ne peut pas
      // aboutir, il n'est pas propose.
      action = Text(k.programmeVide, key: cleSansProgramme, style: muet);
    } else {
      action = Align(
        alignment: AlignmentDirectional.centerStart,
        child: ActionPrincipale(
          key: cle,
          libelle: k.definir,
          niveau: NiveauAction.secondaire,
          pleineLargeur: false,
          onPress: () => _ouvrir(context, ref, etapes),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[phrase, Ecart.vSm, action],
    );
  }
}

class _ChoixEtape extends StatefulWidget {
  const _ChoixEtape({required this.choix, required this.etapes});

  final _Choix<String> choix;
  final List<NiveauProgramme> etapes;

  @override
  State<_ChoixEtape> createState() => _EtatChoixEtape();
}

class _EtatChoixEtape extends State<_ChoixEtape> {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(
        t.ge.eleves.dossier.corrections.etape.choix,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      Ecart.vSm,
      SelecteurNiveauProgramme(
        niveaux: widget.etapes,
        selectionne: widget.choix.valeur,
        onSelectionner: (String id) => setState(() => widget.choix.valeur = id),
      ),
    ],
  );
}

// --- La relance de la famille (MANQUES-GESTES, 14/12/2026) -----------------

/// La phrase ecrite sur l'objet pour la derniere relance : « Famille relancee
/// par X, le ... » ; la meme dans le volet et dans le dossier.
String? phraseRelance(FicheRelance f) {
  final FaitCorrection? d = f.derniere;
  if (d == null) return null;
  final k = t.ge.eleves.relanceFamille;
  final String le = d.le == null ? '' : dateHeureDuGeste(d.le!);
  return d.par.isEmpty
      ? k.faitLe(le: le)
      : k.faitPar(par: isolerSens(d.par), le: le);
}

/// « Relancer la famille » (ou « Demander au tuteur », [libelle]) : la
/// famille recoit une notification qui nomme ce qui manque (la photo, la
/// fiche d'inscription). Le bouton n'est rendu que si le serveur dit que le
/// geste peut aboutir ; sinon une phrase vraie dit pourquoi, y compris
/// pendant la lecture, apres un echec de lecture (avec « Reessayer », qui
/// relit seulement) et hors connexion (FINITIONS-MANQUES, 14/12/2026 : une
/// ligne sans geste possible le dit). Sous le bouton,
/// la verite du geste ecrite sur l'objet (« Famille relancee par X, le ... »).
/// Une notification informe, elle n'agit pas : rien ne change pour la
/// famille tant qu'elle n'a pas fait le geste elle-meme.
class RelancerFamille extends ConsumerStatefulWidget {
  /// Cree le geste.
  const RelancerFamille({required this.eleveId, this.libelle, super.key});

  /// L'eleve.
  final String eleveId;

  /// Le verbe du bouton ; par defaut « Relancer la famille ».
  final String? libelle;

  /// Le bouton (tests).
  static const Key cle = ValueKey<String>('relancer-famille');

  /// La phrase ecrite sur l'objet (tests).
  static const Key clePhrase = ValueKey<String>('relancer-famille-phrase');

  /// La phrase qui dit pourquoi aucun bouton n'est rendu (tests).
  static const Key cleRaison = ValueKey<String>('relancer-famille-raison');

  /// La phrase de l'etat de la lecture ou du reseau : en lecture, lecture en
  /// echec, hors connexion (tests).
  static const Key cleEtat = ValueKey<String>('relancer-famille-etat');

  /// « Reessayer » apres un echec de lecture : relit, n'ecrit rien (tests).
  static const Key cleReessayer = ValueKey<String>(
    'relancer-famille-reessayer',
  );

  @override
  ConsumerState<RelancerFamille> createState() => _EtatRelancer();
}

class _EtatRelancer extends ConsumerState<RelancerFamille> {
  /// Une cle par intention : gardee apres une erreur reseau (le renvoi ne
  /// relance pas deux fois), renouvelee apres une reponse du serveur.
  String _cle = const Uuid().v4();
  bool _enCours = false;

  Future<void> _relancer() async {
    final PortRelanceFamille? port = ref.read(portRelanceFamilleProvider);
    if (port == null || _enCours) return;
    final k = t.ge.eleves.relanceFamille;
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    setState(() => _enCours = true);
    try {
      final ReponseGeste r = await port.relancer(widget.eleveId, cle: _cle);
      _cle = const Uuid().v4();
      final Object? n = r.donnees['notifies'];
      avis.reussite(k.fait(n: n is num ? n.toInt() : 0));
    } on GesteRefuse catch (e) {
      _cle = const Uuid().v4();
      // Deja relancee aujourd'hui : une information, pas un echec.
      if (e.code == RaisonRelance.dejaRelanceeAujourdhui.code) {
        avis.dire(messageDeRefus(e));
      } else {
        avis.echec(k.echec(cause: messageDeRefus(e)));
      }
    } on Object catch (e) {
      avis.echec(k.echec(cause: messageDeRefus(e)));
    } finally {
      ref.invalidate(relanceFamilleProvider(widget.eleveId));
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.relanceFamille;
    if (ref.watch(portRelanceFamilleProvider) == null) {
      return const SizedBox.shrink();
    }
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(textes.bodySmall ?? const TextStyle());
    // Hors connexion, une fiche deja lue reste montree telle quelle.
    final AsyncValue<FicheRelance> lecture = lectureHorsLigne(
      ref.watch(relanceFamilleProvider(widget.eleveId)),
      horsLigne: horsLigne,
    );
    final FicheRelance? f = lecture.value;
    if (f == null) {
      // Aucune fiche lue : la ligne dit pourquoi elle n'a pas de bouton.
      if (horsLigne) {
        return Text(k.horsLigne, key: RelancerFamille.cleEtat, style: muet);
      }
      if (!lecture.hasError) {
        return Text(k.lecture, key: RelancerFamille.cleEtat, style: muet);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(k.lectureEchec, key: RelancerFamille.cleEtat, style: muet),
          LienFleche(
            key: RelancerFamille.cleReessayer,
            libelle: t.commun.reessayer,
            fleche: false,
            alignerEnDebut: true,
            onPress: () =>
                ref.invalidate(relanceFamilleProvider(widget.eleveId)),
          ),
        ],
      );
    }
    final String? raison = switch (f.raison) {
      RaisonRelance.familleInjoignable => k.injoignable,
      RaisonRelance.dejaRelanceeAujourdhui => k.demain,
      RaisonRelance.rienNeManque => null,
      null => f.peutRelancer ? null : k.sansGeste,
    };
    final String? phrase = phraseRelance(f);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (f.peutRelancer && !horsLigne)
          LienFleche(
            key: RelancerFamille.cle,
            libelle: widget.libelle ?? k.relancer,
            fleche: false,
            alignerEnDebut: true,
            // H11-TER : l'attente se voit (l'anneau prend la place du
            // libelle d'avant), un seul envoi.
            enCours: _enCours,
            onPress: _relancer,
          ),
        if (phrase != null)
          Text(phrase, key: RelancerFamille.clePhrase, style: muet),
        if (raison != null)
          Text(raison, key: RelancerFamille.cleRaison, style: muet),
        // Le geste serait possible, mais pas sans reseau : la ligne le dit.
        if (f.peutRelancer && horsLigne)
          Text(k.horsLigne, key: RelancerFamille.cleEtat, style: muet),
      ],
    );
  }
}
