#!/usr/bin/env bash
# debloat-brave.sh — strip Brave's extras and harden its privacy settings
# using Brave's official enterprise policies (macOS + Linux).
#
# Usage:
#   ./debloat-brave.sh apply        Apply policies
#   ./debloat-brave.sh revert       Remove every policy this script sets
#   ./debloat-brave.sh profile      macOS: write a .mobileconfig (enforced, user can't override)
#   ./debloat-brave.sh show         Print the policies that would be applied
#   Add --dry-run to apply/revert to print the commands instead of running them.
#   Add --policies FILE to use your own policy JSON.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
POLICY_FILE="$SCRIPT_DIR/policies/brave-policies.json"
MAC_DOMAIN="com.brave.Browser"
LINUX_POLICY_DIR="/etc/brave/policies/managed"
LINUX_POLICY_NAME="brave-debloat.json"
PROFILE_OUT="$SCRIPT_DIR/brave-debloat.mobileconfig"
DRY_RUN=0
CMD=""

die()  { printf 'error: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }
run()  { if (( DRY_RUN )); then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }

usage() { sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while (( $# )); do
  case "$1" in
    apply|revert|profile|show) CMD="$1" ;;
    --dry-run)  DRY_RUN=1 ;;
    --policies) shift; POLICY_FILE="${1:?--policies needs a file}" ;;
    -h|--help)  usage 0 ;;
    *)          printf 'unknown argument: %s\n\n' "$1" >&2; usage 1 ;;
  esac
  shift
done
[[ -n "$CMD" ]] || usage 1
[[ -f "$POLICY_FILE" ]] || die "policy file not found: $POLICY_FILE"
command -v jq >/dev/null || die "jq is required (macOS 15+ ships it; otherwise: brew install jq / apt install jq)"
jq -e 'type == "object"' "$POLICY_FILE" >/dev/null || die "$POLICY_FILE is not a JSON object"

OS="$(uname -s)"

brave_running() {
  pgrep -xq "Brave Browser" 2>/dev/null || pgrep -x brave >/dev/null 2>&1 || pgrep -x brave-browser >/dev/null 2>&1
}

finish_note() {
  (( DRY_RUN )) && return
  if brave_running; then
    info "Brave is running: fully quit and reopen it for changes to take effect."
  fi
  info "Check the result at brave://policy"
}

# ---------- macOS ----------
mac_apply() {
  local key type value
  while IFS=$'\t' read -r key type value; do
    case "$type" in
      boolean) run defaults write "$MAC_DOMAIN" "$key" -bool "$value" ;;
      number)  run defaults write "$MAC_DOMAIN" "$key" -int "$value" ;;
      string)  run defaults write "$MAC_DOMAIN" "$key" -string "$value" ;;
      array)
        local items=()
        while IFS= read -r item; do items+=("$item"); done < <(jq -r --arg k "$key" '.[$k][] | tostring' "$POLICY_FILE")
        run defaults write "$MAC_DOMAIN" "$key" -array "${items[@]}" ;;
      *) info "skipping $key: unsupported type '$type' (use the 'profile' command for complex policies)" ;;
    esac
  done < <(jq -r 'to_entries[] | [.key, (.value|type), (.value|tostring)] | @tsv' "$POLICY_FILE")
  info "Applied $(jq length "$POLICY_FILE") policies to $MAC_DOMAIN."
  info "Note: on a Mac without MDM these act as defaults you could still change in Settings."
  info "For enforced policies run: $0 profile"
  finish_note
}

mac_revert() {
  local key
  while IFS= read -r key; do
    if (( DRY_RUN )); then
      run defaults delete "$MAC_DOMAIN" "$key"
    else
      defaults delete "$MAC_DOMAIN" "$key" 2>/dev/null || true
    fi
  done < <(jq -r 'keys[]' "$POLICY_FILE")
  info "Removed this script's policies from $MAC_DOMAIN."
  info "If you installed the .mobileconfig, remove it in System Settings > General > Device Management."
  finish_note
}

mac_profile() {
  local tmp
  tmp="$(mktemp)"
  jq --arg u1 "$(uuidgen)" --arg u2 "$(uuidgen)" --arg dom "$MAC_DOMAIN" '
    {
      PayloadDisplayName: "Brave Debloat",
      PayloadDescription: "Disables Brave bloat and telemetry, hardens privacy defaults.",
      PayloadIdentifier: "local.brave-debloat",
      PayloadOrganization: "brave-debloat",
      PayloadScope: "User",
      PayloadType: "Configuration",
      PayloadUUID: $u1,
      PayloadVersion: 1,
      PayloadContent: [
        . + {
          PayloadDisplayName: "Brave policies",
          PayloadIdentifier: ("local.brave-debloat." + $dom),
          PayloadType: $dom,
          PayloadUUID: $u2,
          PayloadVersion: 1,
          PayloadEnabled: true
        }
      ]
    }' "$POLICY_FILE" > "$tmp"
  plutil -convert xml1 -o "$PROFILE_OUT" "$tmp"
  rm -f "$tmp"
  plutil -lint "$PROFILE_OUT" >/dev/null
  info "Wrote $PROFILE_OUT"
  info "Install it: double-click the file, then open System Settings > General > Device Management"
  info "(older macOS: Privacy & Security > Profiles) and click Install."
}

# ---------- Linux ----------
linux_target() { printf '%s/%s' "$LINUX_POLICY_DIR" "$LINUX_POLICY_NAME"; }

sudo_if_needed() { if [[ $EUID -eq 0 ]]; then run "$@"; else run sudo "$@"; fi; }

linux_apply() {
  sudo_if_needed mkdir -p "$LINUX_POLICY_DIR"
  sudo_if_needed install -m 0644 "$POLICY_FILE" "$(linux_target)"
  info "Installed $(jq length "$POLICY_FILE") policies to $(linux_target)"
  info "Note: Flatpak/Snap builds of Brave are not covered; see README."
  finish_note
}

linux_revert() {
  sudo_if_needed rm -f "$(linux_target)"
  info "Removed $(linux_target)"
  finish_note
}

# ---------- main ----------
case "$CMD" in
  show) jq . "$POLICY_FILE" ;;
  apply|revert|profile)
    case "$OS" in
      Darwin) "mac_$CMD" ;;
      Linux)
        [[ "$CMD" == profile ]] && die "'profile' is macOS-only; on Linux 'apply' is already enforced."
        "linux_$CMD" ;;
      *) die "unsupported OS '$OS' — on Windows use debloat-brave.ps1" ;;
    esac ;;
esac
