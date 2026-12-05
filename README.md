# brave-debloat

Strip the extras out of [Brave](https://brave.com) and tighten its privacy settings, using
**Brave's own enterprise policies**. No patched binaries, no hacks: the same settings an IT department would push.
Everything is reversible with one command.

Works on **macOS**, **Linux** and **Windows**. All settings live in one file:
[`policies/brave-policies.json`](policies/brave-policies.json).

## Quick start

### macOS
```bash
git clone https://github.com/voidedlegacy/brave-debloat.git
cd brave-debloat
./debloat-brave.sh apply
```
Without MDM, macOS treats these as *defaults* you could still change in Settings.
To **enforce** them (greyed out, "managed by your organization"):
```bash
./debloat-brave.sh profile
open brave-debloat.mobileconfig
```
then approve it in **System Settings → General → Device Management**.

### Linux
```bash
./debloat-brave.sh apply        # writes /etc/brave/policies/managed/brave-debloat.json (uses sudo)
```
Covers the native `.deb`/`.rpm` packages. Flatpak and Snap builds use sandboxed paths and are not covered.

### Windows (PowerShell as Administrator)
```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\debloat-brave.ps1 -Action apply
```

Then **fully quit and reopen Brave**, and open `brave://policy` to confirm.

## Commands

| Command | What it does |
|---|---|
| `apply` | Apply every policy in the JSON file |
| `revert` | Remove every policy the JSON file lists |
| `profile` | macOS only: build an enforced `.mobileconfig` |
| `show` | Print the policies |
| `--dry-run` | Print what would change, change nothing |
| `--policies FILE` | Use your own policy file |

> `revert` removes each key listed in the JSON, including any you had set yourself by hand before.

## What it changes

### Removes bloat
| Policy | Value | Effect |
|---|---|---|
| BraveRewardsDisabled | true | No Rewards / BAT / Brave ads |
| BraveWalletDisabled | true | No crypto wallet |
| BraveVPNDisabled | true | No VPN upsell |
| BraveAIChatEnabled | false | No Leo AI assistant |
| BraveLocalAIEnabled | false | No on-device AI features |
| BraveNewsDisabled | true | No News feed on new tab |
| BraveTalkDisabled | true | No Brave Talk |
| BravePlaylistEnabled | false | No Playlist |
| BraveSpeedreaderEnabled | false | No Speedreader |
| BraveWaybackMachineEnabled | false | No Wayback Machine prompts |
| EmailAliasesEnabled | false | No Brave email aliases |
| IPFSEnabled | false | No IPFS |
| PromotionsEnabled | false | No promotional content |
| ShoppingListEnabled | false | No shopping features |
| DefaultBrowserSettingEnabled | false | Stops "make Brave default" nags |
| BackgroundModeEnabled | false | Brave doesn't keep running after you close it |

### Stops telemetry
| Policy | Value | Effect |
|---|---|---|
| BraveP3AEnabled | false | No Privacy-Preserving Product Analytics |
| BraveStatsPingEnabled | false | No daily usage ping |
| BraveWebDiscoveryEnabled | false | No Web Discovery Project |
| MetricsReportingEnabled | false | No crash/usage reports |
| UrlKeyedAnonymizedDataCollectionEnabled | false | No URL-keyed data collection |
| SafeBrowsingExtendedReportingEnabled | false | No extended Safe Browsing reports |
| DomainReliabilityAllowed | false | No network-error reporting |
| FeedbackSurveysEnabled / UserFeedbackAllowed | false | No surveys or feedback prompts |

### Hardens privacy
| Policy | Value | Effect |
|---|---|---|
| DefaultBraveAdblockSetting | 2 | Block ads |
| DefaultBraveFingerprintingV2Setting | 3 | Fingerprinting protection on |
| DefaultBraveHttpsUpgradeSetting | 3 | Prefer HTTPS |
| DefaultBraveReferrersSetting | 2 | Cap leaky referrers |
| BraveDeAmpEnabled | true | Skip Google AMP pages |
| BraveDebouncingEnabled | true | Skip tracking redirects |
| BraveTrackingQueryParametersFilteringEnabled | true | Strip tracking params (`fbclid`, etc.) |
| BraveGlobalPrivacyControlEnabled | true | Send Global Privacy Control signal |
| BraveReduceLanguageEnabled | true | Hide language fingerprint |
| BlockThirdPartyCookies | true | Block third-party cookies |
| SearchSuggestEnabled | false | Address bar doesn't send keystrokes to search engine |
| AlternateErrorPagesEnabled | false | No "did you mean" lookups |
| NetworkPredictionOptions | 2 | No preloading pages you haven't clicked |
| SpellCheckServiceEnabled | false | No cloud spellcheck |
| PaymentMethodQueryEnabled | false | Sites can't check for saved payment methods |
| AutofillAddressEnabled / AutofillCreditCardEnabled | false | Don't store addresses or cards |
| WebRtcIPHandlingPolicy | default_public_interface_only | WebRTC can't leak your local IP (calls still work) |
| EnableMediaRouter | false | No Chromecast discovery on your network |
| DnsOverHttpsMode | automatic | Encrypted DNS when your resolver supports it |

### Left alone on purpose
- **Tor windows**: a privacy feature, kept available.
- **Password manager, Sync, Translate**: local or end-to-end encrypted; your call.
- **HTTPS-only (strict)**: breaks some sites, so it's "prefer HTTPS" instead.

## Customize
Edit `policies/brave-policies.json`, or copy it and pass `--policies my.json`.
Full policy list: [Brave group policy docs](https://support.brave.com/hc/en-us/articles/360039248271-Group-Policy)
and the [Chromium policy list](https://chromeenterprise.google/policies/).

## License
MIT
