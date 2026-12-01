# ShopFast — Data Retention Policy (draft)

**Version:** 0.1 · **Owner:** Data Protection Officer (DPO) · **Approved by DPO on:** pending (draft submitted 2026-12-01) · **Review:** every 12 months

## 1. Purpose and scope
This policy applies the storage limitation principle (GDPR art. 5.1.e): personal data is kept only as long as the purpose that justified collecting it lasts, then it is deleted or anonymised. It covers every system that holds ShopFast customer data: the PostgreSQL schemas `raw`, `analytics` and `governance`, the CSV files and exports derived from them (including OpenRefine, Presidio and Great Expectations outputs), the dbt DuckDB file, backups and logs. It does not replace a longer period required by law, and it does not apply to truly anonymous data (aggregates with groups of 10 or more people).

## 2. Retention schedule
| Data category | Example tables | Retention period | Starts from | Legal or business reason | Action at the end (delete / anonymise / archive) |
|---|---|---|---|---|---|
| Customer account | raw.customers, analytics.customers | 3 years | Last order or last login (account inactivity), or immediately on an erasure request | Contract and customer relationship; CNIL guidance of 3 years of inactivity for customer data | **Anonymise** the identifying fields (keep id and country for the kept orders) |
| Orders & invoices | raw.orders, raw.payments | 10 years | End of the financial year in which the invoice was issued | Legal obligation: accounting records (Code de commerce L123-22), tax audit | **Archive** (restricted access, finance only, no card digits), then **delete** |
| Support tickets | raw.support_tickets | 3 years | Closing date of the ticket | Handling of complaints and warranty claims; legitimate interest in service quality | **Anonymise** (erase the free text, keep date, channel, subject) |
| Marketing lists | raw.marketing_campaign_export | Until consent is withdrawn, at most 3 years | Last purchase or last contact by the customer, or the withdrawal of consent | Consent (art. 6.1.a); CNIL guidance for prospecting | **Delete** the row |
| Analytics aggregates | marts (e.g. fct_orders, sales per country and month) | 5 years | Date of the aggregated period | Business reporting. Aggregates with groups of 10+ are anonymous; pseudonymised features (`v_ds_churn_features`) follow the account period | **Delete**; pseudonymised features: **delete** when the account is anonymised |
| Logs & backups | database backups, access logs, `governance.erasure_log` | Backups 35 days · access logs 12 months · erasure log 5 years | Date of the backup / of the log entry | Security and recovery; the erasure log is our proof of compliance (art. 5.2) and contains no personal data | **Delete** automatically; a restored backup is never opened to users before pending erasures are replayed |

## 3. Legal hold
Deletion is suspended for the records concerned (and only those) when there is a dispute or lawsuit, a tax or other audit, or a request from the police or a court. Only the **DPO** can start or lift a hold, on a written request from Legal; the data owner cannot decide it alone. Every hold is recorded in a `governance.legal_hold` register (request reference, tables or customer concerned, reason, start date, who decided, expected end date, review date every 3 months), and the purge job skips any record listed there. When the hold ends, the normal deletion happens at the next run, and the end date is written in the register. Erasure requests (art. 17) are answered anyway for data that is not under hold; the customer is told what is kept and why.

## 4. Roles (RACI)
R = does the work · A = accountable (one only) · C = consulted · I = informed

| Activity | DPO | Data owner (domain head) | Data steward | Custodian (DBA / data engineer) | Legal |
|---|---|---|---|---|---|
| Defines periods and rules | **A** | R | C | I | C |
| Approves the policy and each change | **A/R** | C | I | I | C |
| Runs the purge job (monthly) | I | I | C | **A/R** | I |
| Checks the result (row counts, sample, log) | **A** | I | **R** | C | I |
| Starts and lifts a legal hold | **A/R** | C | I | I | R |
| Handles an erasure request | **A** | C | R (finds all copies) | R (executes) | C |

## 5. Evidence
- Every purge and every erasure writes one line per table to `governance.erasure_log` (request or job reference, date, executing role, table, action, number of rows, reason). It never contains a name, email or customer id.
- The monthly purge report (rows deleted or anonymised per category) is kept for 5 years, with the DPO's check and sign-off.
- Automated tests run after each purge: no row older than its retention period remains (one query per row of the schedule), and the Presidio scan of free-text columns finds nothing.
- The legal-hold register, the RoPA (`ropa.csv`, retention column) and this policy are reviewed together every 12 months.
