# Plán vývoje

- **Distribuce 2026-12-09:** lokální IPA 0.0.18 připraveno; zbývá instalace na iPhonu a obnovení vzdáleného sestavení (GitHub nepřidělil runner).

- **TachoSpy – přejmenování (2026-12-08):** aplikace, projekt, modul, schéma, zdroje a distribuce přejmenovány; sestavení a 67 testů prošlo. Zbývají interní targety v Xcode a publikování nové verze.

- **0.0.1 – základ (hotovo):** úvodní obrazovka, verze, dokumentace, místní Git, sestavení a spuštění v simulátoru. Ruční kontrola na iPhonu čeká na majitele.
- **0.0.2 – datový základ (hotovo):** model jízdy, lokální JSON archiv a konfigurovatelné experimentální parametry; 12 úspěšných jednotkových testů. Datová vrstva zatím bez napojení na UI.
- **0.0.3 – oprávnění a ruční záznam (implementováno):** Core Location v popředí, lokální ukládání bodů, obnova rozpracované jízdy a souhrn. Všech 23 testů a základní ovládání v simulátoru prošly. Dialog oprávnění a skutečná GPS na iPhonu čekají na ověření majitelem.
- **0.0.4 – detekce (implementováno):** volitelný Core Motion + poloha v popředí, předběžný konec, 34 úspěšných testů. Skutečné senzory na iPhonu čekají na ověření.
- **0.0.5 – pozadí a návaznost jízd (implementováno):** pokračování spuštěné polohy na pozadí, obnova rozpracované jízdy po restartu s ručním pokračováním, konzervativní spojování do 15 minut a 200 m. Všech 47 testů prošlo; reálný zamčený iPhone a spotřeba čekají na ověření.
- **0.0.6 – přehled (implementováno):** seznam uložených jízd, detail s mapou oddělených úseků, odhad zachycené vzdálenosti a volitelné lokální upozornění bez zvuku. Obnovena ikona auta v záhlaví a přidána hlavní ikona aplikace pro plochu. 59 úspěšných testů; reálné doručení na iPhonu čeká na ověření.
- **Příprava 0.0.7 (hotovo 2026-12-07):** opravené vazby po přejmenování projektu, sestavení a 59 testů úspěšné; aktualizované distribuční cesty.
- **0.0.7 – nastavení (implementováno):** formulář prahů, validace, výslovné uložení a obnova výchozích hodnot, 67 testů. Majitel potvrdil úspěšný test předchozí verze při zamčení a detekce startu/konce.
- **0.0.8 – ověřování (zahájeno):** automatická část hotová, 70 testů prošlo včetně dlouhé jízdy, opakovaného zastavení a GPS výpadku po upozornění. Protokol v README; skutečná spotřeba, senzory a oznámení čekají na test iPhonu.
- **Distribuce iOS:** ikona aplikace, automatické číslování verzí a vydávání IPA přes zdroj SideStore a AltStore Classic. Aktualizaci na fyzickém iPhonu ověřit se stávající instalací.

Parametry: jízda 20 km/h, potvrzení 20 s, zastavení 3 km/h, tiché upozornění po 60 s (vypnuto), předběžný konec po 180 s pozorované nečinnosti, spojování do 15 min. Rychlost sama nestačí. Všechny uvedené prahy jsou konfigurovatelné v aplikaci.

Další etapa začne až na pokyn majitele. Plán je pracovní, nikoli příslib spolehlivého rozpoznávání na pozadí.
