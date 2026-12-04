#!/usr/bin/env python3
"""Genere lib/core/i18n/fuseaux_iana_pays.dart : fuseau IANA -> pays ISO.

Lot DRAPEAUX-ENSEIGNANTS, decision du directeur du 03/12/2026 (un seul pays,
celui du fuseau horaire). Sources : les fichiers standard de la base IANA
(`zone.tab`, `zone1970.tab`, `tzdata.zi`), lus dans /usr/share/zoneinfo ou dans
le dossier donne en argument.

Regle :
1. `zone.tab` d'abord : un fuseau, un pays (Europe/Paris -> FR ; Monaco a son
   propre fuseau, Europe/Monaco -> MC).
2. Un ancien nom (lien `L cible alias` de `tzdata.zi`, par exemple
   Asia/Calcutta -> Asia/Kolkata) prend le pays de sa cible seulement si
   `zone1970.tab` donne a cette cible un seul pays : un ancien nom dont la cible
   sert plusieurs pays (America/Montreal -> America/Toronto, CA et BS) reste
   sans pays.
3. Tout le reste (UTC, Etc/*, GMT, noms inconnus) : aucun pays.

Usage :
  python3 tool/fuseaux_pays/generer.py [dossier_zoneinfo] \
    > lib/core/i18n/fuseaux_iana_pays.dart
"""
import os
import sys

DOSSIER = sys.argv[1] if len(sys.argv) > 1 else '/usr/share/zoneinfo'


def lignes(nom):
    with open(os.path.join(DOSSIER, nom), encoding='utf-8') as fichier:
        for ligne in fichier:
            if ligne.strip() and not ligne.startswith('#'):
                yield ligne.rstrip('\n').split('\t')


def main():
    zone_tab = {}
    for champs in lignes('zone.tab'):
        pays, fuseau = champs[0], champs[2]
        assert fuseau not in zone_tab, fuseau
        zone_tab[fuseau] = pays

    zone1970 = {}
    for champs in lignes('zone1970.tab'):
        zone1970[champs[2]] = champs[0].split(',')

    liens = {}
    version = '?'
    with open(os.path.join(DOSSIER, 'tzdata.zi'), encoding='utf-8') as fichier:
        for ligne in fichier:
            if ligne.startswith('# version'):
                version = ligne.split()[-1]
            elif ligne.startswith('L '):
                _, cible, alias = ligne.split()
                liens[alias] = cible

    table = dict(zone_tab)
    for alias, cible in liens.items():
        if alias in table:
            continue
        vus = {alias}
        while cible in liens and cible not in zone_tab and cible not in vus:
            vus.add(cible)
            cible = liens[cible]
        pays_1970 = zone1970.get(cible)
        if (cible in zone_tab and pays_1970 is not None
                and len(pays_1970) == 1 and pays_1970[0] == zone_tab[cible]):
            table[alias] = zone_tab[cible]

    sortie = [
        '// GENERE par tool/fuseaux_pays/generer.py, ne pas modifier a la main.',
        '//',
        '// Base IANA des fuseaux, version %s : zone.tab (%d fuseaux), puis les'
        % (version, len(zone_tab)),
        "// anciens noms de tzdata.zi dont la cible ne sert qu'un pays dans",
        '// zone1970.tab (%d). Regle et sources : tete du generateur.'
        % (len(table) - len(zone_tab)),
        '// DRAPEAUX-ENSEIGNANTS, decision du directeur du 03/12/2026.',
        '',
        '/// Le pays (ISO 3166-1 alpha-2) de chaque fuseau IANA qui en a un seul.',
        'const Map<String, String> paysDesFuseaux = <String, String>{',
    ]
    for fuseau in sorted(table):
        sortie.append("  '%s': '%s'," % (fuseau, table[fuseau]))
    sortie.append('};')
    print('\n'.join(sortie))


if __name__ == '__main__':
    main()
