// « Mon contrat » : lire, signer, retrouver, imprimer. Le serveur remplit le
// texte et garde la signature. La page montre d'abord les points importants,
// puis ouvre chaque texte en entier ; l'ouvrir ne signe rien.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/signaler_manque.dart';
import '../../core/contrats/contrats.dart';
import '../../core/documents/carte_membre.dart'
    show LangueCarte, languesContrat;
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/pays_iso.dart' show nomDuPays;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_compte.dart' show ColonneSousPage;
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../../core/widgets/zone_saisie.dart';
import '../carte_membre/textes_carte.dart' show dateCarte;
import '../consentements/texte_observation.dart' show CaseAccordTexte;
import 'contrat_signe.dart';
import 'identite_papiers.dart';
import 'ligne_contrat.dart' show contratFermeEnMagasin;
import 'texte_contrat.dart';

/// Les cles de la page, pour les tests.
abstract final class ClesContrat {
  /// Le choix de la langue.
  static const Key langue = ValueKey<String>('contrat-langue');

  /// Une ligne du texte entier.
  static Key piece(PieceContrat p) =>
      ValueKey<String>('contrat-piece-${p.name}');

  /// « J'ai lu… ».
  static const Key lu = ValueKey<String>('contrat-lu');

  /// L'accord sur la religion.
  static const Key religion = ValueKey<String>('contrat-religion');

  /// Une reponse a « sans attendre ? ».
  static Key debut({required bool sansAttendre}) =>
      ValueKey<String>('contrat-debut-$sansAttendre');

  /// Le nom ecrit pour signer.
  static const Key nom = ValueKey<String>('contrat-nom');

  /// « Signer le contrat ».
  static const Key signer = ValueKey<String>('contrat-signer');

  /// Le lien qui ouvre le nom en lettres latines.
  static const Key donnerNom = ValueKey<String>('contrat-donner-nom');
}

/// La page « Mon contrat ».
class ContratPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const ContratPage({required this.onRetour, super.key});

  /// Le retour.
  final VoidCallback onRetour;

  @override
  ConsumerState<ContratPage> createState() => _EtatContratPage();
}

class _EtatContratPage extends ConsumerState<ContratPage> {
  LangueCarte _langue = langueDeLecture();

  /// Ce qui est deja lu reste a l'ecran pendant que l'autre langue arrive.
  EtatContrat? _lu;

  /// Le contrat signe a l'instant : il se montre sans attendre une relecture.
  ContratSigne? _signe;

  void _signer(ContratSigne s) {
    setState(() => _signe = s);
    ref
      ..invalidate(contratProvider)
      ..invalidate(contratsPersonneProvider);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<EtatContrat> lecture = ref.watch(contratProvider(_langue));
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    void relire() => ref.invalidate(contratProvider(_langue));
    if (lecture.hasValue && !lecture.hasError) _lu = lecture.requireValue;
    final EtatContrat? montre = switch (_signe) {
      final ContratSigne s => EtatContrat(sorte: s.sorte, signature: s),
      null => lecture.hasError ? null : _lu,
    };
    final ContratALire? aLire = contratFermeEnMagasin(montre?.sorte)
        ? null
        : montre?.aLire;

    return PageShell(
      titre: t.contrats.titre,
      sousTitre: aLire == null ? null : echeanceContrat(aLire),
      onRetour: widget.onRetour,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (montre == null &&
              sansDonneesHorsLigne(lecture, horsLigne: horsLigne))
            EtatSansDonnees(quoi: t.contrats.erreur, onAction: relire)
          else
            BlocAsynchrone<EtatContrat>(
              valeur: montre == null ? lecture : AsyncData<EtatContrat>(montre),
              squelette: const Skeleton.liste(lignes: 6),
              titreEchec: t.contrats.erreur,
              onReessayer: relire,
              construire: _contenu,
            ),
          ColonneSousPage(
            child: AccordsSignesAvant(seuls: montre != null && montre.estVide),
          ),
        ],
      ),
    );
  }

  Widget _contenu(EtatContrat e) {
    if (contratFermeEnMagasin(e.sorte)) {
      return EtatSysteme(
        nature: NatureEtat.aucunResultat,
        titre: t.magasin.contrat.titre,
        phrase: t.magasin.contrat.phrase,
      );
    }
    if (e.aLire case final ContratALire c) {
      return _ContratASigner(
        contrat: c,
        sorte: e.sorte ?? SorteContratComplet.enseignant,
        langue: _langue,
        onLangue: (LangueCarte l) => setState(() => _langue = l),
        onSigne: _signer,
      );
    }
    if (e.signature case final ContratSigne s) {
      return VueContratSigne(contrat: s, vientDeSigner: _signe != null);
    }
    return Text(t.contrats.rien, style: Theme.of(context).textTheme.bodyLarge);
  }
}

/// Ce qui manque encore pour signer.
enum _Manque { lu, religion, debut, nom }

class _ContratASigner extends ConsumerStatefulWidget {
  const _ContratASigner({
    required this.contrat,
    required this.sorte,
    required this.langue,
    required this.onLangue,
    required this.onSigne,
  });

  final ContratALire contrat;
  final SorteContratComplet sorte;
  final LangueCarte langue;
  final ValueChanged<LangueCarte> onLangue;
  final ValueChanged<ContratSigne> onSigne;

  @override
  ConsumerState<_ContratASigner> createState() => _EtatContratASigner();
}

class _EtatContratASigner extends ConsumerState<_ContratASigner> {
  final TextEditingController _nom = TextEditingController();
  final FocusNode _focusLu = FocusNode(debugLabel: 'contrat-lu');
  final FocusNode _focusReligion = FocusNode(debugLabel: 'contrat-religion');
  final FocusNode _focusNom = FocusNode(debugLabel: 'contrat-nom');

  /// Les textes ouverts, par empreinte de contrat : on ne declare pas lu ce
  /// qui n'a pas ete ouvert, annexes comprises. Une autre empreinte (une autre
  /// langue, un nombre change) redemande tout.
  final Set<(String, PieceContrat)> _ouverts = <(String, PieceContrat)>{};
  bool _lu = false;
  bool _religion = false;
  bool? _debut;
  bool _envoi = false;
  (_Manque, String)? _manque;

  bool get _famille => widget.sorte == SorteContratComplet.famille;

  @override
  void didUpdateWidget(_ContratASigner ancien) {
    super.didUpdateWidget(ancien);
    // Un autre texte (une autre langue, un nombre change) : « j'ai lu » ne
    // vaut plus.
    if (ancien.contrat.empreinte != widget.contrat.empreinte) _lu = false;
  }

  @override
  void dispose() {
    _nom.dispose();
    _focusLu.dispose();
    _focusReligion.dispose();
    _focusNom.dispose();
    super.dispose();
  }

  String? _phrase(_Manque m) => _manque?.$1 == m ? _manque?.$2 : null;

  bool _estOuverte(PieceLue p) =>
      _ouverts.contains((widget.contrat.empreinte, p.piece));

  /// Le premier texte pas encore ouvert, dans l'ordre de la page.
  PieceLue? get _aOuvrir =>
      widget.contrat.pieces.where((PieceLue p) => !_estOuverte(p)).firstOrNull;

  /// Ce qui manque pour cocher « j'ai lu » : le texte a ouvrir, par son nom.
  String get _phraseLu => switch (_aOuvrir) {
    final PieceLue p => t.contrats.manque.ouvrir(piece: nomPiece(p.piece)),
    null => t.contrats.manque.cocher,
  };

  Future<void> _ouvrir(PieceLue p) async {
    setState(() => _ouverts.add((widget.contrat.empreinte, p.piece)));
    await ouvrirTexteContrat(
      context,
      titre: nomPiece(p.piece),
      version: p.version,
      texte: (BuildContext _) =>
          TexteContrat(texte: p.texte, langue: widget.contrat.langue),
      actions: p.piece == PieceContrat.contrat
          ? (BuildContext _) => CopierContrat(pieces: widget.contrat.pieces)
          : null,
    );
  }

  (_Manque, String, FocusNode?)? _cherche() {
    final m = t.contrats.manque;
    if (!_lu) {
      return (_Manque.lu, _phraseLu, _focusLu);
    }
    if (!_religion) return (_Manque.religion, m.cocher, _focusReligion);
    if (widget.contrat.demandeDebut && _debut == null) {
      return (_Manque.debut, m.debut, null);
    }
    final String attendu = widget.contrat.nom ?? '';
    if (_nom.text.trim().isEmpty) return (_Manque.nom, m.nom, _focusNom);
    if (!memeNom(_nom.text, attendu)) {
      return (_Manque.nom, m.nomDifferent(nom: isolerSens(attendu)), _focusNom);
    }
    return null;
  }

  Future<void> _signer() async {
    if (_envoi) return;
    if (_cherche() case (
      final _Manque m,
      final String phrase,
      final FocusNode? champ,
    )) {
      setState(() => _manque = (m, phrase));
      signalerManque(context, phrase, champ: champ);
      return;
    }
    final PortContrats? port = ref.read(portContratsProvider);
    if (port == null) return;
    setState(() {
      _envoi = true;
      _manque = null;
    });
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    final e = t.contrats.echec;
    try {
      final ContratSigne s = await port.signer(
        contrat: widget.contrat,
        nom: _nom.text.trim(),
        religion: _religion,
        debutImmediat: widget.contrat.demandeDebut ? _debut : null,
      );
      avis.reussite(t.contrats.fait);
      if (mounted) widget.onSigne(s);
    } on ContratRefuse catch (r) {
      switch (r.raison) {
        case RefusContrat.texteChange:
          avis.echec(e.texteChange);
          if (mounted) {
            _ouverts.clear();
            setState(() => _lu = false);
            ref.invalidate(contratProvider);
          }
        case RefusContrat.nom:
          if (mounted) {
            final String phrase = t.contrats.manque.nomDifferent(
              nom: isolerSens(widget.contrat.nom ?? ''),
            );
            setState(() => _manque = (_Manque.nom, phrase));
            signalerManque(context, phrase, champ: _focusNom);
          }
        case RefusContrat.acces:
          avis.echec(e.acces);
        case RefusContrat.accord || RefusContrat.panne:
          avis.echec(e.panne);
      }
    } on Object {
      avis.echec(e.panne);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> lecture = _lecture(context);
    final List<Widget> signature = _signature(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) =>
          c.maxWidth < largeurColonnesContrat
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[...lecture, Ecart.vSection, ...signature],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: lecture,
                  ),
                ),
                Ecart.hXxl,
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: signature,
                  ),
                ),
              ],
            ),
    );
  }

  List<Widget> _lecture(BuildContext context) {
    final ContratALire c = widget.contrat;
    final bool attend = c.langue != widget.langue;
    return <Widget>[
      ChoixLangueContrat(
        key: ClesContrat.langue,
        langues: languesContrat,
        valeur: widget.langue,
        onChange: _envoi ? (LangueCarte _) {} : widget.onLangue,
      ),
      Ecart.vXl,
      SectionHeader(titre: t.contrats.points),
      Ecart.vMd,
      AppCard(
        child: attend
            ? const Skeleton.texte(lignes: 8)
            : PointsContrat(points: c.points, langue: c.langue),
      ),
      Ecart.vXl,
      SectionHeader(titre: t.contrats.texte),
      Ecart.vMd,
      if (attend)
        const Skeleton.liste()
      else
        GroupeReglages(
          lignes: <LigneRubrique>[
            for (final PieceLue p in c.pieces)
              LigneRubrique(
                cle: ClesContrat.piece(p.piece),
                icone: AppIcons.document,
                libelle: nomPiece(p.piece),
                legende: _estOuverte(p)
                    ? t.contrats.versionOuverte(version: p.version)
                    : t.contrats.version(version: p.version),
                onPress: () => unawaited(_ouvrir(p)),
              ),
          ],
        ),
      Ecart.vLg,
      CopierContrat(pieces: attend ? null : c.pieces),
    ];
  }

  List<Widget> _signature(BuildContext context) {
    final ContratALire c = widget.contrat;
    final s = t.contrats.signature;
    final n = t.contrats.nom;
    final String? nom = c.nom;
    void donnerNom() => _famille
        ? unawaited(GoRouter.of(context).push(Routes.compteInformations))
        : unawaited(ouvrirIdentitePapiers(context));
    return <Widget>[
      SectionHeader(titre: t.contrats.parties.titre),
      Ecart.vMd,
      _Parties(
        contrat: c,
        famille: _famille,
        corriger: nom == null || _famille ? null : donnerNom,
      ),
      Ecart.vXl,
      SectionHeader(titre: s.titre),
      Ecart.vMd,
      // Sans nom, aucune signature ne peut aboutir : la page dit quoi donner,
      // et ne montre pas un formulaire sans issue.
      if (nom == null)
        BandeauAttention(
          ton: TonEtat.accent,
          titre: n.titre,
          message: _famille ? n.manqueFamille : n.manque,
          action: LienFleche(
            key: ClesContrat.donnerNom,
            libelle: n.donner,
            alignerEnDebut: true,
            onPress: donnerNom,
          ),
        )
      else ...<Widget>[
        CaseAccordTexte(
          key: ClesContrat.lu,
          libelle: _famille ? s.luFamille : s.lu,
          cochee: _lu,
          focusNode: _focusLu,
          erreur: _phrase(_Manque.lu),
          onChanged: _envoi
              ? null
              : (bool v) => setState(() {
                  final bool ouvert = _aOuvrir == null;
                  _lu = v && ouvert;
                  _manque = v && !ouvert ? (_Manque.lu, _phraseLu) : null;
                }),
        ),
        Ecart.vLg,
        CaseAccordTexte(
          key: ClesContrat.religion,
          libelle: _famille ? s.religionFamille : s.religion,
          cochee: _religion,
          focusNode: _focusReligion,
          erreur: _phrase(_Manque.religion),
          onChanged: _envoi
              ? null
              : (bool v) => setState(() {
                  _religion = v;
                  _manque = null;
                }),
        ),
        if (c.demandeDebut) ...<Widget>[Ecart.vXl, _questionDebut(context)],
        Ecart.vXl,
        ZoneSaisie(
          controleur: _nom,
          cleChamp: ClesContrat.nom,
          noeud: _focusNom,
          libelle: s.champ,
          explication: s.champExplication(nom: isolerSens(nom)),
          erreur: _phrase(_Manque.nom),
          maxLignes: 1,
          majuscules: TextCapitalization.words,
          actionClavier: TextInputAction.done,
          lectureSeule: _envoi,
          onChanged: (String _) {
            if (_manque != null) setState(() => _manque = null);
          },
          onSubmitted: (String _) => unawaited(_signer()),
        ),
        Ecart.vXl,
        ActionPrincipale(
          key: ClesContrat.signer,
          libelle: s.signer,
          enCours: _envoi || c.langue != widget.langue,
          onPress: () => unawaited(_signer()),
        ),
      ],
    ];
  }

  Widget _questionDebut(BuildContext context) {
    final s = t.contrats.signature;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String? manque = _phrase(_Manque.debut);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          s.debut(jours: widget.contrat.joursDebut ?? 0),
          style: textes.titleSmall,
        ),
        Ecart.vXs,
        Text(
          s.debutDetail,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        ChoiceCardGroup(
          autoriserSaisieLibre: false,
          compacte: true,
          valeurInitiale: switch (_debut) {
            final bool d => ReponseChoix(valeurs: <String>{'$d'}),
            null => null,
          },
          options: <OptionChoix>[
            for (final bool b in <bool>[true, false])
              OptionChoix(
                cle: ClesContrat.debut(sansAttendre: b),
                valeur: '$b',
                libelle: b ? s.debutOui : s.debutNon,
              ),
          ],
          onChange: (ReponseChoix r) => setState(() {
            _debut = r.valeurs.isEmpty ? null : r.valeurs.contains('true');
            _manque = null;
          }),
        ),
        if (manque != null) ...<Widget>[
          Ecart.vSm,
          Text(
            manque,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}

/// Le meme nom, sans tenir compte des majuscules ni des espaces en trop : la
/// regle du serveur, qui reste le juge.
bool memeNom(String a, String b) {
  String simple(String s) =>
      s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  return simple(a) == simple(b);
}

/// Les deux parties, telles que le contrat les nomme.
class _Parties extends StatelessWidget {
  const _Parties({
    required this.contrat,
    required this.famille,
    required this.corriger,
  });

  final ContratALire contrat;
  final bool famille;
  final VoidCallback? corriger;

  @override
  Widget build(BuildContext context) {
    final p = t.contrats.parties;
    final SignatureAcademie? a = contrat.academie;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Partie(
            role: p.academie,
            lignes: <String>[
              p.societe,
              if (a != null)
                p.academieSigne(
                  nom: isolerSens(a.nom),
                  fonction: nomFonction(a.fonction),
                  date: dateCarte(t, a.le.toLocal()),
                ),
            ],
          ),
          Ecart.vLg,
          const FiletCarte(),
          Ecart.vLg,
          _Partie(
            role: famille ? p.vousFamille : p.vous,
            lignes: <String>[
              if (contrat.nom case final String nom) isolerSens(nom),
              if (contrat.matricule case final String m)
                p.matricule(matricule: isolerSens(m)),
              if (contrat.pays case final String pays) nomDuPays(pays),
              if (contrat.eleves.isNotEmpty)
                p.eleves(
                  prenoms: contrat.eleves
                      .map(isolerSens)
                      .join(
                        LocaleSettings.currentLocale == AppLocale.ar
                            ? '، '
                            : ', ',
                      ),
                ),
            ],
          ),
          if (corriger case final VoidCallback geste) ...<Widget>[
            Ecart.vSm,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: ClesContrat.donnerNom,
                libelle: t.contrats.nom.corriger,
                alignerEnDebut: true,
                onPress: geste,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Partie extends StatelessWidget {
  const _Partie({required this.role, required this.lignes});

  final String role;
  final List<String> lignes;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          role,
          style: AppPalette.of(context).inkMuted
              .applyTo(textes.bodyMedium ?? const TextStyle()),
        ),
        for (final (int i, String l) in lignes.indexed) ...<Widget>[
          Ecart.vXs,
          Text(l, style: i == 0 ? textes.titleSmall : textes.bodyMedium),
        ],
      ],
    );
  }
}
