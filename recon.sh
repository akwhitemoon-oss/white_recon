#!/bin/bash
# Recon automation script for bug bounty
# Usage: ./recon.sh target.com
# Requires: subfinder, assetfinder, amass, httpx, waybackurls, gau, naabu, subjs, nuclei, ffuf, gowitness
# Install missing tools with: go install / apt / pip as needed per tool's own docs.

set -e

if [ -z "$1" ]; then
    echo "Usage: $0 <domain>  (e.g. $0 example.com)"
    exit 1
fi

DOMAIN=$1
OUTDIR="recon_$DOMAIN"
mkdir -p "$OUTDIR"
cd "$OUTDIR"

echo "[*] Target: $DOMAIN"
echo "[*] Output directory: $OUTDIR"

# 1. Subdomain enumeration
echo "[+] Enumerating subdomains..."
subfinder -d "$DOMAIN" -silent -o subs_subfinder.txt 2>/dev/null || touch subs_subfinder.txt
assetfinder --subs-only "$DOMAIN" > subs_assetfinder.txt 2>/dev/null || touch subs_assetfinder.txt
amass enum -passive -d "$DOMAIN" -o subs_amass.txt 2>/dev/null || touch subs_amass.txt

cat subs_subfinder.txt subs_assetfinder.txt subs_amass.txt 2>/dev/null | sort -u > all_subs.txt
echo "[+] Total unique subdomains: $(wc -l < all_subs.txt)"

# 2. Probe alive hosts
echo "[+] Probing alive hosts with httpx..."
cat all_subs.txt | httpx -silent -status-code -title -tech-detect -o alive.txt 2>/dev/null || touch alive.txt
echo "[+] Alive hosts: $(wc -l < alive.txt)"

# Extract just the bare URLs for use with other tools
awk '{print $1}' alive.txt > alive_urls.txt

# 3. Historical URLs
echo "[+] Pulling historical URLs (wayback + gau)..."
cat all_subs.txt | waybackurls > wayback.txt 2>/dev/null || touch wayback.txt
cat all_subs.txt | gau >> wayback.txt 2>/dev/null || true
sort -u wayback.txt -o wayback.txt
echo "[+] Historical URLs collected: $(wc -l < wayback.txt)"

# Clean + dedupe with uro if available
if command -v uro &> /dev/null; then
    cat wayback.txt | uro > wayback_clean.txt
else
    cp wayback.txt wayback_clean.txt
fi

# Filter out static junk
grep -viE "\.(jpg|jpeg|png|gif|svg|css|woff2?|ico|mp4|map|ttf)(\?|$)" wayback_clean.txt > wayback_filtered.txt

# Split: URLs with params vs sensitive paths
grep "?" wayback_filtered.txt > urls_with_params.txt 2>/dev/null || touch urls_with_params.txt
grep -iE "(/api/|/admin|/internal|/v[0-9]/|/graphql|/upload|/export|/reset|/config|\.env|\.git|\.sql|\.bak)" wayback_filtered.txt > urls_sensitive.txt 2>/dev/null || touch urls_sensitive.txt

echo "[+] URLs with params: $(wc -l < urls_with_params.txt)"
echo "[+] Sensitive-looking paths: $(wc -l < urls_sensitive.txt)"

# 4. gf pattern sorting (if gf is installed)
if command -v gf &> /dev/null; then
    echo "[+] Sorting params by vuln type with gf..."
    mkdir -p gf_results
    for pattern in sqli xss ssrf redirect idor lfi rce; do
        cat urls_with_params.txt | gf "$pattern" > "gf_results/$pattern.txt" 2>/dev/null || touch "gf_results/$pattern.txt"
    done
fi

# 5. Port scan
echo "[+] Running port scan with naabu..."
naabu -list all_subs.txt -silent -o ports.txt 2>/dev/null || touch ports.txt

# 6. JS file discovery
echo "[+] Discovering JS files..."
cat alive_urls.txt | subjs > jsfiles.txt 2>/dev/null || touch jsfiles.txt
echo "[+] JS files found: $(wc -l < jsfiles.txt)"

# 7. Nuclei scan (exposures, panels, misconfig, cves)
if command -v nuclei &> /dev/null; then
    echo "[+] Running nuclei scan..."
    nuclei -l alive_urls.txt -t cves/ -t exposed-panels/ -t misconfiguration/ -t exposures/ -o nuclei_results.txt 2>/dev/null || touch nuclei_results.txt
fi

# 8. Screenshots
if command -v gowitness &> /dev/null; then
    echo "[+] Taking screenshots with gowitness..."
    gowitness scan file -f alive_urls.txt 2>/dev/null || true
fi

echo ""
echo "============================================"
echo "[DONE] Recon complete for $DOMAIN"
echo "Results saved in: $(pwd)"
echo "============================================"
echo "Key files to review:"
echo "  - alive.txt            : live hosts, status codes, tech stack"
echo "  - urls_with_params.txt : URLs worth testing for injection bugs"
echo "  - urls_sensitive.txt   : admin/api/config/sensitive paths"
echo "  - gf_results/          : params sorted by vuln type"
echo "  - jsfiles.txt          : JS files to grep for endpoints/secrets"
echo "  - nuclei_results.txt   : automated findings to verify manually"
echo "  - ports.txt            : open ports per host"
