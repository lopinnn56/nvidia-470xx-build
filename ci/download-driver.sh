#!/bin/bash
# Download the NVIDIA 470.256.02 installer with resume/retry.
# The NVIDIA CDN can drop long-lived connections, so keep resuming until
# the file matches the expected size and SHA-512.
set -euo pipefail

URL="https://us.download.nvidia.com/XFree86/Linux-x86_64/470.256.02/NVIDIA-Linux-x86_64-470.256.02.run"
WANT_SHA512="a837946dd24d7945c1962a695f1f31965f3ceb6927f52cd08fd51b8db138b7a888bbeab69243f5c8468a7bd7ccd47f5dbdb48a1ca81264866c1ebb7d88628f88"
WANT_SIZE=272850014
FILE="${1:-cache/NVIDIA-Linux-x86_64-470.256.02.run}"

mkdir -p "$(dirname "$FILE")"

check() {
    [ -f "$FILE" ] || return 1
    [ "$(stat -c%s "$FILE")" -eq "$WANT_SIZE" ] || return 1
    [ "$(sha512sum "$FILE" | cut -d' ' -f1)" = "$WANT_SHA512" ]
}

for i in $(seq 1 60); do
    if check; then
        echo "NVIDIA installer OK: $FILE"
        exit 0
    fi
    # Drop an oversized/corrupt file so curl starts clean.
    if [ -f "$FILE" ] && [ "$(stat -c%s "$FILE")" -ge "$WANT_SIZE" ]; then
        rm -f "$FILE"
    fi
    echo "download attempt $i (current size: $(stat -c%s "$FILE" 2>/dev/null || echo 0))"
    curl -fL --connect-timeout 30 --max-time 300 -C - -o "$FILE" "$URL" || true
done

if check; then
    echo "NVIDIA installer OK: $FILE"
    exit 0
fi

echo "ERROR: failed to download a valid installer" >&2
exit 1
