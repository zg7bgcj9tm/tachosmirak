# Plán vývoje

- **0.0.1 – základ (hotovo):** úvodní obrazovka, verze, dokumentace, místní Git, sestavení a spuštění v simulátoru. Ruční kontrola na iPhonu čeká na majitele.
- **0.0.2 – datový základ (hotovo):** model jízdy, lokální JSON archiv a konfigurovatelné experimentální parametry; 12 úspěšných jednotkových testů. Datová vrstva zatím bez napojení na UI.
- **0.0.3 – oprávnění a ruční záznam (implementováno):** Core Location v popředí, lokální ukládání bodů, obnova rozpracované jízdy a souhrn. Všech 23 testů a základní ovládání v simulátoru prošly. Dialog oprávnění a skutečná GPS na iPhonu čekají na ověření majitelem.
- **0.0.4 – detekce (implementováno):** volitelný Core Motion + poloha v popředí, předběžný konec, 34 úspěšných testů. Skutečné senzory na iPhonu čekají na ověření.
- **0.0.5 – pozadí a návaznost jízd (implementováno):** pokračování spuštěné polohy na pozadí, obnova rozpracované jízdy po restartu s ručním pokračováním, konzervativní spojování do 15 minut a 200 m. Všech 47 testů prošlo; reálný zamčený iPhone a spotřeba čekají na ověření.
- **0.0.6 – přehled (implementováno):** seznam uložených jízd, detail s mapou oddělených úseků, odhad zachycené vzdálenosti a volitelné lokální upozornění bez zvuku. Obnovena ikona auta v záhlaví a přidána hlavní ikona aplikace pro plochu. 59 úspěšných testů; reálné doručení na iPhonu čeká na ověření.
- **0.0.7 – ověření na iPhonu (návrh):** GPS při zamčení, Core Motion a oznámení; opravy podle výsledků, měření spotřeby a rozhodnutí o ukládání tras.
- **Distribuce iOS:** ikona aplikace, automatické číslování verzí a vydávání IPA přes zdroj SideStore a AltStore Classic. Aktualizaci na fyzickém iPhonu ověřit se stávající instalací.

Parametry: jízda 20 km/h, potvrzení 20 s, zastavení 3 km/h, tiché upozornění po 60 s (vypnuto), předběžný konec po 180 s pozorované nečinnosti, spojování do 15 min. Rychlost sama nestačí. Všechny hodnoty budou konfigurovatelné.

Další etapa začne až na pokyn majitele. Plán je pracovní, nikoli příslib spolehlivého rozpoznávání na pozadí.
