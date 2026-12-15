#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FORMULA_FILE="${ROOT_DIR}/Formula/cnb.rb"
UPSTREAM_REPO="lbyxiaolizi/cnb-cli"

usage()
{
  cat <<'EOF'
Usage:
  ./scripts/update-cnb.sh [vX.Y.Z]

Updates Formula/cnb.rb to the specified cnb-cli GitHub Release tag (or the
latest published release when omitted) using verified SHA256SUMS.txt digests.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]
then
  usage
  exit 0
fi

if [[ $# -gt 1 ]]
then
  echo "error: expected at most 1 argument ([vX.Y.Z]), got $#" >&2
  usage >&2
  exit 2
fi

if [[ ! -f "${FORMULA_FILE}" ]]
then
  echo "error: formula file not found at ${FORMULA_FILE}" >&2
  exit 1
fi

AUTH_TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
CURL_AUTH_ARGS=()
if [[ -n "${AUTH_TOKEN}" ]]
then
  CURL_AUTH_ARGS=(-H "Authorization: Bearer ${AUTH_TOKEN}")
fi

RAW_TAG="${1:-}"
if [[ -z "${RAW_TAG}" ]]
then
  API_URL="https://api.github.com/repos/${UPSTREAM_REPO}/releases/latest"
  RELEASE_JSON="$(
    curl -fsSL \
      -H "Accept: application/vnd.github+json" \
      "${CURL_AUTH_ARGS[@]+"${CURL_AUTH_ARGS[@]}"}" \
      "${API_URL}"
  )"
  if command -v ruby >/dev/null 2>&1
  then
    RAW_TAG="$(printf '%s' "${RELEASE_JSON}" | ruby -rjson -e 'puts JSON.parse(STDIN.read).fetch("tag_name")')"
  elif command -v python3 >/dev/null 2>&1
  then
    RAW_TAG="$(printf '%s' "${RELEASE_JSON}" | python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])')"
  else
    echo "error: ruby or python3 is required to parse GitHub API JSON" >&2
    exit 1
  fi
fi

if [[ -z "${RAW_TAG}" ]]
then
  echo "error: failed to resolve upstream release tag" >&2
  exit 1
fi

VERSION="${RAW_TAG#v}"
TAG="v${VERSION}"
if [[ ! "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][A-Za-z0-9._-]+)?$ ]]
then
  echo "error: invalid semantic version '${VERSION}' (from tag '${RAW_TAG}')" >&2
  exit 1
fi

SUMS_URL="https://github.com/${UPSTREAM_REPO}/releases/download/${TAG}/SHA256SUMS.txt"
SUMS_CONTENT="$(curl -fsSL "${SUMS_URL}" | tr -d '\r')"
EXTRACTED_SHA256=""

extract_sha256()
{
  local target="$1"
  local archive="cnb-${TAG}-${target}.tar.gz"
  local digest
  digest="$(
    printf '%s\n' "${SUMS_CONTENT}" |
      awk -v file="${archive}" '$2 == file || $2 == ("*" file) { print tolower($1); exit }'
  )"
  if [[ ! "${digest}" =~ ^[0-9a-f]{64}$ ]]
  then
    echo "error: missing or invalid 64-hex SHA-256 digest for '${archive}' in ${SUMS_URL}" >&2
    exit 1
  fi
  EXTRACTED_SHA256="${digest}"
}

extract_sha256 "aarch64-apple-darwin"
SHA_MACOS_ARM="${EXTRACTED_SHA256}"

extract_sha256 "x86_64-apple-darwin"
SHA_MACOS_INTEL="${EXTRACTED_SHA256}"

extract_sha256 "aarch64-unknown-linux-musl"
SHA_LINUX_ARM="${EXTRACTED_SHA256}"

extract_sha256 "x86_64-unknown-linux-musl"
SHA_LINUX_INTEL="${EXTRACTED_SHA256}"

if command -v ruby >/dev/null 2>&1
then
  FORMULA_FILE="${FORMULA_FILE}" \
    NEW_VERSION="${VERSION}" \
    SHA_MACOS_ARM="${SHA_MACOS_ARM}" \
    SHA_MACOS_INTEL="${SHA_MACOS_INTEL}" \
    SHA_LINUX_ARM="${SHA_LINUX_ARM}" \
    SHA_LINUX_INTEL="${SHA_LINUX_INTEL}" \
    ruby - <<'RUBY'
path = ENV.fetch("FORMULA_FILE")
new_version = ENV.fetch("NEW_VERSION")
digests = {
  "aarch64-apple-darwin"       => ENV.fetch("SHA_MACOS_ARM"),
  "x86_64-apple-darwin"        => ENV.fetch("SHA_MACOS_INTEL"),
  "aarch64-unknown-linux-musl" => ENV.fetch("SHA_LINUX_ARM"),
  "x86_64-unknown-linux-musl"  => ENV.fetch("SHA_LINUX_INTEL")
}

seen_urls = Hash.new(0)
seen_shas = Hash.new(0)
current_os = nil
current_arch = nil
url_target = nil
url_re = %r{(/releases/download/v)([^/]+)(/cnb-v)\2-([A-Za-z0-9_-]+)(\.tar\.gz")}

out_lines = File.readlines(path, chomp: false).map do |line|
  stripped = line.strip
  case stripped
  when /^on_macos\s+do\b/
    current_os = :macos
  when /^on_linux\s+do\b/
    current_os = :linux
  when /^on_arm\s+do\b/
    current_arch = :arm
  when /^on_intel\s+do\b/
    current_arch = :intel
  when "end"
    if current_arch
      current_arch = nil
      url_target = nil
    elsif current_os
      current_os = nil
    end
  end

  if (m_url = line.match(url_re))
    url_target = m_url[4]
    expected_target = case [current_os, current_arch]
                      when [:macos, :arm]   then "aarch64-apple-darwin"
                      when [:macos, :intel] then "x86_64-apple-darwin"
                      when [:linux, :arm]   then "aarch64-unknown-linux-musl"
                      when [:linux, :intel] then "x86_64-unknown-linux-musl"
                      end
    if expected_target != url_target
      abort "error: URL target #{url_target.inspect} does not match block #{[current_os, current_arch].inspect}"
    end
    seen_urls[url_target] += 1
    "#{m_url.pre_match}#{m_url[1]}#{new_version}#{m_url[3]}#{new_version}-#{url_target}#{m_url[5]}#{m_url.post_match}"
  elsif url_target && (m_sha = line.match(/^(\s*sha256\s+)"[0-9a-fA-F]{64}"(\s*)$/))
    digest = digests.fetch(url_target)
    seen_shas[url_target] += 1
    replaced = "#{m_sha[1]}\"#{digest}\"#{m_sha[2]}"
    url_target = nil
    replaced
  else
    line
  end
end

digests.each_key do |target|
  u_count = seen_urls[target]
  s_count = seen_shas[target]
  abort "error: expected exactly 1 url stanza for #{target}, found #{u_count}" unless u_count == 1
  abort "error: expected exactly 1 sha256 stanza for #{target}, found #{s_count}" unless s_count == 1
end

File.write(path, out_lines.join)
RUBY
elif command -v python3 >/dev/null 2>&1
then
  FORMULA_FILE="${FORMULA_FILE}" \
    NEW_VERSION="${VERSION}" \
    SHA_MACOS_ARM="${SHA_MACOS_ARM}" \
    SHA_MACOS_INTEL="${SHA_MACOS_INTEL}" \
    SHA_LINUX_ARM="${SHA_LINUX_ARM}" \
    SHA_LINUX_INTEL="${SHA_LINUX_INTEL}" \
    python3 - <<'PY'
import os, re, sys

path = os.environ["FORMULA_FILE"]
new_version = os.environ["NEW_VERSION"]
digests = {
    "aarch64-apple-darwin": os.environ["SHA_MACOS_ARM"],
    "x86_64-apple-darwin": os.environ["SHA_MACOS_INTEL"],
    "aarch64-unknown-linux-musl": os.environ["SHA_LINUX_ARM"],
    "x86_64-unknown-linux-musl": os.environ["SHA_LINUX_INTEL"],
}
expected_map = {
    ("macos", "arm"): "aarch64-apple-darwin",
    ("macos", "intel"): "x86_64-apple-darwin",
    ("linux", "arm"): "aarch64-unknown-linux-musl",
    ("linux", "intel"): "x86_64-unknown-linux-musl",
}

seen_urls = {k: 0 for k in digests}
seen_shas = {k: 0 for k in digests}
current_os = None
current_arch = None
url_target = None
out_lines = []
url_re = re.compile(r"(/releases/download/v)([^/]+)(/cnb-v)\2-([A-Za-z0-9_-]+)(\.tar\.gz\")")

with open(path, "r", encoding="utf-8") as fh:
    for line in fh:
        s = line.strip()
        if re.match(r"^on_macos\s+do\b", s):
            current_os = "macos"
        elif re.match(r"^on_linux\s+do\b", s):
            current_os = "linux"
        elif re.match(r"^on_arm\s+do\b", s):
            current_arch = "arm"
        elif re.match(r"^on_intel\s+do\b", s):
            current_arch = "intel"
        elif s == "end":
            if current_arch is not None:
                current_arch = None
                url_target = None
            elif current_os is not None:
                current_os = None

        m_url = url_re.search(line)
        m_sha = re.match(r"^(\s*sha256\s+)\"[0-9a-fA-F]{64}\"(\s*)$", line)

        if m_url:
            url_target = m_url.group(4)
            if expected_map.get((current_os, current_arch)) != url_target:
                sys.exit(f"error: URL target {url_target} mismatches block {(current_os, current_arch)}")
            seen_urls[url_target] += 1
            prefix = line[:m_url.start()]
            suffix = line[m_url.end():]
            rebuilt = f"{m_url.group(1)}{new_version}{m_url.group(3)}{new_version}-{url_target}{m_url.group(5)}"
            out_lines.append(f"{prefix}{rebuilt}{suffix}")
        elif url_target and m_sha:
            seen_shas[url_target] += 1
            out_lines.append(f"{m_sha.group(1)}\"{digests[url_target]}\"{m_sha.group(2)}")
            url_target = None
        else:
            out_lines.append(line)

for t in digests:
    if seen_urls[t] != 1:
        sys.exit(f"error: expected 1 url stanza for {t}, found {seen_urls[t]}")
    if seen_shas[t] != 1:
        sys.exit(f"error: expected 1 sha256 stanza for {t}, found {seen_shas[t]}")

with open(path, "w", encoding="utf-8") as fh:
    fh.writelines(out_lines)
PY
else
  echo "error: ruby or python3 is required to update ${FORMULA_FILE}" >&2
  exit 1
fi

cat <<EOF
Updated Formula/cnb.rb to version ${VERSION} (${TAG}):
  aarch64-apple-darwin:       ${SHA_MACOS_ARM}
  x86_64-apple-darwin:        ${SHA_MACOS_INTEL}
  aarch64-unknown-linux-musl: ${SHA_LINUX_ARM}
  x86_64-unknown-linux-musl:  ${SHA_LINUX_INTEL}
EOF
