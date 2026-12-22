// Les papiers pour les demarches d'un enseignant : l'attestation de
// collaboration, le releve d'activite et le releve des versements. Un releve
// long continue a la page suivante ; le total et la signature sont a la fin.
library;

import 'package:flutter/material.dart';

import '../../core/documents/carte_membre.dart' show LangueCarte;
import '../../core/documents/documents_attestes.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../carte_membre/dessin_carte.dart';
import '../carte_membre/textes_carte.dart';
import '../fiche_partage/decor_papier.dart';
import 'briques_attestes.dart';
import 'contrat_papier.dart' show identitePapier;
import 'dessin_attestes.dart';

/// `12:30` : des minutes en heures et minutes, dans toutes les langues.
String heuresPapier(int minutes) =>
    '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';

/// L'attestation de collaboration independante.
class AttestationCollaboration extends StatelessWidget {
  /// Cree l'attestation.
  const AttestationCollaboration({required this.papier, super.key});

  /// Le papier.
  final PapierAtteste papier;

  @override
  Widget build(BuildContext context) {
    final DocumentAtteste d = papier.document;
    final StylesCarte s = papier.styles;
    final Traductions t = papier.textes;
    final p = t.documentsAttestes.papier;
    final demarches = t.documentsAttestes.demarches;
    final c = demarches.collaboration;
    final TextStyle corps = AppPaletteFiche.papier.applyTo(s.corps(28));
    String jour(String fait) => switch (d.date(fait)) {
      final DateTime j => dateCarte(t, j),
      null => '-',
    };
    final String nom = d.nomComplet;
    return TientDansLaPage(
      children: <Widget>[
        TexteMele(p.atteste, style: corps),
        Ecart.vMd,
        Text(
          nom,
          style: AppPaletteFiche.papier.applyTo(
            s.nom(
              nom,
              nom.length > 60
                  ? 40
                  : nom.length > 34
                  ? 48
                  : 60,
            ),
          ),
        ),
        Ecart.vMd,
        TexteMele(
          d.fait('genre') == 'female'
              ? c.phraseFeminin(date: jour('depuis'))
              : c.phrase(date: jour('depuis')),
          style: corps,
        ),
        Ecart.vSm,
        TexteMele(c.mission, style: corps),
        Ecart.vXl,
        FaitsAttestes(
          papier: papier,
          serre: true,
          faits: <(String, String)>[
            (t.listesImprimees.col.matricule, d.fait('matricule')),
            ...identitePapier(t, d),
            if (d.date('contrat_signe_le') != null)
              (c.contrat, jour('contrat_signe_le')),
            (c.classes, '${d.nombre('classes')}'),
            (
              demarches.seances,
              demarches.nombreEtPeriode(
                n: '${d.nombre('seances')}',
                debut: jour('du'),
                fin: jour('au'),
              ),
            ),
            (demarches.heures, heuresPapier(d.nombre('minutes'))),
            (p.valable, jour('valable_jusqu_au')),
          ],
        ),
        Ecart.vXl,
        const Spacer(),
        SigneeDirection(papier: papier),
        Ecart.vXl,
        const Spacer(),
        TexteMele(
          c.mention,
          style: AppPaletteFiche.papier.applyTo(s.corps(20)),
        ),
      ],
    );
  }
}

/// Un releve, coupe en pages.
class RelevePages {
  /// Coupe le releve de [papier] pour des lignes de [largeur] ; [premiere] et
  /// [suite] : la place offerte entre l'en-tete et le bas d'une page, [billet] :
  /// ce que le billet de la derniere page prend en plus.
  RelevePages(
    this.papier, {
    required double largeur,
    required double premiere,
    required double suite,
    required double billet,
  }) {
    final StylesCarte s = papier.styles;
    double haut(String x, double taille) =>
        hauteurDuTexte(x, s.corps(taille), largeur: largeur, arabe: s.arabe);
    final double tete = <double>[
      haut(phrase, _phrase),
      AppSpacing.md,
      if (precisions.isNotEmpty) haut(precisions, _precision) + AppSpacing.md,
      AppSpacing.md,
    ].fold<double>(0, (double a, double b) => a + b);
    final double fin =
        totaux.length * _total +
        2 * AppSpacing.xxl +
        _signature +
        haut(mention, _mention);
    int tient(double place) =>
        ((place - TableauPapier.tete) / TableauPapier.ligne).floor();
    final int n = lignes.length;
    if (n <= tient(premiere - tete - fin - billet)) {
      coupes = <(int, int)>[(0, n)];
      return;
    }
    final List<(int, int)> pages = <(int, int)>[];
    int i = 0;
    while (true) {
      final int reste = n - i;
      if (pages.isNotEmpty && reste <= tient(suite - fin - billet)) {
        pages.add((i, n));
        break;
      }
      final int place = tient(pages.isEmpty ? premiere - tete : suite);
      // Au moins une ligne reste avec le total et la signature.
      final int pris = place < reste ? place : reste - 1;
      pages.add((i, i + pris));
      i += pris;
    }
    coupes = pages;
  }

  /// Le papier.
  final PapierAtteste papier;

  /// La premiere et la derniere ligne (exclue) de chaque page.
  late final List<(int, int)> coupes;

  static const double _phrase = 26;
  static const double _precision = 21;
  static const double _mention = 20;
  static const double _total = 52;
  static const double _signature = 172;

  DocumentAtteste get _d => papier.document;

  bool get _versements => _d.sorte == SorteAttestee.versements;

  Traductions$documentsAttestes$demarches$fr get _t =>
      papier.textes.documentsAttestes.demarches;

  String _jour(Object? v) => switch (DateTime.tryParse('$v')) {
    final DateTime j => dateCarte(papier.textes, j),
    null => '-',
  };

  String _mois(Object? v) => switch (DateTime.tryParse('$v')) {
    final DateTime j => moisCarte(papier.textes, j),
    null => '-',
  };

  static int _entier(Object? v) => v is num ? v.toInt() : 0;

  List<Map<Object?, Object?>> _table(String cle) => <Map<Object?, Object?>>[
    if (_d.imprime[cle] case final List<Object?> l)
      for (final Object? x in l)
        if (x is Map) x,
  ];

  LangueCarte get _l => _d.langue;

  /// Qui, et de quand a quand.
  String get phrase {
    final String debut = _jour(_d.imprime['du']);
    final String fin = _jour(_d.imprime['au']);
    final String nom = _d.nomComplet;
    final String matricule = _d.fait('matricule');
    return _versements
        ? _t.versements.phrase(
            nom: nom,
            matricule: matricule,
            debut: debut,
            fin: fin,
          )
        : _t.activite.phrase(
            nom: nom,
            matricule: matricule,
            debut: debut,
            fin: fin,
          );
  }

  /// Ce que la personne a choisi d'ajouter, puis d'ou viennent les nombres.
  String get precisions => <String>[
    for (final (String k, String v) in identitePapier(papier.textes, _d))
      papier.textes.listesImprimees.bandeau.compte(valeur: k, n: v),
    if (!_versements) _t.activite.source,
  ].join(_versements ? ' · ' : '\n');

  /// Ce que le releve ne prouve pas.
  String get mention =>
      _versements ? _t.versements.mention : _t.activite.mention;

  /// Les intitules des colonnes.
  List<String> get intitules => _versements
      ? <String>[
          _t.versements.verseLe,
          _t.versements.pour,
          _t.versements.moyen,
          _t.versements.reference,
          _t.versements.montant,
        ]
      : <String>[_t.mois, _t.seances, _t.heures];

  /// Les largeurs des colonnes.
  List<int> get poids =>
      _versements ? const <int>[4, 4, 4, 4, 3] : const <int>[4, 3, 3];

  /// Les lignes.
  late final List<List<String>> lignes = <List<String>>[
    for (final Map<Object?, Object?> l in _table('lignes'))
      if (_versements)
        <String>[
          _jour(l['verse_le']),
          _mois(l['mois']),
          switch (l['moyen']) {
            'virement_bancaire' => _t.versements.virement,
            'mobile_money' => _t.versements.mobile,
            _ => _t.versements.autre,
          },
          switch (l['reference']) {
            final String x when x.trim().isNotEmpty => x,
            _ => '-',
          },
          sommePapier(_entier(l['montant_mineur']), '${l['devise']}', _l),
        ]
      else
        <String>[
          _mois(l['mois']),
          '${_entier(l['seances'])}',
          heuresPapier(_entier(l['minutes'])),
        ],
  ];

  /// Le total : un par monnaie, ou les seances et les heures.
  late final List<List<String>> totaux = _versements
      ? <List<String>>[
          for (final Map<Object?, Object?> x in _table('totaux'))
            <String>[
              _t.total,
              sommePapier(_entier(x['montant_mineur']), '${x['devise']}', _l),
            ],
        ]
      : <List<String>>[
          <String>[
            _t.total,
            '${_d.nombre('seances')}',
            heuresPapier(_d.nombre('minutes')),
          ],
        ];

  TextStyle _encre(double taille) =>
      AppPaletteFiche.papier.applyTo(papier.styles.corps(taille));

  /// La page [i].
  Widget page(int i) {
    final StylesCarte s = papier.styles;
    final (int a, int b) = coupes[i];
    final bool derniere = i == coupes.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (i == 0) ...<Widget>[
          TexteMele(phrase, style: _encre(_phrase)),
          Ecart.vMd,
          if (precisions.isNotEmpty) ...<Widget>[
            TexteMele(precisions, style: _encre(_precision)),
            Ecart.vMd,
          ],
          Ecart.vMd,
        ],
        TableauPapier(
          styles: s,
          intitules: intitules,
          poids: poids,
          lignes: lignes.sublist(a, b),
        ),
        if (derniere) ...<Widget>[
          for (final List<String> x in totaux)
            SizedBox(
              height: _total,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: <Widget>[
                    for (final (int j, String v) in x.indexed) ...<Widget>[
                      if (j > 0) Ecart.hMd,
                      Expanded(
                        flex: x.length == poids.length
                            ? poids[j]
                            : j == 0
                            ? 1
                            : 2,
                        child: Align(
                          alignment: j > 0 && j == x.length - 1
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          child: TexteMele(
                            v,
                            style: AppPaletteFiche.encreProfonde.applyTo(
                              s.valeur(26),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const Spacer(),
          SizedBox(
            height: _signature,
            child: SigneeDirection(papier: papier),
          ),
          Ecart.vXl,
          TexteMele(mention, style: _encre(_mention)),
          Ecart.vMd,
        ],
      ],
    );
  }
}
