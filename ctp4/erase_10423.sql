BEGIN;

-- 0. Audit log (created once, readable by the admin and the DPO only)
CREATE SCHEMA IF NOT EXISTS governance;
CREATE TABLE IF NOT EXISTS governance.erasure_log (
    log_id        bigserial   PRIMARY KEY,
    request_ref   text        NOT NULL,
    executed_at   timestamptz NOT NULL DEFAULT now(),
    executed_by   text        NOT NULL DEFAULT current_user,      -- a database role, not a person's name
    system_object text        NOT NULL,
    action        text        NOT NULL CHECK (action IN ('DELETE', 'ANONYMISE', 'KEEP')),
    rows_affected integer     NOT NULL,
    reason        text        NOT NULL
);
REVOKE ALL ON SCHEMA governance FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA governance FROM PUBLIC;

-- 1. Find ALL accounts of the person: same email, or same phone + birth date (she has two accounts)
CREATE TEMP TABLE _subject ON COMMIT DROP AS
SELECT DISTINCT c.customer_id
FROM raw.customers c
JOIN raw.customers ref ON ref.customer_id = '10423'
WHERE lower(trim(c.email)) = lower(trim(ref.email))
   OR (c.phone = ref.phone AND c.birth_date = ref.birth_date);

DO $$ BEGIN
    IF (SELECT email FROM raw.customers WHERE customer_id = '10423') IS NULL THEN
        RAISE EXCEPTION 'Account already erased (or not found): nothing to do';
    END IF;
END $$;

-- 2. Marketing list: DELETE (consent withdrawn, objection art. 21; nothing obliges us to keep it)
WITH d AS (DELETE FROM raw.marketing_campaign_export
           WHERE customer_id IN (SELECT customer_id FROM _subject) RETURNING 1)
INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'raw.marketing_campaign_export', 'DELETE', count(*),
       'Art. 17.1.b and 21: consent withdrawn, no legal duty to keep' FROM d;

-- 3. Support tickets: ANONYMISE (the free text holds name, email, phone, address, birth date)
--    The ticket row stays for service statistics (date, channel, subject), the personal text is erased.
WITH u AS (UPDATE raw.support_tickets
           SET message = '[erased]', agent_notes = NULL
           WHERE customer_id IN (SELECT customer_id FROM _subject) RETURNING 1)
INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'raw.support_tickets', 'ANONYMISE', count(*),
       'Art. 17.1.a: free text erased; ticket row kept without personal data' FROM u;

-- 4. Payments: ANONYMISE the card digits, KEEP the accounting record
WITH u AS (UPDATE raw.payments p
           SET card_last4 = NULL
           FROM raw.orders o
           WHERE o.order_id = p.order_id
             AND o.customer_id IN (SELECT customer_id FROM _subject)
             AND p.card_last4 IS NOT NULL RETURNING 1)
INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'raw.payments.card_last4', 'ANONYMISE', count(*),
       'Data minimisation: card digits are not needed to keep the accounting record' FROM u;

INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'raw.payments', 'KEEP', count(*),
       'Art. 17.3.b legal obligation: accounting records kept 10 years (Code de commerce L123-22)'
FROM raw.payments p JOIN raw.orders o ON o.order_id = p.order_id
WHERE o.customer_id IN (SELECT customer_id FROM _subject);

-- 5. Orders: KEEP (invoice basis, 10 years). They stay linked only to an id whose identity data is erased below.
INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'raw.orders', 'KEEP', count(*),
       'Art. 17.3.b legal obligation: invoices and accounting 10 years'
FROM raw.orders WHERE customer_id IN (SELECT customer_id FROM _subject);

-- 6. Customer accounts (both): ANONYMISE - every identifying field is erased, the technical id and country stay
WITH u AS (UPDATE raw.customers
           SET first_name = NULL, last_name = NULL, email = NULL, phone = NULL, birth_date = NULL,
               address = NULL, city = NULL, postal_code = NULL, signup_date = NULL,
               marketing_consent = 'false', loyalty_tier = NULL
           WHERE customer_id IN (SELECT customer_id FROM _subject) RETURNING 1)
INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'raw.customers', 'ANONYMISE', count(*),
       'Art. 17.1.a: account data erased; id and country kept only so that kept orders stay consistent' FROM u;

-- 7. Analytics copy of the accounts (built from raw by 00_setup_analytics.sql): same treatment
WITH u AS (UPDATE analytics.customers
           SET first_name = NULL, last_name = NULL, email = NULL, phone = NULL, birth_year = NULL,
               city = NULL, postal_code = NULL, has_marketing_consent = false, loyalty_tier = NULL
           WHERE customer_id::text IN (SELECT customer_id FROM _subject) RETURNING 1)
INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'analytics.customers', 'ANONYMISE', count(*),
       'Derived copy: same erasure as the source table' FROM u;

INSERT INTO governance.erasure_log (request_ref, system_object, action, rows_affected, reason)
SELECT 'DSAR-2026-014', 'analytics.orders', 'KEEP', count(*),
       'Derived copy of kept orders (legal obligation)'
FROM analytics.orders WHERE customer_id::text IN (SELECT customer_id FROM _subject);

-- 8. Safety net: abort the whole transaction if anything personal is still there
DO $$
DECLARE left_over integer;
BEGIN
    SELECT
        (SELECT count(*) FROM raw.customers WHERE customer_id IN (SELECT customer_id FROM _subject)
            AND (email IS NOT NULL OR phone IS NOT NULL OR birth_date IS NOT NULL OR address IS NOT NULL
                 OR postal_code IS NOT NULL OR first_name IS NOT NULL OR last_name IS NOT NULL))
      + (SELECT count(*) FROM analytics.customers WHERE customer_id::text IN (SELECT customer_id FROM _subject)
            AND (email IS NOT NULL OR phone IS NOT NULL OR birth_year IS NOT NULL OR postal_code IS NOT NULL
                 OR first_name IS NOT NULL OR last_name IS NOT NULL))
      + (SELECT count(*) FROM raw.marketing_campaign_export WHERE customer_id IN (SELECT customer_id FROM _subject))
      + (SELECT count(*) FROM raw.support_tickets WHERE customer_id IN (SELECT customer_id FROM _subject)
            AND (message <> '[erased]' OR agent_notes IS NOT NULL))
      + (SELECT count(*) FROM raw.payments p JOIN raw.orders o ON o.order_id = p.order_id
            WHERE o.customer_id IN (SELECT customer_id FROM _subject) AND p.card_last4 IS NOT NULL)
    INTO left_over;
    IF left_over > 0 THEN
        RAISE EXCEPTION 'Erasure incomplete: % rows still hold personal data - transaction cancelled', left_over;
    END IF;
END $$;

SELECT system_object, action, rows_affected FROM governance.erasure_log WHERE request_ref = 'DSAR-2026-014' ORDER BY log_id;

COMMIT;
