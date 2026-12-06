# Stav projektu

Aktualizováno: 2026-12-06. Etapa: 0.0.5.

## Distribuce iOS

- Ikona z dodaného obrázku je v katalogu aplikace. Zdroj SideStore používá stejnou ikonu a metadata ze sestaveného IPA.
- Místní Release sestavení pro iPhone vytvořilo IPA s verzí 0.0.11, buildem 7 a Bundle ID `cz.simek.tachosmirak`. Čísla byla simulována hodnotou běhu 6.
- Další místní sestavení vytvořilo verzi 0.0.12 s buildem 8. Pro obě IPA souhlasí velikost, verze, Bundle ID a minimální iOS v distribučním zdroji.
- Prošlo všech 47 stávajících testů. Při instalaci nové verze přes 0.0.5 na samostatném simulátoru zůstal zkušební archiv jízd shodný.
- Místní simulace publikování pokryla první a další vydání, opakování, obnovu konceptu, starší běh i chybu při nahrávání. Skutečné publikování z větve `main` a aktualizace přes SideStore na iPhonu čekají na ověření.

## Hotovo

- Záznam spuštěný v popředí podporuje příjem polohy na pozadí, s indikátorem iOS a oprávněním při používání.
- Nový režim v Configuration/Info.plist; archiv má ochranu umožňující zápis při zamčení po prvním odemčení.
- Detekce stále vyžaduje GPS a Core Motion, po přerušení nové důkazy. Výpadek GPS není zastavení.
- Atomické posouzení/spojení poslední předběžně ukončené jízdy: nejvýše 900 s (konfigurovatelné), použitelné body nejvýše 200 m od sebe. Zachované ID a body, nový úsek trasy přes přestávku.
- Ruční konec se nespojuje. Po restartu je pokračování rozpracované jízdy výslovné, automatický režim vypnutý.

## Ověření

- Opakované ověření 2026-12-06: BuildProject včetně testů úspěšné, bez chyb; RunAllTests znovu 47/47. GitHub Actions tím nejsou ověřeny.
- RunAllTests: 47 úspěšných, 0 neúspěšných, 0 přeskočených, 0 neprovedených.
- Nové testy: příjem na pozadí, oprávnění a návrat, zákaz nevyžádaného startu na pozadí, nový Motion stav po odmlce, automatický start/spojení/konec, časové hranice, polohová návaznost, ruční konec, bodový limit, atomické ukládání a poškozený archiv.
- Ověřen typ i hodnota UIBackgroundModes v sestavené testované aplikaci.
- Simulátor iPhone 17: InstallAndRun úspěšný; start → Home (RunningInBackground) → návrat zachoval otevřenou jízdu i proces. Ukončení a souhrn fungují, při kontrole přibyla devátá testovací jízda bez GPS bodů. První tap na ukončení po návratu nereagoval, opakovaný uspěl. Aplikace zůstala otevřená.
- Skutečný iPhone, GPS při zamčení, Core Motion při suspendaci, ochrana souboru při reálném zamčení, spotřeba a dlouhá jízda: neověřeno.

## Známá omezení

- iOS může aplikaci ukončit nebo omezit doručování. Vynucené ukončení/restart nepřekonáváme; otevřít aplikaci a pokračovat ručně.
- Automatický režim používá polohu i mezi jízdami až do vypnutí, nutné změřit spotřebu.
- Žádné mapy a systémová oznámení; volitelných 60 sekund zobrazí jen zprávu v UI.
- Parametry přes API bez formuláře; načítají se při novém spuštění.
- Limit 10 000 bodů na jízdu a přepis celého JSON archivu. Pro dlouhodobý provoz nutné vyhodnotit efektivnější ukládání.
- Spojování je experimentální odhad; neurčuje stejné vozidlo či řidiče. Délka spojené jízdy zahrnuje přestávku.
- Při vynuceném ukončení mohou chybět dosud neuložené body.
- Při posunutí obrazovky zasahuje odcházející nadpis pod stavový řádek; hlavní ovládání a souhrn jsou čitelné. K doladění v etapě přehledu.
- Drobná lokalizační odchylka systémového data v simulátoru („at“).
- Minimum iOS 27.2; kompatibilita majitelova iPhonu nepotvrzená.
- Verze 0.0.5 nahrána přes propojení GitHub do soukromého repozitáře zg7bgcj9tm/tachosmirak, větev main. Místní main nyní navazuje na historii origin/main; propojení a fetch uspěly s rozšířeným oprávněním.

## Další úkol

Majitel ověří pozadí na skutečném iPhonu podle README. Etapa 0.0.6: přehled po zaparkování, mapy a volitelná tichá oznámení. Zahájit až na další pokyn majitele.
