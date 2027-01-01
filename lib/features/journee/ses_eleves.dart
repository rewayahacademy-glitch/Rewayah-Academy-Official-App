// « Ses eleves » : ce que la grande carte de l'enseignant dit avant d'entrer
// (la page ou l'on reprend, puis chaque eleve avec la seule chose a savoir) et
// pendant le cours (qui est en salle, qui n'est pas encore arrive).
// Cahier : docs/current/ENSEIGNANT-ACCUEIL-SEANCE-2026-12-23/04-SES-ELEVES.md.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_enseignants_classe.dart' show GenreClasse;
import '../../core/coran/service_coran.dart' show Sourate, souratesProvider;
import '../../core/enseignant/eleves_a_savoir.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/presence/service_presence.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../fiche_groupe/preparation_seance.dart' show PreparationSeance;
import '../foyer/photo_eleve.dart';
import 'avant_de_rentrer.dart' show effectifLisible, textePrevu;

/// Au-dela, la liste se replie.
const int elevesVisibles = 5;

/// Vrai quand la personne est dans la salle, faux quand elle n'y est pas encore
/// entree, `null` quand on ne sait pas ou qu'elle en est sortie : rien ne
/// s'ecrit alors (une presence inconnue n'est jamais une absence).
bool? estEnSalle(PresenceParticipant? p) => switch (p?.etat) {
  EtatPresence.presente ||
  EtatPresence.enRetard ||
  EtatPresence.reconnectee => true,
  EtatPresence.planifiee ||
  EtatPresence.enAttente ||
  EtatPresence.absente when p!.entreLe == null => false,
  _ => null,
};

/// Les eleves que la grande carte nomme : ce que le serveur en dit, sinon les
/// prenoms seuls ; `null` tant que rien ne se lit.
List<EleveASavoir>? elevesDeLaCarte(WidgetRef ref, SeanceEnseignant cours) {
  // Un cours sans seance en base n'a encore rien a lire.
  if (cours.aCreer) return null;
  final AsyncValue<ElevesASavoir?> lecture = ref.watch(
    elevesASavoirProvider(cours.id),
  );
  final ElevesASavoir? lu = lecture.value;
  if (lu != null) return lu.eleves;
  if (lecture.isLoading && !lecture.hasError) return null;
  return ref
      .watch(rosterSeanceProvider(cours.id))
      .value
      ?.map(
        (MembreSeance m) => EleveASavoir(
          id: m.studentId,
          prenom: m.prenom?.trim() ?? m.identifiantImmuable,
        ),
      )
      .toList(growable: false);
}

/// « Yanis, Karim et Bilal ».
String prenomsEnPhrase(List<String> prenoms) {
  final List<String> p = prenoms.map(isolerSens).toList(growable: false);
  return p.length < 2
      ? p.join()
      : t.ficheEleve.couleur.prenomsEt(
          premiers: p
              .sublist(0, p.length - 1)
              .join(t.recrutement.parcours.creneaux.separateurListe),
          dernier: p.last,
        );
}

/// « Votre cours a commence. Yanis et Karim vous attendent. »
/// [elles] : une classe de femmes.
String phraseVousAttendent(List<String> enSalle, {bool elles = false}) =>
    <String>[
      t.enseignant.journee.sesEleves.commence,
      if (enSalle.length > 3)
        elles
            ? t.enseignant.journee.sesEleves.attendentNombreElles(
                n: enSalle.length,
              )
            : t.enseignant.journee.sesEleves.attendentNombre(n: enSalle.length)
      else if (enSalle.isNotEmpty)
        elles
            ? t.enseignant.journee.sesEleves.attendentElles(
                n: enSalle.length,
                prenoms: prenomsEnPhrase(enSalle),
              )
            : t.enseignant.journee.sesEleves.attendent(
                n: enSalle.length,
                prenoms: prenomsEnPhrase(enSalle),
              ),
    ].join(' ');

/// « Pas de cours : élève absent, prévenu. », accorde.
String phrasePasDeCours(int eleves, {bool elles = false}) => eleves > 1
    ? elles
          ? t.absenceEleve.pasDeCoursPlusieursElles
          : t.absenceEleve.pasDeCoursPlusieurs
    : elles
    ? t.absenceEleve.pasDeCoursElle
    : t.absenceEleve.pasDeCours;

/// Vrai quand tous les eleves de [cours] ont prevenu de leur absence.
bool pasDeCoursAnnonce(WidgetRef ref, SeanceEnseignant cours) =>
    !cours.aCreer &&
    (ref.watch(elevesASavoirProvider(cours.id)).value?.pasDeCours ?? false);

/// Les eleves d'une seance, dans la grande carte.
class SesEleves extends ConsumerStatefulWidget {
  /// Cree le bloc.
  const SesEleves({
    required this.cours,
    required this.enCours,
    required this.retard,
    required this.remplacement,
    required this.preparation,
    required this.maintenant,
    super.key,
  });

  /// La seance.
  final SeanceEnseignant cours;

  /// Le cours est commence : la presence remplace les faits.
  final bool enCours;

  /// Commence sans l'enseignant.
  final bool retard;

  /// La seance d'un collegue.
  final bool remplacement;

  /// Ce que la preparation sait deja (la page de reprise).
  final PreparationSeance? preparation;

  /// L'heure de la page.
  final DateTime maintenant;

  @override
  ConsumerState<SesEleves> createState() => _SesElevesState();
}

class _SesElevesState extends ConsumerState<SesEleves> {
  bool _tout = false;

  bool get _elles => widget.cours.groupeGenre == GenreClasse.femmes;

  @override
  Widget build(BuildContext context) {
    final SeanceEnseignant cours = widget.cours;
    // Un cours sans seance en base n'a encore rien a lire.
    final AsyncValue<ElevesASavoir?>? lecture = cours.aCreer
        ? null
        : ref.watch(elevesASavoirProvider(cours.id));
    final ElevesASavoir? lu = lecture?.value;
    // Les faits ne se lisent pas : les prenoms seuls, sans rien supposer.
    final AsyncValue<List<MembreSeance>>? noms =
        lecture == null ||
            lu != null ||
            (lecture.isLoading && !lecture.hasError)
        ? null
        : ref.watch(rosterSeanceProvider(cours.id));
    final List<EleveASavoir>? eleves = elevesDeLaCarte(ref, cours);
    final bool attente =
        eleves == null &&
        lecture != null &&
        (noms == null || (noms.isLoading && !noms.hasError));

    final List<PresenceParticipant>? presences = widget.enCours && !cours.aCreer
        ? ref.watch(presenceSeanceProvider(cours.id)).value
        : null;
    final Map<String, bool?> salle = <String, bool?>{
      for (final PresenceParticipant p
          in presences ?? const <PresenceParticipant>[])
        p.profilId: estEnSalle(p),
    };
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    // Tous ont prevenu : le fait d'abord, et rien a preparer.
    final bool pasDeCours = lu?.pasDeCours ?? false;
    final Widget? reprise = widget.retard || pasDeCours
        ? null
        : _reprise(lu?.reprise);

    return Column(
      key: const ValueKey<String>('journee-ses-eleves'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (pasDeCours) ...<Widget>[
          Text(
            '${phrasePasDeCours(eleves?.length ?? 1, elles: _elles)} '
            '${t.absenceEleve.libre} ${t.absenceEleve.viendra}',
            key: const ValueKey<String>('journee-pas-de-cours'),
            style: palette.inkStrong.applyTo(
              textes.bodyLarge ?? const TextStyle(),
            ),
          ),
          Ecart.vLg,
        ] else if (widget.retard) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              phraseVousAttendent(<String>[
                for (final EleveASavoir e in eleves ?? const <EleveASavoir>[])
                  if (salle[e.id] ?? false) e.prenom,
              ], elles: _elles),
              key: const ValueKey<String>('journee-vous-attendent'),
              style: palette.inkStrong.applyTo(
                textes.bodyLarge ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vLg,
        ],
        if (reprise != null) ...<Widget>[reprise, Ecart.vLg],
        if (attente)
          Semantics(
            label: t.commun.chargement,
            child: Skeleton.liste(
              lignes: cours.nbParticipants.clamp(1, elevesVisibles),
            ),
          )
        else if (eleves == null || eleves.isEmpty)
          Text(
            effectifLisible(cours.nbParticipants),
            key: const ValueKey<String>('journee-effectif'),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          )
        else if ((widget.remplacement || (lu?.remplacement ?? false)) &&
            !widget.enCours &&
            !eleves.any((EleveASavoir e) => e.fait == FaitEleve.absentPrevenu))
          _Pile(eleves: eleves)
        else
          ..._lignes(eleves, salle),
      ],
    );
  }

  List<Widget> _lignes(List<EleveASavoir> tous, Map<String, bool?> salle) {
    // Pendant le cours, ceux qui ne sont pas arrives passent devant et ne se
    // replient jamais : c'est cette carte qui le dit, sans autre alerte.
    final List<EleveASavoir> absents = <EleveASavoir>[
      for (final EleveASavoir e in tous)
        if (salle[e.id] == false) e,
    ];
    final List<EleveASavoir> eleves = <EleveASavoir>[
      ...absents,
      for (final EleveASavoir e in tous)
        if (salle[e.id] != false) e,
    ];
    final int visibles = math.max(elevesVisibles, absents.length);
    final int caches = eleves.length - visibles;
    return <Widget>[
      for (final (int i, EleveASavoir e)
          in (_tout ? eleves : eleves.take(visibles)).indexed) ...<Widget>[
        if (i > 0) ...<Widget>[Ecart.vMd, const FiletCarte(), Ecart.vMd],
        _ligne(e, salle[e.id]),
      ],
      if (caches > 0) ...<Widget>[
        Ecart.vSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ActionPrincipale(
            key: const ValueKey<String>('journee-eleves-suite'),
            libelle: _tout
                ? t.commun.texteLong.reduire
                : _elles
                ? t.enseignant.journee.sesEleves.suiteElles(n: caches)
                : t.enseignant.journee.sesEleves.suite(n: caches),
            niveau: NiveauAction.tertiaire,
            pleineLargeur: false,
            onPress: () => setState(() => _tout = !_tout),
          ),
        ),
      ],
    ];
  }

  Widget _ligne(EleveASavoir e, bool? enSalle) {
    final bool elle = _elles;
    final mots = t.enseignant.journee.sesEleves;
    final bool prevenu = e.fait == FaitEleve.absentPrevenu;
    final String? fait = widget.enCours && !prevenu
        ? null
        : switch (e.fait) {
            FaitEleve.nouveau => elle ? mots.nouvelle : mots.nouveau,
            FaitEleve.absentDerniere => elle ? mots.absente : mots.absent,
            FaitEleve.aRenforcer =>
              elle ? mots.aRenforcerElle : mots.aRenforcer,
            FaitEleve.absentPrevenu =>
              elle ? t.absenceEleve.absente : t.absenceEleve.absent,
            null => null,
          };
    return Wrap(
      key: ValueKey<String>('journee-eleve-${e.id}'),
      // La pastille passe dessous quand elle ne tient pas a cote.
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        AvatarNom.enLigne(
          ajuste: true,
          prenom: e.prenom,
          role: fait,
          avatar: _Visage(eleve: e),
          diametre: AppAvatar.petit,
        ),
        // Il a prevenu : ni « en attente », ni « pas encore arrive ».
        if (enSalle != null && (enSalle || !prevenu))
          StatusPill(
            libelle: enSalle
                ? t.tc.groupe.temps.enSalle
                : elle
                ? mots.pasArrivee
                : t.presence.enAttente,
            ton: enSalle ? TonEtat.succes : TonEtat.avertissement,
          ),
      ],
    );
  }

  /// « On reprend : page 42, Al-Baqara · vu lundi ». La page deja connue de la
  /// carte prime ; le nom de la sourate et le jour ne s'ajoutent que s'ils
  /// parlent de la meme page.
  Widget? _reprise(RepriseClasse? serveur) {
    final PreparationSeance? p = widget.preparation;
    final int? page = p?.pageReprise ?? serveur?.page;
    final RepriseClasse? memePage = serveur?.page == page ? serveur : null;
    final bool autre =
        p != null &&
        <String?>[
          p.positionReprise,
          p.supportPrevu,
          p.objectif,
        ].any((String? v) => v?.trim().isNotEmpty ?? false);
    if (autre) {
      return _Panneau(
        cle: t.enseignant.journee.cePrevu,
        valeur: textePrevu(p)!,
      );
    }
    if (page == null) return null;
    final String? sourate = _sourate(memePage)?.trim();
    final DateTime? le = memePage?.vueLe;
    return _Panneau(
      cle: t.enseignant.journee.sesEleves.onReprend,
      valeur: sourate == null || sourate.isEmpty
          ? t.enseignant.journee.sesEleves.page(page: page)
          : t.enseignant.journee.sesEleves.pageSourate(
              page: page,
              sourate: sourate,
            ),
      fin: le == null ? null : _vu(le),
    );
  }

  /// Le nom de la sourate, ecrit comme partout : le serveur rend celui du
  /// corpus. Tant que la liste des sourates n'est pas lue, le sien.
  String? _sourate(RepriseClasse? reprise) {
    final String? corpus = reprise?.sourate;
    if (corpus == null) return null;
    final Iterable<Sourate> connue =
        ref
            .watch(souratesProvider)
            .value
            ?.where((Sourate s) => s.nomTranslittere == corpus) ??
        const <Sourate>[];
    if (connue.firstOrNull case final Sourate s) return s.nom;
    return LocaleSettings.currentLocale == AppLocale.ar
        ? reprise!.sourateArabe
        : corpus;
  }

  String _vu(DateTime le) {
    final DateTime jour = DateUtils.dateOnly(chezMoi(le));
    final DateTime ici = chezMoi(widget.maintenant);
    final int jours = DateTime.utc(
      ici.year,
      ici.month,
      ici.day,
    ).difference(DateTime.utc(jour.year, jour.month, jour.day)).inDays;
    if (jours <= 0) return t.enseignant.journee.sesEleves.vuAujourdhui;
    if (jours < 7) {
      return t.enseignant.journee.sesEleves.vuJour(
        jour: t.disponibilites.joursLongs[jour.weekday - 1],
      );
    }
    return t.enseignant.journee.sesEleves.vuDate(
      jour: jour.day,
      mois: t.commun.dates.mois[jour.month - 1],
    );
  }
}

/// Sa photo, sinon son initiale sur sa couleur, la meme que dans la salle.
class _Visage extends StatelessWidget {
  const _Visage({required this.eleve});

  final EleveASavoir eleve;

  @override
  Widget build(BuildContext context) => PhotoEleve(
    prenom: eleve.prenom,
    cleAvatar: null,
    personneId: eleve.id,
    teinte: AppPalette.of(context).teintePersonne(eleve.id),
    diametre: AppAvatar.petit,
  );
}

/// Le remplacant : les visages et les prenoms, rien d'autre.
class _Pile extends StatelessWidget {
  const _Pile({required this.eleves});

  final List<EleveASavoir> eleves;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Column(
      key: const ValueKey<String>('journee-eleves-pile'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            for (final EleveASavoir e in eleves.take(elevesVisibles))
              ExcludeSemantics(child: _Visage(eleve: e)),
          ],
        ),
        Ecart.vSm,
        Text(
          prenomsEnPhrase(<String>[
            for (final EleveASavoir e in eleves) e.prenom,
          ]),
          style: palette.inkMuted.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
      ],
    );
  }
}

/// Le cadre enfonce : une cle, sa valeur, et le jour au bord de fin.
class _Panneau extends StatelessWidget {
  const _Panneau({required this.cle, required this.valeur, this.fin});

  final String cle;
  final String valeur;
  final String? fin;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return DecoratedBox(
      key: const ValueKey<String>('journee-reprise'),
      decoration: BoxDecoration(
        // Sombre : la surface enfoncee se confond avec la carte, le fond de la
        // page la distingue.
        color: Theme.of(context).brightness == Brightness.dark
            ? palette.surfaceCanvas.background
            : palette.surfaceSunken.background,
        borderRadius: AppRadius.arrondiSm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(cle, style: discret),
                Ecart.vXs,
                Text(
                  valeur,
                  style: palette.inkStrong.applyTo(
                    textes.titleMedium ?? const TextStyle(),
                  ),
                ),
              ],
            ),
            if (fin case final String f) Text(f, style: discret),
          ],
        ),
      ),
    );
  }
}
