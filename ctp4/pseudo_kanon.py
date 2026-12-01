"""CTP 4 - Exercise 3: pseudonymisation is not anonymisation.
Part A: an UNSALTED hash of an email can be reversed by anyone who has a list of emails. A keyed HMAC cannot.
Part B: k-anonymity of a 'harmless' export (postal code + birth year + tier), then generalise and suppress.
Run from 04_CTP4:  python pseudo_kanon.py
The HMAC key is read from the environment (kept outside Git):  set SHOPFAST_HMAC_KEY=...   (PowerShell: $env:SHOPFAST_HMAC_KEY="...")
"""
import hashlib, hmac, os, re, secrets
import pandas as pd

c = pd.read_csv("../shopfast-kit/data/customers.csv", dtype=str).drop_duplicates()
c["email"] = c["email"].str.strip().str.lower()
c = c[c["email"].notna()]

# ---------- Part A ----------
c["email_sha256"] = c["email"].map(lambda e: hashlib.sha256(e.encode()).hexdigest())          # what a junior engineer ships

# TODO A1: HMAC-SHA256 with a secret key. The key lives in an environment variable / secret manager, never in Git.
key_text = os.environ.get("SHOPFAST_HMAC_KEY")
if not key_text:
    key_text = secrets.token_hex(32)          # demo only: random key for this run
    print("(no SHOPFAST_HMAC_KEY set: using a random key for this run)")
SECRET = key_text.encode()
c["email_hmac"] = c["email"].map(lambda e: hmac.new(SECRET, e.encode(), hashlib.sha256).hexdigest())

leaked = pd.read_csv("../shopfast-kit/data/marketing_campaign_export.csv", dtype=str)  # attacker has a list of emails
lookup = {hashlib.sha256(e.strip().lower().encode()).hexdigest(): e for e in leaked["email"].dropna()}
reid_plain = c["email_sha256"].map(lookup).notna().sum()
print(f"Part A - re-identified with a list of {len(lookup)} emails: plain SHA-256 = {reid_plain}")

# TODO A2: same attack on the HMAC column. The attacker can hash all his emails with plain SHA-256, but without the key
#          he cannot produce the HMAC values, so no hash in the file ever matches his dictionary.
reid_hmac = c["email_hmac"].map(lookup).notna().sum()
print(f"Part A - same attack on HMAC-SHA256 (key unknown to the attacker)            = {reid_hmac}")
# (if the key leaks, the attacker simply recomputes the HMACs: the key must be protected and rotated)
key_leaked = {hmac.new(SECRET, e.strip().lower().encode(), hashlib.sha256).hexdigest(): e for e in leaked["email"].dropna()}
print(f"          ... and if the KEY leaks as well                                    = {c['email_hmac'].map(key_leaked).notna().sum()}")

# ---------- Part B ----------
c["birth_year"] = c["birth_date"].map(lambda v: int(re.search(r"(\d{4})", str(v)).group(1)) if re.search(r"(\d{4})", str(v)) else None)
c["loyalty_tier"] = c["loyalty_tier"].str.strip().str.lower().replace({"platinium": "platinum"})   # CTP 2 cleaning
c["postal_code"] = c["postal_code"].str.zfill(5)                                                    # lost leading zero
COUNTRY = {"FR": "FR", "FRANCE": "FR", "FRA": "FR", "DE": "DE", "GERMANY": "DE", "ALLEMAGNE": "DE", "DEU": "DE",
           "ES": "ES", "SPAIN": "ES", "ESPAGNE": "ES", "BE": "BE", "BELGIUM": "BE", "BELGIQUE": "BE", "BEL": "BE"}
c["country_code"] = c["country"].str.strip().str.upper().map(COUNTRY).fillna("??")


def report(label, cols, df=c):
    k = df.groupby(cols)["customer_id"].transform("count")
    print(f"{label:<44} unique (k=1): {int((k == 1).sum()):>5} of {len(df)} = {100 * (k == 1).mean():5.1f}%   "
          f"k<5: {int((k < 5).sum()):>5} = {100 * (k < 5).mean():5.1f}%   smallest group: {int(k.min())}")
    return k


qi = ["postal_code", "birth_year", "loyalty_tier"]          # quasi-identifiers of a 'harmless' export
print("\nPart B")
report("Original  postal code + year + tier", qi)

# TODO B1: generalise - postal code -> 2-digit department, birth year -> decade. Recompute k.
c["department"] = c["postal_code"].str[:2]
c["birth_decade"] = (c["birth_year"] // 10 * 10).astype(int)
report("B1  department + decade + tier", ["department", "birth_decade", "loyalty_tier"])

# TODO B2: generalise more (country instead of department) until k >= 5 for most rows
k2 = report("B2  country + decade + tier", ["country_code", "birth_decade", "loyalty_tier"])

# TODO B3: suppress (remove) the remaining rows with k < 5. How many rows did you lose? Is the export still useful?
export = c[k2 >= 5][["country_code", "birth_decade", "loyalty_tier"]]
lost = len(c) - len(export)
print(f"B3  suppress groups with k < 5: kept {len(export)} rows, lost {lost} ({100 * lost / len(c):.1f}%)")
k3 = export.groupby(["country_code", "birth_decade", "loyalty_tier"])["country_code"].transform("count")
print(f"    check on the exported rows: smallest group = {int(k3.min())} -> k = {int(k3.min())}")
export.to_csv("export_k_anonymous.csv", index=False)
print("    written: export_k_anonymous.csv (rows still have no id, no postal code, no exact year)")
