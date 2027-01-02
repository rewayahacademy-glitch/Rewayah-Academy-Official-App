// Les contrats, cote direction : lire un texte avant qu'il n'engage qui que ce
// soit, le signer pour l'academie, et voir qui a signe quoi. Ouvrir la page ou
// un texte n'ecrit rien ; la mise en vigueur est un bouton qui dit ce qu'il fait.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/reglages/reglage.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/contrats/contrats.dart';
import '../../core/documents/carte_membre.dart' show LangueCarte;
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/zone_saisie.dart';
import '../carte_membre/textes_carte.dart' show dateCarte;
import 'texte_contrat.dart';

/// Les cles de la page, pour les tests.
abstract final class ClesContratsDirection {
  /// La carte d'une sorte de contrat.
  static Key carte(SorteContratComplet s) =>
      ValueKey<String>('contrats-${s.name}');

  /// « Signer pour l'académie ».
  static Key signer(SorteContratComplet s) =>
      ValueKey<String>('contrats-signer-${s.name}');

  /// Un texte a lire.
  static Key piece(SorteContratComplet s, PieceContrat p) =>
      ValueKey<String>('contrats-${s.name}-${p.name}');

  /// Le nom de qui signe.
  static const Key nom = ValueKey<String>('contrats-nom');

  /// Une fonction.
  static Key fonction(FonctionSignataire f) =>
      ValueKey<String>('contrats-fonction-${f.valeurBase}');

  /// « Signer et mettre en vigueur ».
  static const Key confirmer = ValueKey<String>('contrats-confirmer');

  /// Une personne.
  static Key personne(String profilId) =>
      ValueKey<String>('contrats-personne-$profilId');
}

/// Les personnes montrees a la fois.
const int _parPage = 20;

/// L'onglet « Contrats » de la Configuration.
class ContratsDirectionPage extends ConsumerWidget {
  /// Cree la page.
  const ContratsDirectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ContratsDirection> lecture = ref.watch(
      contratsDirectionProvider,
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    void relire() => ref.invalidate(contratsDirectionProvider);
    return PageShell(
      titre: t.contrats.direction.titre,
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.configuration,
        chemin: Routes.adminConfigurationContrats,
      ),
      onRetour: () => retourBureau(
        context,
        repli: Routes.reglagesRubrique(RubriqueReglages.enseignants.name),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppPage.largeurFormulaire,
              ),
              child: Text(
                t.contrats.direction.intro,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          Ecart.vXl,
          if (sansDonneesHorsLigne(lecture, horsLigne: horsLigne))
            EtatSansDonnees(quoi: t.contrats.direction.erreur, onAction: relire)
          else
            BlocAsynchrone<ContratsDirection>(
              valeur: lecture,
              squelette: const Skeleton.liste(lignes: 5),
              titreEchec: t.contrats.direction.erreur,
              onReessayer: relire,
              construire: (ContratsDirection c) => c.versions.isEmpty
                  ? Text(
                      t.contrats.direction.absent,
                      style: Theme.of(context).textTheme.bodyLarge,
                    )
                  : _Contenu(contrats: c),
            ),
        ],
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu({required this.contrats});

  final ContratsDirection contrats;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final SorteContratComplet s in SorteContratComplet.values)
          if (contrats.versionDe(s) case final VersionContratComplet v)
            Padding(
              padding: EdgeInsets.only(
                top: s == SorteContratComplet.values.first
                    ? 0
                    : AppSpacing.section,
              ),
              child: _sorte(v, large: c.maxWidth >= largeurColonnesContrat),
            ),
      ],
    ),
  );

  Widget _sorte(VersionContratComplet v, {required bool large}) {
    final Widget version = _Version(version: v, contrats: contrats);
    final Widget personnes = _Personnes(
      personnes: contrats.personnesDe(v.sorte),
    );
    return large
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: version),
              Ecart.hXxl,
              Expanded(child: personnes),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[version, Ecart.vXl, personnes],
          );
  }
}

/// Un contrat : son etat en une phrase, ses textes, et le geste.
class _Version extends StatelessWidget {
  const _Version({required this.version, required this.contrats});

  final VersionContratComplet version;
  final ContratsDirection contrats;

  @override
  Widget build(BuildContext context) {
    final d = t.contrats.direction;
    final VersionContratComplet v = version;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle doux = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    final int concernees = contrats.personnesDe(v.sorte).length;
    final bool enseignant = v.sorte == SorteContratComplet.enseignant;
    return Column(
      key: ClesContratsDirection.carte(v.sorte),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: enseignant ? d.enseignant : d.famille),
        Ecart.vMd,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(switch (v.enVigueurLe) {
                final DateTime le => d.enVigueur(
                  date: dateCarte(t, le.toLocal()),
                  nom: isolerSens(v.signataire ?? ''),
                ),
                null => d.prete,
              }, style: textes.titleSmall),
              Ecart.vXs,
              Text(t.contrats.version(version: v.version), style: doux),
              if (v.enVigueurLe != null && concernees > 0) ...<Widget>[
                Ecart.vXs,
                Text(
                  d.signatures(n: concernees, signes: v.signes),
                  style: doux,
                ),
              ],
              if (v.enVigueurLe == null) ...<Widget>[
                Ecart.vLg,
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActionPrincipale(
                    key: ClesContratsDirection.signer(v.sorte),
                    libelle: d.signer,
                    // Deux contrats peuvent attendre a la fois : un seul bouton
                    // plein par page, celui de la feuille.
                    niveau: NiveauAction.secondaire,
                    pleineLargeur: false,
                    onPress: () => unawaited(
                      AppBottomSheet.ouvrir<void>(
                        context,
                        titre: d.signer,
                        constructeur: (BuildContext _) => _FeuilleSignature(
                          version: v,
                          concernees: concernees,
                          jours: contrats.delaiJours ?? 0,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Ecart.vLg,
        GroupeReglages(
          titre: d.lire,
          lignes: <LigneRubrique>[
            for (final PieceContrat p in PieceContrat.values)
              if (enseignant || p == PieceContrat.contrat)
                LigneRubrique(
                  cle: ClesContratsDirection.piece(v.sorte, p),
                  icone: AppIcons.document,
                  libelle: nomPiece(p),
                  onPress: () => unawaited(
                    ouvrirTexteContrat(
                      context,
                      titre: nomPiece(p),
                      version: p == PieceContrat.contrat ? v.version : null,
                      texte: (BuildContext _) => _Apercu(version: v, piece: p),
                    ),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

/// Un texte dans les trois langues, avant la signature.
class _Apercu extends StatefulWidget {
  const _Apercu({required this.version, required this.piece});

  final VersionContratComplet version;
  final PieceContrat piece;

  @override
  State<_Apercu> createState() => _EtatApercu();
}

class _EtatApercu extends State<_Apercu> {
  LangueCarte _langue = langueDeLecture();

  @override
  Widget build(BuildContext context) {
    final (SorteContratComplet, String, LangueCarte) cle = (
      widget.version.sorte,
      widget.version.version,
      _langue,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ChoixLangueContrat(
          langues: LangueCarte.values,
          valeur: _langue,
          onChange: (LangueCarte l) => setState(() => _langue = l),
        ),
        Ecart.vLg,
        Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) =>
              BlocAsynchrone<ApercuContrat>(
                valeur: ref.watch(apercuContratProvider(cle)),
                squelette: const Skeleton.texte(lignes: 12),
                titreEchec: t.contrats.direction.erreur,
                onReessayer: () => ref.invalidate(apercuContratProvider(cle)),
                construire: (ApercuContrat a) => _texte(context, a),
              ),
        ),
      ],
    );
  }

  Widget _texte(BuildContext context, ApercuContrat a) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(
        t.contrats.direction.lireIntro,
        style: AppPalette.of(context).inkMuted.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
      Ecart.vLg,
      if (widget.piece == PieceContrat.contrat) ...<Widget>[
        CopierContrat(pieces: a.pieces),
        Ecart.vXl,
      ],
      // Ce que la personne lira d'abord.
      if (widget.piece == PieceContrat.contrat &&
          a.points.isNotEmpty) ...<Widget>[
        SectionHeader(titre: t.contrats.points),
        Ecart.vMd,
        AppCard(
          child: PointsContrat(points: a.points, langue: _langue),
        ),
        Ecart.vXl,
        SectionHeader(titre: t.contrats.texte),
        Ecart.vMd,
      ],
      for (final PieceLue p in a.pieces)
        if (p.piece == widget.piece)
          TexteContrat(texte: p.texte, langue: _langue),
    ],
  );
}

/// Signer pour l'academie : ce que cela declenche, puis le nom et la fonction.
class _FeuilleSignature extends ConsumerStatefulWidget {
  const _FeuilleSignature({
    required this.version,
    required this.concernees,
    required this.jours,
  });

  final VersionContratComplet version;
  final int concernees;
  final int jours;

  @override
  ConsumerState<_FeuilleSignature> createState() => _EtatFeuilleSignature();
}

class _EtatFeuilleSignature extends ConsumerState<_FeuilleSignature> {
  final TextEditingController _nom = TextEditingController();
  FonctionSignataire _fonction = FonctionSignataire.directeur;
  String? _erreur;
  bool _envoi = false;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  Future<void> _signer() async {
    if (_envoi) return;
    final d = t.contrats.direction;
    if (_nom.text.trim().length < 3) {
      setState(() => _erreur = d.feuille.erreurNom);
      return;
    }
    final PortContratsDirection? port = ref.read(portContratsDirectionProvider);
    if (port == null) return;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    try {
      final ContratsDirection fait = await port.mettreEnVigueur(
        version: widget.version,
        nom: _nom.text.trim(),
        fonction: _fonction,
      );
      avis.reussite(d.fait(n: fait.prevenus ?? 0));
      if (!mounted) return;
      ref.invalidate(contratsDirectionProvider);
      Navigator.of(context).pop();
    } on ContratRefuse catch (e) {
      if (mounted) {
        setState(() {
          _envoi = false;
          if (e.raison == RefusContrat.nom) _erreur = d.feuille.erreurNom;
        });
      }
      if (e.raison != RefusContrat.nom) avis.echec(d.echec);
    } on Object {
      if (mounted) setState(() => _envoi = false);
      avis.echec(d.echec);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = t.contrats.direction.feuille;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(f.consequence(n: widget.concernees), style: textes.titleSmall),
        Ecart.vSm,
        Text(f.delai(jours: widget.jours), style: textes.bodyMedium),
        Ecart.vSm,
        Text(f.definitif, style: textes.bodyMedium),
        Ecart.vXl,
        ZoneSaisie(
          controleur: _nom,
          cleChamp: ClesContratsDirection.nom,
          libelle: f.nom,
          erreur: _erreur,
          maxLignes: 1,
          sens: TextDirection.ltr,
          majuscules: TextCapitalization.words,
          actionClavier: TextInputAction.done,
        ),
        Ecart.vXl,
        Text(f.fonction, style: textes.titleSmall),
        Ecart.vSm,
        ChoiceCardGroup(
          autoriserSaisieLibre: false,
          compacte: true,
          valeurInitiale: ReponseChoix(valeurs: <String>{_fonction.valeurBase}),
          options: <OptionChoix>[
            for (final FonctionSignataire x in FonctionSignataire.values)
              OptionChoix(
                cle: ClesContratsDirection.fonction(x),
                valeur: x.valeurBase,
                libelle: enTete(nomFonction(x)),
              ),
          ],
          onChange: (ReponseChoix r) => setState(
            () => _fonction =
                FonctionSignataire.depuis(r.valeurs.firstOrNull) ?? _fonction,
          ),
        ),
        Ecart.vXl,
        ActionPrincipale(
          key: ClesContratsDirection.confirmer,
          libelle: f.confirmer,
          enCours: _envoi,
          onPress: () => unawaited(_signer()),
        ),
      ],
    );
  }
}

/// Les personnes concernees : celles qui n'ont pas signe d'abord.
class _Personnes extends StatefulWidget {
  const _Personnes({required this.personnes});

  final List<PersonneContrat> personnes;

  @override
  State<_Personnes> createState() => _EtatPersonnes();
}

class _EtatPersonnes extends State<_Personnes> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final d = t.contrats.direction;
    final int pages = (widget.personnes.length / _parPage).ceil();
    final int page = pages == 0 ? 0 : _page.clamp(0, pages - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          titre: d.personnes,
          compteur: widget.personnes.isEmpty ? null : widget.personnes.length,
        ),
        Ecart.vMd,
        if (widget.personnes.isEmpty)
          Text(d.aucune, style: Theme.of(context).textTheme.bodyLarge)
        else
          GroupeReglages(
            lignes: <LigneRubrique>[
              for (final PersonneContrat p
                  in widget.personnes.skip(page * _parPage).take(_parPage))
                LigneRubrique(
                  cle: ClesContratsDirection.personne(p.profilId),
                  libelle: isolerSens(p.nom),
                  legende: _detail(p),
                  marque: p.signeLe == null
                      ? StatusPill(libelle: d.pasSigne, ton: TonEtat.neutre)
                      : null,
                  // La carte de membre de la personne porte ses documents :
                  // l'exemplaire s'y imprime.
                  onPress: () => unawaited(
                    GoRouter.of(context).push<void>(
                      RoutesGestionEleves.carteMembrePour(p.profilId),
                    ),
                  ),
                ),
            ],
          ),
        if (pages > 1) ...<Widget>[
          Ecart.vMd,
          BarrePrecedentSuivant(
            position: t.commun.formats.pageSur(
              page: '${page + 1}',
              total: '$pages',
            ),
            libellePrecedent: t.admin.candidatures.pagination.precedente,
            libelleSuivant: t.admin.candidatures.pagination.suivante,
            onPrecedent: page == 0 ? null : () => setState(() => _page--),
            onSuivant: page == pages - 1 ? null : () => setState(() => _page++),
          ),
        ],
      ],
    );
  }

  static String _detail(PersonneContrat p) {
    final d = t.contrats.direction;
    return <String>[
      if (p.matricule case final String m) isolerSens(m),
      if (p.signeLe case final DateTime le)
        t.contrats.signe.detail(
          date: dateCarte(t, le.toLocal()),
          version: p.version ?? '',
        )
      else if (p.ancienSigneLe case final DateTime le)
        d.ancien(date: dateCarte(t, le.toLocal())),
      if (p.attendreDelai) d.attendre,
    ].join('\n');
  }
}
