# is-that-really-your-vendor

Material for "Is That Really Your Vendor?": the checklists and the script for the live demo.

_The script now has its own repository, [Deadringer](https://github.com/andpiazza/deadringer). New versions go there. This one keeps the material for the talk, with the script as it was shown._

In one paragraph: SPF, DKIM and DMARC tell you which domain an email came from. They don't tell you it came from your supplier. A lookalike domain passes all three for itself, and a supplier's hacked mailbox passes them for real. Then when you pay, the receiving bank can post an ACH credit on the account number alone, whatever name is on it. So nobody in the chain checks the one thing you care about, which is whether the supplier actually asked for the change. The files here put that check back at three points: the inbox (security), the vendor record (procurement and AP) and the payment run (finance).

## What's in here

- `ap-procurement-checklist.md` - for AP and procurement. What to do when a supplier asks to change bank details, remit address, contacts or payment method, and what to do if the money already left.
- `audit-tests.md` - for internal audit. What to test at each of the three checkpoints and what evidence to ask for.
- `lookalike-read.sh` - for security and threat intel. Give it a domain you think is posing as a supplier and it pulls what the public sources know about it.

Take what fits your process and change the rest.

## Running the script

```
./lookalike-read.sh corvane-fab.com corvanefab.com
```

First argument is the suspect domain. Second is the real supplier's domain, optional but worth it: that's how you catch the supplier's own defensive registrations before you call something a lookalike. Third is a DKIM selector if you have one (the `s=` value in the DKIM-Signature header of an email they sent). Corvane is the made-up supplier from the talk, so don't expect much back for those two.

It needs curl and jq. If `dig` is installed it uses it, otherwise it asks Cloudflare's DNS over HTTPS, so you can skip installing dig. These are optional:

- a free VirusTotal API key: `export VT_API_KEY=yourkey`
- `pip install dnstwist` to check whether dnstwist would have generated the lookalike

The pivots section asks Webamon's public search how many scans have seen the same IP, name server, mail server and SPF record. No key needed, but the free tier is 20 queries a day and a run uses about five, so answers are cached for a day. `NO_WEBAMON=1` skips it. The counts are scans, not unique domains: a huge number means shared or parking infrastructure, a small one is worth a closer look.

On Linux or macOS you probably have curl already. `apt install jq` (Debian/Ubuntu) or `brew install jq` (Mac) covers the rest.

### Windows

The script is bash, so on Windows 10 or 11 the easy route is WSL:

1. Open PowerShell as administrator and run `wsl --install`. Restart when it asks, then set a username and password in the Ubuntu window that opens.
2. In Ubuntu: `sudo apt update && sudo apt install -y curl jq pipx`, then `pipx install dnstwist` if you want it.
3. Your Windows files are under `/mnt/c/Users/<you>/`. From the folder with the script: `chmod +x lookalike-read.sh` and run it as above.

If your company laptop blocks WSL, ask IT, or run it from any Linux box.

### What it checks

| Looks at | Asks | Worth a look when |
|---|---|---|
| Name | dnstwist, if installed | it's on the list of possible typos of your supplier's name |
| Registration | RDAP, through rdap.org | it's under 90 days old, an old domain whose record just changed, or held by a different registrar or owner than your supplier's |
| Name servers and hosting | DNS, and Team Cymru for the network | the name servers aren't your supplier's, or it sits on parking servers and still takes email |
| Mail setup | MX, SPF, DMARC and the usual DKIM selectors | it can send and receive, has no DMARC while your supplier does, or sends its DMARC reports to somebody else |
| Certificates | crt.sh and Cert Spotter | there are none, the first one is days old, or they go back to before this registration |
| Website | the front page, once | it's empty, parked or doesn't answer |
| Past scans | urlscan.io | nobody has scanned it |
| Reputation | VirusTotal, with your key | engines flag it. If none do, that proves nothing |
| Pivots | Webamon | the same mail server, name server, address or SPF record shows up in only a few other scans |

These point the other way, toward a domain that belongs to your supplier or isn't used for email: a registrar that works for brands, the same registrar, owner or name servers as your supplier, a website that leads to your supplier's, over five years of registration, more than 50 certificates, DMARC at reject, and records that refuse email.

No single line settles it. This version has no score and no verdict: it puts the lines side by side and you decide. If a source doesn't answer, that isn't the same as a clean result.

### Reading the output

The output ends with the evidence it found, plus anything pointing the other way (old registration, a brand protection registrar, DMARC at reject, a long certificate history), since a lot of "lookalikes" turn out to be the supplier's own defensive registrations.

A domain staged for mail usually looks like this: registered recently (or re-registered after someone else let it go), MX and SPF set, no DMARC, no real website, no certificate or a single fresh one, never scanned, and a clean reputation. That last one trips people up. Zero detections on a new domain is normal and tells you nothing.

The script only reads public data. It fetches the front page once, first 64 KB only, to tell a real site from a parking page (set `NO_TOUCH=1` to skip that). Every section also prints a reference link so you can check the same thing by hand. It never sends mail to the domain or submits anything to it.

## Sources mentioned in the talk

- FBI IC3 2025 Internet Crime Report
- AFP 2026 Payments Fraud and Control Survey
- Nacha fraud monitoring rule, Phase 2, in effect since June 19, 2026: https://www.nacha.org/rules/risk-management-topics-fraud-monitoring-phase-2
- Nacha Rules 3.1.2 and UCC 4A-207 on posting by account number: https://law.cornell.edu/ucc/4A/4A-207
- dnstwist: https://github.com/elceef/dnstwist

## License

Checklists are CC BY 4.0, the script is MIT. None of this is legal advice.

Questions or corrections: find me on LinkedIn, https://www.linkedin.com/in/andrepiazza
