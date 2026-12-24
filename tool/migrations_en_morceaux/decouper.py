"""Une migration de plus de 15 Ko s'installe en morceaux qui se verifient eux-memes (pilote, 24/12/2026).

Chaque morceau porte son texte et le md5 de ce texte : une faute de copie le fait echouer sans rien ecrire. A partir du
deuxieme, il refuse aussi de s'installer si le precedent manque, et de se rejouer.

  decouper.py couper <origine.sql> <dossier> <nom> <empreintes.json> <numero> [<numero>...] [--ensemble a,b ...]
  decouper.py verifier <morceau.sql> [<morceau.sql>...]     le md5 de chaque texte, puis celui de leur reunion

`empreintes.json` : {"schema.fonction(types)": md5 de prosrc}, lu sur une base neuve ou l'origine est installee.
`--ensemble a,b` : la fonction a appelle b, creee plus loin ; les deux restent dans le meme morceau, sinon la production
tomberait en panne entre les deux.
"""
import hashlib
import json
import os
import re
import sys

TAILLE = 18 * 1024
FORME = re.compile(r"\ADO \$m\$ DECLARE t text := \$charge\$(.*)\$charge\$; BEGIN IF pg_catalog\.md5\(t\) <> '([0-9a-f]{32})' THEN ", re.S)


def md5(texte):
    return hashlib.md5(texte.encode()).hexdigest()


def instructions(texte):
    """Le texte coupe apres chaque « ; » de premier niveau, sans rien perdre."""
    sortie, debut, i = [], 0, 0
    while i < len(texte):
        if texte.startswith('--', i):
            fin = texte.find('\n', i)
            i = len(texte) if fin < 0 else fin
        elif texte.startswith('/*', i):
            i = texte.index('*/', i) + 2
        elif texte[i] == "'":
            i += 1
            while True:
                i = texte.index("'", i)
                if not texte.startswith("''", i):
                    break
                i += 2
            i += 1
        elif texte[i] == '"':
            i = texte.index('"', i + 1) + 1
        elif texte[i] == '$' and (m := re.match(r'\$[A-Za-z_]*\$', texte[i:])):
            i = texte.index(m[0], i + len(m[0])) + len(m[0])
        elif texte[i] == ';':
            i += 2 if texte.startswith('\n', i + 1) else 1
            sortie.append(texte[debut:i])
            debut = i
        else:
            i += 1
    if texte[debut:].strip():
        sortie.append(texte[debut:])
    elif sortie:
        sortie[-1] += texte[debut:]
    assert ''.join(sortie) == texte
    return sortie


def fonctions(texte):
    """Les fonctions que ce texte cree ou remplace, dans l'ordre : « schema.nom »."""
    return re.findall(r'^CREATE (?:OR REPLACE )?FUNCTION ([a-z_]+\.[a-z0-9_]+)\(', texte, re.M)


def couper(origine, dossier, nom, empreintes, numeros, ensembles):
    texte = open(origine).read()
    assert '$charge$' not in texte and '$m$' not in texte
    parts = instructions(texte)
    # Une fonction et celle qu'elle appelle plus loin ne se separent pas.
    blocs = list(parts)
    for a, b in ensembles:
        i = next(k for k, x in enumerate(blocs) if a in fonctions(x))
        j = next(k for k, x in enumerate(blocs) if b in fonctions(x))
        assert i < j
        blocs[i:j + 1] = [''.join(blocs[i:j + 1])]
    # Les droits et le commentaire d'une fonction restent avec elle.
    k = 1
    while k < len(blocs):
        if not fonctions(blocs[k]) and re.search(r'^(REVOKE|GRANT|COMMENT) ', blocs[k], re.M):
            blocs[k - 1:k + 1] = [blocs[k - 1] + blocs[k]]
        else:
            k += 1
    morceaux = []
    for bloc in blocs:
        if morceaux and len((morceaux[-1] + bloc).encode()) <= TAILLE - 900:
            morceaux[-1] += bloc
        else:
            morceaux.append(bloc)
    assert ''.join(morceaux) == texte
    assert len(numeros) >= len(morceaux), f'il faut {len(morceaux)} numeros'
    par_nom = {}
    for signature in empreintes:
        par_nom.setdefault(signature.split('(')[0], []).append(signature)

    def temoin(m):
        nom_f = fonctions(m)[-1]
        assert len(par_nom[nom_f]) == 1, nom_f
        return par_nom[nom_f][0], empreintes[par_nom[nom_f][0]]

    def lire(signature):
        return ('(SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = '
                f"pg_catalog.to_regprocedure('{signature}'))")

    for n, m in enumerate(morceaux, 1):
        garde = ''
        if n > 1:
            avant, moi = temoin(morceaux[n - 2]), temoin(m)
            garde = (f"\nIF {lire(avant[0])} IS DISTINCT FROM '{avant[1]}' THEN\n"
                     f"  RAISE EXCEPTION 'morceau {n} : le morceau {n - 1} n''est pas installe, rien n''est installe'; END IF;\n"
                     f"IF {lire(moi[0])} = '{moi[1]}' THEN\n"
                     f"  RAISE EXCEPTION 'morceau {n} : deja installe, rien n''est refait'; END IF;\n")
        contenu = (f"DO $m$ DECLARE t text := $charge${m}$charge$; BEGIN IF pg_catalog.md5(t) <> '{md5(m)}' THEN "
                   f"RAISE EXCEPTION 'morceau {n} : texte abime, rien n''est installe'; END IF;{garde or ' '}EXECUTE t; END $m$;\n")
        fichier = os.path.join(dossier, f'{numeros[n - 1]}_{nom}_{n:02}.sql')
        with open(fichier, 'w') as f:
            f.write(contenu)
        print(n, os.path.basename(fichier), len(contenu.encode()), md5(contenu), ' '.join(fonctions(m)))


def verifier(fichiers):
    tout = ''
    for f in fichiers:
        m = FORME.match(open(f).read())
        assert m and md5(m[1]) == m[2], f'{f} : texte abime'
        tout += m[1]
        print(os.path.basename(f), m[2])
    print('reunis :', md5(tout))
    return tout


if __name__ == '__main__':
    args = sys.argv[1:]
    if args[0] == 'verifier':
        verifier(args[1:])
    else:
        ens = [tuple(args[k + 1].split(',')) for k, x in enumerate(args) if x == '--ensemble']
        fin = args.index('--ensemble') if '--ensemble' in args else len(args)
        couper(args[1], args[2], args[3], json.load(open(args[4])), args[5:fin], ens)
