// Le certificat d'inscription, le recu d'un paiement, l'exemplaire d'un
// engagement ou d'un contrat signe et les papiers pour les demarches, dans la
// langue du document, avec le billet qui mene a la verification publique. Tout
// ce qui est ecrit vient du serveur.
//
// Chaque zone de la page a sa hauteur, ecrite ici une fois : un texte long
// passe a la page suivante, aucune zone n'en recouvre une autre.
library;

import 'package:flutter/material.dart';

import '../../core/documents/carte_membre.dart' show EspaceCarte, LangueCarte;
import '../../core/documents/documents_attestes.dart';
import '../../core/documents/format_page.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../carte_membre/dessin_carte.dart';
import '../carte_membre/textes_carte.dart';
import '../fiche_partage/bandeau_papier.dart';
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';
import '../listes_imprimees/dessin_liste.dart' show DessinListe;
import 'briques_attestes.dart';
import 'contrat_papier.dart';
import 'demarches_papier.dart';
import 'mise_en_pages.dart';
import 'textes_attestes.dart';

/// [document], pret a enregistrer en PDF ou a imprimer sous le nom [titre].
PapierASortir papierDe(
  DocumentAtteste document,
  Traductions textes, {
  required String titre,
}) {
  final PapierAtteste p = PapierAtteste(document, textes);
  return PapierASortir(
    pages: p.pages,
    page: p.page,
    format: PapierAtteste.format,
    titre: titre,
    langue: document.langue.name,
    creeLe: document.emisLe,
  );
}

/// Un document atteste, mis en pages.
class PapierAtteste {
  /// Met [document] en pages ; [textes] : les mots de sa langue.
  PapierAtteste(this.document, this.textes)
    : styles = StylesCarte(arabe: document.langue == LangueCarte.ar) {
    tete = switch (TeteContrat(papier: this, largeur: _largeur)) {
      final TeteContrat t when t.montree => t,
      _ => null,
    };
    final double haut = _haut + (tete?.hauteur ?? 0);
    texte = switch (document.texte) {
      null => null,
      final String t => TexteEnPages.couper(
        t,
        styles: styles,
        largeur: _largeur,
        hauteurs: HauteursTexte(
          seule: _corps(haut: haut, bas: _signature + _billet),
          premiere: _corps(haut: haut, bas: _sansBillet),
          suite: _corps(haut: _hautSuite, bas: _sansBillet),
          derniere: _corps(haut: _hautSuite, bas: _signature + _billet),
        ),
      ),
    };
    releve = switch (document.sorte) {
      SorteAttestee.activite || SorteAttestee.versements => RelevePages(
        this,
        largeur: _largeur,
        premiere: _corps(haut: _hautSansRappels, bas: _sansBillet),
        suite: _corps(haut: _hautSuite, bas: _sansBillet),
        billet: _billet - _sansBillet,
      ),
      _ => null,
    };
  }

  /// Le document, tel que le serveur l'a emis.
  final DocumentAtteste document;

  /// Les mots, dans la langue du document.
  final Traductions textes;

  /// Les styles de la langue du document.
  final StylesCarte styles;

  /// Le texte signe, coupe ; `null` pour un certificat ou un recu.
  late final TexteEnPages? texte;

  /// Les parties et les nombres d'un contrat, au-dessus du texte ; `null` pour
  /// un autre papier.
  late final TeteContrat? tete;

  /// Un releve, coupe en pages ; `null` pour un autre papier.
  late final RelevePages? releve;

  /// Le papier.
  static const FormatPage format = FormatPage.a4;

  /// La cle du titre.
  static const Key cleTitre = ValueKey<String>('atteste-titre');

  /// La cle du code.
  static const Key cleCode = ValueKey<String>('atteste-code');

  /// Le nombre de pages.
  int get pages => texte?.pages.length ?? releve?.coupes.length ?? 1;

  /// La page [i], a partir de 0.
  Widget page(int i) => _Page(papier: this, rang: i);

  // Les zones, de haut en bas.
  static double get _haut =>
      BandeauPapier.hauteur(rappelsMontres: true) + AppSpacing.xxl;
  static const double _teteSuite = 72;
  static const double _hautSuite =
      EntetePapier.hauteur + AppSpacing.titreEcran + _teteSuite;

  static double get _hautSansRappels =>
      BandeauPapier.hauteur(rappelsMontres: false) + AppSpacing.section;

  static double get _largeur => format.taille.width - 2 * DessinListe.marge;

  double get _signature =>
      signeDesDeux(document) ? DeuxSignatures.hauteur : 260;
  static const double _billet = 256;
  static const double _sansBillet = 32;

  static double get _pied =>
      format.taille.width *
      (PiedMedaillon.depassement + PiedMedaillon.bande) /
      PiedMedaillon.largeurAffiche;

  static double _corps({required double haut, required double bas}) =>
      format.taille.height - haut - bas - AppSpacing.xxxl - _pied;

  /// Le titre du document.
  String get titre {
    final d = textes.documentsAttestes;
    return switch (document.sorte) {
      SorteAttestee.engagement => titreEngagement(
        textes,
        document.fait('sorte'),
      ),
      SorteAttestee.recu => d.recu.titre,
      SorteAttestee.certificat => d.certificat.titre,
      SorteAttestee.collaboration => d.demarches.collaboration.titre,
      SorteAttestee.activite => d.demarches.activite.titre,
      SorteAttestee.versements => d.demarches.versements.titre,
    };
  }

  /// L'espace dont parle le document, d'ou ses couleurs : l'eleve, la famille
  /// qui paie, l'enseignant qui s'engage.
  EspaceCarte get _espace => switch (document.sorte) {
    SorteAttestee.certificat => EspaceCarte.eleve,
    SorteAttestee.recu => EspaceCarte.tuteur,
    SorteAttestee.engagement =>
      document.fait('fait') == 'tuteur' ||
              document.fait('sorte') == 'guardian_terms'
          ? EspaceCarte.tuteur
          : EspaceCarte.enseignant,
    SorteAttestee.collaboration ||
    SorteAttestee.activite ||
    SorteAttestee.versements => EspaceCarte.enseignant,
  };

  /// Sous le bandeau d'un engagement, qui l'a signe et quand : la signature est
  /// a la derniere page. Un contrat nomme ses parties juste dessous, il ne les
  /// repete pas ici. Un certificat et un recu disent deja tout plus bas.
  List<(String, String)> get _rappels {
    final DateTime? signe = document.date('signe_le');
    if (texte == null || signe == null) return const <(String, String)>[];
    final p = textes.documentsAttestes.papier;
    final bool parties = document.fait('piece') == 'contrat';
    return <(String, String)>[
      if (!parties) ...<(String, String)>[
        (p.personne, document.nomComplet),
        (textes.listesImprimees.col.matricule, document.fait('matricule')),
      ],
      (p.signeLe, dateCarte(textes, signe.toUtc())),
      if (parties)
        if (etatPapier(textes, document) case final String etat)
          (textes.documentsAttestes.contrat.etat, etat),
      (p.delivreLe, dateCarte(textes, document.emisLe.toLocal())),
    ];
  }

  /// Le micro-texte : l'academie et le code de ce papier-la.
  String get micro => 'REWAYAH ACADEMY ${document.codeLisible}';
}

class _Page extends StatelessWidget {
  const _Page({required this.papier, required this.rang});

  final PapierAtteste papier;
  final int rang;

  @override
  Widget build(BuildContext context) {
    final PapierAtteste a = papier;
    final StylesCarte s = a.styles;
    final p = a.textes.documentsAttestes.papier;
    final TexteEnPages? texte = a.texte;
    final bool premiere = rang == 0;
    final bool derniere = rang == a.pages - 1;
    return Directionality(
      textDirection: s.arabe ? TextDirection.rtl : TextDirection.ltr,
      child: SizedBox.fromSize(
        size: PapierAtteste.format.taille,
        child: ColoredBox(
          color: AppPaletteFiche.papier.background,
          child: Stack(
            children: <Widget>[
              if (texte == null)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: PapierAtteste._pied,
                  height: 640,
                  child: const SilhouetteMosquee(
                    teinte: AppPaletteFiche.silhouettePapier,
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (premiere) ...<Widget>[
                    BandeauPapier(
                      espace: a._espace,
                      textes: a.textes,
                      styles: s,
                      marge: DessinListe.marge,
                      titre: a.titre,
                      cleTitre: PapierAtteste.cleTitre,
                      gravure: a.document.codeLisible,
                      bande: texte == null
                          ? p.numero(code: a.document.codeLisible)
                          : p.exemplaire(version: a.document.fait('version')),
                      precision: a.pages == 1
                          ? null
                          : a.textes.listesImprimees.page(
                              page: '1',
                              pages: '${a.pages}',
                            ),
                      infos: a._rappels,
                    ),
                    if (texte == null) Ecart.vSection else Ecart.vXxl,
                  ] else ...<Widget>[
                    EntetePapier(
                      date: dateCarte(a.textes, a.document.emisLe.toLocal()),
                      styleDate: s.corps(22),
                      marge: DessinListe.marge,
                      precision: a.textes.listesImprimees.page(
                        page: '${rang + 1}',
                        pages: '${a.pages}',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.titreEcran),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DessinListe.marge,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (!premiere)
                            SizedBox(
                              height: PapierAtteste._teteSuite,
                              child: TexteMele(
                                '${a.titre} · ${a.document.codeLisible}',
                                style: AppPaletteFiche.encreProfonde.applyTo(
                                  s.valeur(24),
                                ),
                              ),
                            ),
                          if (premiere) ?a.tete,
                          Expanded(
                            child: switch (a.document.sorte) {
                              SorteAttestee.engagement => Align(
                                alignment: AlignmentDirectional.topStart,
                                child: TexteDePage(
                                  morceaux: texte!.pages[rang],
                                  taille: texte.taille,
                                  styles: s,
                                ),
                              ),
                              SorteAttestee.recu => _Recu(papier: a),
                              SorteAttestee.certificat => _Certificat(
                                papier: a,
                              ),
                              SorteAttestee.collaboration =>
                                AttestationCollaboration(papier: a),
                              SorteAttestee.activite ||
                              SorteAttestee.versements => a.releve!.page(rang),
                            },
                          ),
                          if (derniere && texte != null)
                            SizedBox(
                              height: a._signature,
                              child: signeDesDeux(a.document)
                                  ? DeuxSignatures(papier: a)
                                  : _Signataire(papier: a),
                            ),
                          SizedBox(
                            height: derniere
                                ? PapierAtteste._billet
                                : PapierAtteste._sansBillet,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: <Widget>[
                                LigneMicro(
                                  a.micro,
                                  style: StylesCarte.latin(9),
                                  couleur: AppPaletteFiche.encreViolette,
                                ),
                                if (derniere) ...<Widget>[
                                  Ecart.vMd,
                                  _Billet(papier: a, p: p),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxxl),
                  PiedMedaillon(
                    fond: AppPaletteFiche.papier,
                    comptes: PiedMedaillon.joindre,
                    mention: mentionCarte(a.textes),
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

class _Billet extends StatelessWidget {
  const _Billet({required this.papier, required this.p});

  final PapierAtteste papier;
  final Traductions$documentsAttestes$papier$fr p;

  @override
  Widget build(BuildContext context) {
    final StylesCarte s = papier.styles;
    final DocumentAtteste d = papier.document;
    return BilletQr(
      lien: lienVerification(d.langue, d.code),
      coteQr: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TexteMele(
            p.verifier,
            style: AppPaletteFiche.lavande.applyTo(s.titre(30)),
          ),
          TexteMele(
            p.scanner,
            style: AppPaletteFiche.lavande.applyTo(s.corps(21)),
          ),
          SuiteLatine(
            adresseVerification(d.langue),
            style: AppPaletteFiche.lavande.applyTo(StylesCarte.latin(21)),
          ),
          Ecart.vSm,
          SuiteLatine(
            d.codeLisible,
            key: PapierAtteste.cleCode,
            style: AppPaletteFiche.lavande.applyTo(StylesCarte.latin(34)),
          ),
        ],
      ),
    );
  }
}

class _Certificat extends StatelessWidget {
  const _Certificat({required this.papier});

  final PapierAtteste papier;

  @override
  Widget build(BuildContext context) {
    final DocumentAtteste d = papier.document;
    final StylesCarte s = papier.styles;
    final p = papier.textes.documentsAttestes.papier;
    final TextStyle corps = AppPaletteFiche.papier.applyTo(s.corps(28));
    String jour(String fait) => switch (d.date(fait)) {
      final DateTime j => dateCarte(papier.textes, j),
      null => '-',
    };
    final String nom = d.nomComplet;
    return TientDansLaPage(
      children: <Widget>[
        TexteMele(p.atteste, style: corps),
        Ecart.vMd,
        // Le nom se coupe entre deux mots ; un nom tres long est plus petit.
        Text(
          nom,
          style: AppPaletteFiche.papier.applyTo(
            s.nom(
              nom,
              nom.length > 60
                  ? 40
                  : nom.length > 34
                  ? 48
                  : 64,
            ),
          ),
        ),
        Ecart.vMd,
        TexteMele(
          d.fait('genre') == 'female'
              ? p.inscrite(
                  matricule: d.fait('matricule'),
                  date: jour('membre_depuis'),
                )
              : p.inscrit(
                  matricule: d.fait('matricule'),
                  date: jour('membre_depuis'),
                ),
          style: corps,
        ),
        Ecart.vXxl,
        FaitsAttestes(
          papier: papier,
          faits: <(String, String)>[
            (p.classe, d.fait('classe')),
            (p.depuis, jour('classe_depuis')),
            (
              p.rythme,
              p.seances(
                n: d.nombre('seances_semaine'),
                minutes: d.fait('minutes'),
              ),
            ),
            (p.valable, jour('valable_jusqu_au')),
          ],
        ),
        Ecart.vXl,
        const Spacer(),
        SigneeDirection(papier: papier),
        Ecart.vXl,
        const Spacer(),
        TexteMele(
          p.mention,
          style: AppPaletteFiche.papier.applyTo(s.corps(20)),
        ),
      ],
    );
  }
}

class _Recu extends StatelessWidget {
  const _Recu({required this.papier});

  final PapierAtteste papier;

  @override
  Widget build(BuildContext context) {
    final DocumentAtteste d = papier.document;
    final StylesCarte s = papier.styles;
    final r = papier.textes.documentsAttestes.recu;
    final String devise = d.fait('devise');
    String somme(int mineur) => formaterMontant(Montant(mineur, devise));
    final List<LigneRecu> lignes = d.lignesRecu;
    final int frais = d.nombre('frais_mineur');
    final DateTime? paye = d.date('paye_le');
    return TientDansLaPage(
      children: <Widget>[
        TexteMele(
          r.phrase(
            nom: d.nomComplet,
            matricule: d.fait('matricule'),
            date: paye == null ? '-' : dateCarte(papier.textes, paye),
          ),
          style: AppPaletteFiche.papier.applyTo(s.corps(28)),
        ),
        Ecart.vXxl,
        FaitsAttestes(
          papier: papier,
          serre: lignes.length > 4,
          faits: <(String, String)>[
            for (final LigneRecu l in lignes)
              (
                l.nom,
                l.moisDebut == null || l.mois < 1
                    ? somme(l.montantMineur)
                    : '${somme(l.montantMineur)} · ${r.mois(n: l.mois, debut: moisCarte(papier.textes, l.moisDebut!))}',
              ),
            if (frais > 0) (r.frais, somme(frais)),
            (r.reference, d.fait('reference')),
            (r.moyen, r.enLigne),
          ],
        ),
        Ecart.vXl,
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Expanded(
              child: TexteMele(
                r.total,
                style: AppPaletteFiche.encreProfonde.applyTo(s.titre(36)),
              ),
            ),
            SuiteLatine(
              somme(d.nombre('total_mineur')),
              style: AppPaletteFiche.papier.applyTo(StylesCarte.latin(56)),
            ),
          ],
        ),
        Ecart.vXl,
        const Spacer(),
        SigneeDirection(papier: papier),
        Ecart.vXl,
        const Spacer(),
        TexteMele(
          r.mention,
          style: AppPaletteFiche.papier.applyTo(s.corps(20)),
        ),
      ],
    );
  }
}

/// Qui a signe, quand, et l'empreinte du texte.
class _Signataire extends StatelessWidget {
  const _Signataire({required this.papier});

  final PapierAtteste papier;

  @override
  Widget build(BuildContext context) {
    final DocumentAtteste d = papier.document;
    final StylesCarte s = papier.styles;
    final p = papier.textes.documentsAttestes.papier;
    final TextStyle petit = AppPaletteFiche.papier.applyTo(s.corps(20));
    // L'heure universelle : la meme pour tous ceux qui relisent le papier.
    final DateTime? signe = d.date('signe_le')?.toUtc();
    final String date = signe == null ? '-' : dateCarte(papier.textes, signe);
    String deux(int n) => n.toString().padLeft(2, '0');
    final String heure = signe == null
        ? '-'
        : '${deux(signe.hour)}:${deux(signe.minute)}';
    final String ecrit = d.fait('signataire');
    final String nom = d.nomComplet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ecart.vSm,
        Divider(
          height: AppSpacing.md,
          thickness: 2,
          color: AppPaletteFiche.lavande.background,
        ),
        Expanded(
          child: AvecSceau(
            papier: papier,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                TitreAjuste(
                  nom,
                  hauteurMax: 80,
                  styles: <TextStyle>[
                    for (final double t in const <double>[32, 28, 24])
                      AppPaletteFiche.papier.applyTo(s.nom(nom, t)),
                  ],
                ),
                TexteMele(
                  p.matricule(matricule: d.fait('matricule')),
                  style: petit,
                ),
                TexteMele(
                  ecrit.isEmpty
                      ? p.signeAccord(date: date, heure: heure, nom: nom)
                      : p.signeNom(date: date, heure: heure, nom: ecrit),
                  style: petit,
                ),
              ],
            ),
          ),
        ),
        Ecart.vSm,
        TexteMele(
          p.empreinte(empreinte: d.fait('empreinte_texte')),
          maxLines: 1,
          style: petit.copyWith(fontSize: 16),
        ),
      ],
    );
  }
}
