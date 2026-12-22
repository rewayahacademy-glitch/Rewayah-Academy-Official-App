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
import '../listes_imprimees/dessin_liste.dart' show BandePapier, DessinListe;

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
    return Directionality(
      textDirection: arabe ? TextDirection.rtl : TextDirection.ltr,
      child: SizedBox.fromSize(
        size: format.taille,
        child: ColoredBox(
          color: AppPaletteFiche.papier.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              BandePapier(
                date: dateCarte(textes, document.emisLe.toLocal()),
                styles: s,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DessinListe.marge,
                    vertical: AppSpacing.respiration,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        engagement
                            ? titreEngagement(textes, document.fait('sorte'))
                            : textes.documentsAttestes.certificat.titre,
                        key: cleTitre,
                        style: AppPaletteFiche.encreProfonde.applyTo(
                          s.titre(engagement ? 48 : 64),
                        ),
                      ),
                      Text(
                        engagement
                            ? p.exemplaire(version: document.fait('version'))
                            : p.numero(code: document.codeLisible),
                        style: AppPaletteFiche.papier.applyTo(s.corps(24)),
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
                      Ecart.vXl,
                      BilletQr(
                        lien: lienVerification(document.langue, document.code),
                        coteQr: 150,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              p.verifier,
                              style: AppPaletteFiche.lavande.applyTo(
                                s.titre(30),
                              ),
                            ),
                            Text(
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
        ),
      ),
    );
  }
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
        Text(p.atteste, style: corps),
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
        Text(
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
                  Expanded(flex: 2, child: Text(k, style: cle)),
                  Expanded(flex: 3, child: Text(v, style: valeur)),
                ],
              ),
            ),
          ),
        Ecart.vXxl,
        Text(
          p.fait(date: dateCarte(textes, document.emisLe.toLocal())),
          style: corps,
        ),
        Text(p.signature, style: valeur),
        const Spacer(),
        Text(
          p.mention,
          style: AppPaletteFiche.papier.applyTo(styles.corps(20)),
        ),
      ],
    );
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
        // Un texte plus long que la page se resserre : jamais coupe.
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext _, BoxConstraints c) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(
                width: c.maxWidth,
                child: Text(
                  document.texte ?? '',
                  style: AppPaletteFiche.papier.applyTo(styles.corps(23)),
                ),
              ),
            ),
          ),
        ),
        Ecart.vLg,
        Divider(
          height: AppSpacing.xl,
          thickness: 2,
          color: AppPaletteFiche.lavande.background,
        ),
        Text(
          document.nomComplet,
          style: AppPaletteFiche.papier.applyTo(
            styles.nom(document.nomComplet, 32),
          ),
        ),
        Text(p.matricule(matricule: document.fait('matricule')), style: petit),
        Text(
          ecrit.isEmpty
              ? p.signeAccord(
                  date: date,
                  heure: heure,
                  nom: document.nomComplet,
                )
              : p.signeNom(date: date, heure: heure, nom: ecrit),
          style: petit,
        ),
        Text(
          p.empreinte(empreinte: document.fait('empreinte_texte')),
          style: petit.copyWith(fontSize: 16),
        ),
      ],
    );
  }
}
