#!/usr/bin/env python3
"""Controleert dat docs/privacy.md dezelfde tekst heeft als de privacyverklaring in de app."""
import pathlib
import re
import sys
import textwrap

HOOFD = pathlib.Path(__file__).resolve().parent.parent
SWIFT = HOOFD / "apple/Darts/Views/OverScherm.swift"
DOC = HOOFD / "docs/privacy.md"
TITEL = "# Privacyverklaring Darts\n\n"

gevonden = re.search(r'static let tekst = """\n(.*?)\n[ \t]*"""', SWIFT.read_text(encoding="utf-8"), re.S)
if not gevonden:
    sys.exit("FOUT: privacytekst niet gevonden in OverScherm.swift")
verwacht = TITEL + textwrap.dedent(gevonden.group(1)) + "\n"

# Met --schrijf wordt docs/privacy.md bijgewerkt vanuit de app.
if "--schrijf" in sys.argv:
    DOC.write_text(verwacht, encoding="utf-8")
elif DOC.read_text(encoding="utf-8") != verwacht:
    sys.exit("FOUT: docs/privacy.md wijkt af van de app. Doe: python3 scripts/controleer-privacy.py --schrijf")
print("Privacytekst: app en docs/privacy.md zijn gelijk.")
