# Audit tests for each checkpoint

What to test at the three points where a fake bank change should get stopped, and the evidence to ask for. Sample from the audit period, not from what the team picks.

## Inbox (security)

1. Your sending domains publish DMARC at quarantine or reject. Evidence: the DNS record.
2. Inbound mail that fails DMARC from a supplier publishing reject gets quarantined or rejected. Evidence: the policy setting and gateway logs of DMARC failures.
3. Top suppliers' domains are under lookalike monitoring. Evidence: the last run date and what it found.
4. External sender and display name warnings are on, and mail from new domains or from free webmail using a supplier's name gets flagged. Evidence: the rules and one flagged example.

## Vendor record (procurement and AP)

1. Sample the period's bank changes. For each one, where did the callback number come from? It only passes if the number was on file before the request.
2. Each change has call evidence: date, number, person reached, details confirmed.
3. A different person entered and approved each change.
4. Contact and remit address changes in the sample went through the same procedure.
5. Change notices went to every contact on file.
6. MFA is enforced on bank detail changes, either as a setting in your portal or as a contract term where suppliers change details in their own systems.
7. Edit rights on vendor bank details are limited to a small named group, and someone reviews the change log every month.

## Payment (finance)

1. For each change, the time from the change to the first payment to the new account. Flag anything inside the hold period.
2. First payments to new accounts were held, and every exception is approved and documented.
3. The account holder's name was confirmed against the supplier before the first payment.
4. If you send ACH payments as a business: Nacha's fraud monitoring rule (Phase 2, in effect since June 19, 2026) expects a written, risk-based process to spot ACH credits sent under false pretenses, reviewed at least once a year.
