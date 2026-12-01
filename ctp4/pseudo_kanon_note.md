# Exercise 3 — when is an export anonymous enough to leave ShopFast?

Part A: with a list of 600 leaked emails the attacker re-identifies **604 customers** (4 accounts share an email) from the plain SHA-256 hashes, but **0** from the HMAC-SHA256 hashes, because without the secret key he cannot compute the values that are in the file (if the key leaks as well, he gets all 604 again). Part B: postal code + birth year + tier makes **91.1%** of rows unique (k = 1); department + decade gives 57.0%; country + decade + tier gives 1.7%, and suppressing groups with k < 5 removes **143 of 1,185 rows (12.1%)**, leaving an export with k = 5.

When is an export anonymous enough?
1. Only when it holds no direct identifier or key (no email, no hash, no customer id) and every combination of the remaining quasi-identifiers (here country, birth decade, tier) appears at least 5 times, ideally 10 or more, as statistics offices require.
2. A hash or a pseudonym is never enough: it is pseudonymisation, so GDPR still applies; the export must also be checked against other data an attacker could join with it, and the test (k) must be re-run every time a column is added.
3. If it fails, generalise more or suppress rows (we lost 12% of the rows and the export is still useful for tier and country statistics), or publish aggregates only (sales per country and month, groups of 10+).
