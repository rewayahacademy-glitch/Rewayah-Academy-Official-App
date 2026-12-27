# La salle, l'enseignant, des gestes au hasard (tourner, partager, cacher, montrer, ranger, attendre), un moteur dont
# chaque reponse arrive tard, en desordre ou en refus, et le Coran lent. A chaque geste : ce que l'ecran dit de la classe
# est-il vrai ? Ecrit test/features/zz_hasard_test.dart dans l'application, le joue, l'efface toujours.
#   APP=<dossier de l'application> python3 parties-au-hasard.py <parties> <gestes> [premiere partie]
# Flutter doit etre dans le PATH. Le moteur imite dit ses refus ; le vrai (`livekit_session_provider.dart`) ne les dit
# pas : il renvoie la page au retour de la connexion.
import os, subprocess, sys, re
R=os.path.join(os.environ['APP'],''); env=dict(os.environ)
GRAINES=int(sys.argv[1]) if len(sys.argv)>1 else 40; PAS=int(sys.argv[2]) if len(sys.argv)>2 else 40; DE=int(sys.argv[3]) if len(sys.argv)>3 else 0
s=open(R+'test/features/salle_partage_generique_test.dart',encoding='utf8').read()
s=s.replace("import 'dart:convert';","import 'dart:convert';\nimport 'dart:math';",1)
s=s.replace("Future<FauxMoteurSalle> _monter(","""class _CoranRetenu extends PositionRepriseAbsente {
  @override
  Future<int?> pageDeLaClasse(String groupeId) async => 42;
  @override
  Future<int?> pageDeLaSeance(String sessionId) async => 42;
}

/// Chaque envoi se voit tout de suite chez l'enseignant, et attend sa reponse a lui.
class _MoteurHasard extends FauxMoteurSalle {
  final List<(ContenuPresente, Completer<void>)> enVol = <(ContenuPresente, Completer<void>)>[];
  ContenuPresente? classe; // ce que les eleves ont vraiment
  DateTime? cacherRefuse; // deja dans main : « Cacher » refuse, la classe voit encore la page
  int coran = 0;
  @override
  Future<void> presenterContenu(ContenuPresente contenu) async {
    contenusPresentesDemandes.add(contenu);
    publierContenu(contenu);
    if (contenu.estCoran && !contenu.estRetire) coran++;
    final Completer<void> c = Completer<void>();
    enVol.add((contenu, c));
    await c.future;
  }
  void repondre(int i, {bool refus = false}) {
    final (ContenuPresente contenu, Completer<void> c) = enVol.removeAt(i);
    if (contenu.estRetire && refus) { if (cacherRefuse == null || contenu.emisLe.isAfter(cacherRefuse!)) cacherRefuse = contenu.emisLe; } else if (!refus && cacherRefuse != null && contenu.emisLe.isAfter(cacherRefuse!)) { cacherRefuse = null; }
    if (refus) { c.completeError(Exception('refus')); return; }
    if (classe == null || !contenu.emisLe.isBefore(classe!.emisLe)) classe = contenu;
    c.complete();
  }
}

Future<FauxMoteurSalle> _monter(""",1)
s=s.replace("  ThemeMode theme = ThemeMode.light,\n}) async {\n  // Une salle neuve","  ThemeMode theme = ThemeMode.light,\n  FauxMoteurSalle? fourni,\n}) async {\n  // Une salle neuve",1).replace("  final FauxMoteurSalle moteur = FauxMoteurSalle();\n  await tester.pumpWidget(\n    hoteCapture(\n      SallePage(key:","  final FauxMoteurSalle moteur = fourni ?? FauxMoteurSalle();\n  await tester.pumpWidget(\n    hoteCapture(\n      SallePage(key:",1)
i=s.index("    testWidgets('une page du Coran qui tarde ne revient pas devant la classe '")
essai="""    for (int graine = %d; graine < %d; graine++) {
      testWidgets('ZZ hasard $graine', (WidgetTester tester) async {
        final Random h = Random(graine);
        final SupportDeSalle demo = supportDemonstration(), autre = _autreDocument();
        final _CoranLent corpus = _CoranLent();
        final _MoteurHasard moteur = _MoteurHasard();
        await _monter(tester, role: 'teacher', taille: ordinateur, supports: <SupportDeSalle>[demo, autre], corpus: corpus, coran: _CoranRetenu(), fourni: moteur);
        final List<String> journal = <String>[];
        String nom(ContenuPresente? c) => c == null || c.estRetire ? 'rien' : '${c.support} ${c.page}';
        Future<void> pause([int ms = 40]) async { for (int k = 0; k < 6; k++) { await tester.pump(Duration(milliseconds: ms)); } }
        int toursMax = 0, dits = 0, enRoute = 0, quittes = 0;
        void verifier(String apres) {
          final Object? e = tester.takeException();
          if (e != null) fail('exception : $e\\n${journal.join(' | ')}');
          final String vrai = nom(moteur.classe);
          for (final Element x in find.textContaining(RegExp(r'La classe voit la page \\d+')).evaluate()) {
            final String dit = (x.widget as Text).data!; final int n = int.parse(RegExp(r'\\d+').firstMatch(dit)!.group(0)!);
            dits++;
            final String titreClasse = moteur.contenusPresentesDemandes.last.estCoran ? 'Coran' : moteur.contenusPresentesDemandes.last.support == autre.id ? autre.titre : demo.titre;
            final bool ailleurs = !find.textContaining(RegExp(r' · Page \\d+')).evaluate().any((Element e) => (e.widget as Text).data!.startsWith(titreClasse));
            if (ailleurs) quittes++;
            if (moteur.classe == null || moteur.classe!.estRetire || moteur.classe!.page != n) fail('$apres : « $dit », mais la classe voit $vrai\\n${journal.join(' | ')}');
          }
          if (find.textContaining(t.salle.partage.envoi).evaluate().isNotEmpty) enRoute++;
          final bool cacher = find.text(t.salle.etagere.cacherPage).evaluate().isNotEmpty, amener = find.text(t.salle.partage.amener).evaluate().isNotEmpty;
          if (amener) fail('$apres : « Amener la classe ici » alors que l enseignant ne l a jamais quittee (classe : $vrai)\\n${journal.join(' | ')}');
          if (cacher && find.text(t.salle.etagere.montrerPage).evaluate().isNotEmpty) fail('$apres : cacher et montrer\\n${journal.join(' | ')}');
        }
        await _toucherCle(tester, 'bibliotheque-deplier-${demo.id}'); journal.add('partager demo');
        for (int pas = 0; pas < %d; pas++) {
          String quoi;
          switch (h.nextInt(22)) {
            case < 8:
              final bool suivante = h.nextBool();
              final Finder f = find.bySemanticsLabel(RegExp(suivante ? t.salle.seance.pageSuivante : t.salle.seance.pagePrecedente));
              if (f.evaluate().isEmpty) continue;
              if (moteur.classe?.estCoran ?? false) { for (int p = 40; p < 60; p++) { if (h.nextInt(3) == 0) corpus.attendues.putIfAbsent(p, Completer<void>.new); } }
              await tester.tap(f.first, warnIfMissed: false); quoi = suivante ? '>' : '<';
            case < 10:
              final Finder f = find.text(h.nextBool() ? t.salle.etagere.cacherPage : t.salle.etagere.montrerPage);
              if (f.evaluate().isEmpty) continue;
              quoi = (f.evaluate().first.widget as Text).data!; await tester.tap(f.first, warnIfMissed: false);
            case < 12:
              final String id = <String>[demo.id, autre.id, 'coran'][h.nextInt(3)];
              final Finder f = find.byKey(ValueKey<String>('bibliotheque-deplier-$id'));
              if (f.evaluate().isEmpty) continue;
              await tester.ensureVisible(f); await tester.pump(); await tester.tap(f, warnIfMissed: false); quoi = 'partager $id';
            case < 13:
              final Finder f = find.text(t.commun.reessayer);
              if (f.evaluate().isEmpty) continue;
              await tester.tap(f.first, warnIfMissed: false); quoi = 'reessayer';
            case < 17:
              if (moteur.enVol.isEmpty) continue;
              final int k = h.nextInt(moteur.enVol.length); final bool refus = h.nextInt(5) == 0; quoi = '${refus ? 'refus' : 'reponse'} ${nom(moteur.enVol[k].$1)}';
              moteur.repondre(k, refus: refus);
            case < 19:
              final List<int> A = <int>[for (final MapEntry<int, Completer<void>> e in corpus.attendues.entries) if (!e.value.isCompleted) e.key];
              if (A.isEmpty) continue;
              final int p = A[h.nextInt(A.length)]; corpus.attendues[p]!.complete(); quoi = 'la page $p du Coran arrive';
            case < 21:
              final Finder f = find.text(t.salle.etagere.rangerDocument);
              if (f.evaluate().isEmpty) continue;
              await tester.ensureVisible(f.first); await tester.pump(); await tester.tap(f.first, warnIfMissed: false); await pause(80); quoi = 'ranger';
              final Finder oui = find.text(t.salle.partage.fermerConfirmer);
              if (oui.evaluate().isNotEmpty) { final bool accepte = h.nextInt(3) > 0; await tester.tap(accepte ? oui.first : find.text(t.commun.annuler).first, warnIfMissed: false); await pause(80); quoi = accepte ? 'fermer pour la classe' : 'ranger, puis annuler'; }
            default:
              await tester.pump(const Duration(seconds: 21)); quoi = '21 secondes';
          }
          journal.add(quoi); await pause(); journal.add('[parti ${nom(moteur.contenusPresentesDemandes.lastOrNull)}, classe ${nom(moteur.classe)}]');
          verifier(quoi);
          toursMax = max(toursMax, moteur.enVol.length);
        }
        // Au repos : tout arrive ; ce que l'enseignant regarde et ce que la classe voit sont la meme page, sauf si l'ecran dit le contraire.
        for (final Completer<void> c in corpus.attendues.values) { if (!c.isCompleted) c.complete(); }
        await pause();
        while (moteur.enVol.isNotEmpty) { moteur.repondre(0); await pause(); }
        await tester.pump(const Duration(seconds: 8)); await pause(200);
        verifier('au repos');
        final bool cachee = find.text(t.salle.etagere.montrerPage).evaluate().isNotEmpty, doute = find.text(t.commun.reessayer).evaluate().isNotEmpty;
        final String ecran = find.textContaining(RegExp(r'La classe voit la page \\d+')).evaluate().isEmpty ? '-' : (find.textContaining(RegExp(r'La classe voit la page \\d+')).evaluate().first.widget as Text).data!;
        if (cachee && !(moteur.classe?.estRetire ?? false)) fail('au repos : cachee, mais la classe voit ${nom(moteur.classe)}\\n${journal.join(' | ')}');
        final Iterable<String> entetes = find.textContaining(RegExp(r' · Page \\d+')).evaluate().map((Element e) => (e.widget as Text).data!);
        final ContenuPresente? vue = (moteur.classe?.estRetire ?? true) ? null : moteur.classe;
        if (vue != null && !cachee && !doute && ecran != '-') {
          final String titre = vue.estCoran ? 'Coran' : vue.support == autre.id ? autre.titre : demo.titre;
          if (!entetes.any((String e) => e.endsWith('Page ${vue.page}') && (vue.estCoran || e.startsWith(titre)))) fail('au repos : la classe voit $titre ${vue.page}, l enseignant $entetes\\n${journal.join(' | ')}');
        }
        if (vue != null && !cachee && !doute && ecran == '-' && moteur.cacherRefuse == null) { final String T = find.byType(Text).evaluate().map((Element e) => (e.widget as Text).data ?? '').where((String x) => x.length > 2).join(' ; '); fail('au repos : la salle ne dit rien ; classe ${nom(moteur.classe)} ; ECRAN $T\\n${journal.join(' | ')}'); }
        debugPrint('ZZ $graine : $dits phrases vraies, $enRoute en cours, ${journal.length ~/ 2} gestes, ${moteur.coran} pages du Coran, $quittes quittes, ${journal.where((String x) => x == 'ranger').length} ranges, ${journal.where((String x) => x == 'fermer pour la classe').length} fermes ; au repos : ${cachee ? 'cachee' : doute ? 'reessayer' : ecran}');
        await tester.pumpWidget(const SizedBox.shrink()); await tester.pump(const Duration(seconds: 40));
      });
    }

""" % (DE,DE+GRAINES,PAS)
Z=R+'test/features/zz_hasard_test.dart'
try:
    open(Z,'w',encoding='utf8').write(s[:i]+essai+s[i:])
    r=subprocess.run(['flutter','test','--no-pub',Z,'--plain-name','ZZ hasard'],cwd=R,env=env,capture_output=True,text=True)
    o=(r.stdout+r.stderr).replace('\r','\n'); open(os.environ.get('SORTIE','/dev/null'),'w').write(o)
    print([l for l in o.split('\n') if re.match(r'^[0-9:]+ \+',l)][-1][:90]); Z2=[l for l in o.split('\n') if l.startswith('ZZ ')]; print(len(Z2),'parties au bout'); print('\n'.join(Z2[:4]))
    print('gestes',sum(int(re.search(r', (\d+) gestes',l).group(1)) for l in Z2),'phrases',sum(int(re.search(r': (\d+) phrases',l).group(1)) for l in Z2),'en cours',sum(int(re.search(r'vraies, (\d+) en',l).group(1)) for l in Z2),'pages du Coran',sum(int(re.search(r', (\d+) pages du Coran',l).group(1)) for l in Z2),'document quitte, pas sur',sum(int(re.search(r', (\d+) quittes',l).group(1)) for l in Z2),'ranges',sum(int(re.search(r', (\d+) ranges',l).group(1)) for l in Z2),'fermes',sum(int(re.search(r', (\d+) fermes',l).group(1)) for l in Z2))
    for b in o.split('EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK')[1:7]: print('-----',re.sub(r'\s*\n\s*',' ',b.split('When the exception was thrown')[0])[-2600:])
    F=re.findall(r"(?:TestFailure was thrown running a test:\n|EXCEPTION CAUGHT[^\n]*\n[^\n]*\n)([^\n]+)\n([^\n]*)",o); print(len(F),'echecs'); 0
    if 'rror:' in o[:3000]: print(o[:3000])
finally:
    if os.path.exists(Z): os.remove(Z)
