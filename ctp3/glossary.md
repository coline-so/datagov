{% docs gross_revenue %}
**Gross revenue (EUR)** - total amount paid by the customer for an order, VAT included, shipping included, before refunds.
Owner: Head of Sales · Steward: Karim Benali · Status: approved (2026-11-10)
{% enddocs %}

{% docs net_revenue %}
**Net revenue (EUR)** - the money ShopFast keeps from an order: what the customer paid minus refunds, excluding VAT, with shipping fees included.
Formula: (gross revenue - refunds) ÷ 1.20.
Example: order 700002, paid €217.38, no refund -> 217.38 ÷ 1.20 = €181.15. Order 700005, cancelled and fully refunded -> €0.
Sales can still read its VAT-included amount as gross revenue minus refunds; that amount is not called net revenue.
Owner: Head of Finance (Paul Girard) · Steward: Karim Benali · Status: approved (2026-12-01)
{% enddocs %}

{% docs active_customer %}
**Active customer** - a customer who placed at least one order that was not cancelled in the last 12 months.
Formula: latest non-cancelled order_date ≥ today - 12 months.
Example on 2026-12-01: customer 10003 (last non-cancelled order 2025-12-16) is active; customer 10017 (last one 2025-10-16) is not.
Sales keeps its 6-month view as a separate term, "recently active customer": a non-cancelled order in the last 6 months, used for marketing campaigns.
Owner: Head of Sales (Sara Martin) · Steward: Karim Benali · Status: approved (2026-12-01)
{% enddocs %}

{% docs churned_customer %}
**Churned customer** - a customer who has bought before but has no non-cancelled order in the last 12 months, in other words a former active customer.
Formula: at least one non-cancelled order AND latest non-cancelled order_date < today - 12 months.
Example on 2026-12-01: customer 10017, last non-cancelled order on 2025-10-16, is churned.
Owner: Head of Sales (Sara Martin) · Steward: Karim Benali · Status: draft (2026-12-01)
{% enddocs %}

{% docs customer %}
**Customer** - a person or company with an account on ShopFast, identified by a customer_id.
Rule: one customer = one row of dim_customers, once exact duplicate rows are removed. Accounts that share an email are still counted separately until they are merged.
Example: customer 10002 (country FR, loyalty tier silver).
Owner: Head of Sales (Sara Martin) · Steward: Karim Benali · Status: approved (2026-12-01)
{% enddocs %}

{% docs order %}
**Order** - one purchase made by a customer in a single transaction, identified by an order_id and always in one status: pending, shipped, delivered, cancelled or returned.
Rule: one order = one row of fct_orders; a duplicated order_id is kept once.
Example: order 700002, placed on 2026-10-08 by customer 10845 on the mobile app, shipped to Belgium, €217.38, delivered.
Owner: Head of Sales (Sara Martin) · Steward: Karim Benali · Status: approved (2026-12-01)
{% enddocs %}
