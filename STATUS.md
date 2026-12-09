# Stav projektu

Aktualizováno: 2026-12-09. Verze aplikace: 0.0.7.

## Distribuce – 2026-12-09

- Zdrojové změny TachoSpy a 70 testů jsou na GitHubu v commitu 9ea7908.
- Dva pokusy GitHub Actions nepřidělily hosted runner; kompilace tam nezačala. Poslední veřejné vydání při kontrole: ios-9 / 0.0.15.
- Opraven PRODUCT_NAME na TachoSpy; původní název výstupu neodpovídal balicímu workflow.
- Lokální Release pro iPhone úspěšný, IPA build/distribution-local-0.0.18/TachoSpy.ipa: verze 0.0.18, build 12, minimum iOS 27.2. Bundle ID a ikona ověřeny, ZIP bez poškození.
- BuildProject a všech 70 testů po opravě prošlo. Instalace IPA na telefonu zatím neověřena.
- IPA je lokální a nepodepsané; podpis provede SideStore. Připojení GitHub neposkytuje nástroj k nahrání binárního Release assetu.

## Etapa 0.0.8 – automatická část dokončena

- Přidány tři testy dlouhé jízdy, GPS výpadku po upozornění a opakovaného zastavení. Produkční chování beze změny.
- BuildProject: úspěšné sestavení aplikace a testů bez chyb. RunAllTests: 70 úspěšných, 0 neúspěšných, 0 přeskočených, 0 neprovedených.
- README obsahuje postup ručního ověření na iPhonu. Doručení oznámení, fyzické senzory a spotřeba v této etapě neověřeny.
- Funkční verze zůstává 0.0.7. Změny této etapy dosud nepublikovány.

## TachoSpy – aktuální přejmenování

- Projekt TachoSpy.xcodeproj, schéma TachoSpy, modul TachoSpy, produkt TachoSpy.app a zdroje TachoSpy/. Testovací zdroje TachoSpyTests/.
- Název na ploše, v UI, oprávněních a distribuci změněn; ikona auta zachována.
- BuildProject: úspěch bez chyb. RunAllTests: 67 prošlo, 0 selhalo, 0 přeskočeno, 0 neprovedeno.
- Bundle ID, lokální archiv, identifikátory oznámení a SideStore zachovány.
- Zbývá ručně přejmenovat targety TACHOŠMÍRÁK a MyAppTests podle README; nástroje tuto operaci nenabízejí.
- Repozitář a pracovní kořenová složka mají původní název. Nové změny zatím nejsou publikované, SideStore je ještě nenabízí.
- Simulátor iPhone 17: název TachoSpy a ikona auta správně na ploše i v aplikaci; historie se otevírá. Tato instalace již před změnou měla 0 jízd, zachování skutečné historie tedy tímto neověřeno. Starší samostatná instalace Tachošmírák nebyla mazána.
- Generátor SideStore ověřen se syntetickým IPA: nový název, ikona, odkaz TachoSpy.ipa, stabilní identifikátor zdroje a číslování; syntaxe publikačního shell skriptu platná. Nejde o skutečné Release sestavení ani publikování.
- Fyzický iPhone a skutečná aktualizace přes SideStore po přejmenování neověřeny.
- Níže jsou historické výsledky předchozích etap; jejich původní názvy popisují tehdejší stav.

## Etapa 0.0.7

- Přidán formulář Nastavení detekce, kontrola hodnot, obnova prahů a výslovné lokální uložení. Prahy se mění jen mimo záznam/detekci; chyby zápisu zachovávají původní nastavení.
- BuildProject: úspěch. RunAllTests: 67 úspěšných, 0 neúspěšných, 0 přeskočených, 0 neprovedených.
- Nové testy: české desetinné číslo a minuty, vadné vstupy, vztahy prahů, výchozí hodnoty, zachování historie/volby oznámení, blokace za jízdy a na pozadí, selhání a opakování zápisu, nový práh použitý detektorem.
- Majitel dne 2026-12-07 potvrdil úspěšný ruční test předchozí verze na iPhonu: záznam při zamčení a rozpoznání začátku/konce. Podrobný protokol, model telefonu a měření spotřeby nebyly dodány. Oznámení tím nejsou samostatně ověřena.
- Simulátor iPhone 17: šest polí a jednotky čitelné, klávesnice Hotovo i posouvání funkční; změna bez uložení zahozená, uložených 25,5 znovu načteno, vadná rychlost a prázdné pole blokují uložení. Výchozí prahy obnoveny a opětovně ověřeny.
- Tlačítko Uložit rozšířeno na šířku řádku; po opravě ověřena reakce na hitPoint zpřístupnění a návrat na úvod.
- Blokace během jízdy ověřena jednotkovými testy; v UI simulátoru neprovedena kvůli nepovolené poloze.
- Nové nastavení na fyzickém iPhonu zatím neověřeno.

## Kontrola po přesunu projektu

- Projekt a target TACHOŠMÍRÁK: opravená cesta testovací aplikace a stabilní název Swift modulu MyApp. Bundle ID zůstává cz.simek.tachosmirak.
- BuildProject a všech 59 testů prošlo. Před opravou nástroj sestavení nevrátil protokol; tyto pokusy nejsou započtené jako úspěšné.
- Opravené cesty ve workflow build-ios a generátoru SideStore; číslování a zdroj ověřeny na syntetickém IPA. Skutečné Release sestavení a GitHub Actions po přejmenování zatím neověřeny.
- Workflow Swift nahrazeno testováním schématu TACHOŠMÍRÁK přes xcodebuild na simulátoru iPhone 17. Vzdálený výsledek se ověří po nahrání.
- Změny zatím nejsou nahrané na GitHub. První výsledky majitele jsou uvedeny výše.

## Distribuce iOS

- Ikona z dodaného obrázku je v katalogu aplikace. Zdroj SideStore používá stejnou ikonu a metadata ze sestaveného IPA.
- Místní Release sestavení pro iPhone vytvořilo IPA s verzí 0.0.11, buildem 7 a Bundle ID `cz.simek.tachosmirak`. Čísla byla simulována hodnotou běhu 6.
- Další místní sestavení vytvořilo verzi 0.0.12 s buildem 8. Pro obě IPA souhlasí velikost, verze, Bundle ID a minimální iOS v distribučním zdroji.
- Prošlo všech 47 stávajících testů. Při instalaci nové verze přes 0.0.5 na samostatném simulátoru zůstal zkušební archiv jízd shodný.
- Místní simulace publikování pokryla první a další vydání, opakování, obnovu konceptu, starší běh i chybu při nahrávání. Skutečné publikování z větve `main` a aktualizace přes SideStore na iPhonu čekají na ověření.

## Hotovo

- Hlavní ikona AppIcon z obrázku majitele (1024 × 1024, bez alfa kanálu), ručně přiřazená v Xcode; výsledný Info.plist potvrzuje ikonu pro iPhone i iPad.

- Obnovena ikona auta v záhlaví úvodní obrazovky; sestavení a 59 testů po opravě úspěšné.
- Seznam ukončených jízd od nejnovějších, detail s časem, trváním a body.
- Mapa MapKit, oddělené úseky při mezerách a odhad zachycené vzdálenosti; bez odhadování chybějící trasy.
- Tiché lokální upozornění při pozorovaném zastavení na pozadí, bez zvuku/odznaku/polohy. V popředí zpráva v UI. Výchozí stav vypnuto.
- Oprávnění vyžádané tlačítkem, preference ukládaná lokálně; chyby oznámení neblokují záznam.
- Historie reaguje na navázání jízdy pod stejným ID, časy formátované česky.
- Dřívější detekce, pozadí a spojování zachované; schéma archivu stále 3.

## Ověření

- Hlavní ikona ověřena na ploše simulátoru iPhone 17: černé auto na bílém podkladu s názvem Tachošmírák. Data zachována.

- BuildProject aplikace i testů úspěšné, bez chyb. Chyby kompilace při vývoji opravené před testováním.
- RunAllTests: 59 úspěšných, 0 neúspěšných, 0 přeskočených, 0 neprovedených.
- Nové testy: oddělení úseků a vzdálenost, prázdná trasa a jediný bod, pořadí historie, preference, zamítnutí oprávnění, selhání uložení nastavení/doručení, výpadek GPS, foreground zpráva vs. background oznámení a obsah bez zvuku i soukromých údajů.
- RenderPreview: první pokus timeout, statický snímek ještě bez mapových dat. Interaktivní náhled na iPhone 18 Pro / iOS 27.2 následně úspěšně zobrazil podklad Apple Maps a dva úseky bez propojení mezery. Ukázková data nejsou uložená v deníku.
- Simulátor: ruční start/stop zvýšil počet jízd z 10 na 11, česká data zobrazena správně. Původní chyba otevření detailu opravena a následně ověřena celá cesta úvod → historie → detail → seznam → úvod bez pádu. Detail bez GPS bodů ukazuje správné vysvětlení. Preference upozornění ověřena jako vypnutá.
- Kontrola zapnutí oznámení přerušena kvůli neodpovídajícímu nástroji simulátoru; výsledek nelze považovat za úspěšný.
- Podle majitele fungoval záznam při zamčení a start/konec jízdy. Skutečné doručení/smazání oznámení, spotřeba a dlouhá jízda zůstávají samostatně neověřené.
- GitHub Actions nejsou tímto místním sestavením ověřeny.

## Známá omezení

- Příjem po vynuceném ukončení/restartu se sám neobnoví; otevřít aplikaci a pokračovat ručně.
- Automatická detekce používá polohu i mezi jízdami, nutné změřit spotřebu.
- Mapový podklad vyžaduje dostupné služby Apple Maps; offline zobrazení není garantované. Archiv jízd se neodesílá.
- Oznámení podléhají oprávnění, Soustředění a nastavení iOS. Zapnutá preference není důkaz dostupného systémového oprávnění.
- Nastavení je experimentální; kontrola formátu a vztahů hodnot negarantuje spolehlivost detekce při libovolných prazích.
- Limit 10 000 bodů na jízdu, přepis celého JSON a možné ztracení dosud neuložených bodů při ukončení procesu.
- Vzdálenost je odhad z GPS; trvání zahrnuje přestávky. Spojení neurčuje řidiče ani stejné vozidlo.
- Minimum iOS 27.2; instalace a podepisování na osobním iPhonu zatím neověřené.
- Místní Git propojen s origin/main. Zápis přes shell může vyžadovat rozšířené oprávnění; poslední push přes shell neměl přihlášení, fungovalo propojení GitHub.

## Další úkol

Provést protokol 0.0.8 z README na iPhonu a zaznamenat výsledky. Podle výsledků vybrat případnou opravu; další funkční etapu nezahajovat automaticky.
