import 'package:a_dysfagie/models/exercise.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Exercise> allExercises = [
  // Polykací manévry
  Exercise(
    category: 'Polykací manévry',
    name: 'Supraglotické polknutí',
    videoPath: 'assets/videos/supragloticke_polknuti.mp4',
    steps: [
      'Zhluboka se nadechněte a zadržte dech, jako byste se chystali skočit do bazénu.',
      'Dech stále držte a polkněte.',
      'Ihned po polknutí si odkašlete.',
    ],
  ),
  Exercise(
    category: 'Polykací manévry',
    name: 'Super-supraglotické polknutí',
    videoPath: 'assets/videos/super_supragloticke_polknuti.mp4',
    steps: [
      'Nadechněte se a pevně zadržte dech, jako byste tlačili do krku (měli byste cítit, že se zapojují i břišní svaly).',
      'Zatímco dech stále zadržujete a tlačíte, polkněte.',
      'Ihned po polknutí si odkašlete a ještě jednou polkněte.',
    ],
  ),
  Exercise(
    category: 'Polykací manévry',
    name: 'Usilovné polknutí',
    videoPath: 'assets/videos/usilovne_polknuti.mp4',
    steps: [
      'Představte si, že polykáte něco hodně velkého, třeba celé vejce.',
      'Zapojte všechny svaly v ústech a v krku a polkněte co nejsilněji.',
    ],
  ),
  Exercise(
    category: 'Polykací manévry',
    name: 'Mendelsohnův manévr 1',
    videoPath: 'assets/videos/mendelsohnuv_manevr_1.mp4',
    steps: [
      'Jemně si položte prsty na ohryzek.',
      'Polkněte a vnímejte prsty, jak se ohryzek při polknutí zvedne nahoru a potom zase klesne dolů.',
      'Tento pohyb si dobře zapamatujte, budete ho potřebovat při dalším nácviku.',
    ],
  ),
  Exercise(
    category: 'Polykací manévry',
    name: 'Mendelsohnův manévr 2',
    videoPath: 'assets/videos/mendelsohnuv_manevr_2.mp4',
    steps: [
      'Polkněte a ve chvíli, kdy je ohryzek v nejvyšší poloze, se ho snažte nahoře udržet jen pomocí svých svalů.',
      'Chvíli v této poloze vydržte.',
      'Potom svaly uvolněte a polknutí dokončete.',
    ],
  ),
  Exercise(
    category: 'Polykací manévry',
    name: 'Mendelsohnův manévr 3',
    videoPath: 'assets/videos/mendelsohnuv_manevr_3.mp4',
    steps: [
      'Přiložte prsty na ohryzek.',
      'Polkněte, a jakmile se ohryzek zvedne, jemně ho prsty podržte nahoře a chvíli takto vydržte.',
      'Potom ohryzek pusťte a polknutí dokončete.',
    ],
  ),
  Exercise(
    category: 'Polykací manévry',
    name: 'Masako manévr 1',
    videoPath: 'assets/videos/masako_manevr_1.mp4',
    steps: [
      'Vysuňte jazyk z úst a jeho špičku lehce skousněte mezi zuby.',
      'Jazyk nechte mezi zuby a v této poloze polkněte sliny.',
      'Potom jazyk uvolněte a vraťte do úst.',
    ],
  ),
  Exercise(
    category: 'Polykací manévry',
    name: 'Masako manévr 2',
    videoPath: 'assets/videos/masako_manevr_2.mp4',
    steps: [
      'Vysuňte jazyk z úst.',
      'Špičku jazyka chyťte přes gázu a přidržte ji prsty, aby se jazyk nevracel do úst.',
      'Takto polkněte sliny a potom jazyk pusťte.',
    ],
    equipment: 'Pomůcky: gáza/kapesník',
  ),

  // Posilovací cvičení
  Exercise(
    category: 'Posilovací cvičení',
    name: 'Shakerův cvik 1',
    videoPath: 'assets/videos/shaker_1.mp4',
    steps: [
      'Lehněte si na záda na rovnou podložku a ruce nechte volně podél těla.',
      'Zvedněte hlavu tak, abyste viděli na prsty u nohou (ramena přitom zůstávají na podložce).',
      'Hlavu ihned opatrně položte zpět.',
      'Pohyb opakujte několikrát za sebou, nejvýše třicetkrát.',
    ],
    equipment: 'Pomůcky: podložka (postel nebo podložka na cvičení). Pozor: Při potížích s krční páteří tento cvik nedělejte, dokud to nepovolí lékař.',
  ),
  Exercise(
    category: 'Posilovací cvičení',
    name: 'Shakerův cvik 2',
    videoPath: 'assets/videos/shaker_2.mp4',
    steps: [
      'Lehněte si na záda na rovnou podložku.',
      'Zvedněte hlavu tak, abyste viděli na prsty u nohou, ramena nechte na podložce a v této poloze vydržte nejdéle jednu minutu.',
      'Potom hlavu opatrně položte a jednu minutu odpočívejte.',
      'Celé cvičení zopakujte třikrát.',
    ],
    equipment: 'Pomůcky: podložka (postel nebo podložka na cvičení). Pozor: Při potížích s krční páteří tento cvik nedělejte, dokud to nepovolí lékař.',
  ),
  Exercise(
    category: 'Posilovací cvičení',
    name: 'Přítah brady proti odporu 1',
    videoPath: 'assets/videos/ctar.mp4',
    steps: [
      'Sedněte si rovně a dejte si palce pod bradu.',
      'Bradou tlačte dolů proti palcům, jako byste ji chtěli přitáhnout k hrudníku, a chvíli tlačte.',
      'Potom povolte. Tlačení a uvolnění několikrát vystřídejte.',
    ],
  ),
  Exercise(
    category: 'Posilovací cvičení',
    name: 'Přítah brady proti odporu 2',
    videoPath: 'assets/videos/ctar2.mp4',
    steps: [
      'Sedněte si rovně a dejte si pod bradu smotaný menší ručník nebo molitanový míček.',
      'Bradou tlačte dolů proti ručníku, jako byste ji chtěli přitáhnout k hrudníku, a chvíli tlačte.',
      'Potom povolte. Tlačení a uvolnění několikrát vystřídejte.',
    ],
    equipment: 'Pomůcky: smotaný menší ručník nebo molitanový míček.',
  ),
  Exercise(
    category: 'Posilovací cvičení',
    name: 'Posilování hlasivkového uzávěru 1',
    videoPath: 'assets/videos/posilovani_hlasivkoveho_uzaveru_1.mp4',
    steps: [
      'Sedněte si rovně, nadechněte se a zadržte dech.',
      'Přiložte dlaně k sobě na úrovni hrudníku a silně je zatlačte proti sobě.',
      'Chvíli vydržte, potom povolte a vydechněte.',
    ],
  ),
  Exercise(
    category: 'Posilovací cvičení',
    name: 'Posilování hlasivkového uzávěru 2',
    videoPath: 'assets/videos/posilovani_hlasivkoveho_uvaveru_2.mp4',
    steps: [
      'Sedněte si rovně, položte si dlaň na čelo, nadechněte se a zadržte dech.',
      'Tlačte dlaní proti čelu a čelem zároveň proti dlani.',
      'Chvíli vydržte, potom povolte a vydechněte.',
    ],
  ),
  Exercise(
    category: 'Posilovací cvičení',
    name: 'Posilování hlasivkového uzávěru 3',
    videoPath: 'assets/videos/posilovani_hlasivkoveho_uvaveru_3.mp4',
    steps: [
      'Sedněte si na pevnou židli, nadechněte se a zadržte dech.',
      'Uchopte židli zespodu po stranách a tlačte, jako byste ji chtěli přitáhnout k sobě a zabořit se do ní.',
      'Chvíli vydržte, potom povolte a vydechněte.',
    ],
    equipment: 'Pomůcky: pevná židle bez koleček.',
  ),

  // Oromotorická cvičení
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Vyplazování jazyka rovně – bez odporu',
    videoPath: 'assets/videos/plazeni_jazyka_rovne.mp4',
    steps: [
      'Otevřete ústa a vyplázněte jazyk rovně dopředu co nejdále.',
      'Jazyk držte uprostřed, aby neuhýbal do strany, a chvíli vydržte.',
      'Potom jazyk pomalu vraťte do úst.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Vyplazování jazyka rovně – proti odporu',
    videoPath: 'assets/videos/plazeni_jazyka_rovne_proti_odporu.mp4',
    steps: [
      'Otevřete ústa a vyplázněte jazyk, držte ho rovně.',
      'Přiložte špátli ke špičce jazyka a tlačte jí proti jazyku, jazykem přitom tlačte proti špátli.',
      'Ústa nechte otevřená a dolní čelist nepředsouvejte.',
    ],
    equipment: 'Pomůcky: dřevěná lékařská špátle.',
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Vyplazování jazyka do stran – bez odporu',
    videoPath: 'assets/videos/plazeni_jazyka_lateralne.mp4',
    steps: [
      'Otevřete ústa a vyplázněte jazyk.',
      'Posuňte ho do jednoho koutku úst a chvíli vydržte.',
      'Potom ho přesuňte do druhého koutku. Hlavou ani bradou přitom nehýbejte.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Vyplazování jazyka do stran – proti odporu',
    videoPath: 'assets/videos/plazeni_jazyka_lateralne_proti_odporu.mp4',
    steps: [
      'Vyplázněte jazyk a přiložte špátli k jeho boku.',
      'Špátlí tlačte proti jazyku a jazykem zároveň proti špátli (brada by se přitom neměla posouvat do strany).',
      'Potom totéž zopakujte na druhé straně jazyka.',
    ],
    equipment: 'Pomůcky: dřevěná lékařská špátle.',
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Olizování stoliček 1',
    videoPath: 'assets/videos/oliznuti_stolicek.mp4',
    steps: [
      'Otevřete ústa.',
      'Špičkou jazyka pomalu olízněte zadní zuby (stoličky) na jedné straně, snažte se dosáhnout co nejdále dozadu.',
      'Potom totéž zopakujte na druhé straně.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Olizování stoliček 2',
    videoPath: 'assets/videos/oliznuti_stolicek_2.mp4',
    steps: [
      'Otevřete ústa.',
      'Špičkou jazyka pomalu olízněte zadní zuby (stoličky) na jedné straně, snažte se dosáhnout co nejdále dozadu.',
      'Potom totéž zopakujte na druhé straně.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Přisátí jazyka k patru',
    videoPath: 'assets/videos/prisati_k_patru.mp4',
    steps: [
      'Otevřete ústa.',
      'Přisajte celý jazyk k patru, jako byste chtěli mlasknout, a v této poloze chvíli vydržte.',
      'Potom jazyk uvolněte.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Špulení rtů – zepředu',
    videoPath: 'assets/videos/spuleni_rtu.mp4',
    steps: [
      'Sevřete rty k sobě a vyšpulte je co nejvíce dopředu, jako byste chtěli dát pusu.',
      'Chvíli vydržte a potom rty uvolněte.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Vtahování rtů – bez pomůcky',
    videoPath: 'assets/videos/vtahovani_rtu.mp4',
    steps: [
      'Zavřete ústa a vtáhněte oba rty dovnitř úst.',
      'Chvíli vydržte a potom rty uvolněte.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Vtahování rtů – se špátlí',
    videoPath: 'assets/videos/vtahovani_rtu_2.mp4',
    steps: [
      'Vložte si špátli mezi rty a pevně je sevřete (špátli držte jen rty, ne zuby ani dásněmi).',
      'Prsty zkoušejte špátli jemně vytahovat, rty ji přitom držte.',
    ],
    equipment: 'Pomůcky: dřevěná lékařská špátle.',
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Knoflík na niti',
    videoPath: 'assets/videos/knoflik.mp4',
    steps: [
      'Na větší knoflík uvažte zubní nebo obyčejnou nit.',
      'Knoflík vložte do úst přímo za rty, před zuby, a rty pevně sevřete (držte jej jen rty, ne zuby ani dásněmi).',
      'Za nit lehce tahejte a snažte se knoflík udržet v ústech.',
    ],
    equipment: 'Pomůcky: větší knoflík a zubní nebo obyčejná nit.',
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Boule jazykem do tváří – bez odporu',
    videoPath: 'assets/videos/boule_do_tvari.mp4',
    steps: [
      'Zavřete ústa.',
      'Jazykem zatlačte zevnitř do tváře, aby se na ní vytvořila boule, a chvíli vydržte.',
      'Potom totéž udělejte na druhé straně.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Boule jazykem do tváří – proti odporu',
    videoPath: 'assets/videos/boule_do_tvari_proti_odporu.mp4',
    steps: [
      'Zavřete ústa a jazykem zatlačte zevnitř do tváře.',
      'Prstem zvenku tlačte proti bouli a jazykem zároveň proti prstu a chvíli vydržte.',
      'Potom totéž udělejte na druhé straně.',
    ],
  ),
  Exercise(
    category: 'Oromotorická cvičení',
    name: 'Otevírání úst',
    videoPath: 'assets/videos/maximalni_otevirani.mp4',
    steps: [
      'Pomalu otevřete ústa co nejvíce.',
      'V této poloze chvíli vydržte a potom ústa pomalu zavřete.',
    ],
  ),
];

final _asyncPrefs = SharedPreferencesAsync();

Future<void> saveChosenExercises() async {
  List<String> selectedIds = allExercises
      .where((exercise) => exercise.isSelected)
      .map((exercise) => exercise.name)
      .toList();
  await _asyncPrefs.setStringList('selected_exercise_ids', selectedIds);
}

Future<void> loadChosenExercises() async {
  List<String>? chosenIds =
  await _asyncPrefs.getStringList('selected_exercise_ids');

  if (chosenIds != null) {
    for (var exercise in allExercises) {
      exercise.isSelected = chosenIds.contains(exercise.name);
    }
  }
}