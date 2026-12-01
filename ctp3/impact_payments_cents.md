# Impact note: payments `amount` switches from euros to cents

**To:** Payments team and Paul Girard (Head of Finance) 
**Before:** the change goes live

1. **What breaks:** `dbt ls --select source:shopfast_raw.payments+` shows `stg_payments` feeding `fct_orders`, then `dim_customers`, then the Sales dashboard, the Finance monthly revenue report and the churn-prediction model; with amounts 100 times too big, a refunded order such as 700005 (217.80 EUR) gets a net revenue of -17,968.50 EUR instead of 0.
2. **Owners to warn:** Paul Girard (owner of payments and of the Finance report), Sara Martin (owner of `fct_orders`, `dim_customers`, the Sales dashboard and the churn model) and Karim Benali (steward who updates the models).
3. **Test to add:** a range test on `stg_payments.amount` (greater than 0 and at most 5,000), plus a check on the median and on two decimals, that runs in `dbt build` before `fct_orders` is built and stops the load if it fails.
4. **Who approves:** Paul Girard, as Owner of payments, with Sara Martin's sign-off because her dashboard and model depend on it; nothing is loaded without both.
5. **How to roll it out:** announce the change at least two weeks ahead in a pull request that updates the data dictionary (`amount` = euros with 2 decimals) and either keeps euros or converts cents back in `stg_payments`, with a rollback plan.
