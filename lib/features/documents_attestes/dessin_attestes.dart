// Le certificat d'inscription et l'exemplaire d'un engagement signe : une page
// A4 chacun, dans la langue du document, avec le billet qui mene a la
// verification publique. Tout ce qui est ecrit vient du serveur.
library;

import 'package:flutter/material.dart';

import '../../core/documents/carte_membre.dart' show LangueCarte;
import '../../core/documents/documents_attestes.dart';
import '../../core/documents/format_page.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../carte_membre/dessin_carte.dart';
import '../carte_membre/textes_carte.dart';
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';
import '../listes_imprimees/dessin_liste.dart' show DessinListe;

/// Le nom d'un engagement, dans la langue de [t] ; une sorte inconnue garde le
/// nom de la base.
String titreEngagement(Traductions t, String sorte) {
  final s = t.documentsAttestes.sortes;
  return switch (sorte) {
    'teacher_nda' => s.contrat,
    'teacher_religious_framework' => s.cadre,
    'teacher_conduct_code' => s.conduite,
    'teacher_pay_conditions' => s.remuneration,
    'guardian_terms' => s.tuteur,
    'recording_and_control_notice' => s.controle,
    _ => sorte,
  };
}

/// La page d'un document atteste.
class PageAttestee extends StatelessWidget {
  /// Cree la page.
  const PageAttestee({required this.document, required this.textes, super.key});

  /// Le document, tel que le serveur l'a emis.
  final DocumentAtteste document;

  /// Les mots, dans la langue du document.
  final Traductions textes;

  /// Le papier.
  static const FormatPage format = FormatPage.a4;

  /// La hauteur du pied de page a medaillon, a la largeur du papier.
  static double get hauteurPied =>
      format.taille.width *
      (PiedMedaillon.depassement + PiedMedaillon.bande) /
      PiedMedaillon.largeurAffiche;

  /// La hauteur de la silhouette lointaine, au-dessus du pied.
  static const double hauteurSilhouette = 640;

  /// La cle du titre.
  static const Key cleTitre = ValueKey<String>('atteste-titre');

  /// La cle du code.
  static const Key cleCode = ValueKey<String>('atteste-code');

  @override
  Widget build(BuildContext context) {
    final bool arabe = document.langue == LangueCarte.ar;
    final StylesCarte s = StylesCarte(arabe: arabe);
    final p = textes.documentsAttestes.papier;
    final bool engagement = document.texte != null;
    final String microTexte = _micro(document);
    return Directionality(
      textDirection: arabe ? TextDirection.rtl : TextDirection.ltr,
      child: SizedBox.fromSize(
        size: format.taille,
        child: ColoredBox(
          color: AppPaletteFiche.papier.background,
          child: Stack(
            children: <Widget>[
              if (!engagement)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: hauteurPied,
                  height: hauteurSilhouette,
                  child: const SilhouetteMosquee(
                    teinte: AppPaletteFiche.silhouettePapier,
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  EntetePapier(
                    date: dateCarte(textes, document.emisLe.toLocal()),
                    styleDate: s.corps(22),
                    marge: DessinListe.marge,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        DessinListe.marge,
                        AppSpacing.titreEcran,
                        DessinListe.marge,
                        AppSpacing.section,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TexteMele(
                            engagement
                                ? titreEngagement(
                                    textes,
                                    document.fait('sorte'),
                                  )
                                : textes.documentsAttestes.certificat.titre,
                            key: cleTitre,
                            style: AppPaletteFiche.encreProfonde.applyTo(
                              s.titre(engagement ? 48 : 64),
                            ),
                          ),
                          Ecart.vMd,
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: BandeSituation(
                              texte: engagement
                                  ? p.exemplaire(
                                      version: document.fait('version'),
                                    )
                                  : p.numero(code: document.codeLisible),
                              style: s.valeur(24),
                              surPapier: true,
                            ),
                          ),
                          Ecart.vXxl,
                          Expanded(
                            child: engagement
                                ? _Engagement(
                                    document: document,
                                    textes: textes,
                                    styles: s,
                                  )
                                : _Certificat(
                                    document: document,
                                    textes: textes,
                                    styles: s,
                                  ),
                          ),
                          Ecart.vLg,
                          LigneMicro(
                            microTexte,
                            style: StylesCarte.latin(9),
                            couleur: AppPaletteFiche.encreViolette,
                          ),
                          Ecart.vMd,
                          BilletQr(
                            lien: lienVerification(
                              document.langue,
                              document.code,
                            ),
                            coteQr: 150,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                TexteMele(
                                  p.verifier,
                                  style: AppPaletteFiche.lavande.applyTo(
                                    s.titre(30),
                                  ),
                                ),
                                TexteMele(
                                  p.scanner,
                                  style: AppPaletteFiche.lavande.applyTo(
                                    s.corps(21),
                                  ),
                                ),
                                SuiteLatine(
                                  adresseVerification(document.langue),
                                  style: AppPaletteFiche.lavande.applyTo(
                                    StylesCarte.latin(21),
                                  ),
                                ),
                                Ecart.vSm,
                                SuiteLatine(
                                  document.codeLisible,
                                  key: cleCode,
                                  style: AppPaletteFiche.lavande.applyTo(
                                    StylesCarte.latin(34),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  PiedMedaillon(
                    fond: AppPaletteFiche.papier,
                    mention: mentionCarte(textes),
                    styleReseaux: StylesCarte.latin(22),
                    styleMention: s.corps(20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le micro-texte d'un papier : l'academie et le code de ce papier-la.
String _micro(DocumentAtteste d) => 'REWAYAH ACADEMY ${d.codeLisible}';

/// La signature de l'academie et son sceau, face a face.
class _Signature extends StatelessWidget {
  const _Signature({required this.document, required this.child});

  final DocumentAtteste document;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: <Widget>[
      Expanded(child: child),
      Ecart.hXxl,
      SceauPorte(
        texte: _micro(document),
        style: StylesCarte.latin(12).copyWith(letterSpacing: 1),
        hauteur: 168,
      ),
    ],
  );
}

class _Certificat extends StatelessWidget {
  const _Certificat({
    required this.document,
    required this.textes,
    required this.styles,
  });

  final DocumentAtteste document;
  final Traductions textes;
  final StylesCarte styles;

  @override
  Widget build(BuildContext context) {
    final p = textes.documentsAttestes.papier;
    final TextStyle corps = AppPaletteFiche.papier.applyTo(styles.corps(28));
    final TextStyle cle = AppPaletteFiche.encreProfonde.applyTo(
      styles.corps(24),
    );
    final TextStyle valeur = AppPaletteFiche.papier.applyTo(styles.valeur(26));
    String jour(String fait) => switch (document.date(fait)) {
      final DateTime d => dateCarte(textes, d),
      null => '-',
    };
    final String nom = document.nomComplet;
    final bool feminin = document.fait('genre') == 'female';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TexteMele(p.atteste, style: corps),
        Ecart.vMd,
        TitreAjuste(
          nom,
          lignes: 2,
          hauteurMax: 160,
          styles: <TextStyle>[
            for (final double t in const <double>[64, 56, 48, 40])
              AppPaletteFiche.papier.applyTo(styles.nom(nom, t)),
          ],
        ),
        Ecart.vMd,
        TexteMele(
          feminin
              ? p.inscrite(
                  matricule: document.fait('matricule'),
                  date: jour('membre_depuis'),
                )
              : p.inscrit(
                  matricule: document.fait('matricule'),
                  date: jour('membre_depuis'),
                ),
          style: corps,
        ),
        Ecart.vXxl,
        for (final (String k, String v) in <(String, String)>[
          (p.classe, document.fait('classe')),
          (p.depuis, jour('classe_depuis')),
          (
            p.rythme,
            p.seances(
              n: document.nombre('seances_semaine'),
              minutes: document.fait('minutes'),
            ),
          ),
          (p.valable, jour('valable_jusqu_au')),
        ])
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: AppPaletteFiche.lavande.background,
                  width: 2,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  RepereArc(
                    couleur: AppPaletteFiche.encreViolette.asBorderSide().color,
                    hauteur: 20,
                  ),
                  Ecart.hMd,
                  Expanded(flex: 2, child: TexteMele(k, style: cle)),
                  Expanded(flex: 3, child: TexteMele(v, style: valeur)),
                ],
              ),
            ),
          ),
        const Spacer(),
        _Signature(
          document: document,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteMele(
                p.fait(date: dateCarte(textes, document.emisLe.toLocal())),
                style: corps,
              ),
              TexteMele(p.signature, style: valeur),
            ],
          ),
        ),
        const Spacer(),
        TexteMele(
          p.mention,
          style: AppPaletteFiche.papier.applyTo(styles.corps(20)),
        ),
      ],
    );
  }
}

/// Le texte signe, mot pour mot, a la plus grande taille qui tient dans la
/// page : jamais coupe. Un paragraphe dont la premiere ligne est un titre court
/// porte le repere de la marque.
class _TexteSigne extends StatelessWidget {
  const _TexteSigne({required this.texte, required this.styles});

  final String texte;
  final StylesCarte styles;

  static const double _retrait = 32;
  static const int _titreCourt = 60;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final TextDirection sens = Directionality.of(context);
      double taille = 25;
      while (taille > 12 && _hauteur(taille, c.maxWidth, sens) > c.maxHeight) {
        taille -= 0.5;
      }
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: c.maxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, (String?, String) p)
                  in _paragraphes.indexed) ...<Widget>[
                if (i > 0) SizedBox(height: taille * 0.8),
                if (p.$1 case final String titre)
                  Row(
                    children: <Widget>[
                      SizedBox(
                        width: _retrait,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: RepereArc(
                            couleur: AppPaletteFiche.encreViolette
                                .asBorderSide()
                                .color,
                            hauteur: taille * 0.85,
                          ),
                        ),
                      ),
                      Expanded(child: TexteMele(titre, style: _titre(taille))),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: _retrait),
                  child: TexteMele(p.$2, style: _corps(taille)),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );

  TextStyle _titre(double t) =>
      AppPaletteFiche.encreProfonde.applyTo(styles.valeur(t));

  TextStyle _corps(double t) => AppPaletteFiche.papier.applyTo(styles.corps(t));

  List<(String?, String)> get _paragraphes => <(String?, String)>[
    for (final String p in texte.split(RegExp(r'\n\s*\n')))
      if (p.trim().isNotEmpty) _decouper(p.trim()),
  ];

  static (String?, String) _decouper(String p) {
    final int fin = p.indexOf('\n');
    if (fin < 1 || fin > _titreCourt) return (null, p);
    return (p.substring(0, fin), p.substring(fin + 1));
  }

  double _hauteur(double t, double largeur, TextDirection sens) {
    double de(String x, TextStyle s) {
      final TextPainter m = TextPainter(
        text: TextSpan(text: x, style: s),
        textDirection: sens,
      )..layout(maxWidth: largeur - _retrait);
      final double h = m.height;
      m.dispose();
      return h;
    }

    double total = -t * 0.8;
    for (final (String? titre, String corps) in _paragraphes) {
      total += t * 0.8 + de(corps, _corps(t));
      if (titre != null) total += de(titre, _titre(t));
    }
    return total;
  }
}

class _Engagement extends StatelessWidget {
  const _Engagement({
    required this.document,
    required this.textes,
    required this.styles,
  });

  final DocumentAtteste document;
  final Traductions textes;
  final StylesCarte styles;

  @override
  Widget build(BuildContext context) {
    final p = textes.documentsAttestes.papier;
    final TextStyle petit = AppPaletteFiche.papier.applyTo(styles.corps(20));
    // L'heure universelle : la meme pour tous ceux qui relisent le papier.
    final DateTime? signe = document.date('signe_le')?.toUtc();
    final String date = signe == null ? '-' : dateCarte(textes, signe);
    String deux(int n) => n.toString().padLeft(2, '0');
    final String heure = signe == null
        ? '-'
        : '${deux(signe.hour)}:${deux(signe.minute)}';
    final String ecrit = document.fait('signataire');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: _TexteSigne(texte: document.texte ?? '', styles: styles),
        ),
        Ecart.vLg,
        Divider(
          height: AppSpacing.xl,
          thickness: 2,
          color: AppPaletteFiche.lavande.background,
        ),
        _Signature(
          document: document,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteMele(
                document.nomComplet,
                style: AppPaletteFiche.papier.applyTo(
                  styles.nom(document.nomComplet, 32),
                ),
              ),
              TexteMele(
                p.matricule(matricule: document.fait('matricule')),
                style: petit,
              ),
              TexteMele(
                ecrit.isEmpty
                    ? p.signeAccord(
                        date: date,
                        heure: heure,
                        nom: document.nomComplet,
                      )
                    : p.signeNom(date: date, heure: heure, nom: ecrit),
                style: petit,
              ),
            ],
          ),
        ),
        Ecart.vSm,
        TexteMele(
          p.empreinte(empreinte: document.fait('empreinte_texte')),
          style: petit.copyWith(fontSize: 16),
        ),
      ],
    );
  }
}
