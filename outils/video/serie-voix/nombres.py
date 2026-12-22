"""Les nombres en lettres : la machine qui réécoute écrit « 3h12 » ou « 600 », le texte dit « trois heures douze », « six cents »."""
import re

UN = "zero un deux trois quatre cinq six sept huit neuf dix onze douze treize quatorze quinze seize".split()
DIZ = {20: "vingt", 30: "trente", 40: "quarante", 50: "cinquante", 60: "soixante", 80: "quatre vingt"}


def lettres(n):
    """Un nombre en lettres, sans accent ni trait d'union : la machine écrit « 3h12 », le texte dit « trois heures douze »."""
    if n < 17: return UN[n]
    if n < 20: return "dix " + UN[n - 10]
    if n < 100:
        d = n // 10 * 10; d = 60 if d == 70 else 80 if d == 90 else d; r = n - d
        return DIZ[d] + ("" if not r else (" et " if r in (1, 11) and d != 80 else " ") + lettres(r))
    if n < 1000: return ("" if n < 200 else UN[n // 100] + " ") + "cent" + ("" if not n % 100 else " " + lettres(n % 100))
    return ("" if n < 2000 else lettres(n // 1000) + " ") + "mille" + ("" if not n % 1000 else " " + lettres(n % 1000))


def en_lettres(s):
    """Une phrase en minuscules, sans accents : ses nombres en toutes lettres, « cents » et « vingts » sans s."""
    s = re.sub(r"(\d+)\s*h(?![a-z])\s*(\d*)", lambda m: f" {m[1]} heures {m[2]} ", s)
    s = re.sub(r"(?<=\d) (?=\d{3}\b)", "", s)   # « 6 000 »
    return re.sub(r"\b(cent|vingt)s\b", r"\1", re.sub(r"\d{1,5}", lambda m: f" {lettres(int(m[0]))} ", s))
