# Erasure runbook — request DSAR-2026-014 (Camille Rousseau)

**Deadline:** one month from receipt (GDPR art. 12.3) -> 2027-01-01 (request received 2026-12-01 08:12). ATTENTION : Ticket 30421 (2026-10-02, subject "Delete my account") looks like an earlier request from the same person; if the DPO counts from that date the deadline (2026-11-02) is already missed. The reply below says so openly.
**Owner of the decision:** Sara Martin, Head of Sales (owner of customer data, CTP 3)   DPO informed on: 2026-12-01   Executed by custodian, inventory by the steward (Karim Benali)

## 1. Identify the person (all accounts)
| System / table | How we searched | IDs found |
|---|---|---|
| raw.customers | Same email as the request, or same phone + birth date as account 10423 (the two accounts differ only by capitalisation of the name and the creation date) | **10423 and 11233** (2 accounts) |
| raw.orders | `customer_id` of the 2 accounts | 9 orders (7 + 2) |
| raw.payments | join on `order_id` of those orders | 9 payments |
| raw.support_tickets | `customer_id` of the 2 accounts, then a free-text search of all 422 tickets for her name, email, phone and street | tickets 30421 and 30422. The free-text search found two other "Camille" (different surnames): not her, not touched |
| raw.marketing_campaign_export | `customer_id` and email | 1 row (10423; 11233 was never exported) |
| analytics.customers / analytics.orders | same ids (copies built from raw) | 2 accounts, 9 orders |

## 2. Inventory of her data (use lineage from CTP 3 + your inventory from the CM 2 lab)
| Where | What | Action: DELETE / ANONYMISE / KEEP | Legal reason if kept | Rows |
|---|---|---|---|---|
| raw.customers | name, email, phone, birth date, address, city, postal code, signup date, consent, tier | **ANONYMISE** (all identifying fields set to NULL; id and country stay so kept orders remain consistent; consent set to false) | — | 2 |
| raw.orders | order id, date, status, channel, shipping country, total | **KEEP** | Art. 17.3.b legal obligation: invoices and accounting records, 10 years (Code de commerce L123-22) | 9 |
| raw.payments | method, amount, status, `card_last4` | **KEEP** the record, **ANONYMISE** `card_last4` | Same legal obligation; card digits are not needed for it, so they go | 9 kept, 5 card values erased |
| raw.support_tickets | free text with name, email, phone, address, birth date | **ANONYMISE** (`message` = `[erased]`, `agent_notes` = NULL; row kept for service statistics) | — | 2 |
| raw.marketing_campaign_export | email, first name, tier, campaign | **DELETE** | — (consent withdrawn, objection art. 21) | 1 |
| analytics.* / dbt DuckDB file | `analytics.customers` is a copy of the accounts; `analytics.orders` a copy of the orders; views read them | customers **ANONYMISE**, orders **KEEP**. The dbt DuckDB file is rebuilt from the CSV sources: re-run `dbt build` after step "CSV files" | Orders: same legal obligation | 2 + 9 (SQL); DuckDB rebuild is manual |
| CSV files, exports, OpenRefine projects | `data/customers.csv`, `data/support_tickets.csv`, `data/marketing_campaign_export.csv`, OpenRefine project and `customers_clean.csv`, **`pii_findings*.csv` (the Presidio output copies her name, email and phone as plain text)**, Great Expectations Data Docs (they print sample values of failing rows) | **DELETE her rows / delete and regenerate the file** (manual, on every laptop that holds a copy). Orders and payments CSV: blank `card_last4` | Orders: legal obligation | manual, list the laptops |
| Backups and logs | database dumps, container and application logs, helpdesk and email-sending tools | **KEEP until normal expiry** (35 days in the retention policy), never restored without replaying `erase_10423.sql`. Ask the email-sending tool and helpdesk providers (processors) to erase her too | Technically impossible to edit a backup; expires on schedule (CNIL position) | not editable |
| governance.erasure_log | what was done, when, by which role | **KEEP** | Accountability (art. 5.2): proof we erased. Contains no id, name or email | 8 lines |

## 3. Execution (SQL file name, date, who)
- File: `erase_10423.sql` — one transaction (`BEGIN … COMMIT`), a safety check aborts everything if any personal value is left, and a second run is refused ("already erased").
- Executed on **2026-12-01** by the custodian (database role `shopfast_admin`) with `-v ON_ERROR_STOP=1`.
- Result written to `governance.erasure_log` (request reference `DSAR-2026-014`): marketing 1 DELETE; tickets 2 ANONYMISE; card digits 5 ANONYMISE; payments 9 KEEP; orders 9 KEEP; customers 2 ANONYMISE; analytics.customers 2 ANONYMISE; analytics.orders 9 KEEP. No personal data in the log.

## 4. Verification (queries proving nothing is left, Presidio re-scan)
Queries are in `verify_erasure_10423.sql`, output in `erasure_verification_output.txt`:
1. Both accounts: every personal column is NULL, only id and country remain.
2. Marketing list: 0 rows.
3. Her two tickets: `message` = `[erased]`, notes NULL.
4. Payments: 0 card values left (9 payment rows kept).
5. Search of all tables for her email, phone and street (search words passed on the command line, not stored in Git): 0 traces.
6. Analyst view (`v_customers_masked`) shows no initial, email or decade for her ids.
7. Presidio re-scan of her ticket text (`rescan_10423.py`): **before 7 findings** (email, phone, name, address, birth date) → **after 0 findings** (`rescan_output.txt`).

Still to do by hand (cannot be done in SQL): delete her rows from the CSV copies and `pii_findings*.csv`, re-run `dbt build`, ask the processors, confirm in a month that backups have expired.

## 5. Answer to the customer (5 lines: what was deleted, what is kept and why, until when)
Subject: Your erasure request - done

1. We received your request on 1 December 2026 and have erased your personal data: both of your ShopFast accounts (name, email, phone, birth date, address), the content of your two messages to customer service, and your marketing subscription. You will not receive promotional emails any more.
2. We kept your 9 orders and their payment records (dates, amounts, payment method) because French accounting law requires us to keep invoices for 10 years; they are no longer linked to your name, and we removed the card digits.
3. Those records are used only for accounting and tax, are visible to the finance team only, and are deleted automatically when the 10 years end (the most recent ones in December 2036).
4. Our backups cannot be edited: your data disappears from them within 35 days, and it is never restored without being erased again. Our email-sending and support providers are being asked to erase it as well.
5. We also found a message from you dated 2 October asking for the same thing, and we apologise that it was not handled then. You can write to privacy@shopfast.example, and you have the right to complain to the CNIL.
