// C6-CHARGEMENT, revue finale du 04/12/2026 (arbitrage du pilote, point 3) :
// l'ouverture HTML ne dit « erreur au demarrage » que si aucune image
// n'arrive ATTENTE_ERREUR_CODE apres `runApp` (signale par Dart), ou, sans ce
// signal, apres un plafond strictement superieur a AppDelais.demarrageMax ;
// et « Reessayer » ou « Recharger » ne rechargent jamais une adresse qui porte
// un lien de connexion deja consomme.
//
// Le vrai code de `web/index.html` est extrait et rejoue sous Node, avec une
// horloge et une adresse simulees, quand Node 18 ou plus est present.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';

String _bloc(String page, String debut, String fin) {
  final int i = page.indexOf(debut);
  expect(i, greaterThanOrEqualTo(0), reason: debut);
  final int j = page.indexOf(fin, i);
  expect(j, greaterThan(i), reason: fin);
  return page.substring(i, j + fin.length);
}

Future<bool> _nodePresent() async {
  try {
    final ProcessResult v = await Process.run('node', <String>['--version']);
    final int majeure =
        int.tryParse(
          RegExp(r'v(\d+)').firstMatch('${v.stdout}')?.group(1) ?? '',
        ) ??
        0;
    return majeure >= 18;
  } on ProcessException {
    return false;
  }
}

Future<Map<String, Object?>> _rejouer(String script) async {
  final Directory dossier = await Directory.systemTemp.createTemp('ouv');
  addTearDown(() => dossier.delete(recursive: true));
  final File f = File('${dossier.path}/s.js')..writeAsStringSync(script);
  final ProcessResult r = await Process.run('node', <String>[f.path]);
  expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
  return jsonDecode('${r.stdout}'.trim().split('\n').last)
      as Map<String, Object?>;
}

void main() {
  final String page = File('web/index.html').readAsStringSync();

  test('les constantes : 8 s apres runApp, un plafond au-dela de '
      'demarrageMax avec sa marge ; le meme nom de rappel des deux cotes', () {
    final int attente = int.parse(
      RegExp(r'var ATTENTE_ERREUR_CODE = (\d+);').firstMatch(page)!.group(1)!,
    );
    final int plafond = int.parse(
      RegExp(r'var PLAFOND_ERREUR_CODE = (\d+);').firstMatch(page)!.group(1)!,
    );
    expect(attente, 8000);
    // Au moins 10 s de marge au-dela du plus long appel du demarrage.
    expect(
      plafond,
      greaterThanOrEqualTo(AppDelais.demarrageMax.inMilliseconds + 10000),
    );
    expect(
      File('lib/core/vivant/entree/signal_lancement_web.dart')
          .readAsStringSync(),
      contains("@JS('window.rewayahLancement')"),
    );
    expect(page, contains('window.rewayahLancement = function () {'));
    // Chaque `runApp` du demarrage passe par le signal.
    final String main = File('lib/main.dart').readAsStringSync();
    expect(
      RegExp(r'^\s+runApp\(', multiLine: true).allMatches(main).length,
      1,
      reason: 'un seul runApp, dans _lancer',
    );
    expect(main, contains('signalerLancement();\n  runApp(app);'));
    // Les deux boutons de l'ouverture retirent le lien avant de recharger.
    expect(
      page,
      contains(
        "getElementById('ouverture-reessayer').addEventListener('click', "
        'rechargerSansLien);',
      ),
    );
    expect(
      page,
      contains(
        "getElementById('ouverture-recharger').addEventListener('click', "
        'rechargerSansLien);',
      ),
    );
  });

  test(
    'erreur du code pendant l attente de Supabase : aucun echec avant '
    'runApp ; echec 8 s apres runApp sans image ; plafond sans runApp',
    () async {
      if (!await _nodePresent()) {
        markTestSkipped('Node absent : harnais non rejoue ici.');
        return;
      }
      final String bloc = _bloc(page, 'var ATTENTE_ERREUR_CODE', '}, true);');
      final String script =
          '''
let maintenant = 0;
let minuteries = [];
function setTimeout(f, ms) { minuteries.push({ t: maintenant + ms, f }); }
function avancer(ms) {
  const fin = maintenant + ms;
  for (;;) {
    minuteries.sort((a, b) => a.t - b.t);
    const m = minuteries[0];
    if (!m || m.t > fin) break;
    minuteries.shift();
    maintenant = m.t;
    m.f();
  }
  maintenant = fin;
}
function scenario(lancement, image) {
  maintenant = 0; minuteries = [];
  const ecoute = {};
  const window = { addEventListener(n, f) { ecoute[n] = f; } };
  const etat = { echec: false, premiereImage: false, cause: null,
    echouer(c) { if (etat.echec || etat.premiereImage) return;
      etat.echec = true; etat.cause = c; etat.quand = maintenant; } };
  $bloc
  ecoute.error({ filename: 'https://app.example/main.dart.js' });
  const res = {};
  if (lancement !== null) { avancer(lancement); window.rewayahLancement(); }
  if (image !== null) { avancer(image - maintenant); etat.premiereImage = true; }
  avancer(60000);
  return { echec: etat.echec, quand: etat.quand ?? null };
}
console.log(JSON.stringify({
  // L'echange du code dure 9,5 s, puis runApp et l'image : aucun echec.
  lent: scenario(9500, 9600),
  // runApp a 9,5 s, aucune image : echec 8 s apres runApp.
  sansImage: scenario(9500, null),
  // Le code s'arrete avant runApp : echec au plafond.
  sansLancement: scenario(null, null),
}));
''';
      final Map<String, Object?> r = await _rejouer(script);
      expect(r['lent'], <String, Object?>{'echec': false, 'quand': null});
      expect(r['sansImage'], <String, Object?>{'echec': true, 'quand': 17500});
      final Map<String, Object?> sans =
          r['sansLancement']! as Map<String, Object?>;
      expect(sans['echec'], isTrue);
      expect(
        sans['quand']! as int,
        greaterThan(AppDelais.demarrageMax.inMilliseconds),
      );
    },
  );

  test(
    '« Reessayer » : apres runApp, le lien de connexion consomme est retire de '
    'l adresse, l arrivee par l invitation garde son code',
    () async {
      if (!await _nodePresent()) {
        markTestSkipped('Node absent : harnais non rejoue ici.');
        return;
      }
      final String fonction = _bloc(
        page,
        'function rechargerSansLien() {',
        '        location.reload();\n      }',
      );
      final String script =
          '''
function essai(href, lancee = true) {
  let adresse = href; let recharge = false;
  const etat = { lancee };
  const window = {
    get location() { return { href: adresse }; },
    history: { state: null, replaceState(_, __, u) { adresse = u; } },
  };
  const location = { reload() { recharge = true; } };
  $fonction
  rechargerSansLien();
  return { adresse, recharge };
}
console.log(JSON.stringify({
  pkce: essai('https://app.example/connexion?code=abc&mode=connexion'),
  jeton: essai('https://app.example/connexion?token_hash=x&type=magiclink'),
  implicite: essai('https://app.example/accueil#access_token=x&refresh_token=y'),
  echec: essai('https://app.example/connexion?error=a&error_code=b&error_description=c'),
  invitation: essai('https://app.example/connexion?mode=creer&invitation=1&code=INV'),
  retourInvite: essai('https://app.example/?invitation=1&code_invitation=INV&code=pkce'),
  invitationAilleurs: essai('https://app.example/?invitation=1&code=pkce'),
  simple: essai('https://app.example/accueil'),
  // Avant runApp (attente longue, ou echec « fichier ») : l'echange du code
  // n'a pas ete tente, l'adresse est rechargee telle quelle.
  lentAvantLancement: essai('https://app.example/?code=abc', false),
  fichierAvantLancement: essai('https://app.example/connexion?token_hash=x&type=magiclink', false),
  // Contre-epreuve : la meme adresse apres runApp perd son code.
  lentApresLancement: essai('https://app.example/?code=abc', true),
}));
''';
      final Map<String, Object?> r = await _rejouer(script);
      Map<String, Object?> v(String k) => r[k]! as Map<String, Object?>;
      for (final String k in r.keys) {
        expect(v(k)['recharge'], isTrue, reason: k);
      }
      expect(
        v('pkce')['adresse'],
        'https://app.example/connexion?mode=connexion',
      );
      expect(v('jeton')['adresse'], 'https://app.example/connexion');
      expect(v('implicite')['adresse'], 'https://app.example/accueil');
      expect(v('echec')['adresse'], 'https://app.example/connexion');
      expect(
        v('invitation')['adresse'],
        'https://app.example/connexion?mode=creer&invitation=1&code=INV',
      );
      // Retour du lien de connexion d'un enseignant invite : le `code` de
      // Supabase part, celui de l'invitation (`code_invitation`) reste.
      expect(
        v('retourInvite')['adresse'],
        'https://app.example/?invitation=1&code_invitation=INV',
      );
      // `invitation=1` hors de l'arrivee par le courriel : le code part.
      expect(
        v('invitationAilleurs')['adresse'],
        'https://app.example/?invitation=1',
      );
      expect(v('simple')['adresse'], 'https://app.example/accueil');
      expect(
        v('lentAvantLancement')['adresse'],
        'https://app.example/?code=abc',
      );
      expect(
        v('fichierAvantLancement')['adresse'],
        'https://app.example/connexion?token_hash=x&type=magiclink',
      );
      expect(v('lentApresLancement')['adresse'], 'https://app.example/');
    },
  );

  test('attente longue (30 s) : une seule phrase, celle de la scene '
      'Flutter dans le meme etat (hors ligne : « Vous etes hors ligne »), '
      'dans les cinq langues ; ni barre ni phrase d ouverture', () async {
    if (!await _nodePresent()) {
      markTestSkipped('Node absent : harnais non rejoue ici.');
      return;
    }
    final String bloc = _bloc(page, '      var L = arabe ? {', '      };\n');
    final String fonction = _bloc(
      page,
      'function direLent() {',
      'annonce.textContent = texte;\n      }',
    );
    final String script =
        '''
function essai(langue, enLigne) {
  const arabe = langue === 'ar';
  const span = { textContent: '' };
  const annonce = { textContent: '' };
  const ouverture = { classList: { contains(c) { return c === 'lent'; } } };
  const document = { getElementById() { return span; } };
  const navigator = { onLine: enLigne };
  $bloc
  $fonction
  direLent();
  return [span.textContent, annonce.textContent];
}
const r = {};
for (const l of ['fr', 'en', 'ar', 'es', 'pt']) {
  r[l + '-en-ligne'] = essai(l, true);
  r[l + '-hors-ligne'] = essai(l, false);
}
console.log(JSON.stringify(r));
''';
    final Map<String, Object?> r = await _rejouer(script);
    for (final String l in <String>['fr', 'en', 'ar', 'es', 'pt']) {
      final Map<String, Object?> i18n = jsonDecode(
        File('assets/i18n/$l.i18n.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final String lent =
          (i18n['chargementPraxis']! as Map<String, Object?>)['lent']!
              as String;
      final String horsLigne =
          (((i18n['commun']! as Map<String, Object?>)['etats']!
                      as Map<String, Object?>)['horsLigne']!
                  as Map<String, Object?>)['titre']!
              as String;
      // La phrase dite et la phrase annoncee au lecteur d'ecran.
      expect(r['$l-en-ligne'], <String>[lent, lent], reason: l);
      expect(r['$l-hors-ligne'], <String>[horsLigne, horsLigne], reason: l);
    }
    // Avant tout script, le HTML porte deja la phrase en ligne, seule dans
    // son bloc, suivie de « Recharger » (mots-rewayah) : aucun titre en plus.
    final String blocLent = _bloc(
      page,
      '<div class="ouverture-lent">',
      '</div>',
    );
    expect(
      blocLent,
      contains(
        '<p id="ouverture-lent-phrase" data-ar="الفتح يستغرق وقتًا أطول من '
        'المعتاد" data-en="Opening is taking longer than usual" '
        'data-es="Tarda en abrirse más de lo habitual" '
        'data-pt="Está a demorar a abrir mais do que o habitual">Ouverture '
        "plus longue que d'habitude</p>",
      ),
    );
    expect(blocLent, isNot(contains('<strong')));
    expect(RegExp('<p').allMatches(blocLent).length, 1);
    expect(
      blocLent,
      contains(
        'data-ar="إعادة التحميل" data-en="Reload" data-es="Recargar" '
        'data-pt="Recarregar">Recharger</button>',
      ),
    );
    // Ni la barre ni la phrase d'ouverture pendant l'attente longue.
    expect(
      page,
      contains(
        '#ouverture.lent .ouverture-barre, #ouverture.lent .ouverture-phrase '
        '{ display: none; }',
      ),
    );
    expect(
      page,
      contains(
        "          ouverture.classList.add('lent');\n          direLent();",
      ),
    );
  });
}
