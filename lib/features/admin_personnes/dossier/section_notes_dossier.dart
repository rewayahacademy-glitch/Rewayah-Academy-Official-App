// V1-E-ELEVES-FAMILLES-B : les notes internes du dossier de l'eleve
// (DECISIONS C3 : direction seulement, jamais d'information medicale, effacees
// avec le compte). Visible seulement avec `eleves.voir` et `eleves.noter` :
// la fonction serveur de lecture exige les deux. Le serveur ne peut pas
// verifier l'absence d'information medicale : la consigne est fixe, sous le
// champ. Liste paginee (curseur du serveur), ajouter, retirer avec motif
// (seul l'auteur le peut : `non_auteur` est traduit).
//
// LOT 5A (14/12/2026, ligne 19 de l'inventaire) : « Noter le contact » note
// un contact fait hors de l'application (appel, WhatsApp, courriel, rencontre,
// autre) et son jour ; la note le porte (« Appel, le ... »), avec son auteur
// et son heure d'ecriture, comme toute note. Les retours passent par l'avis
// en haut (un seul canal de message) ; une saisie incomplete se dit sous le
// champ.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/fraicheur/avis_ephemere.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/notes_eleve.dart';
import '../../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/champ_date.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/controle_segmente.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/texte_tout_lire.dart';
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

  /// Le choix « Une note » ou « Un contact hors de l'application ».
  static const Key cleGenre = ValueKey<String>('dossier-note-genre');

  /// Un canal de contact (`appel`, `whatsapp`...).
  static Key cleCanal(String canal) =>
      ValueKey<String>('dossier-note-canal-$canal');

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

  /// Vrai : la saisie note un contact hors de l'application.
  bool _contact = false;
  String? _canal;
  DateTime? _jour;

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
    final k = t.ge.eleves.dossier.notes;
    final String texte = _texte.text.trim();
    if (texte.isEmpty || texte.length > 2000) {
      setState(() => _erreur = k.manque);
      return;
    }
    final String? canal = _canal;
    if (_contact && canal == null) {
      setState(() => _erreur = k.canalManque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    try {
      final PortNotesEleve port = ref.read(portNotesEleveProvider);
      if (_contact && canal != null) {
        await port.noterContact(
          widget.eleveId,
          canal: canal,
          texte: texte,
          le: _instantDuContact(),
          cle: _cle,
        );
      } else {
        await port.ajouter(widget.eleveId, texte, cle: _cle);
      }
      if (!mounted) return;
      _texte.clear();
      _cle = const Uuid().v4();
      avis.reussite(_contact ? k.contactNote : k.ajoutee);
      setState(() {
        _canal = null;
        _jour = null;
      });
      _relire();
    } on Object catch (e) {
      avis.echec(messageDeRefus(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  /// Aujourd'hui : maintenant. Un autre jour : midi de ce jour, pour que le
  /// fuseau ne le fasse pas changer de jour.
  DateTime _instantDuContact() {
    final DateTime maintenant = ref.read(horlogeFormulairesProvider)();
    final DateTime? j = _jour;
    if (j == null ||
        (j.year == maintenant.year &&
            j.month == maintenant.month &&
            j.day == maintenant.day)) {
      return maintenant;
    }
    return DateTime(j.year, j.month, j.day, 12);
  }

  Future<void> _retirer(NoteEleve n) async {
    final k = t.ge.eleves.dossier.notes;
    final bool? fait = await FeuilleConfirmation.ouvrir(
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
    if ((fait ?? false) && mounted) {
      ref.read(avisEphemereProvider.notifier).reussite(k.retiree);
    }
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
                  if (n.contactCanal case final String canal) ...<Widget>[
                    Text(
                      _ligneContact(canal, n.contactLe),
                      style: textes.labelLarge,
                    ),
                    Ecart.vXs,
                  ],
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
          ControleSegmente<bool>(
            key: SectionNotesDossier.cleGenre,
            segments: <Segment<bool>>[
              Segment<bool>(valeur: false, libelle: k.note),
              Segment<bool>(valeur: true, libelle: k.contact),
            ],
            valeur: _contact,
            onChange: (bool v) => setState(() {
              _contact = v;
              _erreur = null;
            }),
          ),
          if (_contact) ...<Widget>[
            Ecart.vMd,
            Text(k.canal, style: textes.bodySmall),
            Ecart.vSm,
            // Choix de formulaire, pas un filtre : la valeur du geste.
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                for (final String c in canauxContact)
                  FilterPill(
                    key: SectionNotesDossier.cleCanal(c),
                    libelle: _nomCanal(c),
                    retenue: _canal == c,
                    onPress: () => setState(() {
                      _canal = c;
                      _erreur = null;
                    }),
                  ),
              ],
            ),
            Ecart.vMd,
            ChampDate(
              libelle: k.jour,
              valeur: _jour ?? _aujourdhui(),
              aujourdhui: _aujourdhui(),
              premier: _aujourdhui().subtract(const Duration(days: 365)),
              dernier: _aujourdhui(),
              aide: k.quand(
                date: dateDansLaPhrase(
                  widget.formatDate(_jour ?? _aujourdhui()),
                ),
              ),
              onChoix: (DateTime j) => setState(() => _jour = j),
            ),
          ],
          Ecart.vMd,
          ChampEtiquete(
            cleChamp: SectionNotesDossier.cleChamp,
            libelle: k.champ,
            controller: _texte,
            maxLines: 3,
            onChanged: (String _) => setState(() => _erreur = null),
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
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: SectionNotesDossier.cleAjouter,
              libelle: _contact ? k.ajouterContact : k.ajouter,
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

  DateTime _aujourdhui() {
    final DateTime m = ref.read(horlogeFormulairesProvider)();
    return DateTime(m.year, m.month, m.day);
  }

  /// « Appel, le lundi 14 decembre 2026 ».
  String _ligneContact(String canal, DateTime? le) {
    final k = t.ge.eleves.dossier.notes;
    if (le == null) return _nomCanal(canal);
    return k.contactLigne(
      canal: _nomCanal(canal),
      le: dateDansLaPhrase(widget.formatDate(le.toLocal())),
    );
  }

  String _nomCanal(String canal) {
    final c = t.ge.eleves.dossier.notes.canaux;
    return switch (canal) {
      'appel' => c.appel,
      'whatsapp' => c.whatsapp,
      'courriel' => c.courriel,
      'rencontre' => c.rencontre,
      _ => c.autre,
    };
  }
}
