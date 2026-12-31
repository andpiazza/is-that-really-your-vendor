# is-that-really-your-vendor

_The script now lives in its own repository: [Deadringer](https://github.com/andpiazza/deadringer). This one keeps the material for the talk._
Material for "Is That Really Your Vendor?": the checklists and the script for the live demo.

In one paragraph: SPF, DKIM and DMARC tell you which domain an email came from. They don't tell you it came from your supplier. A lookalike domain passes all three for itself, and a supplier's hacked mailbox passes them for real. Then when you pay, the receiving bank can post an ACH credit on the account number alone, whatever name is on it. So nobody in the chain checks the one thing you care about, which is whether the supplier actually asked for the change. The files here put that check back at three points: the inbox (security), the vendor record (procurement and AP) and the payment run (finance).

## What's in here

- `ap-procurement-checklist.md` - for AP and procurement. What to do when a supplier asks to change bank details, remit address, contacts or payment method, and what to do if the money already left.
- `audit-tests.md` - for internal audit. What to test at each of the three checkpoints and what evidence to ask for.
- `lookalike-read.sh` - for security and threat intel. Give it a domain you think is posing as a supplier, or the email it came in, plus the supplier's real domain. If you don't know that one, it looks for it. It puts the two side by side, numbers the evidence so you can paste it into a takedown request, asks which intent the whole picture fits, and ends with a verdict (benign, suspicious or malicious) and what to do about it, in order.

- `bec-lookalike-read.ps1` - the same script for Windows. It runs on the PowerShell that comes with Windows 10 and 11, with nothing to install.

Take what fits your process and change the rest.

## Running the script

```
./lookalike-read.sh corvane-fab.com corvanefab.com
./lookalike-read.sh email.eml corvanefab.com
./lookalike-read.sh email.eml
```

**The suspect** comes first: a domain, or an email. You can paste the domain with `https://`, with a path, as an email address, or defanged. Put a defanged one in quotes (`"corvane-fab[.]com"`), because the Mac's shell reads square brackets as a search pattern.

**An email** is better, if you have one. Save the original as `.eml`, or paste its internet headers into a text file. The script reads who wrote it, where the replies go, who signed it, what your mail server made of it and which address sent it, then reads the domain behind it. The file stays on your machine: only the names and addresses in it get looked up. If the email comes from the supplier's real domain or from free webmail, there's no lookalike to read, so it tells you that and who to call. It also says so when an email passes as the real supplier on SPF alone and the supplier normally signs with DKIM.

**The real supplier's domain** comes second, and it's best coming from you: the vendor record or an old contract, never the email. Most of the read depends on it, because the comparison is how you catch a supplier's own domain before you block it. If you leave it out, the script goes looking and tells you why it picked one. More on that below.

Third is a DKIM selector if you have one (the `s=` value in the DKIM-Signature header). With an email file the script finds it by itself. Corvane is the made-up supplier from the talk, so don't expect much back for those two.

It needs curl and jq. DNS goes to public resolvers over HTTPS (Cloudflare, then Google), because a company's own DNS often filters the very names you're checking. If your network blocks those and you have `dig`, it uses that.

On Linux or macOS you probably have curl already. `apt install jq` (Debian/Ubuntu) or `brew install jq` (Mac) covers the rest.

These settings go in front of the command:

- `SHORT=1` prints only the ending. Use it on a projector: it's just under 50 lines at 120 columns. It leaves out the names of other people and companies (whoever owns the domain or the Microsoft 365 account it sits in), because they can be victims too. `NAMES=1` shows them anyway.
- `VENDORS=vendors.csv` gives it your vendor list, for when you don't type the supplier.
- `NO_TOUCH=1` doesn't open the suspect's website.
- `NO_WEBAMON=1` skips Webamon, which can take 25 seconds to answer.

### Which parts need a key

None. The script can check up to 39 resources, all listed under [Resources Checked](#resources-checked-39). Five can take a key, and all five are optional. Without it the script goes on, says what it couldn't check, and gives you a link to look it up by hand.

| Source | Without a key | With a key | Can it change the verdict? | Which script |
|---|---|---|---|---|
| VirusTotal | Skipped | Which engines flag it and as what, malicious files that talk to it, old WHOIS | Yes, up to 3 points for the engines, 1 for the files and 1 for an old takedown | both |
| Spamhaus | Asked through your own DNS. It often turns home connections and public DNS away | A steady answer about the suspect. With the API login that's one lookup a read, out of 5,000 a month | Yes. 2 or 3 points | both. The API login is Windows only |
| Kaspersky | A link | Its own answer, which can be newer than the one on VirusTotal | Yes. 2 points, or 1 for "not trusted" | Windows |
| urlscan.io | Scans from the last 30 days | Scans from further back. With a paid plan (urlscan Pro) also its own verdict | Rarely. 3 points when a scan caught it handing out a file, 1 when urlscan.io calls a page on it malicious | Windows |
| Webamon | 20 searches a day, enough for about 3 reads | 1,000 a day with a free account | Only through a pivot: 2 points when a record is shared with a fake that somebody caught | both |

If you only get one key, get VirusTotal's. It brings the most points, and one key asks dozens of engines. Spamhaus comes next, and only if your own network's DNS doesn't get an answer from it. The report says which way it asked.

dnstwist isn't a key but an install: `pip install dnstwist`. With it the script says if dnstwist would have come up with this lookalike.

How much do the keys matter? In the first three reads we checked, they didn't decide any verdict. In two of them they added no points. In the third they brought 5 of the 9 points for "others caught it", and the other 4 were already enough. Three reads are too few to be sure. What they add is detail you can put in a takedown request. In the Windows script `-Trace` shows what each key cost and added, and `-NoKeys` runs without them.

In the bash version a key is a line in your terminal, such as `export VT_API_KEY=yourkey` or `export SPAMHAUS_KEY=yourkey` (put it in `~/.zshrc` or `~/.bashrc` to keep it). In the Windows version they go in `bec-keys.txt`. Keep them out of chats, tickets and slides.

- VirusTotal's gives you 500 lookups a day, four a minute, and a run uses three. Its terms keep the free key out of commercial products and out of business workflows that don't send it new files, so at work use your company's paid key if there is one.
- Spamhaus's comes with the [free Data Query Service](https://www.spamhaus.com/data-access/free-data-query-service/), for non-commercial use. It's there because Spamhaus doesn't take questions from public DNS resolvers. If your own network's DNS gets an answer, the script uses that and you don't need the key.

### How long it takes

Usually 10 to 15 seconds, and closer to 30 when one of the free sources has a bad day. After about 30 it stops waiting, and whatever hasn't answered by then shows up as "didn't answer". Leaving out the supplier adds 5 to 10 seconds for the search.

While it works, one line counts the answers and says what's still out:

```
  4s  38 of 57 answers in. Waiting for certificates (crt.sh is slow), other lookalikes
```

Then that line goes away and the whole result prints at once.

Answers from crt.sh, urlscan.io, Webamon, Wikipedia and a few others are kept for a day in `~/.cache/lookalike-read`. If you're going to show this to people, run it once beforehand: crt.sh is often down.

### Finding the real supplier

When all you have is the email, go down this list and stop at the first one that answers.

1. **Your own records.** The vendor record, the contract, the purchase order, or the contractor service your plant uses for prequalification.
2. **Your own mail.** Search for the person or the company and look at messages older than this one. The domain you've been writing to for years is the real one.
3. **The email itself.** When somebody takes over a thread, the real address is still in the quoted part below. Whoever wrote the email picked those words too, so it's a lead and not proof.
4. **The name with the trick undone.** `rn` back to `m`, `l` back to `i`, the extra letter out, `-invoice` off the end. Then see which of those names takes mail and was there years before the suspect.
5. **Public records.** Wikidata has official websites, and Tranco has a list of the busiest ones.
6. **A phone call**, on a number you had before the email came.

The script does 1, 3, 4 and 5. For the first one, export the domains from your vendor record into any text file and point to it. The file stays on your machine:

```
VENDORS=vendors.csv ./lookalike-read.sh email.eml
```

Tried on 126 lookalikes with the supplier left out, it did well with a list and so-so without one. With a list of 53 vendors it picked the right one 123 times and asked the other 3. Without a list it picked the right one 91 times, asked 25 times, and picked another company 10 times. So give it the list if you can, and check what it picked either way. On a terminal it always asks before it goes on. Anywhere else it only goes on when one is clearly ahead of the rest.

### Windows

Use `bec-lookalike-read.ps1`. It asks the same sources, counts the same points and prints the same sections. There's nothing to install and no admin rights needed.

1. Download it. Windows blocks scripts that came from the internet, so right-click the file, choose Properties, tick **Unblock** and press OK. You do that once per download. Read a script before you unblock it.
2. Open PowerShell in that folder and run it:

```
.\bec-lookalike-read.ps1 corvane-fab.com corvanefab.com
.\bec-lookalike-read.ps1 email.eml corvanefab.com
.\bec-lookalike-read.ps1 email.eml
```

Every read is also saved as a text file in the folder you're in (`bec-read-<name>-<date>-<time>.txt`). `-NoSave` turns that off.

The settings go after the command here: `-Short`, `-Names`, `-Vendors vendors.csv`, `-NoTouch` and `-NoWebamon`. `-Trace` adds the lookups that broke, the slowest ones, and what your keys cost and added. `-NoKeys` leaves your keys out of a run, to save your quota or to compare: that text file ends in `-nokeys`. Saved answers go in `%LOCALAPPDATA%\lookalike-read`.

Keys are optional. Put them in `bec-keys.txt` next to the script, one per line, or at the top of the script itself. The file is safer, because a new version of the script doesn't wipe it. Never publish it.

```
URLSCAN_API_KEY=
VT_API_KEY=
WEBAMON_API_KEY=
SPAMHAUS_KEY=
SPAMHAUS_USER=
SPAMHAUS_PASSWORD=
KASPERSKY_KEY=
```

This version does a few things the bash one doesn't yet:

- It takes a urlscan.io key, and leaves your team's private scans out of the report.
- It asks ctlogs.dev for certificates too, so it never waits for crt.sh. ctlogs.dev is free for non-commercial use.
- VirusTotal names each engine that flagged the domain and what it called it, with the date of the last scan. VirusTotal gives one date for all of them. A scan from before the current registration doesn't count.
- Webamon has its own section: past scans of the suspect, pages that load something from it, similar names, and what each pivot found. That takes up to 6 searches a run.
- [NordSpam](https://nordspam.com/usage/) is a fourth email list. It's free, also for commercial use, up to 10,000 questions a day. It fills in when URIBL turns your network away.

- With a key from [Kaspersky's portal](https://opentip.kaspersky.com) it asks Kaspersky directly, because VirusTotal can lag behind the vendors.
- The top of the report says how many resources it checked and in how many seconds, how many answered, which ones didn't, and the count by type. The end says what the whole read took: checks, data, rules and time.
- AdGuard is a sixth DNS filter.
- Every pivot shows how many scans hold that record, the skipped ones too. urlscan.io stops counting at 10,000.
- Spamhaus gets asked through your own DNS first, because that also says what a listing is for. When that gets no answer, there's a second way in: the login of a free [Developer License](https://www.spamhaus.com/developer/sia/) (six months, 5,000 lookups a month). It works from a home connection, and it gives a score and tags such as `phish`. With the login in place, the suspect always gets asked this way. To save your quota, only the suspect gets looked up that way, once a day: one lookup a read. The script logs in once a day and keeps that login encrypted, so only your own Windows account can read it. The supplier, the providers and similar names still get checked on the other lists. Use a password you don't use anywhere else, because it sits in a text file.

If it says scripts are disabled on this system, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once. If a company policy blocks it anyway, ask IT.

The bash version still has an older set of points, so the two can give the same domain a different verdict. The points and rules in this README are the Windows ones.

### Sample output

`lunbdeck[.]com` posed as the drug maker Lundbeck, with two letters swapped. Somebody bought it on October 5, 2026 and wrote to Lundbeck's vendors as one of its employees, asking for internal information. On December 8, 2026 a WIPO panel ordered the name transferred to Lundbeck ([case D2026-4826](https://app.midpage.ai/document/h-lundbeck-a-s-v--87f8a8a6-0526-49f4-9a4d-8807d0368733)).

```
.\bec-lookalike-read.ps1 lunbdeck.com lundbeck.com
```

This is a real run from December 29, 2026, shortened. `[...]` marks what was left out.

```
Lookalike Read, 2026-12-30 05:53 UTC. Checked 35 resources in 28 seconds
Answered: 32 of 35. No answer from Team Cymru, Spamhaus (addresses), Quad9
By Type:  WHOIS / RDAP 3, DNS 3, DNS history 3, certificates 3, mail account 1, email lists 10, DNS filters 6, verdicts
          2, web scans 2, the name 2
Suspect:  lunbdeck[.]com
Supplier: lundbeck.com (on Wikidata, the website of Lundbeck)

[...]

--- Suspected vs. Legit Side by Side
                   lunbdeck[.]com                 lundbeck.com
THE USUAL CHECKS                                                               STOPS IT?
SPF                passes as lunbdeck[.]com       passes as lundbeck.com       no
DKIM               no key found, nothing to fail  passes as lundbeck.com       no
DMARC              no rule, nothing to fail       p=reject, own name only      no
Email Lists        on none of 4                   on none of 4                 no
DNS Filters        on none of 5                   on none of 5                 no
Browser Warnings   no data                        none                         no
THIS READ'S CHECKS                                                             TELLS THEM APART?
Name               1 character off                a trademark, one meaning     YES
Registered         2026-10-05 (86 days)           1996-05-14 (30 years)        YES
Registrar          NameCheap, Inc.                Nom-iq Ltd. dba COM LAUDE    YES
Registrant         WITHHELD FOR PRIVACY LLC, Del  name hidden, DK              YES
Name Servers       registrar-servers[.]com        comlaude-dns.co.uk, comlaud  YES
Mailbox (MX)       Namecheap Private Email        Microsoft 365                YES
Microsoft 365 *    no account                     "H. Lundbeck A/S" ca625151   YES
Website Content    no website                     "Home"                       YES
Certificates       2, since 2023-12-23            2 or more in use             YES
* Only the supplier's own login puts a domain in here, so the same on both sides means one owner
Usual checks that stop it: 0 of 6. This read's checks that tell them apart: 9 of 9

--- Evidence (copy from here into the takedown request)

[...]

--- Intent (What Was It Set Up to Do?)
The Picture:       1 character off the supplier's name, bought 86 days ago, a mailbox that can send and answer, no
                   website
Email Fraud:       FITS. It explains the whole picture
Held to Sell:      DOESN'T FIT. Can't explain (4): a mailbox somebody set up (4)
Supplier's Own:    DOESN'T FIT. Can't explain (7): a mailbox outside the supplier's account (4), not at the corporate
                   registrar the supplier pays for and other name servers (3)
Honest Business:   DOESN'T FIT. Can't explain (7): a name 1 character off (3), mail and no website (3), a mailbox on a
                   name like this (1)
How to Read It:    the points say how hard that is to explain for somebody with that intent. From 4 up it doesn't fit

--- Verdict
MALICIOUS: one character off your supplier, with a mailbox ready to answer as them. (Evidence 1, 2 and 3)
What Would Change It: the supplier saying it's theirs, on a number you already have. Nothing in the records says so

[...]
```

On the day of this run, 12 weeks after somebody bought it and three weeks after the ruling, no list or filter that answered had it. That's the gap this read is for.

### Reading the output

The top half is the raw detail, with a `Ref:` link in every section so you can check the same thing by hand. The ending has five parts. The suspect's names and addresses come out defanged (`corvane-fab[.]com`) so nobody clicks one by accident. The links stay whole, because they go to the tool and not to the domain.

**Suspected vs. Legit Side by Side.** Two sets of checks, for the suspect and for the real supplier.

- The usual checks: SPF, DKIM, DMARC, email reputation lists, DNS filters and browser warnings. They ask if an email may go out under this name, and if anybody has complained about it. A new lookalike passes the first with its own name, and nobody has complained yet. The last column says which of them would stop it.
- This read's checks: the name, the registration, the name servers, the mailbox, the Microsoft 365 account, the website content and the certificates. They ask who is behind the name. "Website Content" shows the title of the page in quotes, or what's there instead (no website, a parking page, a copy of the supplier's).
- `NO, SAME OWNER` can only show up in the rows with a star: the Microsoft 365 account, and the name servers when the supplier has a set of its own. Microsoft lets a domain into an account after you prove it's yours. Akamai gives every customer its own name servers, and they only answer for domains that customer added. So when the suspect sits in there too, somebody with the supplier's login put it there, and it's theirs. Sharing a registrar or a mail service proves nothing, and those rows just say `no, the same`.

**Evidence**, numbered, in up to ten groups. It's written to be copied as it is into a takedown request, with a `Check:` line of links under each group so whoever reads it can see for themselves.

1. The Email: who it says it's from, where the replies go, whether it names the supplier, what it asks about.
2. Others Caught It: email lists, resolvers that block it, browser warnings, a past takedown, a file it handed out, VirusTotal.
3. Name: what was changed in it, the trademark it copies, when it was bought, whether somebody had it before.
4. Armed Mailbox: MX, SPF, DMARC, DKIM and the Microsoft 365 account, each with what it means.
5. Website Content: the title, how often it mentions the supplier, files it loads from the supplier's site, and any sign that it collects passwords.
6. Shared With Other Fakes: a record it has in common with a copy of the supplier that somebody already caught, or a second armed copy bought along with it.
7. Runs on Flagged Infrastructure: its own mail server, sending address, website address, name servers or registrant on a reputation list. A big provider's don't count, because thousands of customers share them.
8. Proof It's Genuine.
9. What Could Explain It: an agency, a namesake, a business of its own, years of history.
10. Looks Genuine, but Anyone Can Copy It.

**Intent.** Nobody can see intent. What you can see is what somebody paid for and switched on, and each intent needs a different setup. So the script puts the whole picture in one sentence and holds it next to the things this domain could be for:

| Intent | What it takes |
|---|---|
| The supplier's own | The supplier's registrar, name servers and Microsoft 365 account. Or an agency that sends email for a living |
| An honest business | A name of its own, a website that says who they are, and mail under that same name |
| A name held to sell | Nothing switched on |
| Posing as the supplier | A name that reads like the supplier's, plus a mailbox (email fraud), a page that asks for passwords (password theft) or a file to hand out (malware) |

For each one it says `FITS`, `COULD FIT` or `DOESN'T FIT`, and what that intent can't explain. No single finding decides. A sales agency's mailbox and a fraudster's look alike until you see whose account they sit in, and a surname that many share stops being an excuse when the mail runs under somebody else's name.

You can do this on a whiteboard without any numbers. The script needs some, so it counts how much each intent leaves unexplained. Under 2 points it fits, at 2 it could fit, and from 3 up it doesn't. A fact that suits all of them, like a hidden owner or a domain bought last week, gets no points however bad it looks.

| Evidence | The supplier's own | An honest business |
|---|---|---|
| Armed mailbox, on a misspelled, disguised or baited name | 4, or 2 when both use the same mail service | 1 |
| Armed mailbox, on a name that carries the supplier's | 3, or 0 when both use the same mail service | 1 |
| The same, but an agency runs it | 1 | 1 |
| Mail that only gets passed on to another mailbox | 1, or 2 next to a bait word | 1 |
| A mailbox in a stranger's Microsoft 365 account (not the supplier's, not its own name, not an agency) | as above | 2 more |
| Its Microsoft 365 account calls itself the supplier | 1 more | 3 more |
| A mailbox and no website | | 3, or 2 when the website only gives an error |
| Content that plays the supplier, or a hostname made to lure people (shared-document-access, docusign) | 2 | 3 |
| A page that sends the passwords people type to somebody else's server | 4 | 4 |
| Letters disguised as others (rn for m, 0 for o) | | 4 |
| A misspelled name | | 3, or 2 when it's two letters off a short name |
| The same name with another ending | | 3 for a trademark with one meaning, otherwise 2 |
| A name that carries the supplier's | | 2 for a trademark with one meaning, otherwise 1 |
| Two or three letters, not counting llc or grp | | 1 at most |
| A bait word next to it (invoice, payroll) | | 3 more |
| An email that names the supplier | | 3 |
| Replies that go to another name than the sender's | 1 | 1 |
| Listed for phishing or malware, a browser warning on the whole site, or five VirusTotal engines | 3 each | 3 each |
| Listed for spam, a browser warning on some pages, or two VirusTotal engines | 2 each | 2 each |
| Taken down before, or a malicious file that talks to it | 1 each | 1 each |
| Blocked by DNS filters | 1 for all of them together | 1 for all of them together |
| Shares a record with a fake that others caught, or was bought with a second armed copy | 2 | 2 |
| Runs on flagged infrastructure | 1 to 3 | 1 to 3 |
| Another registrar | 1, or 2 when the supplier pays for one that only works for companies. 0 when an agency runs it | |
| Other name servers | 1, or 0 when an agency runs it | |

Everything others caught adds up to four points at most.

Posing as the supplier has things it can't explain too: proof that the name is the supplier's (9 points, and 9 against an honest business), a site of its own or a name that doesn't copy the supplier's (3), more than three years under the current registration with no suspension on record (2, or 3 after ten), and 2 each for an offer to sell it with no way to send email, a page that leads to another business, a mailbox that refuses email, an older business with the same name, plain initials, and test servers like a software team has (dev, stg, uat). Mail that nobody can send from counts 1.

Comparing explanations like this is Richards Heuer's Analysis of Competing Hypotheses, from *Psychology of Intelligence Analysis* (CIA, 1999). Tests of the method found that it doesn't make people judge better by itself ([Karvetski and Mandel, 2020](https://www.cambridge.org/core/product/9ED40E4658EE77914D2C7A265154B59A/core-reader)). What it does is write down what you weighed and why, which is what a registrar, a change board or an auditor will ask you.

The points were set on 348 known fakes that had a mailbox and 187 genuine domains. This is what the Windows script made of them on December 30, 2026, without any keys:

| | MALICIOUS | SUSPICIOUS | BENIGN | No verdict yet |
|---|---|---|---|---|
| Known fakes (348) | 278 | 68 | 0 | 2 |
| Genuine domains (187) | 0 | 52 | 134 | 1 |

That took 141,000 checks and about 43,000 applied rules. "No verdict yet" means the registry didn't answer.

- **The two mistakes that matter:** no fake came out benign, and no genuine domain came out malicious. The rules put that first, so anything in doubt becomes `SUSPICIOUS` and a person looks.
- **Zero in a sample isn't zero forever.** With samples this size the true rate can still be close to 1% for fakes called benign, and 1.6% for genuine domains called malicious.

The rules were tuned on those same names, so expect other numbers on new names. The points are a start and not a law, so change them if yours say otherwise (look for `weigh` in the script).

**Verdict**, one word and one sentence, with the numbers of the evidence it stands on and what would overturn it. It comes from three things, in this order: proof, what others caught, and the points above.

The script goes down this list and stops at the first line that fits:

1. There's proof that it's the supplier's: `BENIGN`, whatever else it looks like.
2. The mail, name server or registration lookup got no answer, and others haven't caught it: `NO VERDICT YET`. No answer isn't the same as no record. The same goes for endings whose registry has no public lookup.
3. Nobody has registered the name: `BENIGN`. But if you have an email from it, `SUSPICIOUS`, because somebody made the sender up.
4. It's for sale and nothing shows that it can send email: `SUSPICIOUS`, also when others list it. More on that below.
5. It's a busy site (on Tranco's list), registered for more than three years and more than a year before the supplier's domain you gave, on a name that isn't misspelled or baited, and nobody caught it: `BENIGN`.
6. Others caught it, with 3 points or more, not counting the DNS filters or urlscan.io's own verdict: `MALICIOUS`.
7. The points say malicious, but nobody caught it and one of these fits: `SUSPICIOUS`.
   - It's older than the supplier's domain you gave.
   - It's on Tranco's list of busy sites. A domain under a year old only counts when it's in the first million, because two new fakes got in at number 3.3 million.
   - Somebody has held it for over a year, and the name isn't misspelled.
   - The registration names an owner that isn't the supplier, the name isn't misspelled, and nothing else speaks against it. That can be a new business with a similar name.
8. The supplier's own and an honest business both have 3 points or more, posing as the supplier has less than 2, and there's something to attack with (a mailbox, or a page that plays the supplier): `MALICIOUS`.
9. A live site that says its own name and doesn't play the supplier or show its name anywhere, held for more than three years, that nobody caught, on a name that carries the supplier's and isn't baited: `BENIGN`, if it's also a busy site, has no mailbox, or is over a year older than the supplier's.
10. Anything else: `SUSPICIOUS`. A phone call can settle it.

**A name that's for sale** (its page sends you to a marketplace such as Sedo or Afternic, or says it's for sale) never comes out as `BENIGN` when nothing proves it's the supplier's, and it isn't `MALICIOUS` when nothing shows that it can send email. Nobody is using it today, so there's nothing to take down. But it carries the supplier's name, and whoever buys it can set up mail in minutes. So the actions are to buy it or to watch it. Its name servers and mail belong to today's owner, and a buyer starts with his own. A "for sale" page on a name that can send email is no excuse: that one goes through the same steps as any other.

**`SUSPICIOUS` comes with a direction,** when there is one: `SUSPICIOUS, LEANS MALICIOUS` or `SUSPICIOUS, LEANS BENIGN`. Under it are the points for each side, and Suggested Actions gets a group called "Decide" with what to look for. The lean never changes the verdict. On the known names it pointed the right way for 44 of 68 undecided fakes and 42 of 52 undecided genuine domains, the wrong way for two fakes and one genuine domain, and it said nothing about the rest.

| Leans malicious | Leans benign |
|---|---|
| A second copy of the supplier with a mailbox, on the same private address or pair of name servers, both under two years old | People visit it (Tranco's list of busy sites) |
| The page uses the supplier's trademark in its title and in one more place (description, logo, copyright line) | It's older than the supplier's domain you gave |
| Somebody lists it already, or urlscan.io calls a page on it malicious | It shares a mail host or name servers with the supplier that few others use |
| It's under a year old and already has a mailbox | |

Age and a redirect to the supplier are shown, but don't make it lean benign by themselves, because old fakes have those too.

How to decide when you find something new:

| You find | Then |
|---|---|
| The supplier says it isn't theirs, or didn't send that email | Malicious |
| An email from it that names the supplier, or asks for money, bank details or a login | Malicious |
| A caught fake of the same supplier on the same address, name servers, registrant or page title | Malicious |
| An email list, Google, or two antivirus engines list it | Malicious |
| The page uses the supplier's logo, texts or people as its own | Malicious, unless the supplier says it's a partner |
| The supplier confirms it on a number you already have, or links to it from its own site | Benign |
| It's in the supplier's Microsoft 365 account or on its certificate | Benign |
| The company behind it is in the company register, with an address and phone you found somewhere else | Benign as a company. Still check what they want from you |
| Only what the owner says on the page, in the registration or in an email | Nothing. Anybody can write that |
| Something for both sides | Call the supplier before you unblock anything |
| Nothing | Keep its mail in quarantine and look again in 30 days |

Which checks can speak for which verdict:

| Can say malicious | Can say benign | Only gives context |
|---|---|---|
| Email lists: Spamhaus, SURBL, URIBL, NordSpam | A link on the supplier's own front page | Wikipedia, DuckDuckGo: one company or many |
| Google Safe Browsing, VirusTotal, Kaspersky | The supplier's Microsoft 365 account, or its own name servers | Wikidata: who the supplier is |
| urlscan.io, when it saw a file handed out | The supplier's own certificate (crt.sh, Cert Spotter, ctlogs.dev) | dnstwist: is it on its list of lookalikes |
| | A DMARC record at the supplier that lets this domain send its reports there | Team Cymru: whose network it is |
| The name, the mailbox and the page together | A registrar that only works for companies (WHOIS / RDAP) | Tranco: a busy site is hardly ever a fake, so it holds back `MALICIOUS` |
| | More than three clean years (WHOIS / RDAP) with a site of its own, plus one of the extras in step 9 | |
| Mnemonic, Robtex, MISP: an earlier takedown (1 point) | | |
| DNS filters (1 point, never enough alone) | | |
| Webamon, urlscan.io: a record shared with a caught fake | | |
| Address lists and Spamhaus DROP: what it runs on | | |

No list can say benign. "Not listed" only means nobody has complained yet.

What "others caught it" is made of. Add them up:

| Source | Points |
|---|---|
| Google Safe Browsing warns about the whole site | 3. For some of its pages, 2 |
| VirusTotal, five engines or more | 3. Two to four, 2. One doesn't count, because one engine can be wrong |
| Spamhaus lists it for phishing, malware or botnet control | 3. For spam, 2 |
| Spamhaus's API gives it a score of -3 or lower, tagged phishing or malware | 3. Any other score that low, or a phishing tag with a score below 0, is 2. A tag on a name with a good score counts for nothing, because big genuine sites get those too |
| SURBL lists it for phishing or malware | 3. For spam or a hacked site, 2 |
| urlscan.io saw it hand out a program or script | 3 |
| Cloudflare shows a phishing warning in place of the page | 3 |
| urlscan.io calls a page on it malicious (needs a paid plan) | 1. It judges single pages, also on real sites that got hacked, so like the DNS filters it never settles the verdict. A scan from before the current registration counts for nothing, and neither does any scan of a busy site (on Tranco's list), because most big sites have a few |
| NordSpam lists it | 2 |
| URIBL lists it for spam | 2. For bulk mail, 1 |
| Quad9, Cloudflare, Control D, CleanBrowsing, OpenDNS or AdGuard blocks it | 1 for all of them together. They judge websites, and an email fraud rarely has one, so they never settle the verdict |
| Kaspersky, asked directly, calls it dangerous | 2. "Not trusted" is 1. Neither counts when VirusTotal already has Kaspersky's vote |

| Taken down before, or malicious files talk to it | 1 each |

The exceptions, which are where most of the judgment sits:

- **Proof beats everything,** also a mailbox in a strange account. Only the supplier's own login could have put the name there.
- **"Not listed" never counts in its favor.** New fakes aren't on any list yet.
- **A VirusTotal scan from before the current registration** is about somebody else, so it counts for nothing.
- **A list that fails its own test entry** counts as "not checked", never as "not listed".
- **A common name is no excuse.** On the known fakes, "many companies share this name" let 51 go and saved no genuine domain. So it's in the evidence and has no points. - **A named owner is a question, not an answer.** Anybody can type a name into a registration, so it never makes a domain benign. When it isn't the supplier's name, it can turn `MALICIOUS` into `SUSPICIOUS`, because a brand-new honest business looks like that. One that hides its owner still comes out as malicious.
- **A redirect to the supplier's site is no proof.** Anybody can set one up.
- **A full name on a Microsoft 365 account is no excuse** either, because anybody can type one.
- **Time only counts when it's clean:** the current registration, with no suspension on record. When the registry doesn't publish the date, the first time anybody saw the name counts a little, and it's almost never enough for `BENIGN`.
- **A misspelled name** gets no benefit from an agency or a namesake.
- **A mail service isn't an agency.** Some providers collect their customers' DMARC reports themselves. That says nothing about who hired whom.
- **A shared record counts only** when somebody already caught the other name on it.
- **A Google warning on both sites,** the suspect's and the supplier's, doesn't tell them apart, so it doesn't count.
- **Big providers don't count** when they're flagged, because thousands of customers share them.

A few things about how it reads:

- **The name.** One that copies a trademark is grounds for a complaint before anybody sends an email. To tell a trademark from a common word, the script looks the name up on Wikipedia. If it leads to one company, the name weighs more. Otherwise it weighs less, but it still counts. A misspelling always weighs more than a name that's only carried. A bait word next to the name (invoice, tender, payroll, careers, refund, giveaway) always weighs more. That word list will always miss some and hit some genuine names, so it's the weakest part of the read.
- **Distance.** For misspellings it prints the Damerau-Levenshtein distance: how many characters you add, drop, change or swap to get from one name to the other. Most typosquats are at 1. Names of four letters or fewer are left out, because too many real words sit one letter away. Endings like `llc` and `grp` don't count either: `fsgrp` is just `fs`.
- **Email lists.** Mail servers ask these before they let an email in. They learn from mail that already went out, so a mailbox that hasn't written to anybody isn't on them, and "not on it" isn't a pass. The script asks each list for its own test entry first, because a refusal can look just like "not listed".
- **Shared records.** Two copies of the supplier on one address, or bought on the same day, only say one buyer owns both. A law firm, a reseller or the supplier itself can be that buyer. So a shared record counts when others already caught the other name. A shared purchase also counts when both names have a mailbox, because somebody who arms two copies of the supplier within three days has a plan. It also counts when a second armed copy sits on the same private address or the same pair of Cloudflare name servers, and both are under two years old. Big shared hosts, site builders and parking pages are left out: thousands of strangers share those, so a caught fake next door means nothing. Everything else is a lead to open.
- **The page.** A page can give away what the domain name hides. The script looks for the supplier's name in the title, the description, the logo and picture names and the copyright line, and leaves out the domain's own name. The title plus one more place, on a domain under a year old, counts as playing the supplier. When the domain name shows nothing, that alone makes it suspicious, and it takes a password field or a title that asks for something (log in, claim, a sum of money) to go further. We tried this on 108 fakes whose names hide the brand: 26 had it on the page in one of those places. Of 219 ordinary busy sites, none did.
- **The mailbox.** It counts when somebody had to set it up. Mail that a registrar or a web host switches on by default doesn't. Mail that only gets passed on counts little, because companies do that with their spare names.
- **DKIM.** No key for the domain doesn't mean unsigned. Microsoft 365 signs with the account's onmicrosoft.com name until somebody adds a key ([Microsoft](https://learn.microsoft.com/en-us/powershell/module/exchangepowershell/new-dkimsigningconfig?view=exchange-ps)).
- **Hostnames.** Certificates give away what somebody is building. But some servers get a certificate for any name that a scanner asks them for, so a list of more than 20 hostnames doesn't count.
- **Explanations.** A sales agency that sends mail for the supplier, a namesake, another business or years of history turn a block into a phone call. When the domain sits in somebody else's Microsoft 365 account, the script tries to say whose. The account keeps the name it was opened under, and if that company's own domain has the same account id, it's theirs. Then it reads their front page. If they do sales, marketing or lead generation, the supplier may have hired them. If they're a church or a geology firm, nobody hired them, and the account is probably borrowed, stolen or made up. A misspelled name doesn't get the benefit of the doubt.
- **Proof.** A fake can copy the name, the page, the SPF and DMARC text, and it can send visitors to the real site. It can't get:
  - into the supplier's Microsoft 365 account. Microsoft makes you prove a domain is yours before you can add it, so the same account id on both domains means the same owner. The account's name proves nothing, anyone can type that.
  - an answer for its domain from the supplier's own name servers. When the registry doesn't say which servers a domain points at, the Windows script asks the supplier's servers directly. First it checks that they don't answer for just anybody, and that they aren't rented. A server can carry the supplier's name and still belong to a DNS company, where other customers may get an answer too. Then it's a hint and not proof.
  - onto the supplier's own certificate.
  - a registrar that only works for companies, such as MarkMonitor or CSC.

**Other Names Like the Supplier's** sits higher up, in the detail. "Supplier's Own" means the same Microsoft 365 account, mail host or private name servers. "Can't Tell Whose" is everything else that somebody owns, so run those through here next.

**Suggested Actions**, numbered, in the order to do them, only the ones that apply:

1. Do Nothing
2. Engage: who to bring in, inside and outside, and what for. When the name is for sale, a step called "Acquire" comes next, and there's no takedown
3. Request Takedown: the registrar, the mail host and the web host, with their abuse contacts looked up for you, plus the trademark route. ICANN comes last, for when the registrar ignores you, and it asks for proof that you went there first.
4. Disrupt: Spamhaus, the email providers, public DNS resolvers, browsers and your ISAC. They don't take a domain down. They stop its email from arriving, and people from reaching it, while you wait.
5. Investigate: other names, scans and records worth opening, with a link next to each
6. Monitor: the specific thing that would change the answer
7. Consider Defensive Registrations: lookalikes of the supplier's name that nobody has bought yet

If the domain is genuine it says to do nothing, and not to add it to an allowlist either. A hacked mailbox at a genuine domain passes every check here.

It will still get some wrong. A new business that happens to be one letter away from your supplier's name, with a mailbox and no website yet, looks exactly like a fake. That's why the first step is one you can undo and there's always a phone call.

**What It Took** is the last section (Windows version). It shows how much went into the verdict, counted while it ran:

| Line | What it counts |
|---|---|
| Resources | The different sources it asked, from the 39 under [Resources Checked](#resources-checked-39), how many didn't answer, and how many used one of your API keys |
| API Key Calls | How many calls this run made with each key, so you can see what it does to your quota. Where the free plan has a published limit, it's next to it. Answers kept from earlier the same day cost no call |
| Checks | Every question to them. One source gets many, because the supplier, similar names and shared records get looked up too. Answers kept from earlier the same day are counted apart |
| Raw Data Received | Everything they sent back over the web, unpacked. DNS questions through your own network are in the checks, not in the size |
| Rules Applied | The rules that can move the points, the verdict or the lean, by category. Every category has a section with the same name higher up in the report. A rule that had nothing to work with, such as a page rule when there's no website, isn't counted as applied |
| Also Looked At | Other names like the supplier's, and dated events from the domain's past |
| Evidence | Findings written down |
| By Hand | Links you would have to open to see the same picture yourself |
| Time | Seconds spent on the checks, on the analysis, and in total |

The categories are sorted by how much they moved the verdict. First come the ones that decided something without points, such as an owner's name that held `MALICIOUS` back. Then it goes by points, and then by how many rules found something. The points are the ones in the tables above. When a finding counts against two intents, the higher number is shown, and the cap of four on what others caught isn't applied here. Pivots never have points of their own: a record shared with a caught fake counts under Malicious Associations.

"Found something" isn't good or bad by itself. A link on the supplier's front page counts, and so does a misspelled name. `-Trace` lists which rules found something and which couldn't run.

**Was it taken down before?** DNS History puts everything it finds about the name on one timeline, with a line for the current registration, and Takedown Check says which suspension pages and sinkholes it compared the old addresses with. That list has two sources:

- Table 1 of [Cracking the Wall of Confinement](https://www.ndss-symposium.org/wp-content/uploads/2019/02/ndss2019_02B-1_Alowaisheq_paper.pdf) (Alowaisheq and others, NDSS 2019). The authors went through court orders, takedown reports and published sinkhole lists, and only kept servers with a known operator that do nothing else.
- MISP's [list of known sinkholes](https://github.com/MISP/misp-warninglists/tree/main/lists/sinkholes), about 200 addresses, downloaded once a day. The ones at Cloudflare, Azure and OpenDNS are left out, because innocent names sit on them too.

Free records have gaps, so no trace doesn't mean it never happened. Old WHOIS settles it better, because a suspension shows up there as a hold. The script reads it if you have a VirusTotal key, and there's a link to look it up by hand if you don't. A hold in the first 15 days usually means the owner never verified, and one around the renewal date means nobody paid, so those two don't count as a takedown. That rule is from the same paper.

**Pivots** are other domains that use the same IP, name server, mail server or SPF record, or show the same page title. `skip` means the real supplier uses it too, or everyone at that provider does. `weak` means nobody else seen on it copies your supplier. `lead` means somebody does, so open those first. `STRONG` means somebody does and others already caught them.

Zero engines on VirusTotal is normal for a new domain and tells you nothing.

The script only reads public data. It fetches the suspect's front page once, first 64 KB only, and runs none of its code (set `NO_TOUCH=1` to skip that), and the supplier's to compare. It never sends mail to the domain or submits anything to it.

## The usual checks and this one

They answer different questions, so expect different things from them.

| | SPF, DKIM, DMARC | Lists, DNS filters, browser warnings, antivirus engines | This read |
|---|---|---|---|
| The question | May this server send for this domain? | Has anybody complained about it? | Who is behind this name, and could it be anybody but the supplier? |
| When it works | On every email, in a second | After somebody was attacked and reported it | On the first email, before anybody reported it |
| What it needs | Nothing from you | Nothing from you | The supplier's real domain, from your own records |
| A new lookalike with its own records | Passes | Nothing found | Usually malicious or suspicious |
| A fake that others already caught | Passes | Catches it | Catches it, and says who did |
| Somebody forging the supplier's exact domain | Catches it, if the supplier has DMARC at quarantine or reject | Nothing found | Reads your mail server's result when you give it the email |
| A hacked mailbox at the real supplier | Passes | Nothing found | Can't tell. It says the domain is genuine, and that's all it says |
| The supplier's own odd-looking domain | Passes | Nothing found | Looks for proof that it's theirs, so you don't block a real supplier |
| An honest new business with a similar name | Passes | Nothing found | Can get it wrong, which is why the first step can be undone |
| How it runs | By itself, on all your mail | By itself, on all your mail | One domain at a time, when somebody asks |
| What you get | Pass or fail | Listed or not | Evidence, a verdict, what would change it and what to do next |

So keep the usual checks on. Use this one when a supplier asks for something that costs money: new bank details, a new contact, a first order.

Email security products cover part of this too. Some flag lookalikes of your suppliers and watch how each supplier normally writes to you. This script doesn't see your mail and doesn't learn what's normal. What it does is show its reasons, so procurement, a registrar or an auditor can check them.

A clean result here never replaces the phone call for a bank change.

## What SPF, DKIM and DMARC prove

They stop strangers from using a real domain's exact name. None of them says whose company it is.

| | The question it answers | What it protects | How a fraudster gets around it |
|---|---|---|---|
| SPF | May this server send for this domain? | The return address: a stranger's server can't send as `corvanefab.com` | Buys `corvane-fab.com` and writes an SPF record of its own. SPF never looks at the From line that people read |
| DKIM | Did this domain sign it, and did anybody change it since? | The message: a signature breaks when somebody edits it | Signs with its own domain. Or takes a real signed email, such as an invoice from a payment service, and sends it on unchanged. It still passes |
| DMARC | Does the From line match the domain that passed SPF or DKIM? If not, what should the mail server do? | The exact name, once its owner asks for quarantine or reject | Uses a name that only looks alike, which the standard itself leaves out ([RFC 9989](https://www.rfc-editor.org/rfc/rfc9989)). Or free webmail with the supplier's name on it |

So a supplier that sets DMARC to reject does everybody a favor, and pushes the fraudster to a lookalike, where all three pass. A hacked mailbox at the real supplier passes all three as well.

SPF has one more gap. It approves servers, and everybody on Microsoft 365 or Google sends from the same ones. So when a supplier lists Microsoft's servers in its SPF record, it trusts Microsoft to keep other customers from using its name. From October to December 6, 2026 that failed. Attackers ran mail through a free Microsoft 365 account of their own and told it the email had come from one of the brand's approved IP addresses. Microsoft believed them and sent it on from its own servers, with the brand's return address intact. SPF passed, and DMARC passes when SPF does. It hit 101 brands. Six of them looked up on December 26 (GitHub, Cisco, Accenture, Hilton, American Airlines, UBS) all had DMARC at quarantine or reject, so a stricter policy wouldn't have stopped it ([Guardio](https://guard.io/labs/softseal---microsoft-365-flaw-let-attackers-forge-emails-from-major-brands), [Microsoft ADV260002](https://msrc.microsoft.com/update-guide/vulnerability/ADV260002)). An email like that should give itself away: it passes on SPF alone, because the attacker doesn't have the brand's DKIM key. The script checks for that. A pass was never a reason to change a bank account.

## Resources and Tools

Two lists. The first is for you: the question you have, and where to look it up yourself. The second is what the script checks for you. Everything here has a free way in, though some of it is only free for non-commercial use, so read the terms before you use it at work.

### Recommended Tools (23)

23 questions. The last column says if the script answers it or if you have to look yourself.

| # | Question | Where | Who checks it |
|---|---|---|---|
| 1 | Who is the real supplier? | Your vendor record and your own mail first. Then [Wikidata](https://www.wikidata.org) (official websites) and [Tranco](https://tranco-list.eu) (busy sites) | You, then the script |
| 2 | Who sold it, when, and is it on hold? | [ICANN Lookup](https://lookup.icann.org), [rdap.org](https://rdap.org) | The script |
| 3 | What do its DNS records say? | [MXToolbox](https://mxtoolbox.com/SuperTool.aspx) | The script |
| 4 | Whose network is the IP address on? | [bgp.he.net](https://bgp.he.net) | The script |
| 5 | Whose Microsoft 365 account is it in? | `https://login.microsoftonline.com/<domain>/.well-known/openid-configuration` for the account id, and `https://login.microsoftonline.com/getuserrealm.srf?login=nn@<domain>&json=1` for its name | The script |
| 6 | Which certificates did it get? | [crt.sh](https://crt.sh), [Cert Spotter](https://sslmate.com/certspotter/), [ctlogs.dev](https://ctlogs.dev) | The script |
| 7 | Which IP addresses, name servers and mail servers did it use in the past, and when? | [Mnemonic](https://passivedns.mnemonic.no), [Robtex](https://www.robtex.com). [dns.coffee](https://dns.coffee) for name servers by date | The script. dns.coffee: you |
| 8 | Is one of those old addresses a sinkhole? | [MISP's list](https://github.com/MISP/misp-warninglists/tree/main/lists/sinkholes) | The script |
| 9 | Who owned it before, and was it ever suspended? | [WhoisFreaks](https://whoisfreaks.com), [VirusTotal](https://www.virustotal.com) | You, or the script with a VirusTotal key |
| 10 | Was there a trademark case? | [udrp.tools](https://udrp.tools) | You |
| 11 | Which email lists is it on? | [Spamhaus](https://check.spamhaus.org), [SURBL](https://surbl.org), [URIBL](https://admin.uribl.com). [MultiRBL](https://multirbl.valli.org) asks a hundred more | The script. MultiRBL: you |
| 12 | Do browsers warn about it? | [Google Safe Browsing](https://transparencyreport.google.com/safe-browsing/search), which Chrome, Firefox and Safari use. Edge uses Microsoft SmartScreen, and that has no public lookup | The script |
| 13 | Is it on a network that criminals run? | [Spamhaus DROP](https://www.spamhaus.org/drop/) | The script |
| 14 | Which resolvers block it? | [Quad9](https://quad9.net), [Control D](https://controld.com/tools/dragonfly-url-filtering). [IPVoid](https://www.ipvoid.com/dns-reputation/) asks a dozen more | The script. IPVoid: you |
| 15 | What did the page look like? | [urlscan.io](https://urlscan.io) for past scans, [Wayback Machine](https://web.archive.org) for older ones | The script lists the scans. The pictures: you |
| 16 | What do antivirus engines say? | [VirusTotal](https://www.virustotal.com) for all of them. Straight from the vendor: [Kaspersky](https://opentip.kaspersky.com), [ESET](https://www.eset.com/us/home/link-checker), [Webroot](https://brightcloud.com/tools/url-ip-lookup.php), and [more](https://zeltser.com/lookup-malicious-websites/) | The script with a key for VirusTotal or Kaspersky. The rest: you |
| 17 | Who else uses the same records? | [Webamon](https://webamon.com), [urlscan.io](https://urlscan.io/docs/search), [Robtex](https://www.robtex.com) | The script. Robtex: you |
| 18 | What else can you pivot on? | urlscan.io: `page.ip:"192.0.2.1"`, `page.title:"Sign in"`, `hash:<sha256 of any file on the page>`, `filename:"kit.zip"`, `page.domain:corvane*` ([all fields](https://urlscan.io/docs/search)) | The script does the address, the title and the name. The rest: you |
| 19 | Which other lookalikes exist? | [dnstwist](https://dnstwist.it) | The script tries about a dozen. The full list: you |
| 20 | Is the name one company or many? | [Wikipedia](https://en.wikipedia.org) | The script |
| 21 | Is it a registered trademark? | [WIPO](https://branddb.wipo.int), [TMview](https://www.tmdn.org/tmview/), [USPTO](https://tmsearch.uspto.gov) | You |
| 22 | Where do I report the domain? | [NetBeacon](https://app.netbeacon.org) for registrars and hosts, [Google Safe Browsing](https://safebrowsing.google.com/safebrowsing/report_phish/) for browsers, [ICANN](https://www.icann.org/compliance/complaint) when a registrar ignores you | You. The script never reports anything |
| 23 | Where do I report the email? | [Spamhaus](https://submit.spamhaus.org) takes the domain or the whole email. [SpamCop](https://www.spamcop.net) takes its full source. Both need a free account. Attach it (don't forward it inline) to phish@office365.microsoft.com and reportphishing@apwg.org | You |

### Resources Checked (39)

What the script asks by itself, by type. A star means only the Windows version asks it: it can check 39, and the bash version 35. One run usually checks fewer, because some only get asked when another one doesn't answer, or when you add a key. The Windows version prints the count at the top of each report. "n/a" means the script takes no key for it.

**WHOIS / RDAP (3)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 1 | The registry of that ending, from [IANA's list](https://data.iana.org/rdap/dns.json) | When it was bought, when it runs out, its status and registrar | n/a |
| 2 | The registrar's own RDAP | Who registered it, if that isn't hidden | n/a |
| 3 | [rdap.org](https://rdap.org) | The abuse contact of a mail or web host, and the registry when IANA's list doesn't load | n/a |

**DNS (3)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 4 | [Cloudflare DNS](https://developers.cloudflare.com/1.1.1.1/) | Name servers, addresses, MX, SPF, DKIM, DMARC | n/a |
| 5 | [Google DNS](https://dns.google) | The same, when Cloudflare doesn't answer | n/a |
| 6 | [Team Cymru](https://www.team-cymru.com/ip-asn-mapping) | Whose network an address is on | n/a |

**DNS history (3)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 7 | [Mnemonic](https://passivedns.mnemonic.no) | Past IP addresses, name servers and mail servers, with first and last dates | n/a |
| 8 | [Robtex](https://www.robtex.com) | The same, with the first date only | n/a |
| 9 | [MISP's sinkhole list](https://github.com/MISP/misp-warninglists/tree/main/lists/sinkholes) | If one of the old addresses belongs to a takedown | n/a |

**Certificates (3)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 10 | [crt.sh](https://crt.sh) | Every certificate it ever got, and the hostnames on them | n/a |
| 11 | [Cert Spotter](https://sslmate.com/certspotter/) | The ones that are still valid, for the suspect and the supplier | n/a |
| 12 | [ctlogs.dev](https://ctlogs.dev) * | The same as crt.sh, for when that one is down | n/a |

**Mail account (1)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 13 | [Microsoft 365](https://login.microsoftonline.com) | Which account each domain sits in, and what it calls itself | n/a |

**Email lists (10)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 14 | [Spamhaus](https://check.spamhaus.org), names | If the domain is listed, and why | A steady answer, because Spamhaus often turns home connections and public DNS away |
| 15 | [SURBL](https://surbl.org) | The same | n/a |
| 16 | [URIBL](https://uribl.com) | The same | n/a |
| 17 | [NordSpam](https://nordspam.com/usage/) * | If the domain is listed | n/a |
| 18 | [Spamhaus](https://check.spamhaus.org), addresses | If its own mail or web server is listed | The same as 14 |
| 19 | [SpamCop](https://www.spamcop.net) | The same | n/a |
| 20 | [PSBL](https://psbl.org) | The same | n/a |
| 21 | [Mailspike](https://mailspike.org) | The same | n/a |
| 22 | [UCEPROTECT](https://www.uceprotect.net) | The same | n/a |
| 23 | [Spamhaus DROP](https://www.spamhaus.org/drop/) | If it's on a network that criminals run | n/a |

**DNS filters (6)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 24 | [Quad9](https://quad9.net) | If it blocks the domain, and on whose list it is | n/a |
| 25 | [Cloudflare 1.1.1.2](https://developers.cloudflare.com/1.1.1.1/setup/) | If it blocks the domain | n/a |
| 26 | [Control D](https://controld.com/tools/dragonfly-url-filtering) | The same | n/a |
| 27 | [CleanBrowsing](https://cleanbrowsing.org) | The same | n/a |
| 28 | [OpenDNS](https://www.opendns.com) | The same | n/a |
| 29 | [AdGuard](https://adguard-dns.io) * | The same | n/a |

**Verdicts (3)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 30 | [Google Safe Browsing](https://transparencyreport.google.com/safe-browsing/search) | If browsers warn about it | n/a |
| 31 | [VirusTotal](https://www.virustotal.com) | Which engines flag it, malicious files that talk to it, old WHOIS | Without one it's skipped, and an earlier suspension stays hidden |
| 32 | [Kaspersky](https://opentip.kaspersky.com) * | Its own answer, which can be newer than the one on VirusTotal | Without one it's skipped, and you get a link |

**Web scans (2)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 33 | [urlscan.io](https://urlscan.io) | Past scans, files it handed out, other names on the same address or with the same page title | Scans from more than 30 days back, and urlscan.io's own verdict with a paid plan (Windows version) |
| 34 | [Webamon](https://webamon.com) | Who else uses the same address, name server, mail server or SPF record | 1,000 searches a day and not 20 |

**The name (5)**

| # | Resource | What the script asks | How a key would help |
|---|---|---|---|
| 35 | [Wikipedia](https://en.wikipedia.org) | If the name means one company or many | n/a |
| 36 | [DuckDuckGo](https://duckduckgo.com) | The same, when Wikipedia is busy | n/a |
| 37 | [Wikidata](https://www.wikidata.org) | Whose official website the supplier's domain is | n/a |
| 38 | [Tranco](https://tranco-list.eu) | If people visit the suspect's site, and how busy a candidate is when you don't name the supplier | n/a |
| 39 | [dnstwist](https://github.com/elceef/dnstwist) | If the suspect is on its list of lookalikes | n/a. It's an install, not a key |

It also opens the front page of the suspect once, and the supplier's to compare them and to see if it links to the suspect. Those are what it reads, so they aren't in the count.

## Sources

- FBI IC3 2025 Internet Crime Report
- AFP 2026 Payments Fraud and Control Survey
- Nacha fraud monitoring rule, Phase 2, in effect since June 19, 2026: https://www.nacha.org/rules/risk-management-topics-fraud-monitoring-phase-2
- Nacha Rules 3.1.2 and UCC 4A-207 on posting by account number: https://law.cornell.edu/ucc/4A/4A-207
- dnstwist: https://github.com/elceef/dnstwist
- Richards J. Heuer, Psychology of Intelligence Analysis, chapter 8 (CIA, 1999)
- Guardio Labs on SoftSeal, December 14, 2026: https://guard.io/labs/softseal---microsoft-365-flaw-let-attackers-forge-emails-from-major-brands

## License

Checklists are CC BY 4.0, the script is MIT. None of this is legal advice.

Questions or corrections: find me on LinkedIn, https://www.linkedin.com/in/andrepiazza
