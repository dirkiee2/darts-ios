#!/usr/bin/env python3
"""Vraagt Apple of de API-sleutel werkt en of iCloud bij de App ID aan staat. Leest alleen, wijzigt niets.

De log is openbaar: hier worden nooit sleutels, tokens, namen of nummers van het account getoond.
Gebruik: ASC_KEY_ID, ASC_ISSUER_ID en ASC_KEY_P8 als omgevingsvariabelen. Stopt met 1 als Apple de sleutel weigert of als iCloud uit staat.
"""
import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

APP = "nl.dirkdarts.app"


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def rauw(der):
    """ECDSA-handtekening van DER (openssl) naar de 64 bytes die een JWT nodig heeft."""
    i = 2
    uit = b""
    for _ in range(2):
        n = der[i + 1]
        uit += der[i + 2:i + 2 + n].lstrip(b"\0").rjust(32, b"\0")
        i += 2 + n
    return uit


def token(key_id, issuer, p8):
    nu = int(time.time())
    kop = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    inhoud = {"iss": issuer, "iat": nu, "exp": nu + 600, "aud": "appstoreconnect-v1"}
    tekst = b64(json.dumps(kop).encode()) + "." + b64(json.dumps(inhoud).encode())
    with tempfile.NamedTemporaryFile("w", suffix=".p8") as f:
        f.write(p8.strip() + "\n")
        f.flush()
        r = subprocess.run(["openssl", "dgst", "-sha256", "-sign", f.name], input=tekst.encode(), capture_output=True)
    if r.returncode != 0:
        sys.exit("::error::ASC_KEY_P8 is geen geldige sleutel: plak de hele inhoud van het .p8-bestand opnieuw.")
    return tekst + "." + b64(rauw(r.stdout))


def vraag(tok, pad, **q):
    url = "https://api.appstoreconnect.apple.com/v1/" + pad + "?" + urllib.parse.urlencode(q)
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"Authorization": "Bearer " + tok}), timeout=30) as r:
            return r.status, json.load(r)
    except urllib.error.HTTPError as e:
        try:
            codes = [f.get("code") for f in json.load(e).get("errors", [])]
        except ValueError:
            codes = []
        return e.code, {"codes": codes}


def main():
    key_id, issuer, p8 = (os.environ.get(n, "") for n in ("ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_KEY_P8"))
    print("Vorm van ASC_KEY_ID goed:", bool(re.fullmatch(r"[A-Z0-9]{10}", key_id)))
    print("Vorm van ASC_ISSUER_ID goed:", bool(re.fullmatch(r"[0-9a-fA-F-]{36}", issuer)))
    print("Vorm van ASC_KEY_P8 goed:", p8.strip().startswith("-----BEGIN PRIVATE KEY-----")
          and p8.strip().endswith("-----END PRIVATE KEY-----"))
    tok = token(key_id, issuer, p8)

    status, d = vraag(tok, "apps", **{"filter[bundleId]": APP})
    print("App in App Store Connect:", status, d.get("codes") or f"{len(d['data'])} gevonden")
    if status == 401:
        sys.exit("::error::Apple weigert de API-sleutel (401): controleer ASC_KEY_ID, ASC_ISSUER_ID en ASC_KEY_P8 bij de geheimen.")
    icloud = None  # onbekend als Apple de vraag niet beantwoordt

    status, d = vraag(tok, "bundleIds", **{"filter[identifier]": APP, "include": "bundleIdCapabilities"})
    if status == 200:
        soorten = sorted(i["attributes"]["capabilityType"] for i in d.get("included", []))
        icloud = "ICLOUD" in soorten
        print("App ID:", status, f"{len(d['data'])} gevonden; mogelijkheden:", soorten, "; iCloud aan:", icloud)
    else:
        print("App ID:", status, d.get("codes"))

    for naam in ("certificates", "profiles"):
        status, d = vraag(tok, naam, limit=200)
        print(f"{naam}:", status, d.get("codes") or f"{len(d['data'])} gevonden")

    if icloud is False:
        sys.exit("::error::De sleutel werkt, maar iCloud staat uit bij App ID nl.dirkdarts.app. Zet het aan bij "
                 "developer.apple.com (Identifiers) en koppel container iCloud.nl.dirkdarts.app.")


if __name__ == "__main__":
    main()
