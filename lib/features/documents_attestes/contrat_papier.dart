// Ce qu'un contrat complet ajoute au texte sur le papier : les deux parties en
// tete, les nombres du contrat en un tableau, et les deux signatures datees a la
// fin. Tout vient de l'exemplaire scelle par le serveur.
library;

import 'package:flutter/material.dart';

import '../../core/documents/documents_attestes.dart';
import '../../core/i18n/pays_iso.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../carte_membre/dessin_carte.dart';
import '../carte_membre/textes_carte.dart';
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';
import 'briques_attestes.dart';
import 'dessin_attestes.dart';

/// Vrai pour un contrat complet ou l'une de ses annexes : l'academie l'a signe
/// elle aussi.
bool signeDesDeux(DocumentAtteste d) =>
    d.fait('academie_signataire').isNotEmpty;

/// La fonction de qui signe pour l'academie, dans la langue du papier.
String fonctionPapier(Traductions t, String fonction) => switch (fonction) {
  'directeur' => t.contrats.fonctions.directeur,
  'fondateur_directeur' => t.contrats.fonctions.fondateurDirecteur,
  _ => t.contrats.fonctions.representant,
};

/// L'etat du contrat le jour ou le papier a ete cree.
String? etatPapier(Traductions t, DocumentAtteste d) {
  final c = t.documentsAttestes.contrat;
  return switch (d.fait('etat_contrat')) {
    'en_cours' => c.enCours,
    'remplace' => c.remplace,
    'fini' => c.fini,
    _ => null,
  };
}

/// Ce que la personne a choisi de donner, avec son intitule.
List<(String, String)> identitePapier(Traductions t, DocumentAtteste d) {
  final c = t.documentsAttestes.contrat;
  final Map<Object?, Object?> p = switch (d.imprime['parties']) {
    final Map<Object?, Object?> m => m,
    _ => const <Object?, Object?>{},
  };
  String? pays(Object? code) => switch (paysDuCode(code as String?)) {
    null => null,
    final PaysIso x => switch (d.langue.name) {
      'ar' => x.ar,
      'en' => x.en,
      _ => x.fr,
    },
  };
  final DateTime? naissance = DateTime.tryParse('${p['naissance']}');
  return <(String, String)>[
    if (pays(p['pays']) case final String x) (c.residence, x),
    if (naissance != null) (c.naissance, dateCarte(t, naissance)),
    if (pays(p['nationalite']) case final String x) (c.nationalite, x),
    if (p['adresse'] case final String x) (c.adresse, x),
    if (p['piece_fin'] case final String x) (c.pieceFin, x),
    if (p['eleves'] case final List<Object?> l when l.isNotEmpty)
      (
        c.eleves,
        <String>[
          for (final Object? e in l)
            if (e is Map) '${e['prenom']} (${e['matricule']})',
        ].join(' · '),
      ),
  ];
}

/// Les deux parties et les nombres du contrat, au-dessus du texte.
class TeteContrat extends StatelessWidget {
  /// Cree la tete.
  const TeteContrat({required this.papier, required this.largeur, super.key});

  /// Le papier.
  final PapierAtteste papier;

  /// La largeur du texte.
  final double largeur;

  static const double _titre = 34;

  /// L'adresse au registre britannique, celle du texte.
  static const String _siege =
      '71-75 Shelton Street, Covent Garden, London WC2H 9JQ';

  DocumentAtteste get _d => papier.document;

  bool get _famille => _d.fait('sorte') == 'family_service_contract';

  /// Les parties sont en tete du contrat, pas de ses annexes.
  bool get _parties => _d.fait('piece') == 'contrat';

  Map<Object?, Object?> get _n => switch (_d.imprime['chiffres']) {
    final Map<Object?, Object?> m => m,
    _ => const <Object?, Object?>{},
  };

  /// Vrai s'il y a quelque chose a poser au-dessus du texte.
  bool get montree => _parties || _n.isNotEmpty;

  double get _colonne => (largeur - AppSpacing.xl) / 2;

  double get _dansLaCarte => _colonne - 2 * AppSpacing.xl;

  TextStyle get _intitule =>
      AppPaletteFiche.encreViolette.applyTo(papier.styles.valeur(19));

  TextStyle get _ligne =>
      AppPaletteFiche.papier.applyTo(papier.styles.corps(20));

  TextStyle _nom(String nom) =>
      AppPaletteFiche.papier.applyTo(papier.styles.nom(nom, 28));

  TextStyle get _note =>
      AppPaletteFiche.encreProfonde.applyTo(papier.styles.corps(18));

  String _deuxPoints(String a, String b) =>
      papier.textes.listesImprimees.bandeau.compte(valeur: a, n: b);

  (String, String, List<String>) get _academie {
    final c = papier.textes.documentsAttestes.contrat;
    return (
      c.academie,
      'Rewayah Academy Ltd',
      <String>[
        c.representee(
          nom: _d.fait('academie_signataire'),
          fonction: fonctionPapier(papier.textes, _d.fait('academie_fonction')),
        ),
        _deuxPoints(c.siege, _siege),
      ],
    );
  }

  (String, String, List<String>) get _personne {
    final Traductions t = papier.textes;
    return (
      partiePapier(t, _d),
      _d.nomComplet,
      <String>[
        t.documentsAttestes.papier.matricule(matricule: _d.fait('matricule')),
        for (final (String k, String v) in identitePapier(t, _d))
          _deuxPoints(k, v),
      ],
    );
  }

  double _haut(String x, TextStyle s, double l) =>
      hauteurDuTexte(x, s, largeur: l, arabe: papier.styles.arabe);

  double _carte((String, String, List<String>) p) =>
      2 * AppSpacing.lg +
      _haut(p.$1, _intitule, _dansLaCarte) +
      AppSpacing.xs +
      _haut(p.$2, _nom(p.$2), _dansLaCarte) +
      <double>[
        for (final String l in p.$3)
          AppSpacing.xs + _haut(l, _ligne, _dansLaCarte),
      ].fold<double>(0, (double a, double b) => a + b);

  double get _hauteurCartes {
    final double a = _carte(_academie);
    final double b = _carte(_personne);
    // Deux pixels de trait en haut et en bas.
    return (a > b ? a : b) + 4;
  }

  String get _phrase {
    final c = papier.textes.documentsAttestes.contrat;
    String part(String k) => partPapier(_entier(k), _d.langue);
    return _famille
        ? c.prixNote(deux: part('remise_2'), trois: part('remise_3'))
        : c.paieNote(
            part: part('part_absent'),
            jour: '${_entier('jour_paie')}',
          );
  }

  int _entier(String k) => switch (_n[k]) {
    final num x => x.toInt(),
    _ => 0,
  };

  /// La hauteur du tout, mesuree avant de couper le texte en pages.
  double get hauteur => <double>[
    if (_parties) _hauteurCartes + AppSpacing.xxl,
    if (_n.isNotEmpty)
      _titre +
          AppSpacing.sm +
          TableauPapier.hauteur(2) +
          AppSpacing.sm +
          _haut(_phrase, _note, largeur) +
          AppSpacing.xxl,
  ].fold<double>(0, (double a, double b) => a + b);

  Widget _dessinerCarte((String, String, List<String>) p) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: AppPaletteFiche.lavande.background, width: 2),
      borderRadius: BorderRadius.circular(AppSpacing.xl),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl - 2,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TexteMele(p.$1, style: _intitule),
          const SizedBox(height: AppSpacing.xs),
          TexteMele(p.$2, style: _nom(p.$2)),
          for (final String l in p.$3) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            TexteMele(l, style: _ligne),
          ],
        ],
      ),
    ),
  );

  List<String> _rangee(String nom, {required bool enfant}) {
    final c = papier.textes.documentsAttestes.contrat;
    final String k = enfant ? 'enfant' : 'adulte';
    final String devise = switch (_n['devise']) {
      final String x => x,
      _ => 'USD',
    };
    String somme(String cle) => sommePapier(_entier(cle), devise, _d.langue);
    final String duree = c.minutes(n: '${_entier('duree_$k')}');
    return _famille
        ? <String>[
            nom,
            '${_entier('seances_semaine')}',
            duree,
            somme('prix_$k'),
          ]
        : <String>[
            nom,
            '${_entier('capacite_$k')}',
            duree,
            partPapier(_entier('part_$k'), _d.langue),
            somme('taux_$k'),
          ];
  }

  @override
  Widget build(BuildContext context) {
    final StylesCarte s = papier.styles;
    final c = papier.textes.documentsAttestes.contrat;
    return SizedBox(
      height: hauteur,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_parties) ...<Widget>[
            SizedBox(
              height: _hauteurCartes,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: _dessinerCarte(_academie)),
                  const SizedBox(width: AppSpacing.xl),
                  Expanded(child: _dessinerCarte(_personne)),
                ],
              ),
            ),
            Ecart.vXxl,
          ],
          if (_n.isNotEmpty) ...<Widget>[
            SizedBox(
              height: _titre,
              child: Row(
                children: <Widget>[
                  RepereArc(
                    couleur: AppPaletteFiche.encreViolette.asBorderSide().color,
                    hauteur: 20,
                  ),
                  Ecart.hMd,
                  Expanded(
                    child: TexteMele(
                      _famille ? c.prix : c.paie,
                      style: AppPaletteFiche.encreProfonde.applyTo(
                        s.valeur(23),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Ecart.vSm,
            TableauPapier(
              styles: s,
              poids: _famille
                  ? const <int>[4, 3, 2, 2]
                  : const <int>[4, 2, 2, 2, 3],
              intitules: _famille
                  ? <String>['', c.semaine, c.duree, c.mois]
                  : <String>['', c.capacite, c.duree, c.part, c.taux],
              lignes: <List<String>>[
                _rangee(c.enfants, enfant: true),
                _rangee(c.adultes, enfant: false),
              ],
            ),
            Ecart.vSm,
            TexteMele(_phrase, style: _note),
          ],
        ],
      ),
    );
  }
}

/// « L'enseignant », « L'enseignante », « La famille ».
String partiePapier(Traductions t, DocumentAtteste d) {
  final c = t.documentsAttestes.contrat;
  return d.fait('fait') == 'tuteur'
      ? c.famille
      : d.fait('genre') == 'female'
      ? c.enseignante
      : c.enseignant;
}

/// L'academie et la personne, chacune son nom, son jour et son heure, le sceau
/// entre les deux, puis l'empreinte du texte.
class DeuxSignatures extends StatelessWidget {
  /// Cree les signatures.
  const DeuxSignatures({required this.papier, super.key});

  /// Le papier.
  final PapierAtteste papier;

  /// La hauteur de la zone.
  static const double hauteur = 288;

  /// La cle de la signature de l'academie.
  static const Key cleAcademie = ValueKey<String>('signature-academie');

  /// La cle de la signature de la personne.
  static const Key clePersonne = ValueKey<String>('signature-personne');

  @override
  Widget build(BuildContext context) {
    final DocumentAtteste d = papier.document;
    final StylesCarte s = papier.styles;
    final Traductions t = papier.textes;
    final c = t.documentsAttestes.contrat;
    final TextStyle petit = AppPaletteFiche.papier.applyTo(s.corps(18));
    Widget bloc(
      Key cle,
      String titre,
      String nom,
      String precision,
      String quand,
    ) => Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TexteMele(
          titre,
          style: AppPaletteFiche.encreViolette.applyTo(s.valeur(20)),
        ),
        const SizedBox(height: AppSpacing.xs),
        Flexible(
          child: TitreAjuste(
            nom,
            hauteurMax: 76,
            styles: <TextStyle>[
              for (final double taille in const <double>[30, 26, 22])
                AppPaletteFiche.papier.applyTo(s.nom(nom, taille)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TexteMele(precision, style: petit),
        TexteMele(_signeLe(t, d.date(quand)), style: petit),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ecart.vSm,
        Divider(
          height: AppSpacing.md,
          thickness: 2,
          color: AppPaletteFiche.lavande.background,
        ),
        Ecart.vMd,
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: bloc(
                  cleAcademie,
                  c.pourAcademie,
                  d.fait('academie_signataire'),
                  fonctionPapier(t, d.fait('academie_fonction')),
                  'academie_signe_le',
                ),
              ),
              Ecart.hXl,
              SceauPorte(
                texte: papier.micro,
                style: AppTypography.microDePorte(StylesCarte.latin(12)),
                hauteur: 156,
              ),
              Ecart.hXl,
              Expanded(
                child: bloc(
                  clePersonne,
                  partiePapier(t, d),
                  d.fait('signataire').isEmpty
                      ? d.nomComplet
                      : d.fait('signataire'),
                  t.documentsAttestes.papier.matricule(
                    matricule: d.fait('matricule'),
                  ),
                  'signe_le',
                ),
              ),
            ],
          ),
        ),
        TexteMele(
          t.documentsAttestes.papier.empreinte(
            empreinte: d.fait('empreinte_texte'),
          ),
          maxLines: 1,
          style: petit.copyWith(fontSize: 16),
        ),
      ],
    );
  }

  static String _signeLe(Traductions t, DateTime? quand) {
    // L'heure universelle : la meme pour tous ceux qui relisent le papier.
    final DateTime? u = quand?.toUtc();
    if (u == null) return '-';
    String deux(int n) => n.toString().padLeft(2, '0');
    return t.documentsAttestes.contrat.signeLe(
      date: dateCarte(t, u),
      heure: '${deux(u.hour)}:${deux(u.minute)}',
    );
  }
}
