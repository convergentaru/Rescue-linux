#!/bin/bash
set -euo pipefail
cat <<'EOF'
Sysvera Rescue does not embed API keys, passwords, or customer secrets in ISO images.
Configure AI credentials only after boot, in the live user's private home directory,
or obtain short-lived credentials from an authenticated control plane.
No build-time secrets were requested or written.
EOF
exit 0
