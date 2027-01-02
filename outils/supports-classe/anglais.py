#!/usr/bin/env python3
"""Les phrases en anglais des trois livres illustres : les ablutions, la priere, les invocations (pilote, 23/12/2026 : « redigees directement en anglais, jamais traduites »).

Les pages, les dessins, les paroles arabes et leur lecture en lettres latines sont les memes que pour le francais ; seuls changent les phrases et le sens des paroles. Chaque phrase part du geste et de la source
anglaise, pas de la phrase francaise. Les mots et l'orthographe sont ceux de l'application en anglais (« ablutions », « surah », « Quran », « favour »). On parle a l'eleve : « Wash your hands », a tout age.
`illustres.py` relit ce fichier, verifie qu'il suit les pages une a une, et l'ecrit dans `illustres.json`. Le poular attend (pilote, 23/12/2026).

Relu le 23/12/2026 par un second agent, qui ne connaissait pas ces choix : dix-neuf remarques, et quelques mots plus simples, presque tous suivis. Aucune de ces phrases ne sert avant la relecture du directeur : le sens de chaque parole
est sur sa page « A relire par le directeur ».
"""
import re

# ───────── Les sources du sens, lues le 23/12/2026 ─────────
SOURCES = {
    "L": ("Livret du cheikh Ibn Baz en anglais, point {}", "https://risala.prh.gov.sa/en/contents/118"),
    "H": ("Hisn al-Muslim en anglais, chapitre {}", "https://d1.islamhouse.com/data/en/ih_books/single/risala_en_hisnulmuslim.pdf"),
    "Q": ("Coran {}, traduction Rowwad", "https://quranenc.com/en/browse/english_rwwad/{}"),
    "E": ("HadeethEnc, hadith {}", "https://hadeethenc.com/en/browse/hadith/{}"),
    "I": ("Islam Q&A, réponse {}", "https://islamqa.info/en/answers/{}"),
    "T": ("Notre phrase, écrite d'après le texte arabe : Turath, {}", "https://app.turath.io/book/{}"),
    "D": ("The Daily Practices of the Prophet, page {} du fichier", "https://d1.islamhouse.com/data/en/ih_books/single/en-almenah-al3aleah.pdf"),
}

# ───────── Le sens de chaque parole : (la phrase, sa source) ─────────
SENS = {
    "bismillah": ("In the name of Allah", "H 8"),
    "attestation-1": ("I bear witness that none is worthy of worship except Allah, alone, with no partner", "H 15, L 6"),
    "attestation-2": ("And I bear witness that Muhammad is His servant and His Messenger", "L 13"),
    "tawwabin": ("O Allah, make me one of those who constantly repent, and one of those who constantly purify themselves", "H 9"),
    "takbir": ("Allah is the Greatest", "L 3"),
    "ouverture-1": ("Glory and praise be to You, O Allah. Blessed is Your name", "L 6"),
    "ouverture-2": ("Exalted is Your majesty, and none is worthy of worship except You", "L 6"),
    "refuge": ("I seek refuge with Allah from Satan, the accursed", "L 6"),
    "basmala": ("In the name of Allah, the Most Compassionate, the Most Merciful", "L 6"),
    "amin": ("O Allah, answer our supplication", "D 79"),
    "ruku": ("Glory be to my Lord, the Most Great", "L 7, Q 56/74"),
    "leve": ("Allah hears whoever praises Him", "H 18"),
    "louange": ("Our Lord, to You belongs all praise", "L 8"),
    "sujud": ("Glory be to my Lord, the Most High", "L 9"),
    "pardon": ("My Lord, forgive me", "H 20"),
    "tachahhoud-1": ("All greetings, prayers and good things are for Allah", "L 13"),
    "tachahhoud-2": ("Peace be upon you, O Prophet, and the mercy of Allah and His blessings", "I 98031"),
    "tachahhoud-3": ("Peace be upon us, and upon the righteous servants of Allah", "L 13"),
    "tachahhoud-4": ("I bear witness that none is worthy of worship except Allah, and I bear witness that Muhammad is His servant and His Messenger", "I 98031, L 13"),
    "salat-1": ("O Allah, send Your grace upon Muhammad and upon the family of Muhammad", "E 5377"),
    "salat-2": ("As You sent Your grace upon Ibrahim and upon the family of Ibrahim; indeed, You are worthy of praise, full of glory", "E 5377, I 98031"),
    "salat-3": ("And bless Muhammad and the family of Muhammad", "E 5377"),
    "salat-4": ("As You blessed Ibrahim and the family of Ibrahim; indeed, You are worthy of praise, full of glory", "E 5377, I 98031"),
    "salut": ("Peace be upon you, and the mercy of Allah", "L 13"),
    "inv-1": ("In the name of Allah", "H 69"),
    "inv-2": ("In the name of Allah, at its beginning and at its end", "H 69"),
    "inv-3": ("Praise be to Allah", "E 5798"),
    "inv-4": ("Peace be upon you, and the mercy of Allah and His blessings", "E 3587"),
    "inv-5": ("Praise be to Allah", "E 3433"),
    "inv-6": ("May Allah have mercy on you", "E 3433"),
    "inv-7": ("May Allah guide you and set your affairs right", "H 77"),
    "inv-8": ("May Allah reward you with goodness", "H 87"),
    "inv-9": ("Praise be to Allah, who gave us life after He caused us to die, and to Him is the resurrection", "H 1"),
    "inv-10": ("In Your name, O Allah, I die and I live", "H 28"),
    "inv-11": ("O Allah, I seek refuge with You from the male and female devils", "H 6"),
    "inv-12": ("I seek Your forgiveness", "H 7"),
    "inv-13": ("In the name of Allah, I place my trust in Allah; there is no power and no strength except through Allah", "H 10, L 14"),
    "inv-14": ("In the name of Allah", "H 11"),
    "inv-15": ("O Allah, open for me the doors of Your mercy", "H 13"),
    "inv-16": ("O Allah, I ask You for Your favour", "H 14"),
    "inv-17": ("I seek refuge with Allah from Satan, the accursed", "H 82"),
    "inv-18": ("My Lord, have mercy upon them, as they raised me when I was small", "Q 17/24"),
    "inv-19": ("My Lord, increase me in knowledge", "Q 20/114"),
    "inv-20": ("The thirst is gone, the veins are moist, and the reward is certain, if Allah wills", "T 1726?page=3159"),
    "inv-21": ("No harm; may it purify you, if Allah wills", "T 735?page=5599"),
    "inv-22": ("Glory and praise be to You, O Allah. I bear witness that none is worthy of worship except You. I ask for Your forgiveness and I turn to You in repentance", "T 1435?page=5662"),
    "inv-23": ("O Allah, by You we reach the morning, and by You we reach the evening. By You we live, by You we die, and to You is the resurrection", "T 1726?page=6929"),
    "inv-24": ("O Allah, by You we reach the evening, and by You we reach the morning. By You we live, by You we die, and to You is the final return", "T 1198?page=5345"),
    "inv-25": ("Glory and praise be to Allah", "T 31307?page=64"),
    "inv-27": ("In the name of Allah. With His name, nothing on earth or in the sky can cause harm. He is the All-Hearing, the All-Knowing", "T 1726?page=6949"),
    "inv-28": ("I seek refuge in the perfect words of Allah from the evil of what He has created", "T 31307?page=125"),
    "inv-29": ("O Allah, I ask You for knowledge that benefits, provision that is good, and deeds that are accepted", "T 1198?page=1189"),
    "inv-30": ("O Allah, You are my Lord. None is worthy of worship except You. You created me, and I am Your servant", "T 735?page=9538"),
    "inv-31": ("I keep to Your covenant and Your promise as best I can. I seek refuge with You from the evil I have done", "T 735?page=9538"),
    "inv-32": ("I acknowledge Your favour upon me, and I acknowledge my sin. Forgive me, for no one forgives sins except You", "T 735?page=9538"),
    "inv-33": ("O Allah, make it a rain that benefits", "T 31307?page=105"),
    "inv-34": ("Glory be to the One who placed this at our service; we could never have done it ourselves", "Q 43/13"),
    "inv-35": ("And to our Lord we will surely return", "Q 43/14"),
    "inv-36": ("We belong to Allah, and to Him we will return", "Q 2/156"),
    "chahada-1": ("I bear witness that none is worthy of worship except Allah", "T 1726?page=673"),
    "chahada-2": ("I bear witness that Muhammad is the Messenger of Allah", "T 1726?page=673"),
    "hayya-1": ("Come to prayer", "T 1726?page=673"),
    "hayya-2": ("Come to success", "T 1726?page=673"),
    "aube": ("Prayer is better than sleep", "T 1726?page=674"),
    "tahlil": ("None is worthy of worship except Allah", "T 1726?page=673"),
    "hawla": ("There is no power and no strength except through Allah", "T 1727?page=796"),
    "iqama": ("The prayer is about to begin", "T 1726?page=673"),
    "apres-1": ("O Allah, Lord of this perfect call and of the prayer about to be performed", "T 735?page=7003"),
    "apres-2": ("Grant Muhammad al-wasîla and al-fadîla, and raise him to the praised station that You promised him", "T 735?page=7003"),
    "astaghfir": ("I ask Allah for forgiveness", "T 1727?page=1275"),
    "paix-1": ("O Allah, You are Peace, and peace comes from You", "T 1727?page=1275"),
    "paix-2": ("Blessed are You, full of majesty and generosity", "T 1727?page=1275"),
    "trente-trois": ("Glory be to Allah, praise be to Allah, and Allah is the Greatest", "T 1727?page=1293"),
    "cent-1": ("None is worthy of worship except Allah, alone, with no partner", "T 1727?page=1293"),
    "cent-2": ("His is the dominion and His is the praise, and He has power over all things", "T 1727?page=1293"),
}
# Nos mots s'ecartent de la traduction publiee, et le sens s'entend autrement : le directeur doit le savoir (en francais, sur sa page). Un mot plus simple, de meme sens, ne se note pas.
ECARTS = {
    "attestation-1": "Des traductions publiées écrivent « there is no god but Allah ». Nous écrivons « none is worthy of worship except Allah » : c'est le sens exact, comme en français.",
}

# ───────── Les pages, dans l'ordre : (moment, geste, ce qu'on dit en changeant de position, une precision) ─────────
L, S = "Raise your hands and say:", "Without raising your hands, say:"
PAGES = {
    "ablutions": [
        ("At the start", "Make your intention in your heart, without saying it. Then say:", None, "First, remove anything that stops water from reaching your skin, such as nail polish or glue."),
        ("The hands", "Wash your hands, up to the wrists."),
        ("The mouth and nose", "Take water in your right hand. Rinse your mouth, then sniff water into your nose. Blow it out with your left hand."),
        ("The face", "Wash your whole face: from the top of your forehead to your chin, and from ear to ear."),
        ("The arms", "Wash your right arm, from your fingertips to your elbow, elbow included."),
        ("The arms", "Then wash your left arm, in the same way."),
        ("The head", "Wipe your whole head with wet hands: from your forehead to where your hair ends at the back, then to the front again."),
        ("The ears", "Wipe your ears with your wet fingers, inside and behind."),
        ("The feet", "Wash your right foot, heel and ankle included."),
        ("The feet", "Then wash your left foot, in the same way."),
        ("At the end", "When you have finished, say:"),
        ("At the end", "Then continue:"),
        ("At the end", "Then say:"),
        ("In order", "Washing once is enough, if the water has reached the whole part; three times is best. Wipe the head and ears only once. Keep to this order, without a long break."),
    ],
    "priere": [
        ("The adhan", "The adhan announces the time of prayer. When you hear it, stop and repeat each phrase.", None, "A man or a boy makes the call: standing, facing the qiblah, a finger in each ear, in a loud voice. Women and girls do not call; they repeat, like everyone who hears it."),
        ("The adhan", "He says:"),
        ("The adhan", "Then he says:"),
        ("The adhan", "Then he says:"),
        ("The adhan", "He turns his head to the right, without moving his body, and says:"),
        ("The adhan", "He turns his head to the left, and says:"),
        ("The adhan", "At dawn only, he adds:"),
        ("The adhan", "Then again:"),
        ("The adhan", "And he ends with:"),
        ("The whole adhan", "Fifteen phrases, in this order."),
        ("When you hear it", "Repeat each phrase. But after “Hayya 'ala-s-salâh” and “Hayya 'ala-l-falâh”, say:"),
        ("When it is over", "Send blessings upon the Prophet \uFDFA, as in the last sitting of the prayer. Then say:"),
        ("When it is over", "Then continue:", None, "Al-wasila and al-fadila: a very high rank, in Paradise."),
        ("The iqamah", "The iqamah announces that the prayer is about to begin. It is said standing, faster than the adhan.", None, "A woman or a girl starts her prayer without adhan or iqamah."),
        ("The iqamah", "Only one phrase is new:"),
        ("The whole iqamah", "Eleven phrases, in this order."),
        ("Standing", "Stand facing the Kaaba. Make your intention in your heart, without saying it."),
        ("Standing", "Raise your hands to the level of your shoulders or your ears, and say:"),
        ("Standing", "Place your right hand over your left hand, on your chest. Say quietly:"),
        ("Standing", "Then continue:"),
        ("Standing", "Then say quietly:"),
        ("Standing", "Then say quietly:"),
        ("Standing", "In every unit (rak'ah), recite Al-Fatiha. When you finish it, say:", None, "Aloud if you recite aloud; if not, quietly."),
        ("Standing", "In the first two units, recite another surah after Al-Fatiha."),
        ("Bowing", "Bow: back straight, head level with your back, hands on your knees, fingers spread. Say:", L),
        ("Rising", "Stand back up, raising your hands. The imam, or anyone praying alone, says:"),
        ("Rising", "Standing, hands on the chest, everyone says:"),
        ("Prostration", "Prostrate, with seven parts of your body on the ground: your forehead with your nose, both hands, both knees, and the toes of both feet. Say:", S),
        ("Sitting", "Sit on your left foot, with your right foot upright and your hands on your thighs. Say:", S),
        ("Prostration", "Prostrate a second time. Say:", S),
        ("The second unit", "Stand up, and do the same again, starting from Al-Fatiha.", S),
        ("The tashahhud", "After the second unit, sit. Close your right hand and point with your index finger, to show that Allah is One. Your left hand stays on your thigh. Say:", S),
        ("The tashahhud", "Then continue:"),
        ("The tashahhud", "Then continue:"),
        ("The tashahhud", "Finish with the testimony of faith:"),
        ("The remaining units", "In a prayer of three or four units, stand up after the first tashahhud. Raise your hands and say:", None, "In the remaining units, recite only Al-Fatiha; the actions do not change."),
        ("The last sitting", "In the last sitting, say the tashahhud, then send blessings upon the Prophet \uFDFA:"),
        ("The last sitting", "Then continue:"),
        ("The last sitting", "Then continue:"),
        ("The last sitting", "Finish with:"),
        ("The salam", "Turn your head to the right, and say:"),
        ("The salam", "Then turn your head to the left, and say it again:"),
        ("After the prayer", "After the salam, stay seated, facing the Kaaba. Say:"),
        ("After the prayer", "Then continue:", None, "“Peace”, As-Salâm, is a name of Allah."),
        ("After the prayer", "Then continue:"),
        ("After the prayer", "Count on your fingers. Say:"),
        ("After the prayer", "And once, to make a hundred:"),
        ("After the prayer", "Then continue:"),
        ("After the prayer", "Recite Al-Ikhlas, Al-Falaq and An-Nas, once each.", None, "After the dawn and sunset prayers, three times is better."),
        ("Prostration of recitation", "Fifteen verses of the Quran call for a prostration. The Mushaf marks them with this sign: ۩. The reader prostrates, and so does anyone listening."),
        ("Prostration of recitation", "Wherever you are, sitting or standing, say:", None, "Then prostrate, once only."),
        ("Prostration of recitation", "While prostrating, say:", None, "Once is enough."),
        ("Prostration of recitation", "Sit up without saying anything, and go on reading.", None, "During a prayer, say “Allâhu akbar” as you go down and as you come up."),
        ("Prostration of recitation", "It is a sunnah: you are rewarded for it, and there is no sin in leaving it. It is better with ablutions, facing the qiblah."),
        ("The five prayers", "Five prayers every day. Here is the number of units (rak'ahs) in each one."),
    ],
    "invocations": [
        ("At the table", "Before eating or drinking, say:"),
        ("At the table", "If you forgot to say “Bismillâh” at the start, say:"),
        ("At the table", "After eating or drinking, say:"),
        ("At the table", "When you break your fast, say:"),
        ("With others", "When you meet someone, say:"),
        ("With others", "When you sneeze, say:"),
        ("With others", "When someone sneezes and says “Al-hamdu lillâh”, reply:", None, "To a woman or a girl, say:"),
        ("With others", "Then the person who sneezed answers:"),
        ("With others", "To thank someone, say:", None, "To a woman or a girl, say:"),
        ("With others", "When you visit someone who is ill, say:"),
        ("With others", "Before you part, say:"),
        ("Waking and sleeping", "When you wake up, say:"),
        ("Waking and sleeping", "Before you go to sleep, say:"),
        ("At home", "Before you go into the bathroom, say:"),
        ("At home", "When you come out of the bathroom, say:"),
        ("At home", "When you leave the house, say:"),
        ("At home", "When you come home, say:", None, "Then greet the people who are there."),
        ("Morning and evening", "In the morning, say:"),
        ("Morning and evening", "In the evening, say:"),
        ("Morning and evening", "Morning and evening, say:"),
        ("Morning and evening", "Morning and evening, recite Al-Ikhlas, Al-Falaq and An-Nas."),
        ("Morning and evening", "Morning and evening, say:"),
        ("Morning and evening", "In the evening, say:"),
        ("Morning and evening", "After the dawn prayer, say:"),
        ("Morning and evening", "Morning and evening, ask for forgiveness:"),
        ("Morning and evening", "Then say:"),
        ("Morning and evening", "Finish with:"),
        ("At the mosque", "When you enter the mosque, say:"),
        ("At the mosque", "When you leave the mosque, say:"),
        ("Out and about", "When it rains, say:"),
        ("Out and about", "When you travel, say “Allâhu akbar” three times, then:"),
        ("Out and about", "Then continue:"),
        ("From the heart", "When you feel anger rising, say:"),
        ("From the heart", "For your parents, say:"),
        ("From the heart", "To ask for knowledge, say:"),
        ("From the heart", "When something bad happens, say:"),
    ],
}
TITRES = {"ablutions": "Ablutions", "priere": "Prayer", "invocations": "Supplications"}
UNITES = ["Dawn", "Midday", "Afternoon", "Sunset", "Night"]


def sources(codes):
    """Le nom et l'adresse de chaque source : « H 15, L 6 » → le chapitre 15 du recueil, le point 6 du livret."""
    return [[SOURCES[k][0].format(n.replace("/", ":")), SOURCES[k][1].format(n)] for k, n in (c.split(" ") for c in codes.split(", "))]


def ecrire(livres, paroles, unites):
    """Les phrases anglaises, verifiees une a une contre les pages : rien ne manque, rien n'est en trop, et rien n'est reste en francais."""
    assert set(SENS) == set(paroles), ("un sens manque, ou est en trop", set(SENS) ^ set(paroles))
    assert set(ECARTS) <= set(SENS) and len(UNITES) == len(unites)
    R = {n: dict(sens=s, sources=sources(c), **({"ecart": ECARTS[n]} if n in ECARTS else {})) for n, (s, c) in SENS.items()}
    B = {}
    for livre, P in PAGES.items():
        Fr = livres[livre]["pages"]
        assert len(P) == len(Fr), (livre, len(P), len(Fr))
        X = []
        for i, ((moment, geste, *reste), f) in enumerate(zip(P, Fr), 1):
            passage, note = (*reste, None, None)[:2]; ou = f"{livre}, page {i}"
            assert geste.endswith(":" if "parole" in f else "."), (ou, geste)          # une parole suit, ou non
            assert bool(passage) == ("passage" in f) and bool(note) == ("note" in f), (ou, "la phrase dite en changeant de position, ou la precision")
            assert i == 1 or (P[i - 2][0] == moment) == (Fr[i - 2]["moment"] == f["moment"]), (ou, "le moment change ailleurs qu'en francais")
            X.append(dict(moment=moment, geste=geste, **({"passage": passage} if passage else {}), **({"note": note} if note else {})))
        B[livre] = dict(titre=TITRES[livre], pages=X)
    for t in [x["sens"] for x in R.values()] + [v for b in B.values() for p in b["pages"] for v in p.values()] + UNITES + list(TITRES.values()):
        # l'ecriture anglaise : pas de blanc devant « : », pas de guillemets francais, pas d'accent hors des noms arabes, pas de tiret long
        assert not re.search(r"\s[:;?!]|[«»—–]|[éèêëàùçœ]|\"|  ", t), t
    return dict(paroles=R, livres=B, unites=UNITES)
