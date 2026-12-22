# AP and procurement checklist: supplier bank and contact changes

Use this when a supplier asks to change bank details, remit address, contacts or how you pay them. Adjust the numbers (hold days, how many contacts) to your own shop.

## At onboarding

1. Record the supplier's accounts receivable phone number from the contract or a source you found yourself (their website, an invoice you already paid). Never take it from a request, and note where it came from.
2. Record every domain the supplier sends mail from.
3. Flag any free webmail address.
4. Check the supplier's DMARC policy in public DNS (`dig TXT _dmarc.supplier.com`) and record it: none, quarantine or reject. If it says `p=reject`, mail spoofing that exact domain should be refused.
5. Get at least two named contacts at the supplier.
6. If suppliers change bank details in your portal, turn on MFA for those changes. If they change them in their own systems, make MFA on bank detail changes a contract term.
7. Send your top suppliers' domains to security for lookalike monitoring (dnstwist runs or a newly registered domain feed).

## When a change request comes in

This covers bank details, remit address, contacts and payment method.

1. Treat a contact, remit address or payment method change as a bank change, and the same goes for a new account number printed on an invoice or remittance PDF. Same verification for all of them.
2. Only accept changes through the channel you set up (portal with MFA, or a form returned through it). Never by email reply.
3. Call back the number you recorded at onboarding, not the one in the email, letter, invoice or signature. Talk to someone other than the person who asked.
4. On the call, have the supplier read you the account holder's name, the bank, and the full routing and account numbers, and compare them with the request. Don't read them out yourself.
5. Compare the sender's domain with the vendor record. A new or lookalike domain goes to security first.
6. A second person approves the change. Whoever enters a bank change doesn't release payments to it.
7. Send a change notice to every contact on file through the existing channel, not just to the requester.
8. Log who asked, the date, the number you called, who answered, what they confirmed and who approved.

## Before the first payment to a new account

1. Hold the first payment for a set number of business days after the change notice (three is a reasonable start).
2. Confirm the account holder's name matches the supplier through your bank's account validation service. A prenote only tells you the account is open.
3. Escalate on red flags: urgency, "payments to the old account will be returned", "confirm by reply", an account in another name or country, or a change right before a large payment.

## If the money already went out

1. Call your bank right away and ask for a recall and a freeze at the receiving bank. Hours matter.
2. Report it to the FBI at ic3.gov the same day.
3. Tell the real supplier and your security team, and figure out whose mailbox sent the request: yours, theirs or a lookalike. Keep the original email with full headers. Don't delete it or forward it inline.
