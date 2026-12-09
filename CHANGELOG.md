# Historie změn

## Lokální distribuce – 2026-12-09

- Opraven název produktu na TachoSpy pro balení IPA.
- Release IPA 0.0.18 (12) vytvořeno a zkontrolováno lokálně; sestavení a 70 testů prošlo.
- GitHub ani při opakování nepřidělil runner. Doplněn postup ruční instalace přes SideStore; instalace na telefonu neověřena.

## 0.0.8 – automatická část ověřování, 2026-12-08

- Tři regresní scénáře: dvouhodinová jízda s kolonou, nové potvrzování po GPS výpadku po upozornění a opakované zastavení po rozjezdu.
- Doplněn protokol testování na iPhonu včetně omezení měření baterie a dočasného oznámení.
- BuildProject úspěšný, 70 testů prošlo. Produkční kód ani verze 0.0.7 se nemění. Reálné senzory a spotřeba zatím neověřeny.

## TachoSpy – přejmenování 2026-12-08

- Nový název v aplikaci, systémových oprávněních, projektu, schématu, Swift modulu a zdrojových složkách.
- Distribuce připravena na TachoSpy.ipa a nový název zdroje SideStore. Výběr aplikace pro číslování podle stabilního Bundle ID.
- Zachován identifikátor instalace, archiv, oznámení a URL zdroje kvůli kompatibilitě.
- Interní názvy targetů ještě vyžadují ruční přejmenování v Xcode; postup v README.
- BuildProject a 67 testů úspěšné. Název a ikona ověřeny na simulátoru, generátor SideStore se syntetickým IPA. Nové vydání zatím nepublikováno.

## Příprava distribuce 0.0.7 – 2026-12-08

- Nahrazeno neplatné workflow swift build/test kontrolou projektu Xcode; zahrnuto přejmenování projektu a distribučních cest.
- Před nahráním opět úspěšné sestavení a 67 místních testů.

## 0.0.7 – 2026-12-07

- Nastavení šesti detekčních prahů s jednotkami, desetinnou čárkou i tečkou a validací čísel i pořadí časů.
- Výslovné uložení, návrat bez změn a obnovení výchozích prahů; zachování samostatné volby upozornění.
- Úpravy pouze při vypnuté detekci, bez rozpracované jízdy a v popředí. Chyba zápisu zachová původní hodnoty.
- Sdílené ukládání nastavení a upozornění, bez změny schématu archivu.
- BuildProject a všech 67 testů prošlo. Majitel potvrdil úspěšný test předchozí verze na iPhonu (trasa při zamčení, začátek a konec jízdy); nejde o měření spotřeby ani ověření všech situací.

## Příprava další etapy – 2026-12-07

- Dokončena návaznost na přejmenování projektu a aplikace na TACHOŠMÍRÁK: opraven TEST_HOST, zachován modul MyApp pro existující testy.
- Aktualizovány cesty projektu, schéma, produkt a katalog ikon ve workflow a generátoru SideStore.
- Sestavení přes Xcode a 59 testů úspěšné. Číslování a generování zdroje ověřeno se syntetickým IPA; nový distribuční běh zatím neproveden.

## 0.0.6 – 2026-12-06

- Přidána hlavní ikona aplikace z obrázku majitele v AppIcon.appiconset. Přiřazení dokončeno ručně v Xcode; ikona zahrnuta do sestavené aplikace.

- Obnovena původní ikona auta vedle názvu v navigačním záhlaví úvodní obrazovky.
- Seznam všech uložených jízd a detail s časem, trváním a počtem bodů.
- MapKit mapa s oddělenými úseky a odhadem vzdálenosti bez spojnic přes výpadky.
- Volitelné lokální upozornění při pozorovaném zastavení: bez zvuku, výchozí stav vypnuto, oprávnění až při zapnutí. Preference ukládána do existujícího schématu.
- Selhání nebo zamítnutí oznámení neblokuje záznam; v popředí pouze zpráva v aplikaci.
- NavigationStack a české formátování dat, náhled ukázkové trasy bez zápisu do deníku.
- Opraveno otevírání detailu z historie: sjednocený způsob navigace místo kombinace hodnotových a přímých odkazů. Otevření i návrat ověřeny na simulátoru iPhone 17.
- Sestavení úspěšné; všech 59 testů prošlo. Interaktivní Preview zobrazilo podklad a dva oddělené úseky.

## Distribuce iOS

- Přidána ikona s černým automobilem z dodaného obrázku.
- Běhy na větvi `main` sestaví novou verzi a pošlou do GitHub Release IPA, `source.json` a ikonu. Stálá adresa zdroje ukazuje na poslední vydání.
- Bundle ID pro sestavení zůstává `cz.simek.tachosmirak`. Umístění ani formát místního archivu historie jízd se nemění.

## Repozitář – 2026-12-06

- Nahrána verze 0.0.5, projekt Xcode, testy a dokumentace do soukromého GitHub repozitáře zg7bgcj9tm/tachosmirak, větev main.
- Následně propojena původní pracovní složka s origin/main; převzata existující historie a zachováno workflow z GitHubu.
- Opakované místní sestavení a všech 47 testů úspěšné.

## 0.0.5 – 2026-12-06

- Režim polohy na pozadí s viditelným indikátorem a startem v popředí.
- Archiv na iOS zapisovatelný i při zamčení po prvním odemčení zařízení.
- Po přerušení se potvrzování opírá o nový stav Core Motion; GPS výpadek jízdu neukončí.
- Atomické spojení poslední předběžně ukončené jízdy s automatickým startem do nastaveného okna a v blízkosti poslední polohy. Původní ID a body zachovány, mezera oddělena novým úsekem.
- Po restartu zůstává pokračování výslovné; nové odběry se na pozadí samy nespouštějí.
- Aktualizované vysvětlení v UI, postup testu na telefonu a konfigurace Info.plist.
- Sestavení úspěšné; 47 testů prošlo včetně kontroly skutečného UIBackgroundModes v testované aplikaci.
- Simulátor ověřil zachování otevřené jízdy po Home/návratu a následné ukončení. Skutečná GPS při zamčení zatím neověřena.

## 0.0.4 – 2026-12-05

- Volitelná automatická detekce v popředí kombinující Core Motion a polohu.
- Konfigurovatelné potvrzení startu a předběžného konce; výpadek GPS není zastavení.
- Ovládání automatického režimu a zachovaný ruční režim při nedostupném pohybu.
- Schéma archivu 3 ukládá příznak předběžného konce a načte schémata 1 i 2.
- Volitelný práh 60 sekund má pouze zprávu v UI; systémová oznámení zatím nejsou implementována.
- Sestavení aplikace i testů úspěšné; 34 testů prošlo.

## 0.0.3 – 2026-12-05

- Oprávnění k poloze při používání, vyžádané až tlačítkem.
- Ruční start a ukončení, průběžné lokální ukládání bodů, souhrn poslední jízdy.
- Filtr starých, nepřesných, neplatných a příliš častých vzorků.
- Mezery v trase při přerušení; výpadek GPS ani pozadí jízdu neukončí.
- Obnova rozpracované jízdy po restartu, opakování neúspěšného uložení.
- Schéma archivu 2 se zpětným načtením schématu 1.
- Testy ručního záznamu s izolovanými daty a falešným zdrojem polohy.
- Sestavení úspěšné; všech 23 testů prošlo, včetně bodu čekajícího ve frontě při přechodu na pozadí.
- Ovládání oprávnění přesunuto pod start/stop, aby změna oprávnění neposouvala start pod prstem.
- Závěrečný start/stop/souhrn ověřen v simulátoru; dialog oprávnění a příjem syntetické GPS zůstávají neověřené kvůli omezení prostředí.
- Záznam na pozadí, automatická detekce a mapy zatím nejsou implementované.

## 0.0.2 – 2026-12-05

- Model jízdy se stabilní identitou, začátkem, koncem a kontrolou časů.
- Všechny experimentální parametry včetně validace a uložení vlastní konfigurace.
- Lokální verzovaný JSON archiv s atomickým zápisem, vyloučením ze záloh a serializací operací.
- Poškozený či nepodporovaný archiv se nepřepisuje výchozími daty.
- Target MyAppTests a závislost na aplikaci; všech 12 testů prošlo na iPhone 17.
- Verze 0.0.2. Datová vrstva zatím není propojena s úvodní obrazovkou.

## 0.0.1 – 2026-12-05

- Použit existující projekt SwiftUI a schéma MyApp.
- Úvodní obrazovka Tachošmírák s verzí z metadat a stavem aplikace.
- Nastavena verze 0.0.1, sestavení 1 a zobrazovaný název Tachošmírák.
- Odstraněn ukázkový Playground z úvodní obrazovky.
- Přidána vývojová pravidla, návod ke spuštění, plán a stav projektu.
- Připraven místní Git a ignorování generovaných souborů.
- Sestavení pro iPhone 17 / iOS 27.2 úspěšné. Dostupné automatické testy: 0. Ruční test na iPhonu neproveden.
