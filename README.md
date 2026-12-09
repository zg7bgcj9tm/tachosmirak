# TachoSpy

Osobní automatický deník jízd autem pro iPhone. Cílem je rozpoznat začátek a konec jízdy, zaznamenat trasu na pozadí a nabídnout přehled po zaparkování. Historie bude uložena pouze lokálně.

Verze 0.0.7 nabízí ruční záznam a volitelnou experimentální automatickou detekci pomocí polohy a Core Motion. Příjem polohy spuštěný v otevřené aplikaci pokračuje i na pozadí. Navazující automatické jízdy posuzuje podle časového okna a blízkosti polohy. Přidává seznam uložených jízd, detail s mapou a volitelná tichá upozornění. Skutečné chování při zamčení, doručení oznámení a spotřebu je nutné ověřit na iPhonu.

## Struktura

- `TachoSpy/TachoSpyApp.swift`: vstupní bod aplikace.
- `TachoSpy/ContentView.swift`: úvodní obrazovka s ikonou auta v záhlaví; verze se čte z metadat aplikace.
- `TachoSpy/Assets.xcassets`: vizuální prostředky, včetně hlavní ikony `AppIcon` s autem dodaným majitelem.
- `TachoSpy/Models/Trip.swift`: identita jízdy, začátek, volitelný konec a kontrola časů.
- `TachoSpy/Models/RoutePoint.swift`: bod trasy a filtr kvality polohy.
- `TachoSpy/Models/DetectionSettings.swift`: experimentální parametry a kontrola jejich platnosti.
- `TachoSpy/Persistence/LocalTripStore.swift`: čtení a změny archivu přes actor.
- `TachoSpy/Recording/LocationSource.swift`: Core Location a žádost o oprávnění.
- `TachoSpy/Recording/RecordingController.swift`: ruční záznam, obnova jízdy a propojení s UI.
- `TachoSpy/Detection/`: stavový automat, zdroj Core Motion a ovládání automatického režimu.
- `TachoSpy/History/`: přehled jízd, detail a výpočet vzdálenosti uvnitř zaznamenaných úseků.
- `TachoSpy/Notifications/`: tiché lokální upozornění a jeho ovládání.
- `TachoSpyTests/RouteSummaryTests.swift`, `TachoSpyTests/TachoSpyTests.swift`, `RecordingTests.swift`, `DrivingDetectorTests.swift`, `TripContinuationTests.swift`: testy ve Swift Testing.
- `Configuration/Info.plist`: režim polohy na pozadí, sloučený s generovanými metadaty při sestavení.
- `TachoSpy.xcodeproj`: stávající projekt Xcode, schéma `TachoSpy`; interní target zatím `TACHOŠMÍRÁK`.
- Dokumentace v kořeni: pravidla, plán, změny a aktuální stav.

## Lokální data a nastavení

`LocalTripStore.applicationStore()` připraví úložiště v Application Support/Tachosmirak/archive.json uvnitř kontejneru aplikace. Aplikace používá jednu instanci úložiště. API `saveTrip`, `deleteTrip`, `saveSettings` a `load` se volá pomocí async/await. Soubor vznikne při založení první jízdy a průběžně se aktualizuje.

Archiv má verzi schématu 3, stabilní UUID jízd, body trasy a nastavení. Schémata 1 a 2 se načtou a převedou až při úspěšném zápisu. Chybějící trasa je prázdná, chybějící příznak předběžného konce je false. Zápis je atomický. Chybná data, neznámá verze schématu a chyba čtení nesmějí vést k přepsání historie. Složka je vyloučena ze systémové zálohy. Bez serveru a synchronizace; odinstalace aplikace může data odstranit.

Výchozí parametry: jízda 20 km/h, potvrzení pohybu 20 s, zastavení 3 km/h, upozornění po 60 s (vypnuto), předběžný konec po 180 s a spojování do 900 s. Všechny lze změnit v hodnotě `DetectionSettings` a uložit přes `saveSettings`. Rychlosti musí být konečné, mez zastavení nezáporná a nižší než mez jízdy; časy kladné a konečné, upozornění před předběžným koncem a předběžný konec před koncem okna spojování.

Na úvodní obrazovce otevři **Nastavení detekce**. Formulář umožňuje změnit šest číselných prahů; rychlosti zadávej v km/h, časy v sekundách a okno spojení v minutách. Přijímá desetinnou čárku i tečku. Ruční záznam detekční prahy nepoužívá.

1. Před vyjetím ukonči případnou rozpracovanou jízdu a vypni automatickou detekci.
2. Uprav hodnoty. Neplatné číslo nebo pořadí prahů zabrání uložení a zobrazí vysvětlení.
3. Klepni na **Uložit nastavení**. Po úspěšném zápisu se vrátíš na úvod; další detekce použije nové hodnoty bez restartu aplikace. Při chybě zápisu zůstávají platné původní hodnoty.
4. Návrat šipkou zpět bez uložení změny zahodí. **Obnovit výchozí prahy** pouze vyplní původní čísla do formuláře; i potom je nutné uložit.

Zapnutí tichého upozornění se ovládá samostatně na úvodní obrazovce. Formulář ani obnova prahů tuto volbu nemění a nevyžadují nové oprávnění. Prahy jsou experimentální, rychlost samotná nestačí a výpadek GPS není zastavení.

## Experimentální automatická detekce

1. Před vyjetím povol polohu a stiskni **Zapnout automatickou detekci**. Povol přístup k pohybu a kondici, pokud se zobrazí systémový dotaz.
2. Start vyžaduje současně rychlost alespoň 20 km/h a rozpoznaný pohyb autem po dobu 20 sekund. Potvrzovací body se připojí k trase.
3. Předběžný konec vyžaduje rychlost nejvýše 3 km/h a rozpoznanou nečinnost po dobu 180 sekund. Konec se označí jako předběžný; další automatický start může navázat podle pravidel níže.
4. Telefon během jízdy neobsluhuj. Po zaparkování zkontroluj souhrn. Po zapnutí pokračuje příjem na pozadí, iOS zobrazuje indikátor polohy. Přechod mezi popředím a pozadím vyžádá nový stav pohybu a začne nové potvrzování.
5. Vypnutí automatické detekce ponechá otevřenou jízdu v ručním záznamu. Po restartu je automatický režim vypnutý.

Výpadek či nepoužitelný vzorek GPS, mezera nad 30 sekund a přerušení odběru vynulují potvrzování; chybějící data nezvyšují čas nečinnosti. Core Motion posílá změny stavu, nikoli pravidelný tep. Nízká jistota nebo neznámý pohyb rozhodnutí nepotvrdí. V automatickém režimu není vzdálenostní filtr GPS, aby bylo možné sledovat také zastavení.

Volitelný práh 60 sekund zobrazí v popředí zprávu na obrazovce; na pozadí odešle lokální oznámení bez zvuku. Výchozí stav je vypnuto. Nedostupný nebo zamítnutý Core Motion ponechá k dispozici ruční režim. Simulátor neověřuje skutečnou klasifikaci jízdy; tu je nutné měřit na iPhonu.

## Přehled po zaparkování

Na úvodní obrazovce otevři **Uložené jízdy** a vyber jízdu. Seznam je seřazený od nejnovějších a zahrnuje pouze uložené ukončené jízdy. Při automatickém navázání se jízda dočasně vrátí mezi rozpracované a po ukončení se znovu objeví pod původním ID.

Detail ukazuje začátek, konec, dobu záznamu, počet bodů a mapu uložených úseků. Doba zahrnuje zastavení i přestávky. Odhad zachycené vzdálenosti sčítá spojnice sousedních bodů pouze uvnitř úseku; není to údaj tachometru. Výpadky GPS, nové úseky a mezery nad 30 sekund se na mapě nepropojují. Bez bodů se zobrazí vysvětlení, s jediným bodem nelze určit vzdálenost.

MapKit zobrazuje trasu lokálně nad podkladem Apple Maps. Načítání podkladu může používat internet a služby Apple Maps; aplikace neodesílá archiv jízd ani neprovádí serverové vyhledávání tras. Offline dostupnost podkladu není zaručena. Ukázková trasa v Xcode Preview slouží pouze k vývoji a neukládá se do historie.

## Volitelné tiché upozornění

1. Před vyjetím, s vypnutou automatickou detekcí a bez rozpracované jízdy, stiskni **Zapnout tiché upozornění**.
2. Povol oznámení v systémovém dialogu. Zamítnutí ponechá novou volbu vypnutou a neblokuje ruční záznam. Pokud oprávnění odebereš později v iOS, uložení preference samo oprávnění neobnoví.
3. Zapni automatickou detekci. Až detektor pozoruje zastavení po nastavenou dobu (výchozí 60 sekund), v popředí zobrazí zprávu; na pozadí odešle oznámení bez zvuku a odznaku. Neobsahuje polohu ani historii. Není vyžadována reakce.
4. Upozornění není potvrzení zaparkování ani ukončení jízdy. Při rozjezdu, přerušení pozorování nebo ukončení se odstraní. Přechod mezi popředím a pozadím zahajuje nové potvrzování.
5. Po zaparkování lze volbu zase vypnout. Preference se ukládá lokálně; číselný práh zůstává konfigurovatelný přes DetectionSettings.

Není naplánován časovač, který by při výpadku GPS oznámil zastavení. Doručení závisí na oprávnění, režimu Soustředění a nastavení iOS. Chyba oznámení nezastaví ukládání jízdy. Na skutečném telefonu ověř oznámení při zamčení; během jízdy telefon neobsluhuj.

## Ruční záznam a jeho omezení

1. Ještě před vyjetím stiskni **Povolit polohu** a zvol povolení při používání aplikace. Pro trasu je vhodná zapnutá Přesná poloha.
2. Stiskni **Spustit jízdu před vyjetím**. Nejprve se uloží začátek, potom se zapne příjem polohy.
3. Telefon za jízdy neobsluhuj. Po zamčení nebo přepnutí pokračuje zapnutý příjem polohy. Jeho skutečnou dostupnost určuje iOS a oprávnění; záznam není zárukou nepřerušené trasy.
4. Až po zaparkování stiskni **Ukončit jízdu po zaparkování**. Zkontroluj souhrn a počet uložených bodů.
5. Po restartu aplikace se rozpracovaná jízda nabídne k pokračování nebo ukončení. Příjem GPS se po restartu sám nespouští.

Výpadek GPS, chybějící oprávnění ani nulová rychlost jízdu neukončují. Bez bodů je možné uložit jízdu, ale UI výslovně uvede, že trasa nebyla zachycena. Zpráva o posledním bodu není příslibem aktuální polohy.

Filtr přijímá pouze platné souřadnice s nezápornou přesností nejvýše 100 m, nejvýše 30 sekund staré a ne z budoucnosti. Odstup uložených bodů je nejméně 5 sekund; Core Location má v ručním režimu distanceFilter 10 m, v automatickém režimu vzdálenostní filtr vypíná. Přerušení a mezery nad 30 sekund zahajují nový úsek trasy. Tyto hodnoty jsou technický filtr kvality, nikoli detekční prahy 20/3 km/h.

Prototyp má limit 10 000 bodů na jízdu; po jeho dosažení příjem pozastaví a jízdu ponechá otevřenou. Celý JSON archiv se přepisuje, takže před dlouhodobým provozem je třeba vyhodnotit ukládání tras a změřit spotřebu. Při chybě zápisu se příjem pozastaví a poslední změny zůstávají v paměti pro opakování; při vynuceném ukončení mohou dosud neuložené body chybět.

## Pozadí, restart a spojování

Režim `UIBackgroundModes = [location]` a `allowsBackgroundLocationUpdates` umožňují pokračování polohy spuštěné v popředí s oprávněním při používání. Oprávnění „Vždy“ nevyžadujeme. Režim se zapne pouze ručním startem nebo zapnutím automatické detekce. Automatická detekce odebírá polohu i mezi jízdami, dokud ji nevypneš; to může zvýšit spotřebu. Pro úplné zastavení polohy vypni detekci a ukonči otevřenou jízdu.

Po vynuceném ukončení nebo restartu se příjem sám neobnovuje. Otevři aplikaci a u rozpracované jízdy zvol pokračování nebo ukončení. Při odebrání oprávnění se příjem zastaví bez ukončení jízdy; nové spuštění po jeho obnovení vyžaduje návrat do aplikace. Core Motion po možné suspendaci potřebuje nový stav, nikoli odhad z dřívějšího stavu. Mezery v datech nepočítáme do potvrzování zastavení.

Spojení probíhá při novém automaticky potvrzeném startu. Posuzuje se pouze poslední jízda, musí mít předběžný konec, nový začátek musí následovat nejvýše za `mergeWindowSeconds` (výchozí 900 s). Koncový a počáteční bod musí být použitelné, nejvýše 30 s od příslušného konce/začátku, s přesností nejvýše 100 m a vzdáleností nejvýše 200 m. Vzdálenost je konzervativní technická mez v `TripContinuation.maximumDistanceMeters`. Při chybějících bodech, ručním konci, překročení limitu bodů nebo nesplnění podmínek vzniká samostatná jízda.

Spojení zachová původní ID, začátek a body a označí navazující trasu jako nový úsek; mezeru nedoplňuje. Rozhodnutí a zápis jsou jednou operací úložiště. Doba spojené jízdy zahrnuje i přestávku, není to čistý čas pohybu. Příznak předběžného konce popisuje způsob ukončení; po vypršení okna nezaručuje možnost spojení. Spojení neprokazuje totožnost řidiče ani stejné vozidlo.

Archiv na iOS používá ochranu souboru dostupnou po prvním odemčení až do restartu, aby jej šlo aktualizovat při zamčení. Data zůstávají lokální a vyloučená ze záloh. Před prvním odemčením po restartu nejsou dostupná.

## Ověření pozadí na skutečném iPhonu

1. Nainstaluj aplikaci podle postupu níže. Pro test bez debuggeru ukonči běh v Xcode a otevři aplikaci ikonou na telefonu.
2. Povol polohu při používání a Přesnou polohu. Na místě spusť ruční jízdu a počkej na první GPS bod.
3. Zamkni telefon, projdi se několik minut venku a potom jej odemkni. Zkontroluj, zda přibyly body a čas posledního bodu. Ruční jízdu ukonči.
4. Před testovací jízdou autem zapni automatickou detekci a povol Pohyb a kondice. Telefon během jízdy neobsluhuj; zkontroluj záznam až po bezpečném zaparkování a nejméně 3 minutách stání.
5. Při dalším odjezdu do 15 minut ze stejného místa může jízda navázat. Po druhém zaparkování zkontroluj původní začátek a počet jízd. Výsledek závisí na skutečných datech senzorů.
6. Ověř zvlášť restart aplikace a nabídku pokračování rozpracované jízdy. Zapiš model iPhonu, iOS, délku testu, počet bodů a případné chyby. Úspěch simulátoru nenahrazuje tento test.

## Prostředí a spuštění

Ověřeno sestavení v Xcode 27.2 (27B52) pro simulátor iPhone 17 s iOS 27.2. Současné minimum projektu je iOS 27.2. Kompatibilitu se starším iOS je nutné upravit a ověřit v samostatném kroku podle testovacího telefonu.

1. Otevři `TachoSpy.xcodeproj` v Xcode.
2. Nahoře vyber schéma `TachoSpy` a simulátor `iPhone 17`.
3. Stiskni Cmd+R pro sestavení a spuštění.

## Spuštění na skutečném iPhonu

1. Připoj iPhone kabelem k Macu, odemkni jej a potvrď důvěru počítači, pokud se zobrazí dotaz.
2. V Xcode otevři Settings → Accounts a přidej svůj Apple účet, pokud tam ještě není.
3. V navigátoru vyber projekt, potom TARGETS → TACHOŠMÍRÁK → Signing & Capabilities.
4. Zapni Automatically manage signing a vyber svůj Team (případně Personal Team). Pokud Xcode oznámí kolizi identifikátoru, zadej unikátní Bundle Identifier, například `cz.tvojejmeno.tachosmirak`.
5. Na iPhonu zapni Nastavení → Soukromí a zabezpečení → Režim vývojáře (Developer Mode). Pokud je vyžadován restart, restartuj a potvrď zapnutí.
6. V horní liště Xcode vyber svůj iPhone místo simulátoru. Pokud není dostupný, zkontroluj Window → Devices and Simulators a dokonči párování. Telefon musí splňovat minimální verzi iOS uvedenou výše.
7. Stiskni Cmd+R a vyčkej na instalaci. Pokud telefon vyžaduje důvěru vývojářskému profilu, potvrď ji v Nastavení → Obecné → VPN a správa zařízení.
8. Ověř název TachoSpy, verzi 0.0.7 a stav „Připraveno k ručnímu záznamu“. Proveď nejprve krátký test na místě nebo při chůzi podle postupu výše, nikoli při obsluze telefonu za volantem.
9. Zkus tmavý režim, otočení telefonu a větší text v Nastavení → Zpřístupnění → Displej a velikost textu. Text musí být čitelný; obsah lze posouvat.

Podepisování a spuštění na osobním iPhonu zatím nebylo ověřeno. Případnou chybu Xcode předej v přesném znění.

## Aktualizace přes SideStore a AltStore Classic

Po prvním úspěšném běhu workflow na větvi `main` přidej v SideStore nebo AltStore Classic přes **Sources → +** tuto [adresu zdroje](https://github.com/zg7bgcj9tm/tachosmirak/releases/latest/download/source.json).

Každý úspěšný běh na `main` vytvoří GitHub Release s IPA, zdrojem a stejnou ikonou, jakou používá aplikace. Číslo běhu GitHub Actions zvýší verzi i číslo sestavení. Zdroj čte verzi, minimální iOS a Bundle ID z hotového IPA a používá skutečnou velikost souboru v bajtech. Při ručním spuštění na jiné větvi jsou soubory dostupné jako artefakt workflow.

Aktualizuj přes stávající instalaci se stejným Apple účtem a týmem pro podepisování. Historie jízd zůstává v kontejneru aplikace a smazáním aplikace se smaže i tento kontejner. Jestli původní instalace používá jiný identifikátor nebo podpis, nejdřív ověř, zda ji SideStore nabídne aktualizovat na místě.

## Ověření a Git

V Xcode vyber schéma TachoSpy, simulátor iPhone 17 a stiskni Cmd+U. Schéma obsahuje target MyAppTests; běžné spuštění je Cmd+R. Testy používají vlastní dočasné adresáře a falešný zdroj polohy. Ověřují parametry, ukládání, migraci, filtr GPS, oprávnění, ruční start/stop, obnovu jízdy, chyby a přechod na pozadí. Nenahrazují měření skutečné GPS ani spotřeby. Aktuální výsledky viz STATUS.md.

Výchozí větev repozitáře [zg7bgcj9tm/tachosmirak](https://github.com/zg7bgcj9tm/tachosmirak) je `main`. SideStore potřebuje veřejně dostupný zdroj a IPA. Historie jízd z telefonu není součástí repozitáře.

Místní větev `main` je nyní propojená s `origin/main` v tomto repozitáři. Historie GitHubu byla převzata bez změny zdrojových souborů a existující workflow zachováno. Pro další práci lze používat běžné `git status`, `git pull --ff-only`, commit a `git push`. Zápisy do `.git` mohou v prostředí asistenta vyžadovat rozšířené oprávnění.

`.gitignore` vynechává výstupy sestavení a osobní nastavení Xcode. Poslední provedené sestavení a testy jsou uvedené v STATUS.md; samotné nahrání na GitHub není nové spuštění testů.

## Přejmenování na TachoSpy (2026-12-08)

Název aplikace, Swift modul, schéma, projekt, zdrojové složky a distribuční IPA jsou TachoSpy. Ikona auta zůstává stejná. Verze funkční etapy zůstává 0.0.7; distribuční číslo zvyšuje GitHub Actions.

Kvůli kompatibilitě zůstávají Bundle ID `cz.simek.tachosmirak`, archiv `Application Support/Tachosmirak/archive.json`, identifikátor oznámení a identifikátor zdroje SideStore. Repozitář a jeho URL zůstávají `zg7bgcj9tm/tachosmirak`, aby fungoval dosavadní zdroj. Kořenová pracovní složka na Macu má zatím původní jméno.

Dostupné nástroje Xcode nepodporují přejmenování targetů. Pro dokončení interních názvů:

1. V navigátoru Xcode vyber modrou ikonu projektu TachoSpy.
2. V seznamu TARGETS vyber TACHOŠMÍRÁK, stiskni Return a přejmenuj na TachoSpy.
3. Stejně přejmenuj MyAppTests na TachoSpyTests. Pokud Xcode nabídne přejmenování souvisejících položek, zkontroluj, že nemění Bundle Identifier.
4. Zvol schéma TachoSpy, proveď Cmd+B a Cmd+U. Po tomto ručním kroku je nutná nová kontrola sestavení a testů.

Aktualizaci přes SideStore ověř instalací přes stávající aplikaci: název TachoSpy, ikona auta, původní jízdy a nastavení. Aplikaci před aktualizací nemaž.

## Etapa 0.0.8 – protokol ověření na iPhonu

Automatické scénáře ověřují stavový automat se syntetickými daty: dvouhodinovou jízdu včetně pomalé kolony, nový interval potvrzování po výpadku GPS a nové upozornění po opětovném rozjezdu. Neověřují skutečné senzory, spotřebu ani systémové doručení oznámení. Funkční verze aplikace zůstává 0.0.7, tato část etapy mění testy a dokumentaci.

Přípravu i kontrolu prováděj pouze při bezpečném stání. Za jízdy telefon neobsluhuj.

1. Zapiš model iPhonu, iOS, verzi a build aplikace, stav baterie a čas. Poznamenej nabíjení, úsporný režim a Soustředění. Ověř původní historii a uložené prahy; pro první pokus použij výchozí hodnoty.
2. Před vyjetím povol přesnou polohu a pohyb, zapni automatickou detekci, zamkni telefon. Pro první pokus ponech upozornění vypnuté.
3. Po jízdě dlouhé přibližně 30–60 minut bezpečně zaparkuj. Nech telefon alespoň 3 minuty zamčený a v klidu. Potom zkontroluj uloženou jízdu, začátek, konec, mapu a případné mezery. Poznamenej čas a baterii. Změnu procent ber jako orientační pozorování; další aplikace, signál i nabíjení ji ovlivňují.
4. Při dalším pokusu před jízdou zapni tiché upozornění a povol oznámení. Po zaparkování nech telefon zamčený alespoň 3 minuty. Potom zkontroluj centrum oznámení. Upozornění je dočasné a při předběžném ukončení se odstraní; samotná nepřítomnost po 3 minutách nedokazuje chybu doručení. Pro přímou kontrolu se podívej po přibližně 60–120 sekundách stání, stále před ukončením.
5. Pokud trasa přirozeně vede místem bez GPS, po zaparkování ověř, že mezera není spojena smyšlenou trasou a jízda neskončila jen kvůli chybějícím datům. GPS záměrně nevypínej za jízdy.
6. Po ukončení jízdy aplikaci zavři a znovu otevři. Ověř historii a nastavení. Neodinstalovávej ji.

Výsledek zaznamenej pro každý scénář jako prošlo / selhalo / neprovedeno. Při problému napiš očekávaný a skutečný výsledek, přibližné časy, verzi a stav oprávnění. Přesnou trasu ani adresy není nutné sdílet. Zkoušku spotřeby opakuj za srovnatelných podmínek; jeden průjezd není měření dlouhodobé spolehlivosti.

## Ruční instalace lokálního IPA

Při výpadku GitHub runneru je připraveno `build/distribution-local-0.0.18/TachoSpy.ipa` (0.0.18, build 12, iOS 27.2 nebo novější). Soubor není v Gitu ani ve veřejném zdroji SideStore.

1. Na Macu otevři uvedenou složku ve Finderu a přenes TachoSpy.ipa přes AirDrop do iPhonu, případně přes iCloud Drive. Ulož jej do aplikace Soubory.
2. V SideStore otevři My Apps, klepni na + a vyber TachoSpy.ipa. Použij stejný Apple účet jako pro stávající instalaci.
3. Původní aplikaci nemaž. Po instalaci ověř TachoSpy, verzi 0.0.18, historii a nastavení. Pokud SideStore nabídne samostatnou aplikaci místo aktualizace, zachovej původní a nejprve ověř identifikátor/podpis.

IPA není podepsané; SideStore jej podepíše při instalaci. Číslo odpovídá distribučnímu běhu 11; základní vývojová verze v Xcode zůstává 0.0.7.
