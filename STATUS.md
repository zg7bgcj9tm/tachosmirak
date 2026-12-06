# Stav projektu

Aktualizováno: 2026-12-06. Etapa: 0.0.6.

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
- Fyzický iPhone, skutečné doručení/smazání oznámení při zamčení, GPS a Core Motion na pozadí, spotřeba a dlouhá jízda: neověřeno.
- GitHub Actions nejsou tímto místním sestavením ověřeny.

## Známá omezení

- Příjem po vynuceném ukončení/restartu se sám neobnoví; otevřít aplikaci a pokračovat ručně.
- Automatická detekce používá polohu i mezi jízdami, nutné změřit spotřebu.
- Mapový podklad vyžaduje dostupné služby Apple Maps; offline zobrazení není garantované. Archiv jízd se neodesílá.
- Oznámení podléhají oprávnění, Soustředění a nastavení iOS. Zapnutá preference není důkaz dostupného systémového oprávnění.
- Číselné parametry zatím přes API; v UI pouze volba tichého upozornění.
- Limit 10 000 bodů na jízdu, přepis celého JSON a možné ztracení dosud neuložených bodů při ukončení procesu.
- Vzdálenost je odhad z GPS; trvání zahrnuje přestávky. Spojení neurčuje řidiče ani stejné vozidlo.
- Minimum iOS 27.2; instalace a podepisování na osobním iPhonu zatím neověřené.
- Místní Git propojen s origin/main. Zápis přes shell může vyžadovat rozšířené oprávnění; poslední push přes shell neměl přihlášení, fungovalo propojení GitHub.

## Další úkol

Ověřit verzi 0.0.6 na iPhonu podle README: záznam při zamčení, přehled skutečné trasy a volitelné tiché upozornění. Navržená etapa 0.0.7 bude řešit výsledky testu a spotřebu; zahájit až na další pokyn majitele.
