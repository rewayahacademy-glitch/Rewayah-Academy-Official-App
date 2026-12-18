// OUVERTURE-HORS-LIGNE (directeur, 30/11/2026) : un seul service worker,
// `web/push_worker.js`, porte le push ET garde le code de l'application sur
// l'appareil (docs/current/OUVERTURE-HORS-LIGNE.md). Ces tests lisent ses
// fichiers et rejouent son harnais (`test/web/worker_ouverture_harnais.mjs` :
// le vrai worker dans un environnement de service worker simule), quand Node
// 18 ou plus est present.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final String worker = File('web/push_worker.js').readAsStringSync();
  final String client = File('web/push_client.js').readAsStringSync();
  final String arret = File('web/push_worker_arret.js').readAsStringSync();

  test('un seul worker : push_client.js inscrit push_worker.js a la portee '
      '« ./ », et rien d\'autre n\'inscrit de worker', () {
    expect(client, contains("var WORKER = 'push_worker.js';"));
    expect(client, contains("var PORTEE = './';"));
    // inscrire() (push : garde le worker deja inscrit) et preparerOuverture()
    // (une adresse par version : push_worker.js?v=...&m=...), meme fichier,
    // meme portee.
    final List<String> inscriptions = RegExp(
      r'serviceWorker\.register\(([^)]*)\)',
    ).allMatches(client).map((RegExpMatch m) => m.group(1)!).toList();
    expect(inscriptions, <String>[
      'adresseWorker || WORKER, { scope: PORTEE }',
      'adresseWorker, { scope: PORTEE }',
    ]);
    expect(
      client,
      contains("adresseWorker = WORKER + '?v=' + encodeURIComponent(v)"),
    );
    // Le push reconnait le worker avec ou sans adresse versionnee.
    expect(client, contains(r'/push_worker\.js(\?|$)/.test('));
    expect(client, isNot(contains(r'/push_worker\.js$/')));
    for (final String f in <String>[
      'web/index.html',
      'web/flutter_bootstrap.js',
    ]) {
      expect(
        File(f).readAsStringSync(),
        isNot(contains('serviceWorker.register')),
        reason: f,
      );
    }
    expect(
      File('web/flutter_bootstrap.js').readAsStringSync(),
      isNot(contains('serviceWorkerSettings')),
    );
  });

  test('chaque version se range pendant l\'installation du worker', () {
    expect(
      worker,
      contains('event.waitUntil(preparer(moteurDeLAdresse(), true)'),
    );
    expect(worker, contains('function recoder('));
  });

  test('l\'inscription attend la premiere image de Flutter', () {
    expect(client, contains("window.addEventListener('flutter-first-frame'"));
    expect(
      client,
      contains('setTimeout(preparerOuverture, DELAI_PREPARATION)'),
    );
  });

  test('le worker ne lit ni n\'ecrit rien du compte', () {
    // Le code seul : les commentaires peuvent nommer ce qu'il ne fait pas.
    String code(String source) => source
        .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
        .replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');
    final String codeWorker = code(worker);
    final String codeArret = code(arret);
    for (final String interdit in <String>[
      'localStorage',
      'sessionStorage',
      'indexedDB',
      'cookie',
      'importScripts',
      'eval(',
      'new Function',
    ]) {
      expect(codeWorker, isNot(contains(interdit)), reason: interdit);
      expect(codeArret, isNot(contains(interdit)), reason: interdit);
    }
  });

  test('filtre : GET seulement, meme origine, ni Range ni Authorization', () {
    expect(worker, contains("if (requete.method !== 'GET') return;"));
    expect(
      worker,
      contains('if (url.origin !== self.location.origin) return null;'),
    );
    expect(
      worker,
      contains(
        "requete.headers.has('range') || requete.headers.has('authorization')",
      ),
    );
  });

  test('ses caches portent son prefixe, jamais celui du moteur des livres', () {
    expect(worker, contains("var PREFIXE = 'rewayah-ouverture-';"));
    expect(arret, contains("n.indexOf('rewayah-ouverture-') === 0"));
    // Le moteur des livres (PR 771) garde ses polices sous « rewayah-livres-v1 ».
    expect('rewayah-livres-v1'.startsWith('rewayah-ouverture-'), isFalse);
    // Toute suppression d'un cache passe par un filtre sur ce prefixe.
    final List<String> lignes = worker.split('\n');
    for (int i = 0; i < lignes.length; i++) {
      if (!lignes[i].contains('caches.delete(')) continue;
      final String contexte = lignes
          .sublist(i < 6 ? 0 : i - 6, i + 1)
          .join('\n');
      expect(
        contexte.contains('estCacheAMoi') ||
            contexte.contains('PREFIXE_VERSION') ||
            contexte.contains('nomCache('),
        isTrue,
        reason: 'ligne ${i + 1} : ${lignes[i].trim()}',
      );
    }
  });

  test('les pages du site public ne passent jamais par le worker', () {
    final String langues = File('site-public/langues.py').readAsStringSync();
    final RegExpMatch? noms = RegExp(
      r'^NOMS = \{([^}]*)\}',
      multiLine: true,
    ).firstMatch(langues);
    expect(noms, isNotNull);
    final Iterable<String> codes = RegExp(r'"([a-z]{2})":')
        .allMatches(noms!.group(1)!)
        .map((RegExpMatch m) => m.group(1)!);
    expect(codes, isNotEmpty);
    final RegExpMatch? racines = RegExp(r'var RACINES_SITE = \[([^\]]*)\]')
        .firstMatch(worker);
    expect(racines, isNotNull);
    for (final String code in <String>[
      ...codes,
      'langue',
      'robots.txt',
      'sitemap.xml',
      '.well-known',
    ]) {
      expect(racines!.group(1), contains("'$code'"), reason: code);
    }
  });

  test('l\'interrupteur doux est ouvert (mise en cache active)', () {
    expect(worker, contains('var MISE_EN_CACHE = true;'));
    expect(worker, contains('if (MISE_EN_CACHE) {'));
  });

  test('harnais du worker (Node) : routage, versions, hors ligne, morceaux, '
      'push, interrupteurs', () async {
    ProcessResult version;
    try {
      version = await Process.run('node', <String>['--version']);
    } on ProcessException {
      markTestSkipped('Node absent : harnais non rejoue ici.');
      return;
    }
    final int majeure =
        int.tryParse(
          RegExp(r'v(\d+)').firstMatch('${version.stdout}')?.group(1) ?? '',
        ) ??
        0;
    if (majeure < 18) {
      markTestSkipped('Node $majeure : il faut 18 ou plus.');
      return;
    }
    final ProcessResult r = await Process.run('node', <String>[
      'test/web/worker_ouverture_harnais.mjs',
    ]);
    expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
    expect('${r.stdout}', contains('TOUT VERT'));
  }, timeout: const Timeout(Duration(minutes: 2)));

  // H19-E (18/12/2026, rapport H19 enseignant S1-1) : l'alerte touchee alors
  // que l'application est ouverte arrive par l'historique ; la sonde de
  // push_client.js dit qu'elle vient d'ailleurs, pour que l'application
  // l'ouvre au lieu de la refuser comme un retour.
  test('H19-E : sonde de l\'historique (Node) : alerte touchee contre '
      'retour', () async {
    expect(client, contains("window.addEventListener('popstate'"));
    ProcessResult version;
    try {
      version = await Process.run('node', <String>['--version']);
    } on ProcessException {
      markTestSkipped('Node absent : harnais non rejoue ici.');
      return;
    }
    final int majeure =
        int.tryParse(
          RegExp(r'v(\d+)').firstMatch('${version.stdout}')?.group(1) ?? '',
        ) ??
        0;
    if (majeure < 18) {
      markTestSkipped('Node $majeure : il faut 18 ou plus.');
      return;
    }
    final ProcessResult r = await Process.run('node', <String>[
      'test/web/sonde_navigation_harnais.mjs',
    ]);
    expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
    expect('${r.stdout}', contains('TOUT VERT'));
  });
}
