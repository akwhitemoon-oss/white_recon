.# white_recon
Automated reconnaissance script for bug bounty hunting — chains subdomain enumeration, live host probing, historical URL discovery, vulnerability pattern sorting, port scanning, and nuclei scanning into one workflow.
,,



# white_recon

Automated reconnaissance script for bug bounty hunting. Chains subdomain enumeration, live host probing, historical URL discovery, vulnerability pattern sorting, port scanning, and nuclei scanning into one workflow.

## What it does

1. Enumerates subdomains (subfinder, assetfinder, amass)
2. Probes which hosts are alive and detects tech stack (httpx)
3. Pulls historical URLs from Wayback Machine and other sources (waybackurls, gau)
4. Cleans and deduplicates URLs (uro)
5. Splits URLs into "has parameters" and "sensitive paths" (admin, api, config, .env, .git, etc.)
6. Sorts parameter URLs by vulnerability type: SQLi, XSS, SSRF, redirect, IDOR, LFI, RCE (gf patterns)
7. Scans open ports (naabu)
8. Finds JS files for endpoint and secret discovery (subjs)
9. Runs nuclei templates for known CVEs, exposed panels, and misconfigurations
10. Takes screenshots of all live hosts (gowitness)

If a tool is missing, that step is skipped automatically. The script will not crash.

## Installation

### On Kali Linux / Debian-based Linux

Install Go and base tools:

```bash
sudo apt update
sudo apt install golang-go amass -y
```

Add Go's bin folder to your PATH:

```bash
echo 'export PATH=$PATH:$(go env GOPATH)/bin' >> ~/.bashrc
source ~/.bashrc
```

Install each recon tool:

```bash
go install -v github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest
go install github.com/tomnomnom/assetfinder@latest
go install -v github.com/projectdiscovery/httpx/cmd/httpx@latest
go install github.com/tomnomnom/waybackurls@latest
go install github.com/lc/gau/v2/cmd/gau@latest
go install github.com/tomnomnom/gf@latest
go install -v github.com/projectdiscovery/naabu/v2/cmd/naabu@latest
go install github.com/lc/subjs@latest
go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest
go install github.com/sensepost/gowitness@latest
```

Install uro (URL cleaner):

```bash
pip3 install uro --break-system-packages
```

Download gf vulnerability patterns:

```bash
git clone https://github.com/1ndianl33t/Gf-Patterns ~/.gf
```

### On Termux (Android)

Termux cannot run every tool above exactly the same way (some Go tools need extra setup, and naabu/nuclei can be heavy on a phone). At minimum, install Go and git:

```bash
pkg update
pkg install golang git python -y
```

Then follow the same `go install` steps above. Expect some tools (especially amass and naabu) to be slower or partially limited on a phone.

## Usage

Clone the repository:

```bash
git clone https://github.com/akwhitemoon-oss/white_recon.git
cd white_recon
chmod +x recon.sh
```

Run it against an authorized target domain:

```bash
./recon.sh example.com
```

Replace `example.com` with the actual domain you are authorized to test (for example, your bug bounty program's in-scope domain).

## Output

Results are saved in a folder named `recon_<domain>/` in the same directory you ran the script from.

| File | Contents |
|---|---|
| `alive.txt` | Live hosts, status codes, detected tech stack |
| `urls_with_params.txt` | URLs with parameters, worth testing for injection bugs |
| `urls_sensitive.txt` | Admin, API, config, and other sensitive-looking paths |
| `gf_results/` | Parameter URLs sorted by vulnerability type |
| `jsfiles.txt` | Discovered JS files to grep for endpoints and secrets |
| `nuclei_results.txt` | Automated findings to verify manually |
| `ports.txt` | Open ports per host |

If every file comes back empty or shows 0 results, it usually means the required tools above are not installed yet. Check with:

```bash
for t in subfinder assetfinder amass httpx waybackurls gau uro gf naabu subjs nuclei gowitness; do
  command -v $t >/dev/null 2>&1 && echo "OK: $t" || echo "MISSING: $t"
done
```

## Disclaimer

Only run this against domains you are explicitly authorized to test, such as those listed in a bug bounty program's scope. Unauthorized scanning of systems you don't have permission to test may be illegal.
