#!/usr/bin/env python3
"""Vult App Store Connect met docs/app-store (teksten en beelden) en kiest de build. Dient nooit in.

Gebruik: app-store-invullen.py kijken|invullen|build|uitbrengen [buildnummer]
- kijken: leest alleen en laat zien wat er al staat.
- invullen: vult alleen lege velden. Staat er al iets anders, dan blijft dat staan en komt er een regel LET OP.
- build: zet alleen de gekozen build van de versie op dit buildnummer (vervangt een eerder gekozen build).
- uitbrengen: zet de door Apple goedgekeurde versie in de App Store (alleen als die op vrijgeven wacht met dit buildnummer).

De log is openbaar: contactgegevens en copyright worden nooit getoond, alleen of ze ingevuld zijn.
"""
import hashlib
import importlib.util
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("apple", ROOT / "scripts/controleer-apple.py")
apple = importlib.util.module_from_spec(spec)
spec.loader.exec_module(apple)

BASIS = "https://api.appstoreconnect.apple.com/"
TAAL = "nl-NL"
BEELD = "APP_IPHONE_67"  # iPhone 6,9 en 6,7 inch
WEB = "https://github.com/dirkiee2/darts-ios/blob/main/docs/"
OPEN = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}

GEEN = ("alcoholTobaccoOrDrugUseOrReferences contests gamblingSimulated gunsOrOtherWeapons medicalOrTreatmentInformation "
        "profanityOrCrudeHumor sexualContentGraphicAndNudity sexualContentOrNudity horrorOrFearThemes "
        "matureOrSuggestiveThemes violenceCartoonOrFantasy violenceRealisticProlongedGraphicOrSadistic violenceRealistic").split()
NEE = ("advertising gambling healthOrWellnessTopics lootBox messagingAndChat parentalControls ageAssurance "
       "unrestrictedWebAccess userGeneratedContent").split()

fouten = []


class Api:
    def __init__(self):
        self.tok = apple.token(*(os.environ[n] for n in ("ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_KEY_P8")))

    def doe(self, methode, pad, body=None, **q):
        url = pad if pad.startswith("https:") else BASIS + pad
        if q:
            url += "?" + urllib.parse.urlencode(q)
        req = urllib.request.Request(url, method=methode, data=json.dumps({"data": body} if "data" not in (body or {}) else body).encode()
                                     if body is not None else None,
                                     headers={"Authorization": "Bearer " + self.tok, "Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=60) as r:
            t = r.read()
            return json.loads(t) if t else {}

    def lees(self, pad, **q):
        """Een onderdeel dat er nog niet is, is None."""
        try:
            return self.doe("GET", pad, **q).get("data")
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            raise


def uitleg(e):
    try:
        return f"{e.code} " + "; ".join(f"{f.get('code')}: {f.get('detail')}" for f in json.load(e).get("errors", []))
    except ValueError:
        return str(e.code)


def stap(naam, werk):
    try:
        werk()
    except urllib.error.HTTPError as e:
        fouten.append(naam)
        print(f"MISLUKT {naam}: {uitleg(e)}")


def zoek(lijst, **eis):
    return next((x for x in lijst or [] if all(x["attributes"].get(k) == v for k, v in eis.items())), None)


def teksten():
    t = (ROOT / "docs/app-store/teksten.md").read_text()
    return {k: re.search(r"## " + kop + r".*?```\n(.*?)\n```", t, re.S).group(1) for k, kop in
            {"naam": "Naam", "ondertitel": "Ondertitel", "promo": "Promotietekst", "beschrijving": "Beschrijving",
             "zoek": "Zoekwoorden", "notities": "Notities"}.items()}


def leeg_vullen(api, soort, ding, gewenst):
    """Vult alleen lege velden van een bestaand onderdeel."""
    nu = ding["attributes"]
    nieuw = {}
    for k, v in gewenst.items():
        if nu.get(k) in (None, ""):
            nieuw[k] = v
        elif nu[k] != v:
            print(f"LET OP {soort}.{k} is al anders ingevuld en blijft zo")
    if nieuw:
        api.doe("PATCH", f"v1/{soort}/{ding['id']}", {"type": soort, "id": ding["id"], "attributes": nieuw})
    print(f"{soort}: ingevuld {sorted(nieuw) or 'niets (stond er al)'}")


def toon(naam, ding, geheim=()):
    if not ding:
        print(f"{naam}: nog niet aanwezig")
        return
    a = {k: (bool(v) if k in geheim else (v if not isinstance(v, str) or len(v) < 90 else f"{v[:60]}… ({len(v)} tekens)"))
         for k, v in ding["attributes"].items()}
    print(f"{naam}: {json.dumps(a, ensure_ascii=False)}")


class Stand:
    """Alles wat er nu in App Store Connect staat."""

    def __init__(self, api, build):
        self.app = api.lees("v1/apps", **{"filter[bundleId]": apple.APP})[0]
        a = f"v1/apps/{self.app['id']}/"
        self.infos = api.lees(a + "appInfos")
        self.info = next((i for i in self.infos if i["attributes"].get("state") in OPEN), self.infos[0])
        i = f"v1/appInfos/{self.info['id']}/"
        self.info_talen = api.lees(i + "appInfoLocalizations")
        self.leeftijd = api.lees(i + "ageRatingDeclaration")
        self.categorie = api.lees(i + "primaryCategory")
        self.versies = api.lees(a + "appStoreVersions", limit=10)
        self.versie = next((v for v in self.versies if v["attributes"].get("appStoreState") in OPEN), None)
        self.versie_talen, self.review, self.gekozen = [], None, None
        if self.versie:
            v = f"v1/appStoreVersions/{self.versie['id']}/"
            self.versie_talen = api.lees(v + "appStoreVersionLocalizations")
            self.review = api.lees(v + "appStoreReviewDetail")
            self.gekozen = api.lees(v + "build")
        b = api.lees("v1/builds", **{"filter[app]": self.app["id"], "filter[version]": build})
        self.build = b[0] if b else None
        self.prijs = api.lees(a + "appPriceSchedule")
        self.prijzen = {}
        if self.prijs:
            try:
                self.prijzen = api.doe("GET", f"v1/appPriceSchedules/{self.prijs['id']}/manualPrices", include="appPricePoint")
            except urllib.error.HTTPError as e:
                if e.code != 404:  # 404: er is nog nooit een prijs gekozen
                    raise
        self.landen = api.lees(a + "appAvailabilityV2")
        self.sets = {t["id"]: api.lees(f"v1/appStoreVersionLocalizations/{t['id']}/appScreenshotSets") for t in self.versie_talen}

    def print(self, api):
        toon("App", self.app)
        for i in self.infos:
            print("App-info:", i["attributes"].get("state"))
        for t in self.info_talen:
            toon("App-info taal", t)
        print("Categorie:", self.categorie["id"] if self.categorie else None)
        toon("Leeftijd", self.leeftijd)
        for v in self.versies:
            toon("Versie", v, geheim=("copyright",))
        for t in self.versie_talen:
            toon("Versietekst", t)
            for s in self.sets[t["id"]] or []:
                n = api.lees(f"v1/appScreenshotSets/{s['id']}/appScreenshots")
                print("  Beelden", s["attributes"]["screenshotDisplayType"], [(x["attributes"]["fileName"],
                      (x["attributes"].get("assetDeliveryState") or {}).get("state")) for x in n])
        toon("Beoordeling", self.review, geheim=("contactFirstName", "contactLastName", "contactPhone", "contactEmail",
                                                "demoAccountName", "demoAccountPassword"))
        toon("Build", self.build and {"attributes": {k: self.build["attributes"].get(k) for k in
                                                     ("version", "processingState", "expired", "usesNonExemptEncryption")}})
        print("Gekozen build:", self.gekozen["attributes"]["version"] if self.gekozen else None)
        print("Prijs:", [x["attributes"].get("customerPrice") for x in self.prijzen.get("included", [])] or "niet ingesteld")
        print("Landen:", self.landen["attributes"] if self.landen else "niet ingesteld")


def beelden(api, stand, taal):
    fotos = sorted((ROOT / "docs/app-store/beelden").glob("*.png"))
    sets = api.lees(f"v1/appStoreVersionLocalizations/{taal['id']}/appScreenshotSets")
    s = zoek(sets, screenshotDisplayType=BEELD)
    if s is None:
        s = api.doe("POST", "v1/appScreenshotSets", {
            "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": BEELD},
            "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": taal["id"]}}}})["data"]
    al = {x["attributes"]["fileName"] for x in api.lees(f"v1/appScreenshotSets/{s['id']}/appScreenshots")}
    if al:
        print("LET OP er staan al beelden:", sorted(al), "- ik voeg niets toe")
        return
    for f in fotos:
        d = f.read_bytes()
        x = api.doe("POST", "v1/appScreenshots", {
            "type": "appScreenshots", "attributes": {"fileName": f.name, "fileSize": len(d)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": s["id"]}}}})["data"]
        for o in x["attributes"]["uploadOperations"]:
            stuk = d[o["offset"]:o["offset"] + o["length"]]
            r = urllib.request.Request(o["url"], data=stuk, method=o["method"], headers={h["name"]: h["value"] for h in o["requestHeaders"]})
            urllib.request.urlopen(r, timeout=120).close()
        api.doe("PATCH", f"v1/appScreenshots/{x['id']}", {"type": "appScreenshots", "id": x["id"], "attributes": {
            "uploaded": True, "sourceFileChecksum": hashlib.md5(d).hexdigest()}})
        print("Beeld verstuurd:", f.name)
    for _ in range(20):
        staat = [(x["attributes"].get("assetDeliveryState") or {}).get("state") for x in api.lees(f"v1/appScreenshotSets/{s['id']}/appScreenshots")]
        if all(z in ("COMPLETE", "FAILED") for z in staat):
            break
        time.sleep(5)
    print("Beelden verwerkt:", staat)
    if staat != ["COMPLETE"] * len(fotos):
        fouten.append("beelden")


def vul(api, stand):
    t = teksten()

    def info():
        wens = {"subtitle": t["ondertitel"], "privacyPolicyUrl": WEB + "privacy.md"}
        ding = zoek(stand.info_talen, locale=TAAL)
        if ding:
            print("Naam blijft:", ding["attributes"].get("name"))
            leeg_vullen(api, "appInfoLocalizations", ding, wens)
        else:
            api.doe("POST", "v1/appInfoLocalizations", {"type": "appInfoLocalizations", "attributes": {
                "locale": TAAL, "name": t["naam"], **wens}, "relationships": {"appInfo": {"data": {"type": "appInfos", "id": stand.info["id"]}}}})
            print("Nederlandse app-info gemaakt")

    def categorie():
        if stand.categorie:
            print("Categorie blijft:", stand.categorie["id"])
            return
        api.doe("PATCH", f"v1/appInfos/{stand.info['id']}", {"type": "appInfos", "id": stand.info["id"], "relationships": {
            "primaryCategory": {"data": {"type": "appCategories", "id": "SPORTS"}}}})
        print("Categorie: SPORTS")

    def leeftijd():
        nu = stand.leeftijd["attributes"]
        wens = {**{k: "NONE" for k in GEEN}, **{k: False for k in NEE}}
        # Vragen die Apple later toevoegde alleen meesturen als deze app ze heeft.
        wens.update({k: False for k in ("datingAndRelationships", "sharedLocation", "socialMedia") if k in nu})
        leeg_vullen(api, "ageRatingDeclarations", stand.leeftijd, {k: v for k, v in wens.items() if k in nu})

    def rechten():
        leeg_vullen(api, "apps", stand.app, {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"})

    def versie():
        if stand.versie is None:
            stand.versie = api.doe("POST", "v1/appStoreVersions", {"type": "appStoreVersions", "attributes": {
                "platform": "IOS", "versionString": "1.0", "releaseType": "MANUAL"},
                "relationships": {"app": {"data": {"type": "apps", "id": stand.app["id"]}}}})["data"]
            stand.versie_talen = api.lees(f"v1/appStoreVersions/{stand.versie['id']}/appStoreVersionLocalizations")
            print("Versie 1.0 gemaakt")
        print("Verschijnen na goedkeuring:", stand.versie["attributes"].get("releaseType"))

    def tekst():
        wens = {"description": t["beschrijving"], "keywords": t["zoek"], "promotionalText": t["promo"], "supportUrl": WEB + "support.md"}
        ding = zoek(stand.versie_talen, locale=TAAL)
        if ding:
            leeg_vullen(api, "appStoreVersionLocalizations", ding, wens)
        else:
            ding = api.doe("POST", "v1/appStoreVersionLocalizations", {"type": "appStoreVersionLocalizations", "attributes": {
                "locale": TAAL, **wens}, "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": stand.versie["id"]}}}})["data"]
            print("Nederlandse versietekst gemaakt")
        stap("beelden", lambda: beelden(api, stand, ding))

    def beoordeling():
        wens = {"notes": t["notities"], "demoAccountRequired": False}
        if stand.review:
            leeg_vullen(api, "appStoreReviewDetails", stand.review, wens)
        else:
            api.doe("POST", "v1/appStoreReviewDetails", {"type": "appStoreReviewDetails", "attributes": wens, "relationships": {
                "appStoreVersion": {"data": {"type": "appStoreVersions", "id": stand.versie["id"]}}}})
            print("Notities voor de beoordelaar gemaakt")

    def build():
        if stand.gekozen:
            print("Build blijft:", stand.gekozen["attributes"]["version"])
        elif stand.build and stand.build["attributes"]["processingState"] == "VALID":
            api.doe("PATCH", f"v1/appStoreVersions/{stand.versie['id']}", {"type": "appStoreVersions", "id": stand.versie["id"],
                    "relationships": {"build": {"data": {"type": "builds", "id": stand.build["id"]}}}})
            print("Build gekozen:", stand.build["attributes"]["version"])
        else:
            fouten.append("build")
            print("MISLUKT build: niet gevonden of nog niet verwerkt")

    def prijs():
        if stand.prijs and stand.prijzen.get("data"):
            print("Prijs blijft zoals ingesteld")
            return
        punten = api.lees(f"v1/apps/{stand.app['id']}/appPricePoints", **{"filter[territory]": "NLD", "limit": 200})
        gratis = next(p for p in punten if float(p["attributes"]["customerPrice"]) == 0)
        api.doe("POST", "v1/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {
            "app": {"data": {"type": "apps", "id": stand.app["id"]}},
            "baseTerritory": {"data": {"type": "territories", "id": "NLD"}},
            "manualPrices": {"data": [{"type": "appPrices", "id": "${gratis}"}]}}},
            "included": [{"type": "appPrices", "id": "${gratis}", "attributes": {"startDate": None}, "relationships": {
                "appPricePoint": {"data": {"type": "appPricePoints", "id": gratis["id"]}}}}]})
        print("Prijs: gratis")

    for naam, werk in (("app-info", info), ("categorie", categorie), ("leeftijd", leeftijd), ("rechten", rechten),
                       ("versie", versie), ("prijs", prijs)):
        stap(naam, werk)
    if stand.versie:
        for naam, werk in (("tekst", tekst), ("beoordeling", beoordeling), ("build", build)):
            stap(naam, werk)


def kies_build(api, stand, nummer):
    if stand.versie is None:
        sys.exit("::error::Er is geen versie die nog te wijzigen is")
    for _ in range(20):
        b = api.lees("v1/builds", **{"filter[app]": stand.app["id"], "filter[version]": nummer})
        staat = b[0]["attributes"]["processingState"] if b else "nog niet zichtbaar"
        print(f"Build {nummer}: {staat}")
        if staat not in ("nog niet zichtbaar", "PROCESSING"):
            break
        time.sleep(30)
    if staat != "VALID":
        sys.exit(f"::error::Build {nummer} is niet te kiezen: {staat}")
    pad = f"v1/appStoreVersions/{stand.versie['id']}"
    try:
        api.doe("PATCH", pad + "/relationships/build", {"data": {"type": "builds", "id": b[0]["id"]}})
    except urllib.error.HTTPError as e:
        sys.exit("::error::Build kiezen lukte niet: " + uitleg(e))
    nu = api.lees(pad + "/build")["attributes"]["version"]
    if nu != nummer:
        sys.exit(f"::error::Bij de versie staat nog build {nu}")


def landen(api, stand):
    """De landen waar de app te krijgen is."""
    uit, pad = [], f"v2/appAvailabilities/{stand.landen['id']}/territoryAvailabilities"
    d = api.doe("GET", pad, include="territory", limit=200)
    while True:
        uit += [x["relationships"]["territory"]["data"]["id"] for x in d["data"] if x["attributes"].get("available")]
        volgende = d.get("links", {}).get("next")
        if not volgende:
            return sorted(uit)
        d = api.doe("GET", volgende)


def goedgekeurd(api, stand):
    """De versie die op vrijgeven wacht, met het buildnummer dat erbij hoort."""
    v = next((v for v in stand.versies if v["attributes"].get("appStoreState") == "PENDING_DEVELOPER_RELEASE"), None)
    return v, api.lees(f"v1/appStoreVersions/{v['id']}/build")["attributes"]["version"] if v else None


def breng_uit(api, stand, nummer):
    v, build = goedgekeurd(api, stand)
    if v is None:
        sys.exit("::error::Er is geen versie die op vrijgeven wacht")
    if build != nummer:
        sys.exit(f"::error::De goedgekeurde versie heeft build {build}, niet {nummer}")
    try:
        api.doe("POST", "v1/appStoreVersionReleaseRequests", {"type": "appStoreVersionReleaseRequests", "relationships": {
            "appStoreVersion": {"data": {"type": "appStoreVersions", "id": v["id"]}}}})
    except urllib.error.HTTPError as e:
        sys.exit("::error::Vrijgeven lukte niet: " + uitleg(e))
    print("Vrijgegeven: versie", v["attributes"]["versionString"], "build", build)
    time.sleep(20)


def main():
    stand_, build = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "18"
    api = Api()
    try:
        stand = Stand(api, build)
    except urllib.error.HTTPError as e:
        sys.exit("::error::Lezen lukte niet: " + uitleg(e))
    print("=== Wat er nu staat ===")
    stand.print(api)
    if stand.landen:
        l = landen(api, stand)
        print("Te krijgen in", len(l), "landen:", l[:20])
    print("Wacht op vrijgeven met build:", goedgekeurd(api, stand)[1])
    if stand_ == "uitbrengen":
        breng_uit(api, stand, build)
        print("=== Daarna ===")
        Stand(api, build).print(api)
    if stand_ == "build":
        kies_build(api, stand, build)
        print("=== Daarna ===")
        Stand(api, build).print(api)
    if stand_ == "invullen":
        print("=== Invullen ===")
        vul(api, stand)
        print("=== Daarna ===")
        Stand(api, build).print(api)
        if fouten:
            sys.exit("::error::Niet alles is gelukt: " + ", ".join(fouten))


if __name__ == "__main__":
    main()
