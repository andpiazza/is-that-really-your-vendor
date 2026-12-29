#!/usr/bin/env bash
# lookalike-read.sh - quick read on a domain you think is posing as one of your suppliers
#
#   ./lookalike-read.sh suspect.com [real-supplier.com] [dkim-selector]
#
# needs curl and jq. uses dig if you have it, otherwise asks cloudflare's
# dns-over-https (or force that with DOH=1). nice to have: dnstwist and a free
# VirusTotal key in VT_API_KEY. anything missing just gets skipped.
#
# everything here comes from public sources except the website check, which
# fetches the front page once (first 64 KB). set NO_TOUCH=1 to skip that.
# it never sends mail to the domain or fills in anything on it.
# each section prints a ref: link so you can check the same thing by hand.

set -u
S="${1:?usage: $0 suspect.com [real-supplier.com] [dkim-selector]}"
R="${2:-}"
SEL="${3:-}"
EVIDENCE=()  # collected along the way, printed at the end
AGAINST=()   # things that point to a legit or defensive domain

hr() { printf '\n--- %s\n' "$1"; }
ref() { printf 'ref: %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
ev() { EVIDENCE+=("$1"); }
against() { AGAINST+=("$1"); }
days_since() { echo $(( ($(date +%s) - $(date -d "$1" +%s)) / 86400 )); }
oneline() { tr '\n' ' ' | sed 's/ *$//'; }
# dns lookup: dig +short, or the same answers over https when dig isn't there
dq() {
  if [ "${DOH:-0}" = 1 ] || ! have dig; then
    local code; case "$1" in A) code=1;; NS) code=2;; MX) code=15;; TXT) code=16;; esac
    curl -s -m 10 -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=$2&type=$1" \
      | jq -r --argjson c "$code" '.Answer[]? | select(.type == $c) | .data' 2>/dev/null
  else
    dig +short "$1" "$2"
  fi
}
# "." (a null mx) and localhost mean the domain refuses email, so they don't count as mail
mxhosts() { dq MX "$1" | awk '$2 != "." && $2 !~ /^localhost\.?$/ {print $2}' | sort | oneline; }
nomail() { dq MX "$1" | awk '{print $2}' | grep -qxE '\.|localhost\.?'; }
spf() { dq TXT "$1" | tr -d '"' | grep -i 'v=spf1' | head -1; }
dmarc() { dq TXT "_dmarc.$1" | tr -d '"' | grep -i 'v=dmarc1' | head -1; }
nsdomain() { tr ' ' '\n' | sed 's/\.$//' | awk -F. 'NF>=2{print $(NF-1)"."$NF}' | sort -u | oneline; }
mailprov() {
  case "$1" in
    *protection.outlook.com*|*mx.microsoft*) echo "microsoft 365" ;;
    *google.com*|*googlemail.com*) echo "google workspace" ;;
    *pphosted.com*) echo "proofpoint" ;;
    *mimecast*) echo "mimecast" ;;
    *zoho*) echo "zoho" ;;
    *secureserver.net*) echo "godaddy" ;;
    *privateemail.com*) echo "namecheap private email" ;;
    *titan.email*) echo "titan" ;;
    *mx.cloudflare.net*) echo "cloudflare email routing" ;;
    *improvmx*|*forwardemail*|*registrar-servers.com*) echo "forwarding service" ;;
    *protonmail*|*proton.me*) echo "proton" ;;
    *park-mx*|*parking*) echo "parking service" ;;
    "") echo "" ;;
    *) echo "other / self-hosted" ;;
  esac
}
registrar() { jq -r '.entities[]? | select(.roles[]? == "registrar") | .vcardArray[1][]? | select(.[0] == "fn") | .[3]' 2>/dev/null | head -1; }
# registrant from the registrar's own rdap (the registry only links to it).
# names are usually redacted now, but the privacy service and state/country often survive
registrant() {
  local rel j
  rel=$(jq -r '.links[]? | select(.rel == "related") | .href' 2>/dev/null | head -1)
  [ -z "$rel" ] && { echo "?"; return; }
  j=$(curl -sL -m 20 "$rel" | jq -c '.entities[]? | select(.roles[]? == "registrant")' 2>/dev/null | head -1)
  [ -z "$j" ] && { echo "?"; return; }
  echo "$j" | jq -r '
    [.vcardArray[1][]? | select(.[0] == "org" or .[0] == "fn") | .[3] | select(type == "string" and . != "" and (test("REDACTED"; "i") | not))] | first // "redacted"' 2>/dev/null
  echo "$j" | jq -r '[.remarks[]?.title | select(test("privacy|proxy"; "i") and (test("^REDACTED"; "i") | not))] | first // empty' 2>/dev/null
  echo "$j" | jq -r '.vcardArray[1][]? | select(.[0] == "adr") | ([.[3][4], .[1].cc] | map(select(. != null and . != "" and (test("REDACTED"; "i") | not))) | join(" "))' 2>/dev/null
}
regsum() { grep -v '^$' | paste -sd ',' - | sed 's/,/, /g'; }
# webamon public search: how many scans saw this value. free tier is 20 queries a day,
# so answers are cached for a day in ~/.cache/lookalike-read
wurl() { printf 'https://search.webamon.com/search?index=scans&size=10&lucene_query=%s' "$(jq -rn --arg q "$1" '$q|@uri')"; }
wcount() {
  local dir="$HOME/.cache/lookalike-read" key f
  mkdir -p "$dir"; key=$(printf '%s' "$1" | md5sum | cut -c1-16); f="$dir/$key"
  if [ -f "$f" ] && [ -n "$(find "$f" -mmin -1440 2>/dev/null)" ]; then cat "$f"; return; fi
  curl -s -m 30 -G 'https://search.webamon.com/search' --data-urlencode "lucene_query=$1" \
    --data-urlencode index=scans --data-urlencode size=1 --data-urlencode fields=domain.name \
    | grep -o '"total_hits": *[0-9]*' | grep -o '[0-9]*$' > "$f.tmp"
  if [ -s "$f.tmp" ]; then mv "$f.tmp" "$f"; cat "$f"; else rm -f "$f.tmp"; echo "?"; fi
}

for t in curl jq; do
  have "$t" || { echo "missing $t - see the README for install notes"; exit 1; }
done

# --- real infrastructure first, so every record below can be compared to it
if [ -n "$R" ]; then
  R_NS=$(dq NS "$R" | oneline); R_MX=$(mxhosts "$R"); R_SPF=$(spf "$R"); R_DMARC=$(dmarc "$R")
  R_RDAP=$(curl -sL -m 20 "https://rdap.org/domain/$R")
  R_RAR=$(echo "$R_RDAP" | registrar)
  R_REGT=$(echo "$R_RDAP" | registrant | regsum)
  hr "dnstwist"
  if have dnstwist; then
    if dnstwist --format list "$R" 2>/dev/null | grep -qx "$S"; then
      echo "yes, $S is one of the possible typosquats of $R"
      ev "dnstwist lists it as a possible typosquat of $R"
    else
      echo "no, $S isn't among dnstwist's typosquats of $R. add it to the watch list by hand"
    fi
  else
    echo "skipped - pip install dnstwist"
  fi
  ref "https://dnstwist.it/ (web version, enter $R)"
fi

hr "registration (rdap)"
# rdap.org redirects to the right registry, hence -L
RDAP=$(curl -sL -m 20 "https://rdap.org/domain/$S")
REG=$(echo "$RDAP" | jq -r '.events[]? | select(.eventAction == "registration") | .eventDate' 2>/dev/null | head -1)
CHG=$(echo "$RDAP" | jq -r '.events[]? | select(.eventAction == "last changed") | .eventDate' 2>/dev/null | head -1)
STATUS=$(echo "$RDAP" | jq -r '.status[]?' 2>/dev/null | oneline)
RAR=$(echo "$RDAP" | registrar)
echo "registered:   ${REG:-?}"
echo "last changed: ${CHG:-?}"
REGT=$(echo "$RDAP" | registrant | regsum)
echo "registrar:    ${RAR:-?}"
echo "registrant:   ${REGT:-?}$([ "${REGT:-?}" = "?" ] && echo "  (registrar's rdap didn't answer)")"
echo "status:       ${STATUS:-?}"
AGE=""
if [ -n "$REG" ]; then
  AGE=$(days_since "$REG"); echo "age:          $AGE days"
  if [ "$AGE" -le 30 ]; then ev "registered $AGE days ago"
  elif [ "$AGE" -le 90 ]; then ev "registered $AGE days ago (under 90)"; fi
  [ "$AGE" -gt 1825 ] && against "registered over 5 years ago"
fi
# an old domain that changed recently may have been dropped and picked up again
if [ -n "$CHG" ] && [ -n "$AGE" ] && [ "$AGE" -gt 90 ] && [ "$(days_since "$CHG")" -le 30 ]; then
  ev "old domain, but record changed $(days_since "$CHG") days ago"
fi
echo "$STATUS" | grep -qi hold && ev "registry hold (already suspended)"
case "$RAR" in
  *MarkMonitor*|*CSC*|*"Corporation Service"*|*"COM LAUDE"*|*"Com Laude"*|*Safenames*|*Brandsight*|*"Authentic Web"*|*Lexsynergy*)
    against "brand protection registrar ($RAR)" ;;
esac
if [ -n "$R" ] && [ -n "$RAR" ]; then
  if [ "$RAR" = "$R_RAR" ]; then against "same registrar as $R ($RAR)"
  else ev "registrar ($RAR) and different from $R (${R_RAR:-?})"; fi
fi
if [ -n "$R" ] && [ -n "$REGT" ] && [ "$REGT" != "?" ] && [ -n "${R_REGT:-}" ] && [ "$R_REGT" != "?" ]; then
  if [ "$REGT" = "${R_REGT:-}" ] && ! echo "$REGT" | grep -q '^redacted'; then against "same registrant as $R ($REGT)"
  elif [ "$REGT" != "${R_REGT:-}" ]; then ev "registrant ($REGT) and different from $R (${R_REGT:-?})"; fi
fi
ref "https://rdap.org/domain/$S" " | https://lookup.icann.org/en/lookup?name=$S"

hr "dns and hosting"
NS=$(dq NS "$S" | oneline)
IP=$(dq A "$S" | grep -E '^[0-9.]+$' | head -1)
MX=$(mxhosts "$S")
SPF=$(spf "$S")
DMARC=$(dmarc "$S")
PROV=$(mailprov "$MX")
nomail "$S" && { PROV="refuses email"; against "refuses email (null mx): often a held or parked name"; }
echo "ns:    ${NS:-none}"
echo "a:     ${IP:-none}"
ASN=""
if [ -n "$IP" ]; then
  # team cymru answers ip-to-asn over plain dns, no key needed
  REV=$(echo "$IP" | awk -F. '{print $4"."$3"."$2"."$1}')
  ASN=$(dq TXT "$REV.origin.asn.cymru.com" | tr -d '"' | head -1 | awk -F'|' '{gsub(/ /,"",$1); print $1}')
  [ -n "$ASN" ] && echo "host:  AS$ASN $(dq TXT "AS$ASN.asn.cymru.com" | tr -d '"' | awk -F'|' '{print $NF}')"
fi
echo "mx:    ${MX:-none}${PROV:+  ($PROV)}"
echo "spf:   ${SPF:-none}"
echo "dmarc: ${DMARC:-none}"
RUA=$(echo "$DMARC" | grep -o 'rua=[^;]*' | sed 's/rua=//; s/mailto://g')
[ -n "$RUA" ] && echo "dmarc reports go to: $RUA"
ref "https://mxtoolbox.com/SuperTool.aspx?action=mx%3a$S" " | https://mxtoolbox.com/SuperTool.aspx?action=dmarc%3a$S" "${ASN:+| https://bgp.he.net/AS$ASN}"

# each record next to the real one
vs() {  # label, suspect value, real value, real label
  [ -z "$R" ] && return
  if [ -z "$3" ]; then echo ""; elif [ "$2" = "$3" ]; then echo " and the SAME as $R"
  else echo " and different from $R ($3)"; fi
}
if [ -n "$NS" ]; then
  SNSD=$(echo "$NS" | nsdomain); RNSD=$(echo "${R_NS:-}" | nsdomain)
  if [ -n "$R" ] && [ "$SNSD" = "$RNSD" ]; then against "same name servers as $R ($SNSD): maybe their own defensive registration"
  else ev "name servers ($SNSD)$(vs ns "$SNSD" "$RNSD")"; fi
fi
case "$NS" in *dns-parking*|*parkingcrew*|*sedoparking*|*bodis*|*above.com*|*parklogic*)
  [ -n "$MX" ] && ev "parking name servers, yet set up to receive email" ;; esac
if [ -n "$MX" ]; then
  CMP=""
  if [ -n "$R" ] && [ -n "${R_MX:-}" ]; then
    if [ "$MX" = "$R_MX" ]; then CMP=" and the SAME as $R"
    else CMP=" and different from $R ($(mailprov "$R_MX"), $R_MX)"; fi
  fi
  ev "mx set ($PROV, $MX)$CMP"
fi
# spf with nothing but -all says nobody may send as this domain, so it isn't mail setup either
case "$(echo "$SPF" | tr -s ' ' | tr 'A-Z' 'a-z')" in
  "") ;;
  "v=spf1 -all") against "spf says nobody may send as this domain (v=spf1 -all)" ;;
  *) ev "spf set ($SPF)$(vs spf "$SPF" "${R_SPF:-}")" ;;
esac
if [ -n "$MX" ] && [ -z "$DMARC" ]; then
  if [ -n "${R_DMARC:-}" ]; then ev "receives email but publishes no dmarc, while $R does ($(echo "$R_DMARC" | grep -o 'p=[a-z]*'))"
  else ev "receives email but publishes no dmarc"; fi
fi
echo "$DMARC" | grep -q 'p=reject' && against "dmarc at p=reject"
if [ -n "$RUA" ]; then
  RUADOM=$(echo "$RUA" | tr ',' '\n' | sed 's/.*@//; s/!.*//' | head -1)
  case "$RUADOM" in
    *dmarcian*|*valimail*|*vali.email*|*proofpoint*|*mimecast*|*agari*|*ondmarc*|*easydmarc*|*postmarkapp*|*uriports*|*dmarc.report*|*mailhardener*|*redsift*|*powerdmarc*|"$S") ;;
    # attackers often point reports at their own inbox, and the same one turns up on other lookalikes
    *) ev "dmarc reports go to another domain ($RUADOM): pivot on it" ;;
  esac
fi

hr "dkim"
# no way to list selectors from dns. if you have one of their emails, take s= from
# the DKIM-Signature header and pass it as the 3rd arg. otherwise try the usual ones.
# selector1/selector2 = microsoft 365, google = workspace, k1 = mailchimp
KEYS=""
for s in ${SEL:-default selector1 selector2 google k1 k2 s1 s2 mail dkim smtp mx zoho protonmail mandrill}; do
  rec=$(dq TXT "$s._domainkey.$S" | tr -d '"' | tr -d ' \n')
  [ -z "$rec" ] && continue
  key=$(echo "$rec" | grep -o 'p=[^;]*' | sed 's/p=//')
  if [ -z "$key" ]; then
    echo "$s: key revoked (empty p=)"
  else
    # rough size from the encoded public key: ~162 bytes = 1024 bit, ~294 = 2048
    bytes=$(echo "$key" | base64 -d 2>/dev/null | wc -c)
    if [ "$bytes" -lt 200 ]; then bits=1024; elif [ "$bytes" -lt 400 ]; then bits=2048; else bits="4096?"; fi
    echo "$s: key found, about $bits bit"; KEYS="$KEYS $s"
  fi
done
if [ -n "$KEYS" ]; then ev "dkim key published, set up to sign mail (selectors:$KEYS)"
else echo "no key under the selectors tried (doesn't mean there's no dkim)"; fi
ref "https://mxtoolbox.com/SuperTool.aspx?action=dkim%3a$S%3aselector1 (change the selector)"

hr "certificates"
# ask both, every time. crt.sh has the history but can run months behind, and
# cert spotter only lists certs that haven't expired. each one misses some
FIRSTCERT=""; N=""; CRT=""; CS=""; ASKED=""
for i in 1 2 3; do
  CRT=$(curl -s -m 45 "https://crt.sh/?q=$S&output=json")
  echo "$CRT" | jq -e 'type == "array"' >/dev/null 2>&1 && break
  CRT=""; sleep 3
done
CS=$(curl -s -m 20 "https://api.certspotter.com/v1/issuances?domain=$S&include_subdomains=true&expand=dns_names")
echo "$CS" | jq -e 'type == "array"' >/dev/null 2>&1 || CS=""
for src in crt.sh "cert spotter"; do
  if [ "$src" = crt.sh ]; then J="$CRT"; what="certs"; else J="$CS"; what="unexpired"; fi
  if [ -z "$J" ]; then echo "$src: didn't answer"; continue; fi
  ASKED="${ASKED:+$ASKED or }$src"
  n=$(echo "$J" | jq 'length'); f=$(echo "$J" | jq -r 'map(.not_before) | sort | first // empty'); l=$(echo "$J" | jq -r 'map(.not_before) | sort | last // empty')
  echo "$src: $n $what, first ${f:-none}, newest ${l:-none}"
  [ "$n" -gt "${N:-0}" ] && N=$n
  [ -z "$N" ] && N=$n
  if [ -n "$f" ] && { [ -z "$FIRSTCERT" ] || [[ "$f" < "$FIRSTCERT" ]]; }; then FIRSTCERT=$f; fi
done
[ -z "$ASKED" ] && echo "neither one answered. try the links below later"
[ "${N:-}" = 0 ] && ev "no certificates found in $ASKED"
[ -n "$FIRSTCERT" ] && [ "$(days_since "$FIRSTCERT")" -le 30 ] && ev "first cert $(days_since "$FIRSTCERT") days ago"
# certs older than the current registration = someone owned it before. dropped and re-registered
if [ -n "$FIRSTCERT" ] && [ -n "$REG" ] && [ $(( $(days_since "$FIRSTCERT") - $(days_since "$REG") )) -gt 30 ]; then
  ev "certs go back to ${FIRSTCERT:0:10}, before this registration: re-registered domain"
fi
[ "${N:-0}" -gt 50 ] 2>/dev/null && against "long certificate history ($N certs)"
ref "https://crt.sh/?q=$S" " | https://sslmate.com/certspotter/ (search $S)"

hr "website"
if [ "${NO_TOUCH:-0}" = 1 ]; then
  echo "skipped (NO_TOUCH=1)"
elif [ -z "$IP" ]; then
  echo "no address record, so nothing to serve a site from"; ev "no content on website (no address record)"
else
  CONTENT=0
  for p in https http; do
    # follow redirects (up to 5) and judge the page you end up on
    out=$(curl -sL --max-redirs 5 -m 15 -r 0-65535 -o /tmp/lr.$$ -w '%{http_code} %{num_redirects} %{url_effective}' "$p://$S" 2>/dev/null)
    code=$(echo "$out" | awk '{print $1}'); [ "$code" = 206 ] && code=200  # 206 = partial, because we only read 64 KB
    hops=$(echo "$out" | awk '{print $2}'); final=$(echo "$out" | awk '{print $3}')
    body=$(cat /tmp/lr.$$ 2>/dev/null); rm -f /tmp/lr.$$
    case "$code" in
      000) what="no answer (nothing listening, or no valid certificate for https)" ;;
      2*)  if echo "$body" | grep -qiE 'parked|domain (is )?for sale|buy this domain|hostinger|this domain (name )?(has been registered|is registered)|coming soon|sedo|godaddy\.com/domains'; then
             what="page served, but it's a parking or placeholder page"
           elif [ "${#body}" -lt 600 ]; then what="page served, but almost empty (${#body} bytes)"
           else what="page served with real content"; CONTENT=1; fi ;;
      401|403) what="refuses visitors ($code)" ;;
      404) what="server answers, but no page (404)" ;;
      5*)  what="server error ($code)" ;;
      *)   what="status $code" ;;
    esac
    if [ "${hops:-0}" -gt 0 ] 2>/dev/null; then
      what="redirects to $final, which ends in: $what"
      [ -n "$R" ] && case "$final" in *"$R"*) against "website redirects to $R"; CONTENT=1 ;; esac
    fi
    echo "$p: $code - $what"
  done
  [ "$CONTENT" = 0 ] && ev "no content on website"
fi
ref "https://urlscan.io/search/#page.domain:$S (open a past scan instead of visiting)"

hr "urlscan.io (public scans)"
US=$(curl -s -m 20 "https://urlscan.io/api/v1/search/?q=page.domain:$S")
SCANS=$(echo "$US" | jq '.total // 0' 2>/dev/null)
# without a paid plan urlscan only looks back so far (30 days as of december 2026),
# and it says how far in the answer
LIM=$(echo "$US" | jq -r '.search_date_limit_days // empty' 2>/dev/null)
echo "scans: ${SCANS:-?}${LIM:+ in the last $LIM days}"
echo "$US" | jq -r '.results[:5][]? | "  \(.task.time)  \(.page.url)"' 2>/dev/null
[ "${SCANS:-}" = 0 ] && ev "no scans on urlscan.io${LIM:+ in the last $LIM days}"
ref "https://urlscan.io/search/#page.domain:$S"

hr "virustotal"
if [ -n "${VT_API_KEY:-}" ]; then
  # free key is 4 lookups a minute, plenty for this
  curl -s -m 20 -H "x-apikey: $VT_API_KEY" "https://www.virustotal.com/api/v3/domains/$S" | jq -r '
    .data.attributes as $a |
    "engines:    \($a.last_analysis_stats.malicious // 0) malicious, \($a.last_analysis_stats.suspicious // 0) suspicious, \($a.last_analysis_stats.undetected // 0) undetected",
    "first seen: \(($a.creation_date // empty) | todate)",
    "last cert:  \(($a.last_https_certificate_date // empty) | todate) \($a.last_https_certificate.issuer.O // "")"' 2>/dev/null \
    || echo "no answer (bad key or rate limit?)"
  # zero detections on a new domain is normal. it's not a pass
else
  echo "skipped - export VT_API_KEY=<your free key> to turn it on"
fi
ref "https://www.virustotal.com/gui/domain/$S"

hr "pivots (webamon)"
# things other lookalikes from the same crew tend to share, with how many webamon
# scans saw the same value. huge = shared or parking infrastructure, weak pivot.
# small but not zero = worth opening: those scans may be sibling lookalikes
pv() {  # label, value, lucene query
  [ -z "$2" ] && { printf '%-6s none\n' "$1"; return; }
  if [ "${NO_WEBAMON:-0}" = 1 ]; then printf '%-6s %s\n' "$1" "$2"; return; fi
  local c; c=$(wcount "$3")
  printf '%-6s %s  [%s scans]\n' "$1" "$2" "$c"
  printf '       %s\n' "$(wurl "$3")"
  case "$c" in
    "?"|0) ;;
    *) if [ "$c" -le 50 ]; then ev "$1 ($2) seen in only $c other webamon scans: check them for sibling lookalikes"; fi ;;
  esac
  if [ "$1" = mx ] && [ "$c" = 0 ]; then ev "mail server ($2) not seen anywhere else in webamon: a dedicated setup for this domain"; fi
}
pv "ip" "$IP" "domain.ip:\"$IP\""
for n in $NS; do pv "ns" "$n" "domain.dns.ns:\"$n\""; done
while read -r m; do [ -n "$m" ] && pv "mx" "$m" "domain.dns.mx:\"$m\""; done < <(dq MX "$S")
pv "spf" "$SPF" "domain.dns.txt:\"\\\"$SPF\\\"\""
echo "dmarc rua: ${RUA:-none}  (webamon doesn't index _dmarc records, so no count)"

if [ -n "$R" ]; then
  hr "real infrastructure: $R"
  echo "registrar:  ${R_RAR:-?}"
  echo "registrant: ${R_REGT:-?}$([ "${R_REGT:-?}" = "?" ] && echo "  (registrar's rdap didn't answer)")"
  echo "ns:        ${R_NS:-none}"
  echo "mx:        ${R_MX:-none}"
  echo "spf:       ${R_SPF:-none}"
  echo "dmarc:     ${R_DMARC:-none}"
  ref "https://rdap.org/domain/$R" " | https://mxtoolbox.com/SuperTool.aspx?action=mx%3a$R"
fi

hr "evidence"
if [ "${#EVIDENCE[@]}" -eq 0 ]; then echo "  nothing stands out"
else printf '  - %s\n' "${EVIDENCE[@]}"; fi
if [ "${#AGAINST[@]}" -gt 0 ]; then
  echo "points the other way:"
  printf '  + %s\n' "${AGAINST[@]}"
fi
echo
echo "staged for mail usually looks like: new or re-registered, mx and spf set, no dmarc,"
echo "no content on the website, no or one fresh cert, no recent scans. clean reputation proves nothing."
