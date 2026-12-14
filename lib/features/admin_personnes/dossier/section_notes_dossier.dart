// V1-E-ELEVES-FAMILLES-B : les notes internes du dossier de l'eleve
// (DECISIONS C3 : direction seulement, jamais d'information medicale, effacees
// avec le compte). Visible seulement avec `eleves.voir` et `eleves.noter` :
// la fonction serveur de lecture exige les deux. Le serveur ne peut pas
// verifier l'absence d'information medicale : la consigne est fixe, sous le
// champ. Liste paginee (curseur du serveur), ajouter, retirer avec motif
// (seul l'auteur le peut : `non_auteur` est traduit).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/notes_eleve.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../admin_eleves/texte_tout_lire.dart';
import 'feuille_confirmation.dart';

/// La premiere page des notes d'un eleve.
final notesEleveProvider = FutureProvider.autoDispose.family<PageNotes, String>(
  (Ref ref, String eleveId) =>
      ref.watch(portNotesEleveProvider).lister(eleveId),
);

/// La section « Notes internes ».
class SectionNotesDossier extends ConsumerStatefulWidget {
  /// Cree la section.
  const SectionNotesDossier({
    required this.eleveId,
    required this.formatDate,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// La date, ecrite comme le reste de la fiche.
  final String Function(DateTime) formatDate;

  /// La cle de la section.
  static const Key cle = ValueKey<String>('dossier-notes');

  /// Le champ de la nouvelle note.
  static const Key cleChamp = ValueKey<String>('dossier-note-champ');

  /// Le bouton « Ajouter la note ».
  static const Key cleAjouter = ValueKey<String>('dossier-note-ajouter');

  /// Le lien « Retirer la note » d'une note.
  static Key cleRetirer(String id) =>
      ValueKey<String>('dossier-note-retirer-$id');

  /// La phrase d'un retour (note ajoutee ou retiree).
  static const Key cleRetour = ValueKey<String>('dossier-note-retour');

  @override
  ConsumerState<SectionNotesDossier> createState() => _EtatNotes();
}

class _EtatNotes extends ConsumerState<SectionNotesDossier> {
  final TextEditingController _texte = TextEditingController();

  /// Les pages suivantes ; nul tant qu'on n'a pas demande la suite.
  final List<NoteEleve> _suite = <NoteEleve>[];
  String? _curseurSuite;
  bool _suiteLue = false;
  bool _chargeSuite = false;
  bool _echecSuite = false;

  /// Une cle par intention : renouvelee quand l'ajout a abouti, gardee quand
  /// il a echoue (un renvoi ne cree pas deux notes).
  String _cle = const Uuid().v4();
  bool _envoi = false;
  String? _erreur;
  String? _retour;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  void _relire() {
    ref.invalidate(notesEleveProvider(widget.eleveId));
    setState(() {
      _suite.clear();
      _suiteLue = false;
      _curseurSuite = null;
    });
  }

  Future<void> _ajouter() async {
    final String texte = _texte.text.trim();
    if (texte.isEmpty || texte.length > 2000) {
      setState(() => _erreur = t.ge.eleves.dossier.notes.manque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
      _retour = null;
    });
    try {
      await ref
          .read(portNotesEleveProvider)
          .ajouter(widget.eleveId, texte, cle: _cle);
      if (!mounted) return;
      _texte.clear();
      _cle = const Uuid().v4();
      setState(() => _retour = t.ge.eleves.dossier.notes.ajoutee);
      _relire();
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = messageDeRefus(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _retirer(NoteEleve n) async {
    final k = t.ge.eleves.dossier.notes;
    await FeuilleConfirmation.ouvrir(
      context,
      titre: k.retirerTitre,
      phrase: k.retirerPhrase,
      libelleAction: k.retirer,
      fait: k.retiree,
      onConfirmer: (String motif, String cle) async {
        await ref
            .read(portNotesEleveProvider)
            .retirer(n.id, motif: motif, cle: cle);
        if (mounted) _relire();
      },
    );
  }

  Future<void> _plus(String depuis) async {
    setState(() {
      _chargeSuite = true;
      _echecSuite = false;
    });
    try {
      final PageNotes p = await ref
          .read(portNotesEleveProvider)
          .lister(widget.eleveId, curseur: depuis);
      if (!mounted) return;
      setState(() {
        _suite.addAll(p.notes);
        _curseurSuite = p.curseur;
        _suiteLue = true;
      });
    } on Object {
      if (mounted) setState(() => _echecSuite = true);
    } finally {
      if (mounted) setState(() => _chargeSuite = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.notes;
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    // La lecture serveur exige les deux capacites : sans elles, rien.
    if (!caps.a(CapaciteDirection.elevesVoir) ||
        !caps.a(CapaciteDirection.elevesNoter)) {
      return const SizedBox.shrink();
    }
    final AsyncValue<PageNotes> lecture = ref.watch(
      notesEleveProvider(widget.eleveId),
    );
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final PageNotes? page = lecture.value;
    final List<NoteEleve> notes = <NoteEleve>[...?page?.notes, ..._suite];
    final String? suivant = _suiteLue ? _curseurSuite : page?.curseur;
    final Widget liste;
    if (lecture.hasError) {
      liste = Wrap(
        spacing: AppSpacing.lg,
        children: <Widget>[
          Text(k.erreur, style: muet),
          LienFleche(
            libelle: t.ge.eleves.dossier.indisponible.action,
            fleche: false,
            onPress: _relire,
          ),
        ],
      );
    } else if (page == null) {
      liste = const Skeleton.texte(lignes: 2);
    } else if (notes.isEmpty) {
      liste = Text(k.aucune, style: muet);
    } else {
      liste = CarteLignes(
        lignes: <Widget>[
          for (final NoteEleve n in notes)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // LOT 3B (ligne 14) : une note longue se replie.
                  TexteToutLire(isolerSens(n.texte), style: textes.bodyMedium),
                  Ecart.vXs,
                  Text(
                    <String>[
                      if (n.creeLe case final DateTime d)
                        widget.formatDate(d.toLocal()),
                      if (n.auteur case final String a when a.isNotEmpty)
                        k.par(nom: isolerSens(a)),
                    ].join(' · '),
                    style: muet,
                  ),
                  if (n.retirable) ...<Widget>[
                    Ecart.vSm,
                    LienFleche(
                      key: SectionNotesDossier.cleRetirer(n.id),
                      libelle: k.retirer,
                      fleche: false,
                      alignerEnDebut: true,
                      onPress: () => _retirer(n),
                    ),
                  ],
                ],
              ),
            ),
        ],
      );
    }
    return KeyedSubtree(
      key: SectionNotesDossier.cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Ecart.vXxl,
          SectionHeader(titre: k.titre),
          Ecart.vSm,
          Text(k.intro, style: muet),
          Ecart.vMd,
          liste,
          if (_echecSuite) ...<Widget>[
            Ecart.vSm,
            Text(k.erreurPlus, style: muet),
          ],
          if (suivant != null) ...<Widget>[
            Ecart.vMd,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                libelle: t.ge.eleves.dossier.journal.voirPlus,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                enCours: _chargeSuite,
                onPress: () => _plus(suivant),
              ),
            ),
          ],
          Ecart.vLg,
          ChampEtiquete(
            cleChamp: SectionNotesDossier.cleChamp,
            libelle: k.champ,
            controller: _texte,
            maxLines: 3,
            onChanged: (String _) => setState(() {
              _erreur = null;
              _retour = null;
            }),
          ),
          Ecart.vXs,
          // La consigne est fixe : le serveur ne peut pas verifier l'absence
          // d'information medicale (C3).
          Text(k.consigne, style: muet),
          Ecart.vMd,
          if (_erreur case final String e) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                e,
                style: palette.inkAlert.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vMd,
          ],
          if (_retour case final String r) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                r,
                key: SectionNotesDossier.cleRetour,
                style: textes.bodyMedium,
              ),
            ),
            Ecart.vMd,
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: SectionNotesDossier.cleAjouter,
              libelle: k.ajouter,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              enCours: _envoi,
              onPress: _ajouter,
            ),
          ),
        ],
      ),
    );
  }
}
