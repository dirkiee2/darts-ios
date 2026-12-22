#!/usr/bin/env bash
# Installeert de app in een iPhone-simulator en maakt schermafbeeldingen in licht en donker.
# De app draait in proefmodus (-dartsProef …): verzonnen gegevens, echte gegevens blijven onaangeroerd.
# Gebruik: scripts/schermen.sh <pad/naar/Darts.app> <uitvoermap>
set -euo pipefail
APP="$1"
OUT="$2"
mkdir -p "$OUT"
BUNDLE=nl.dirkdarts.app

DEVICE=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
data = json.load(sys.stdin)["devices"]
def versie(rt):
    m = re.search(r"iOS-([0-9-]+)$", rt)
    return tuple(int(x) for x in m.group(1).split("-")) if m else ()
runtimes = sorted((rt for rt in data if versie(rt)), key=versie)
devs = [d for rt in runtimes for d in data[rt]]
uit = ("Plus", "Max", "SE", "Duo")
pick = []
for rt in reversed(runtimes):
    pick = [d for d in data[rt] if d["name"].startswith("iPhone") and not any(w in d["name"] for w in uit) and "e" != d["name"][-1]]
    if pick: break
gekozen = (pick or devs)[-1]
rt = next((r for r in runtimes if gekozen in data[r]), "?")
print("Gekozen:", gekozen["name"], rt.split(".")[-1], file=sys.stderr)
print(gekozen["udid"])
')
echo "Simulator: $DEVICE"
xcrun simctl boot "$DEVICE" || true
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
xcrun simctl install "$DEVICE" "$APP"

# shot <naam> <light|dark> [opstartparameters...]
shot() {
  local name="$1" mode="$2"; shift 2
  xcrun simctl ui "$DEVICE" appearance "$mode" || true
  xcrun simctl terminate "$DEVICE" "$BUNDLE" 2>/dev/null || true
  xcrun simctl launch "$DEVICE" "$BUNDLE" "$@" || return 1
  sleep "${SLAAP:-5}"
  xcrun simctl io "$DEVICE" screenshot "$OUT/$name.png" || return 1
  # Een leeg scherm (alleen de statusbalk) is een heel klein bestand: de app was nog niet klaar. Dan één keer opnieuw, langer wachten.
  if [ "$(wc -c < "$OUT/$name.png")" -lt 100000 ]; then
    echo "  $name lijkt leeg, nog een keer"
    xcrun simctl terminate "$DEVICE" "$BUNDLE" 2>/dev/null || true
    xcrun simctl launch "$DEVICE" "$BUNDLE" "$@"
    sleep 12
    xcrun simctl io "$DEVICE" screenshot "$OUT/$name.png"
  fi
  echo "Schermafbeelding: $name ($mode)"
}

shot 1-start light -dartsProef twee
shot 1b-start-leeg light -dartsProef leeg
shot 1e-start-opnieuw light -dartsProef opnieuw
shot 1f-start-opnieuw-donker dark -dartsProef opnieuw
shot 2-nieuw light -dartsProef leeg -dartsScherm nieuw
shot 2b-nieuw-vier light -dartsProef leeg -dartsScherm nieuw-vier
SLAAP=9 shot 3-spel-twee light -dartsProef twee -dartsScherm spel
shot 3b-spel-twee-donker dark -dartsProef twee -dartsScherm spel
shot 3s-spel-spraak light -dartsProef twee -dartsScherm spel -dartsSpraak YES
shot 3s2-spel-spraak-donker dark -dartsProef twee -dartsScherm spel -dartsSpraak YES
SLAAP=9 shot 3f-finish light -dartsProef twee -dartsScherm spel -dartsFinish YES
shot 3p-per-pijl light -dartsProef twee -dartsScherm spel -dartsPerPijl YES
shot 3p-per-pijl-donker dark -dartsProef twee -dartsScherm spel -dartsPerPijl YES
shot 3p-per-pijl-vier light -dartsProef vier -dartsScherm spel -dartsPerPijl YES
shot 3d-spel-vier light -dartsProef vier -dartsScherm spel
shot 3e-spel-vier-donker dark -dartsProef vier -dartsScherm spel
shot 3g-spel-vier-groot light -dartsProef vier -dartsScherm spel -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 3h-spel-doublein light -dartsProef doublein -dartsScherm spel
shot 3h2-spel-doublein-donker dark -dartsProef doublein -dartsScherm spel
shot 3c-spel-alleen light -dartsProef een -dartsScherm spel
SLAAP=9 shot 4-einde light -dartsProef einde -dartsScherm spel
SLAAP=9 shot 4b-einde-donker dark -dartsProef einde -dartsScherm spel
shot 4c-einde-vier light -dartsProef eindevier -dartsScherm spel
shot 4d-einde-vier-groot light -dartsProef eindevier -dartsScherm spel -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 5-uitslagen light -dartsProef twee -dartsScherm uitslagen
shot 5b-uitslag-detail light -dartsProef twee -dartsScherm uitslag
shot 6-statistieken light -dartsProef twee -dartsScherm statistieken
shot 6b-statistieken-donker dark -dartsProef twee -dartsScherm statistieken
shot 6c-statistieken-groot light -dartsProef twee -dartsScherm statistieken -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 6d-statistieken-leeg light -dartsProef leeg -dartsScherm statistieken
# Eerst een wegwerpopname, zodat een melding van de simulator weg is voor de echte opname.
shot wegwerp light -dartsProef leeg
rm -f "$OUT/wegwerp.png"
SLAAP=9 shot 7-toernooi-nieuw light -dartsProef toernooi -dartsScherm toernooinieuw
shot 7b-toernooi light -dartsProef toernooi -dartsScherm toernooi
shot 7c-toernooi-donker dark -dartsProef toernooi -dartsScherm toernooi
shot 7d-toernooi-einde light -dartsProef toernooiklaar -dartsScherm toernooieinde
shot 7e-toernooi-groot light -dartsProef toernooi -dartsScherm toernooi -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 7f-toernooi-ax light -dartsProef toernooi -dartsScherm toernooi -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL
shot 7g-borden-leider light -dartsProef borden -dartsScherm toernooi
shot 7g2-borden-leider-donker dark -dartsProef borden -dartsScherm toernooi
shot 7h-borden-deelnemer-kwijt light -dartsProef borden-deelnemer -dartsScherm toernooi
shot 7i-meedoen light -dartsProef leeg -dartsScherm meedoen
shot 7i2-meedoen-leeg light -dartsProef leeg -dartsScherm meedoen-leeg
shot 8g-gegevens light -dartsProef leeg -dartsScherm gegevens
shot 8g2-gegevens-donker dark -dartsProef leeg -dartsScherm gegevens
shot 8j-over light -dartsProef leeg -dartsScherm over
shot 8j2-over-donker dark -dartsProef leeg -dartsScherm over
shot 8j3-privacy light -dartsProef leeg -dartsScherm privacy
shot 8j4-privacy-donker dark -dartsProef leeg -dartsScherm privacy
shot 1d-start-groot light -dartsProef twee -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 8-oefenen light -dartsProef twee -dartsScherm oefenen
shot 8b-bobs27 light -dartsProef twee -dartsScherm oefen-bobs27
shot 8c-shanghai-donker dark -dartsProef twee -dartsScherm oefen-shanghai
shot 8d-halveit light -dartsProef twee -dartsScherm oefen-halveit
shot 8d2-halveit-donker dark -dartsProef twee -dartsScherm oefen-halveit
shot 8b2-bobs27-donker dark -dartsProef twee -dartsScherm oefen-bobs27
shot 8e-oefenen-groot light -dartsProef twee -dartsScherm oefenen -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 8f-rondklok light -dartsProef twee -dartsScherm oefen-klok
shot 8f2-rondklok-donker dark -dartsProef twee -dartsScherm oefen-klok
shot 8g-uitgooi light -dartsProef twee -dartsScherm oefen-uitgooi
shot 8g2-uitgooi-donker dark -dartsProef twee -dartsScherm oefen-uitgooi
# Het resultaatvenster komt pas na het opstarten van de oefening: extra wachttijd.
SLAAP=9 shot 8h-oefen-einde-record light -dartsProef twee -dartsScherm oefen-einde
SLAAP=9 shot 8h2-oefen-einde-record-donker dark -dartsProef twee -dartsScherm oefen-einde
SLAAP=9 shot 8i-oefen-einde-eerste light -dartsProef twee -dartsScherm oefen-eerste
shot 6e-statistieken-oefenen light -dartsProef twee -dartsScherm statistieken-oefenen
shot 1c-start-toernooi light -dartsProef toernooi
shot 9-cricket light -dartsProef cricket -dartsScherm cricket
shot 9b-cricket-donker dark -dartsProef cricket -dartsScherm cricket
shot 9c-cricket-vier light -dartsProef cricket-vier -dartsScherm cricket
shot 9c2-cricket-vier-donker dark -dartsProef cricket-vier -dartsScherm cricket
shot 9c3-cricket-vier-xxl light -dartsProef cricket-vier -dartsScherm cricket -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 9c4-cricket-drie light -dartsProef cricket-drie -dartsScherm cricket
shot 9d-cricket-einde light -dartsProef cricket-einde -dartsScherm cricket
shot 9e-nieuw-cricket light -dartsProef leeg -dartsScherm nieuw-cricket
shot 9f-cricket-xxl light -dartsProef cricket -dartsScherm cricket -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 9g-uitslag-cricket light -dartsProef twee -dartsScherm uitslag-cricket
shot 9h-start-cricket light -dartsProef cricket
shot 9i-statistieken-cricket light -dartsProef twee -dartsScherm statistieken-cricket
shot 9j-cricket-treble light -dartsProef cricket -dartsScherm cricket -dartsKeer 3
shot 2-nieuw-bot light -dartsProef leeg -dartsScherm nieuw-bot
shot 3f-spel-bot light -dartsProef bot -dartsScherm spel
shot 3f2-spel-bot-denkt light -dartsProef bot-denkt -dartsScherm spel
shot 3f3-spel-bot-donker dark -dartsProef bot -dartsScherm spel
shot 3f4-spel-bot-uitgooi light -dartsProef bot-uitgooi -dartsScherm spel
shot 9k-killer light -dartsProef killer -dartsScherm killer
shot 9k2-killer-donker dark -dartsProef killer -dartsScherm killer
shot 9l-killer-nieuw light -dartsProef leeg -dartsScherm killer-nieuw
shot 9m-killer-einde light -dartsProef killer-einde -dartsScherm killer
shot 9n-killer-groot light -dartsProef killer -dartsScherm killer -UIPreferredContentSizeCategoryName UICTContentSizeCategoryXXL
shot 9o-cricket-bot light -dartsProef cricket-bot -dartsScherm cricket
shot 9o2-cricket-bot-donker dark -dartsProef cricket-bot -dartsScherm cricket
shot 9o3-cricket-bot-denkt light -dartsProef cricket-bot-denkt -dartsScherm cricket
shot 9p-nieuw-cricket-bot light -dartsProef leeg -dartsScherm nieuw-cricket-bot

# Korte reeks op andere toestellen: de kleinste iPhone (k-…) en een iPad, waarop de iPhone-app in een venster draait (p-…).
# Lukt iets niet (geen toestel, of de app mag er niet op), dan staat dat in de log en gaat de rest gewoon door.

# kies <klein|ipad>: de udid van het toestel, of niets.
kies() {
  xcrun simctl list devices available -j | python3 -c '
import json, re, sys
data = json.load(sys.stdin)["devices"]
def versie(rt):
    m = re.search(r"iOS-([0-9-]+)$", rt)
    return tuple(int(x) for x in m.group(1).split("-")) if m else ()
runtimes = sorted((rt for rt in data if versie(rt) >= (26,)), key=versie, reverse=True)
devs = [d for rt in runtimes for d in data[rt]]
if sys.argv[1] == "klein":
    iphones = [d for d in devs if d["name"].startswith("iPhone")]
    wensen = (r"\bSE\b", r"\bmini\b", r"\d+e$")
    lijst = next((l for l in ([d for d in iphones if re.search(w, d["name"])] for w in wensen) if l), [])
else:
    ipads = [d for d in devs if d["name"].startswith("iPad")]
    lijst = [d for d in ipads if "mini" in d["name"] or "(A" in d["name"]] or ipads
if lijst:
    print("Gekozen:", lijst[0]["name"], file=sys.stderr)
    print(lijst[0]["udid"])
' "$1"
}

# korte_reeks <voorvoegsel> <klein|ipad> <omschrijving>
korte_reeks() {
  local p="$1" wat="$3" toestel
  toestel=$(kies "$2") || toestel=""
  if [ -z "$toestel" ]; then
    echo "OVERGESLAGEN: geen $wat beschikbaar, dus geen $p-schermafbeeldingen."
    return 0
  fi
  xcrun simctl shutdown "$DEVICE" 2>/dev/null || true
  DEVICE="$toestel"
  xcrun simctl boot "$DEVICE" 2>/dev/null || true
  if ! { xcrun simctl bootstatus "$DEVICE" -b && xcrun simctl install "$DEVICE" "$APP"; }; then
    echo "OVERGESLAGEN: de app kan niet op de $wat, dus geen $p-schermafbeeldingen."
    return 0
  fi
  xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
  # Eerst een wegwerpopname: de eerste start op een vers toestel is traag.
  SLAAP=12 shot "$p-wegwerp" light -dartsProef leeg || true
  rm -f "$OUT/$p-wegwerp.png"
  kort "$p-1-begin" -dartsProef twee
  kort "$p-2-x01-twee" -dartsProef twee -dartsScherm spel
  kort "$p-3-x01-vier" -dartsProef vier -dartsScherm spel
  kort "$p-4-per-pijl-vier" -dartsProef vier -dartsScherm spel -dartsPerPijl YES
  kort "$p-5-cricket-vier" -dartsProef cricket-vier -dartsScherm cricket
  kort "$p-6-killer" -dartsProef killer -dartsScherm killer
  SLAAP=9 kort "$p-7-nieuw-toernooi" -dartsProef toernooi -dartsScherm toernooinieuw
  kort "$p-8-over" -dartsProef leeg -dartsScherm over
}

kort() {
  local name="$1"; shift
  shot "$name" light "$@" || echo "OVERGESLAGEN: $name is niet gelukt."
}

korte_reeks k klein "kleine iPhone"
korte_reeks p ipad "iPad"

# App Store-reeks op een iPad van 13 inch (ipad13-…): dezelfde acht onderwerpen als scripts/app-store-beelden.js.
app_store_ipad() {
  local toestel
  echo "Toestelfamilie van de app (1 = iPhone, 2 = iPad): $(/usr/libexec/PlistBuddy -c 'Print :UIDeviceFamily' "$APP/Info.plist" | tr -d '\n' || true)"
  toestel=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
data = json.load(sys.stdin)["devices"]
def versie(rt):
    m = re.search(r"iOS-([0-9-]+)$", rt)
    return tuple(int(x) for x in m.group(1).split("-")) if m else ()
devs = [d for rt in sorted((r for r in data if versie(r) >= (26,)), key=versie, reverse=True) for d in data[rt]]
print("iPads:", sorted({d["name"] for d in devs if d["name"].startswith("iPad")}), file=sys.stderr)
groot = [d for soort in ("iPad Pro 13", "iPad Air 13") for d in devs if d["name"].startswith(soort)]
if groot:
    print("Gekozen:", groot[0]["name"], file=sys.stderr)
    print(groot[0]["udid"])
') || toestel=""
  if [ -z "$toestel" ]; then
    echo "OVERGESLAGEN: geen iPad van 13 inch beschikbaar, dus geen ipad13-schermafbeeldingen."
    return 0
  fi
  xcrun simctl shutdown "$DEVICE" 2>/dev/null || true
  DEVICE="$toestel"
  # Datum in de statusbalk in het Nederlands: taal instellen en opnieuw opstarten.
  xcrun simctl boot "$DEVICE" 2>/dev/null || true
  if xcrun simctl bootstatus "$DEVICE" -b; then
    xcrun simctl spawn "$DEVICE" defaults write -g AppleLanguages -array nl-NL || true
    xcrun simctl spawn "$DEVICE" defaults write -g AppleLocale -string nl_NL || true
    xcrun simctl shutdown "$DEVICE" || true
    xcrun simctl boot "$DEVICE" 2>/dev/null || true
  fi
  if ! { xcrun simctl bootstatus "$DEVICE" -b && xcrun simctl install "$DEVICE" "$APP"; }; then
    echo "OVERGESLAGEN: de app kan niet op de iPad van 13 inch, dus geen ipad13-schermafbeeldingen."
    return 0
  fi
  xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 || true
  SLAAP=20 shot ipad13-wegwerp light -dartsProef leeg || true
  rm -f "$OUT/ipad13-wegwerp.png"
  winkel ipad13-1-scorebord light -dartsProef twee -dartsScherm spel -dartsSpraak YES
  winkel ipad13-2-cricket light -dartsProef cricket -dartsScherm cricket
  winkel ipad13-3-toernooi light -dartsProef toernooi -dartsScherm toernooi
  winkel ipad13-4-borden light -dartsProef borden -dartsScherm toernooi
  winkel ipad13-5-dartbot light -dartsProef bot-uitgooi -dartsScherm spel
  winkel ipad13-6-killer light -dartsProef killer -dartsScherm killer
  winkel ipad13-7-statistieken light -dartsProef twee -dartsScherm statistieken
  winkel ipad13-8-privacy dark -dartsProef twee -dartsScherm spel
}

winkel() {
  SLAAP=9 shot "$@" || echo "OVERGESLAGEN: $1 is niet gelukt."
}

app_store_ipad
