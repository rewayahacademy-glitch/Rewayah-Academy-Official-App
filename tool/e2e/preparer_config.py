"""Copie supabase/ dans un dossier de travail et adapte config.toml au local.

Le dossier supabase/ du depot n'est jamais modifie (zone interdite). Les ecarts :
- SMTP Gmail coupe : les e-mails partent dans la boite Mailpit de la pile ;
- confirmation d'e-mail activee (parcours 3, lien de confirmation) ;
- adresses de retour sur le serveur local de l'application ;
- limites d'envoi relevees (plusieurs inscriptions par passage) ;
- Google coupe (aucune cle en local), analytics et studio coupes.
Usage : python3 preparer_config.py <depot> <dossier de travail> <url de l'app>
"""
import hashlib
import os, pathlib, re, shutil, sys

depot, travail, app = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
cible = travail / 'supabase'
if cible.exists():
    shutil.rmtree(cible)
shutil.copytree(depot / 'supabase', cible, ignore=shutil.ignore_patterns('.temp', '.branches'))
cfg = (cible / 'config.toml').read_text()

def section(nom, f):
    global cfg
    m = re.search(r'(?m)^\[' + re.escape(nom) + r'\]\n', cfg)
    assert m, nom
    fin = re.search(r'(?m)^\[', cfg[m.end():])
    stop = m.end() + (fin.start() if fin else len(cfg[m.end():]))
    cfg = cfg[:m.end()] + f(cfg[m.end():stop]) + cfg[stop:]

def cle(corps, k, v):
    nouveau, n = re.subn(r'(?m)^' + re.escape(k) + r'\s*=.*$', f'{k} = {v}', corps)
    return nouveau if n else corps + f'{k} = {v}\n'

cfg = re.sub(r'(?ms)^additional_redirect_urls = \[.*?^\]\n', 'additional_redirect_urls = []\n', cfg)
cfg = re.sub(r'(?m)^project_id = .*$', 'project_id = "rewayah-e2e"', cfg)
section('auth.email.smtp', lambda c: cle(c, 'enabled', 'false'))
section('auth.email', lambda c: cle(cle(c, 'enable_confirmations', 'true'), 'max_frequency', '"1s"'))
section('auth.rate_limit', lambda c: cle(cle(c, 'email_sent', '1000'), 'sign_in_sign_ups', '1000'))
section('auth', lambda c: cle(cle(c, 'site_url', f'"{app}"'), 'additional_redirect_urls',
                              f'["{app}/**", "http://localhost:8090/**"]'))
section('auth.external.google', lambda c: cle(c, 'enabled', 'false'))
section('studio', lambda c: cle(c, 'enabled', 'false'))
# INVITATION-COMPTE (07/11/2026) : la production refuse toute inscription
# (« Signups not allowed for this instance ») ; E2E_INSCRIPTIONS_FERMEES=1 met
# la pile dans le meme etat, pour prouver la creation de compte sur invitation.
if os.environ.get('E2E_INSCRIPTIONS_FERMEES') == '1':
    section('auth', lambda c: cle(c, 'enable_signup', 'false'))
if re.search(r'(?m)^\[analytics\]', cfg):
    section('analytics', lambda c: cle(c, 'enabled', 'false'))
# Le depot porte des numeros en double (0030, 0032, 0033) que le CI accepte
# (psql dans l'ordre du glob, octet par octet) et que le CLI refuse (cle
# primaire sur la version). On renumerote la copie dans le meme ordre.
mig = cible / 'migrations'
for i, f in enumerate(sorted(p for p in mig.iterdir() if p.suffix == '.sql')):
    f.rename(mig / f'{i + 1:05d}_{f.stem}.sql')
for f in mig.iterdir():
    if f.suffix != '.sql':
        f.unlink()
# Le CLI applique toutes les migrations dans UNE connexion : une fonction de
# `pg_temp` (l'aide `pg_temp.remplacer` des retouches par ancre) creee par
# `CREATE FUNCTION` dans deux migrations y existe deja a la seconde, qui
# echoue (« already exists »). Le CI, lui, ouvre une connexion par fichier.
# On ecrit `CREATE OR REPLACE` dans la copie seulement.
for f in mig.iterdir():
    if f.suffix == '.sql':
        texte = f.read_text()
        corrige = re.sub(r'CREATE FUNCTION pg_temp\.', 'CREATE OR REPLACE FUNCTION pg_temp.', texte)
        # Meme cause, autre ecart : `pg_temp.empreinte` change de signature ou de
        # nom de parametre d'une migration a l'autre (SQLSTATE 42P13). On retire
        # toute version existante juste avant chaque creation (copie seulement).
        corrige = re.sub(
            r'(?m)^CREATE OR REPLACE FUNCTION pg_temp\.(\w+)\(',
            lambda m: ("DO $nettoyer$ DECLARE r record; BEGIN FOR r IN SELECT p.oid::regprocedure AS f FROM pg_proc p "
                       "WHERE p.pronamespace = pg_my_temp_schema() AND p.proname = '" + m.group(1) + "' LOOP "
                       "EXECUTE 'DROP FUNCTION ' || r.f; END LOOP; END $nettoyer$;\n" + m.group(0)),
            corrige)
        if corrige != texte:
            # Une migration en morceaux porte l'empreinte de sa charge, relue
            # avant de l'executer : la copie corrigee porte la sienne, sinon
            # « texte abime » arrete la pile.
            charge = re.search(r"\$charge\$(.*?)\$charge\$.*?<> '([0-9a-f]{32})'", corrige, re.S)
            if charge:
                corrige = corrige.replace(charge[2], hashlib.md5(charge[1].encode()).hexdigest())
            f.write_text(corrige)
# Les fonctions Edge telechargent leurs modules (jsr.io, npm) a travers le
# proxy de l'environnement : le conteneur doit connaitre son certificat.
ca = pathlib.Path('/root/.ccr/ca-bundle.crt')
if ca.exists():
    (cible / 'functions' / '_ca').mkdir(exist_ok=True)
    shutil.copy(ca, cible / 'functions' / '_ca' / 'ca.crt')
# Les chemins des modeles sont relatifs a la racine du projet (dossier de travail).
(cible / 'config.toml').write_text(cfg)
print(f'config locale ecrite dans {cible}/config.toml')
