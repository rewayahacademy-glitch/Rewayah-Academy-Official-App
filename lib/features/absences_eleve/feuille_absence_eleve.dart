/// La feuille d'une absence annoncee d'un eleve : noter, modifier, annuler.
///
/// Ouverte depuis le dossier de l'eleve, la ligne de l'eleve dans sa classe et
/// la ligne d'une seance du planning (avec plusieurs eleves, on choisit
/// d'abord lequel). Elle ne se ferme que sur la reponse du serveur ; un refus
/// se dit sur place et la saisie reste. L'echo passe par l'avis en haut.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/calendrier/libelles_calendrier.dart' show jourEnMots;
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/absences_eleve.dart';
import '../../core/gestion_eleves/reponse_geste.dart' show ReponseGeste;
import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/mon_horloge.dart' show chezMoi;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_personnes/dossier/feuille_confirmation.dart';

/// « Du 1 janvier 2027 au 3 janvier 2027 », ou « Le 1 janvier 2027 ».
String periodeAbsenceEleve(AbsenceEleve a) => a.du == a.au
    ? t.absenceEleve.unJour(jour: jourEnMots(a.du))
    : t.absenceEleve.periode(du: jourEnMots(a.du), au: jourEnMots(a.au));

/// Ouvre la feuille pour [cible]. [absence] : celle a modifier, quand on la
/// connait ; sinon celle du jour, s'il y en a une, sinon une nouvelle.
Future<void> ouvrirFeuilleAbsenceEleve(
  BuildContext context, {
  required CibleAbsences cible,
  AbsenceEleve? absence,
}) => AppBottomSheet.ouvrir<void>(
  context,
  titre: absence == null
      ? t.absenceEleve.feuille.titre
      : t.absenceEleve.feuille.titreModifier,
  constructeur: (BuildContext _) =>
      FeuilleAbsenceEleve(cible: cible, absence: absence),
);

/// Confirme la correction d'une seance notee a tort « enseignant absent ».
Future<void> ouvrirCorrectionSeance(
  BuildContext context,
  WidgetRef ref, {
  required String seanceId,
}) async {
  final bool? fait = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.absenceEleve.corriger.titre,
    libelleFermer: t.commun.fermer,
    constructeur: (BuildContext _) => FeuilleCorrectionSeance(
      seanceId: seanceId,
      onNoter: () {
        Navigator.of(context).pop();
        unawaited(
          ouvrirFeuilleAbsenceEleve(
            context,
            cible: (eleveId: null, seanceId: seanceId),
          ),
        );
      },
    ),
  );
  if ((fait ?? false) && context.mounted) {
    ref
        .read(avisEphemereProvider.notifier)
        .reussite(t.absenceEleve.corriger.fait);
  }
}

/// Qui avait prevenu, ce qui change, et ce que la famille a deja recu ; puis le
/// motif et le geste. Plusieurs eleves dont un sans absence notee : rien ne se
/// corrige, la feuille nomme qui manque et ouvre la saisie.
class FeuilleCorrectionSeance extends ConsumerWidget {
  /// Cree la feuille.
  const FeuilleCorrectionSeance({
    required this.seanceId,
    required this.onNoter,
    super.key,
  });

  /// La seance.
  final String seanceId;

  /// Ouvre la saisie de l'absence qui manque.
  final VoidCallback onNoter;

  /// Le bouton qui ouvre la saisie (tests).
  static const Key cleNoter = ValueKey<String>('correction-noter');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = t.absenceEleve.corriger;
    final TextTheme textes = Theme.of(context).textTheme;
    final CibleAbsences cible = (eleveId: null, seanceId: seanceId);
    final AsyncValue<AbsencesLues> lecture = ref.watch(
      absencesEleveProvider(cible),
    );
    final AbsencesLues? lu = lecture.value;
    if (lu == null) return _EnLecture(lecture: lecture, cible: cible);
    if (lu.eleves.isEmpty) {
      return Text(t.absenceEleve.feuille.aucunEleve, style: textes.bodyMedium);
    }
    String noms(List<EleveEtAbsences> l) =>
        l.map((EleveEtAbsences e) => isolerSens(e.nom)).join(', ');
    final bool plusieurs = lu.eleves.length > 1;
    if (plusieurs && lu.sansAbsence.isNotEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            c.manque(prenoms: noms(lu.sansAbsence)),
            style: textes.bodyMedium,
          ),
          Ecart.vLg,
          ActionPrincipale(
            key: cleNoter,
            libelle: t.absenceEleve.section.noter,
            onPress: onNoter,
          ),
        ],
      );
    }
    return FeuilleConfirmation(
      phrase: plusieurs
          ? c.phrasePlusieurs(prenoms: noms(lu.eleves))
          : c.phraseNom(prenom: noms(lu.eleves)),
      details: <Widget>[
        if (lu.reportAnnonce) Text(c.reportAnnonce, style: textes.bodyMedium),
      ],
      libelleAction: c.bouton,
      fait: c.fait,
      motifInitial: c.motif,
      onConfirmer: (String motif, String cle) => ref
          .read(portAbsencesEleveProvider)
          .corrigerSeance(seanceId, motif: motif, cle: cle),
    );
  }
}

/// La lecture en cours, ou en echec avec « Réessayer ».
class _EnLecture extends ConsumerWidget {
  const _EnLecture({required this.lecture, required this.cible});

  final AsyncValue<AbsencesLues> lecture;
  final CibleAbsences cible;

  @override
  Widget build(BuildContext context, WidgetRef ref) => lecture.hasError
      ? Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              t.absenceEleve.feuille.lecture,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            Ecart.vMd,
            LienFleche(
              libelle: t.commun.reessayer,
              fleche: false,
              onPress: () => ref.invalidate(absencesEleveProvider(cible)),
            ),
          ],
        )
      : const Skeleton.texte(lignes: 4);
}

/// Le contenu de la feuille.
class FeuilleAbsenceEleve extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleAbsenceEleve({required this.cible, this.absence, super.key});

  /// L'eleve, ou la seance.
  final CibleAbsences cible;

  /// L'absence a modifier.
  final AbsenceEleve? absence;

  /// Le champ du motif.
  static const Key cleMotif = ValueKey<String>('absence-eleve-motif');

  /// Le bouton « Noter l'absence » ou « Enregistrer ».
  static const Key cleEnregistrer = ValueKey<String>(
    'absence-eleve-enregistrer',
  );

  /// Le bouton « Annuler cette absence ».
  static const Key cleAnnuler = ValueKey<String>('absence-eleve-annuler');

  /// Le refus.
  static const Key cleErreur = ValueKey<String>('absence-eleve-erreur');

  @override
  ConsumerState<FeuilleAbsenceEleve> createState() => _EtatFeuille();
}

class _EtatFeuille extends ConsumerState<FeuilleAbsenceEleve> {
  final TextEditingController _motif = TextEditingController();

  /// Une cle par intention : la meme si l'envoi a echoue et se refait.
  final String _cle = const Uuid().v4();
  final String _cleAnnulation = const Uuid().v4();

  EleveEtAbsences? _eleve;
  AbsenceEleve? _absence;
  DateTime? _du;
  DateTime? _au;
  bool _pret = false;
  bool _envoi = false;
  bool _annule = false;
  String? _erreur;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  void _choisir(EleveEtAbsences e) {
    final AbsenceEleve? a = widget.absence ?? e.duJour;
    final DateTime m = ref.read(horlogeFormulairesProvider)();
    final DateTime jour = e.jour ?? DateTime(m.year, m.month, m.day);
    _eleve = e;
    _absence = a;
    _du = a?.du ?? jour;
    _au = a?.au ?? jour;
    _motif.text = a?.motif ?? '';
    _pret = true;
  }

  Future<void> _faire(
    Future<ReponseGeste> Function(PortAbsencesEleve port) geste, {
    required String fait,
    bool annule = false,
  }) async {
    setState(() {
      _envoi = true;
      _annule = annule;
      _erreur = null;
    });
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    String? erreur;
    String dit = fait;
    try {
      final ReponseGeste r = await geste(ref.read(portAbsencesEleveProvider));
      // Un cours deja passe « Pas de cours » le reste : la direction le lit.
      if (coursRestesSansCours(r).firstOrNull case final DateTime d) {
        dit = t.absenceEleve.feuille.resteSansCours(
          fait: fait,
          date: jourEnMots(chezMoi(d)),
        );
      }
    } on Object catch (e) {
      erreur = messageDeRefus(e);
    }
    if (!mounted) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final String? refus = erreur;
    if (refus == null) {
      avis.reussite(dit);
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _envoi = false;
      _erreur = refus;
    });
  }

  Future<void> _enregistrer() {
    final f = t.absenceEleve.feuille;
    final AbsenceEleve? a = _absence;
    return _faire(
      (PortAbsencesEleve port) => a == null
          ? port.noter(
              _eleve!.id,
              du: _du!,
              au: _au!,
              motif: _motif.text,
              cle: _cle,
            )
          : port.modifier(
              a.id,
              du: _du!,
              au: _au!,
              motif: _motif.text,
              cle: _cle,
            ),
      fait: a == null ? f.notee : f.modifiee,
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = t.absenceEleve.feuille;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<AbsencesLues> lecture = ref.watch(
      absencesEleveProvider(widget.cible),
    );
    final AbsencesLues? lu = lecture.value;
    if (lu == null) {
      return _EnLecture(lecture: lecture, cible: widget.cible);
    }
    if (lu.eleves.isEmpty) return Text(f.aucunEleve, style: textes.bodyMedium);
    if (!_pret && lu.eleves.length == 1) _choisir(lu.eleves.first);
    return _pret ? _saisie(context, lu) : _choix(context, lu.eleves);
  }

  /// Une seance a plusieurs eleves : qui a prevenu ?
  Widget _choix(BuildContext context, List<EleveEtAbsences> eleves) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(
        t.absenceEleve.feuille.phraseSeance,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      Ecart.vMd,
      CarteLignes(
        lignes: <Widget>[
          for (final EleveEtAbsences e in eleves)
            SettingRow(
              key: ValueKey<String>('absence-eleve-choix-${e.id}'),
              title: isolerSens(e.nom),
              description: e.absent ? t.absenceEleve.absent : null,
              onPress: () => setState(() => _choisir(e)),
            ),
        ],
      ),
    ],
  );

  Widget _saisie(BuildContext context, AbsencesLues lu) {
    final f = t.absenceEleve.feuille;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final DateTime m = ref.read(horlogeFormulairesProvider)();
    final DateTime aujourdhui = DateTime(m.year, m.month, m.day);
    final DateTime ancien = aujourdhui.subtract(
      Duration(days: lu.dureeMaxJours),
    );
    final DateTime premier = _du!.isBefore(ancien) ? _du! : ancien;
    final DateTime loin = aujourdhui.add(
      Duration(days: lu.anticipationMaxJours),
    );
    final bool modifie = _absence != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          f.phrase(prenom: isolerSens(_eleve!.nom)),
          style: textes.bodyMedium,
        ),
        Ecart.vLg,
        ChampDate(
          libelle: f.du,
          valeur: _du,
          aujourdhui: aujourdhui,
          premier: premier,
          dernier: loin,
          aide: f.aide,
          onChoix: (DateTime j) => setState(() {
            _du = j;
            if (_au!.isBefore(j)) _au = j;
            _erreur = null;
          }),
        ),
        Ecart.vMd,
        ChampDate(
          libelle: f.au,
          valeur: _au,
          aujourdhui: aujourdhui,
          premier: _du,
          dernier: _du!.add(Duration(days: lu.dureeMaxJours - 1)),
          aide: f.argent,
          onChoix: (DateTime j) => setState(() {
            _au = j;
            _erreur = null;
          }),
        ),
        Ecart.vMd,
        ChampEtiquete(
          cleChamp: FeuilleAbsenceEleve.cleMotif,
          libelle: f.motif,
          controller: _motif,
          lectureSeule: _envoi,
          textCapitalization: TextCapitalization.sentences,
        ),
        Ecart.vXs,
        Text(f.aideMotif, style: muet),
        if (_erreur case final String e) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleAbsenceEleve.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        Ecart.vLg,
        ActionPrincipale(
          key: FeuilleAbsenceEleve.cleEnregistrer,
          libelle: modifie ? f.modifier : f.enregistrer,
          enCours: _envoi && !_annule,
          onPress: _envoi ? null : _enregistrer,
        ),
        if (modifie) ...<Widget>[
          Ecart.vSm,
          ActionPrincipale(
            key: FeuilleAbsenceEleve.cleAnnuler,
            libelle: f.annuler,
            niveau: NiveauAction.secondaire,
            enCours: _envoi && _annule,
            onPress: _envoi
                ? null
                : () => _faire(
                    (PortAbsencesEleve port) =>
                        port.annuler(_absence!.id, cle: _cleAnnulation),
                    fait: f.annulee,
                    annule: true,
                  ),
          ),
        ],
      ],
    );
  }
}
