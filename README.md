# EarthWorks Terra voor Farming Simulator 25

Dezelfde mod als Earthworks, maar voor **TerraFarm** in plaats van EarthAssist. Gebruik één van de twee, niet allebei.

Het werkscherm van Trimble Earthworks op het scherm in de cabine van een graafmachine: bovenaanzicht, zijaanzicht en dwarsprofiel met het ontwerp, een lichtbalk, en hoeveel de snijkant links, in het midden en rechts boven (CUT) of onder (FILL) het ontwerp zit.

![Het werkscherm](docs/scherm-voorbeeld.png)

Earthworks is een *specialization*, net als LoadAssist: op zichzelf doet de mod niets. Een voertuigmod voegt hem toe met één regel in zijn `modDesc.xml` en een `<earthworks>` tag in de xml van het voertuig.

## Wat je nodig hebt

- **TerraFarm** (`FS25_0_TerraFarm`). EarthWorks Terra meet zelf niets in:
  - de **snijkant** is de werkrand van de TerraFarm-machine: de kraan zelf of de aangekoppelde bak. Staat er een aan, dan die. In de bak hoeft niets bij.
  - de **ontwerpen** zijn de gebieden van TerraFarm (polygonen en paden). Het scherm rekent met het gebied onder het midden van de snijkant; liggen er meer, dan het diepste.
- Een voertuig met een schermvlak in de cabine.

Zet de map `FS25_0_EarthWorks_Terra` in `Documenten\My Games\FarmingSimulator2025\mods`. De map moet precies zo heten.

## Toevoegen aan een voertuig

**1. In de `modDesc.xml` van het voertuig**

```xml
<vehicleTypes>
  <type name="mijnKraan" parent="...">
    <specialization name="FS25_0_EarthWorks_Terra.earthworks" />
  </type>
</vehicleTypes>

<dependencies>
  <dependency>FS25_0_EarthWorks_Terra</dependency>
</dependencies>
```

**2. In de xml van het voertuig**

Het kleinste werkende voorbeeld:

```xml
<earthworks mainScreenNode="0>0|2|1|0|3|1" />
```

Met alles erbij:

```xml
<earthworks machine="wheeledExcavator" offScreenNode="0>0|2|1|0|3|0" mainScreenNode="0>0|2|1|0|3|1">
  <screen topLeftNode="0>0|2|1|0|3|2" topRightNode="0>0|2|1|0|3|3" bottomLeftNode="0>0|2|1|0|3|4"
          debug="false" />
</earthworks>
```

| Attribuut | Wat het doet |
|---|---|
| `mainScreenNode` | Het schermvlak (een vorm). Hier wordt het werkscherm overheen getekend zolang de motor draait. Van buitenaf zie je deze vorm zelf, dus zet er een afbeelding van het scherm op. Verplicht. |
| `machine` | Welke machine het scherm tekent: `excavator` (rupskraan, standaard), `wheeledExcavator` (kraan op banden) of `wheelLoader` (wiellader, met de knik naar de bak toe). Een bulldozer kan niet: het scherm tekent alleen een bak, geen blad. |
| `offScreenNode` | De vorm van het scherm dat uit staat. Zichtbaar zolang de motor uit is. |
| `screen#topLeftNode`, `topRightNode`, `bottomLeftNode` | Drie lege nodes op de hoeken van het beeld. De betrouwbaarste manier: midden, stand en maat komen precies hieruit. |
| `screen#alignNode` | Zonder hoek-nodes: een node met Y omhoog langs het scherm en Z loodrecht erop, naar de bestuurder. Zonder `alignNode` gelden de assen van `mainScreenNode` zelf. |
| `screen#aspect` | Zonder hoek-nodes: breedte / hoogte van het scherm (standaard 571 / 365 = 1,564). |
| `screen#size` | Zonder hoek-nodes: de precieze maat in meter, `breedte hoogte`. |
| `screen#offset` | Het beeld verschuiven in meter: `rechts omhoog`, met een derde getal ook naar de bestuurder toe. |
| `screen#roll` | Het beeld draaien in graden (+ = tegen de klok in). |
| `screen#overlay` | `false` zet het getekende scherm uit; dan blijft alleen de 3D-vorm over. |
| `screen#debug` | `true` tekent een paarse rand om het schermvlak, om het af te stellen. |

Het schermvlak wordt bij het eerste tekenen bepaald; de uitkomst staat in `log.txt` (zoek op `Earthworks: scherm`). Staat het beeld scheef of gespiegeld, zet dan hoek-nodes. Het beeld vult altijd het hele glas. Heeft het glas een andere verhouding dan 571 : 365, dan rekt het beeld mee; zet de hoek-nodes op 571 : 365 (bijvoorbeeld 0,193 × 0,124 m) voor een beeld zonder uitrekken.

## Het scherm

- **Inloggen**: na het starten van de motor vraagt het scherm eerst een pincode van 4 cijfers (standaard `0000`). Intoetsen gaat in het menu (<kbd>Ctrl</kbd> + <kbd>T</kbd>) op het cijferblok; tot dan doen het scherm, de offset-toetsen, de piepjes en de kaart niets. Motor uit = weer uitgelogd.
- **Van buitenaf** (third person): het werkscherm staat als venster in een hoek van je beeld, standaard rechtsonder. Hoek (of uit) en grootte kies je in het menu onder het schermpje. Het menu zelf toont het scherm groot, dan is het venster weg.
- **Regel bovenaan**: de naam van het ontwerp en de offset.
- **Lichtbalk** (links): rood boven het midden als de snijkant te hoog zit, blauw eronder als hij te laag zit; elk blokje is 5 cm en hoe verder naar buiten, hoe donkerder. In het midden wijzen twee pijlen naar elkaar toe: allebei groen op hoogte (standaard tot 2 cm erboven en 2 cm eronder, in te stellen in het menu).
- **Vakken**: standaard drie (rechts groot, links twee kleine), in het menu ook één of twee. Elk vak toont een aanzicht naar keuze:
  - **Bovenaanzicht**: de giek wijst omhoog. Het ontwerp waar je in staat is groen, de andere zijn donker. De stippelcirkel heeft een straal van 9 m, of meer als de bak verder komt (een long reach): dan reiken alle aanzichten ook verder, zodat de bak in beeld blijft. Dat gaat alleen omhoog en staat na het laden weer op 9 m.
  - **Zijaanzicht**: de machine van opzij langs de giek, met het terrein en het doel. De knik van de arm is geschat, de punt klopt. De arm houdt de langste lengte die hij gehaald heeft: haal je de bak naar je toe, dan knikt hij in plaats van te krimpen (na het laden begint dat opnieuw).
  - **Dwarsprofiel**: de bak van achteren gezien. Donker = het terrein, groen = het doel, paars = de snijkant.
  - **3D**: standaard van achter en boven de machine langs de giek: het terrein als raster, de ontwerpen, de cirkel, de machine en de bak met de snijkant. In het menu draai je de camera zelf (zie hieronder); die hoek draait mee met de giek.

  In het boven-, zij- en 3D-aanzicht staat hetzelfde dichte model, geel met schaduw. De rupskraan heeft rupsen met frame en wielen, een grijs contragewicht, roosters, een uitlaat, een cabine met ramen en stijlen (links), een giek met knik, een steel en de hef-, steel- en bakcilinder. De kraan op banden heeft dezelfde bovenwagen op vier dubbele wielen met een schuifblad en stempels; de wiellader heeft hefarmen met cilinders en kantelstangen. De lengtes van giek en steel zijn geschat; de bak staat altijd precies op de snijkant. Hangt er geen bak aan, dan blijven de giek en de steel (of de hefarmen) staan, tot het koppelpunt van de machine. Het beeld wordt 15 keer per seconde opnieuw uitgerekend (dat spaart FPS); het schuift wel elk beeld mee met de cabine.
- **Balk onderaan**: CUT (snijkant boven het doel) of FILL (eronder) links, midden en rechts, en de naam van de bak zoals in de winkel, zonder maat (een lange naam wordt kleiner; leeg als de kraan zelf de TerraFarm-machine is). Boven de streep wijst een rode driehoek omlaag bij CUT, eronder een blauwe omhoog bij FILL; de andere is donkergrijs. Op hoogte is de streep groen. Buiten een ontwerp staat er `-.--`. Het gekozen meetpunt (zie het menu) staat geel en vet. Staat de lijn aan, dan staat rechts in de regel bovenaan `LIJN 0.50 R` (of `L`): hoe ver de bak rechts of links van de lijn A-B zit.
- **TE DIEP**: zakt een punt van de snijkant dieper dan de grens voor groen onder het doel, dan knippert de rand van het scherm rood met `TE DIEP` erin (uit te zetten in het menu).
- **De kaart**: in het bovenaanzicht kleurt elk stuk grond (50 × 50 cm) waar de bak de grond geraakt heeft: rood te hoog, groen goed, blauw te laag, vergeleken met het ontwerp onder de bak nu. De kaart wordt opgenomen terwijl je werkt (alleen waar de bak de grond raakt, niet in de lucht) en bewaard bij het opslaan in `earthworks_terra.xml` in de map van de savegame.
- **Punten A en B** staan als schijfjes met een lijn ertussen in het boven- en 3D-aanzicht.

## Het menu

Met <kbd>Ctrl</kbd> + <kbd>T</kbd> gaat het werkscherm groot open. Je bedient het met de muis op het scherm zelf, zoals op de echte tablet:

- **De naam van het ontwerp** (linksboven): een lijst met **Automatisch (onder de bak)** en alle gebieden van TerraFarm. Automatisch rekent het scherm met het gebied onder de snijkant; buiten elk gebied staat de naam van het werkgebied van de machine. Kies je een gebied, dan rekent het scherm (lichtbalk, CUT/FILL, naam) alleen met dat gebied, ook als de bak erbuiten is (dan `-.--`), en wordt het ook het werkgebied van de TerraFarm-machine (en dat gaat aan). Deze keuze geldt tot je een andere savegame laadt; daarna staat hij weer op Automatisch.
- **De pijlen naast de offset** (0.00 M): het ontwerp 5 cm omhoog of omlaag, net als <kbd>Ctrl</kbd> + <kbd>Page Up</kbd> / <kbd>Page Down</kbd>.
- **De pijlen midden in de lichtbalk**: **Groen op hoogte**, tot hoeveel cm boven (**Boven**) en onder (**Onder**) het doel de lichtbalk en de streep onderaan groen zijn, van 0 tot 50 cm. Erboven rood, eronder blauw.
- **Het schermpje rechtsboven**: de **indeling** (1, 2 of 3 vakken) en per vak het **aanzicht** (bovenaanzicht, zijaanzicht, dwarsprofiel of 3D). Klik op de pijlen of draai het muiswiel boven de regel.
- **Het schermpje** (boven, links van het belletje): de **helderheid** van het scherm (30 tot 150 %), en voor **van buitenaf** de **hoek** van het venster (rechtsonder, rechtsboven, linksboven, linksonder of uit) en de **grootte** (klein, middel, groot). Onder **Bak in 3D** kies je bij **Steel** wat er tussen steel en bak zit: een **vaste bak** (standaard), een **kantelstuk** of een **draaikantelstuk**. Een kantelstuk (0,4 m) heeft de beugel met bussen, pennen en moeren aan de steel; daaronder de kantelwieg met kantelas, twee ronde kantelcilinders en vier slangen, en het snelwisselplaatje met bouten en vergrendeling. De bak kantelt dan mee met de snijkant (om de kantelas, haaks op de steel), maar draait niet. Een draaikantelstuk (0,6 m) heeft daarbij nog het ronde draaihuis met flens en de zilveren draaikrans met bouten; de bak draait en kantelt dan mee met de snijkant. Dit geldt voor het 3D- en bovenaanzicht; niet bij de wiellader. Geldt voor alle kranen.
- **Het belletje** (boven): **Piepjes** aan of uit (standaard uit) en het **volume**. Elke toestand heeft een eigen geluid: te hoog = snelle hoge piepjes, op hoogte = een doorlopende rustige toon, te laag = trage lage piepjes, te diep = een snel tweetonig alarm. Ver van het doel is het stil. Bij het instellen van het volume hoor je de toon van op hoogte.
- **Het poppetje** (boven): de **taal** van het scherm: English (standaard), Nederlands of Deutsch. Alle teksten wisselen mee, ook CUT / FILL onderaan (in het Nederlands AFGRAVEN / OPHOGEN) en de naam van een ontwerp dat je hier maakt. Namen van ontwerpen en bakken blijven zoals ze zijn. Daaronder **Pincode wijzigen** (toets op het cijferblok 4 nieuwe cijfers in en klik OK; wissen op een lege invoer gaat terug zonder te wijzigen, de code geldt voor alle kranen) en **Uitloggen** (meteen weer het inlogscherm).
- **Het raster** (boven, rechts van het poppetje): de **kaart** tonen of niet, hoeveel m² erop staat, en **wissen** (twee keer klikken).
- **De bakknop** (rechts): het **meetpunt** waar lichtbalk en piepjes op letten (links, midden, rechts of 2 punten: de laagste van links en rechts) en **Te diep** aan of uit.
- **Het ronde knopje** (rechtsonder): **A hier** en **B hier** zetten een punt op de snijkant, met de afstand, het hoogteverschil en de helling ertussen, en **wissen**. **Lijn A-B** zet de lijngeleiding aan. Onder **Ontwerp in TerraFarm** maakt **Vlak hier** een pad van 10 m lang en 10 m breed op de hoogte van de snijkant, langs de giek met de bak in het midden, en **Helling A-B** een pad van A naar B met die helling, ook 10 m breed. Ze komen in TerraFarm als gewone paden en worden meteen het werkgebied van de machine; de punten zelf verdwijnen na het laden.
- **Elk vak**: het muiswiel zoomt in en uit (tot 2x dichterbij of verder weg). Elk aanzicht onthoudt zijn eigen zoom. Het boven- en zijaanzicht zoomen rond de bak, zodat die op zijn plek blijft.
- **Een 3D-vak**: sleep daarnaast met de linker muisknop. Links-rechts draait de camera rond de kraan, op-neer kijkt hij van hoger of lager.

Wat je kunt aanklikken licht op onder de muis. Een klik naast een open venster sluit het. Alles geldt meteen, ook op het scherm in de cabine. Sluiten met <kbd>Esc</kbd>, weer <kbd>Ctrl</kbd> + <kbd>T</kbd> of een klik naast het scherm; dan worden de keuzes (behalve het gebied en de offset) bewaard in `Documenten\My Games\FarmingSimulator2025\modSettings\FS25_0_EarthWorks_Terra.xml`, voor alle savegames.

Staat het spel op mijlen, dan toont het scherm voet (FT), anders meter (M).

## De nieuwe stijl

Naast het gele scherm is er de stijl van de nieuwste Trimble Earthworks. Kiezen: <kbd>Ctrl</kbd> + <kbd>T</kbd>, het schermpje bovenin, **Stijl**: geel (standaard), nieuw licht of nieuw donker. De keuze geldt voor alle kranen en wordt bewaard. Het menu werkt hetzelfde; dit is er anders of extra:

- **Lichtbalken** links (hoogte), boven (hoe ver de bak links of rechts zit van het hart van het pad van TerraFarm, met de afstand erbij; staat **Lijn A-B** aan, dan van die lijn; een vlak of put heeft geen hart, dan blijft hij grijs) en rechts, met de naam van het ontwerp, de horizontale offset (naast de lijn) en de verticale offset in de balk bovenaan.
- **3D** staat schuin van achteren, met gevulde vlakken en taluds van de ontwerpen, de lijn A-B met pijlen, de punten als spelden, de machinegrens en het focuspunt. Het ronde knopje linksboven zet de camera terug.
- **Afgraven / ophogen**: een extra aanzicht, ook in het gele scherm.
- **Vergroten**: het knopje rechtsboven in een vak zet dat vak op het hele beeld; nog een keer en het gaat terug.
- **Tegels onderaan**: twee bladzijden van vier. Klik op een tegel om te kiezen wat erin staat (afgraven links, midden en rechts, hoogte, noord, oost, helling, kanteling, bereik en meer).
- **Overlays** (het stapeltje rechtsboven): elk onderdeel van het beeld aan of uit.
- **Verticale offset**: klik op de waarde om er hooguit vijf te bewaren en terug te kiezen.
- **Diepte en helling** (rechtsonder): werken zonder ontwerp. Leg met de bak de richting en de hoogte vast en kies de helling vooruit en opzij in procent. Alleen voor het scherm en AUTO, en alleen tot je het spel afsluit.
- **Kaart nakijken**: klik in het bovenaanzicht om de gemeten waarde op die plek te zien.
- **Dashboard**: klik op Trimble Earthworks linksboven.

### AUTO

Naar *Autos* van Trimble: jij beweegt alleen de arm, AUTO doet de rest. Klik in het menu op een van de tabjes **HANDMATIG** onderin en kies:

| Werkwijze | Wat AUTO stuurt |
|---|---|
| Diepte | De giek en de bak: de snijkant blijft op het ontwerp en de bak houdt zijn hoek |
| Kantelen | Het kantelstuk: de snijkant ligt in de dwarshelling van het ontwerp |
| Diepte en kantelen | Allebei |

- **Bakhoek**: *Vasthouden* houdt de hoek die de bak had toen AUTO het overnam. Of kies een vaste hoek met het ontwerp van -10 tot 45 graden (+ = de achterkant van de bak omhoog).
- AUTO neemt het over zodra je de arm beweegt en de snijkant dicht genoeg bij het ontwerp is: 40 cm voor de diepte, 1 m voor het kantelen (ook bij het bewegen van de giek). Laat je de arm los, dan stopt alles.
- **Zelf sturen gaat altijd voor**: beweeg je de giek, de bak of het kantelstuk, dan laat AUTO los. Draaien van de bak doe je altijd zelf.
- De tabjes onderin tonen de stand, links kantelen en rechts diepte: grijs `HANDMATIG`, blauw `AUTO KLAAR` (wacht op de arm of is te ver weg), groen `AUTO` (stuurt nu) en oranje `NIET KLAAR` (geen ontwerp onder de bak, geen kantelstuk, of een machine zonder losse arm, zoals een wiellader).
- AUTO volgt het ontwerp met de offset, of het vlak van diepte en helling. Bij een vaste bak op een dwarshelling raakt de laagste hoek het ontwerp.
- Na het uitzetten van de motor staat AUTO uit. In multiplayer stuurt de server de giek; dan moet de server deze versie van de mod ook hebben.

Niet nagemaakt: de camera (AR), het wegen van de lading, verboden zones en de licenties van het echte systeem.

## Toetsen

| Functie | Toets |
|---|---|
| Offset +5 cm (het doel ligt hoger dan het ontwerp) | <kbd>Ctrl</kbd> + <kbd>Page Up</kbd> |
| Offset -5 cm | <kbd>Ctrl</kbd> + <kbd>Page Down</kbd> |
| Menu (scherm instellen) | <kbd>Ctrl</kbd> + <kbd>T</kbd> |

Aanpassen kan bij Instellingen, Besturing. De offset geldt alleen voor het scherm en AUTO (TerraFarm graaft nog steeds naar het gebied zelf) en staat na het laden weer op 0.

## Mappen

| Bestand | Inhoud |
|---|---|
| `scripts/Earthworks.lua` | De specialization: de xml, de toetsen en het meten via TerraFarm |
| `scripts/EarthworksFontData.lua`, `textures/font_*.png` | De letters (Archivo, SIL OFL, zie `textures/font_LICENTIE.txt`), overgenomen uit EarthAssist |
| `scripts/EarthworksScreen.lua` | Het schermvlak, het tekenvlak (van LoadAssist), het werkscherm, de instellingen en het menu |
| `scripts/EarthworksModern.lua` | De nieuwe stijl: kleuren, balken, tegels, vensters en wat de aanzichten daar extra tonen |
| `scripts/EarthworksAutos.lua` | AUTO: zoekt de draaipunten van de machine en stuurt giek, bak en kantelstuk bij |
| `textures/icons.png`, `textures/triangle.png` | De symbolen van de nieuwe stijl, en een driehoek voor gevulde vlakken |
| `textures/shapes.png` | Vier witte vormen (schijf, driehoek, afgerond vierkant, bak) die het scherm inkleurt |
| `sounds/*.ogg` | De piepjes: `hoog`, `goed`, `laag` en `diep` |
| `tools/maak-afbeeldingen.ps1` | Maakt `shapes.png`, `icons.png`, `triangle.png` en `icon.png` opnieuw |
| `tools/maak-geluiden.ps1` | Berekent de piepjes en zet ze met ffmpeg (libvorbis) om naar `sounds/*.ogg`; toonhoogte en lengte staan onderaan het script |
| `tools/proefdraai.ps1` | Voert de scripts buiten het spel uit met een nagebootst spel, controleert de uitkomsten en tekent `docs/scherm-voorbeeld.png`. Gebruikt de Lua van OBS Studio. |

Trimble en Earthworks zijn merken van Trimble Inc. Het scherm is nagetekend; er zitten geen bestanden van Trimble in deze mod.
