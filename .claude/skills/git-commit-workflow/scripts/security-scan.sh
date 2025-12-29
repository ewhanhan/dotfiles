#!/usr/bin/env bash
# Security scan for staged git changes using gitleaks
# Usage: security-scan.sh
# Exit codes: 0 = clean, 1 = secrets found, 2 = gitleaks not installed, 3 = nothing staged

set -euo pipefail

# Check if gitleaks is installed
if ! command -v gitleaks &>/dev/null; then
  echo "gitleaks not installed - security scan skipped"
  exit 2
fi

# Check if there are staged changes
if git diff --staged --quiet 2>/dev/null; then
  echo "No staged changes to scan"
  exit 3
fi

# Scan staged diff through gitleaks pipe mode (most reliable for pre-commit)
# --verbose: show finding details, --no-banner: cleaner output, --redact: mask secrets
output=$(git diff --staged | gitleaks detect --pipe --verbose --no-banner --redact 2>&1) || exit_code=$?
exit_code=${exit_code:-0}

# Handle results
if [[ $exit_code -eq 0 ]]; then
  echo "Security scan passed"
  exit 0
elif [[ $exit_code -eq 1 ]]; then
  echo "Secrets detected:"
  echo "$output"
  echo ""
  echo "Remediation options:"
  echo "  1. Remove the secret and use environment variables"
  echo "  2. Add file to .gitignore if it should not be tracked"
  exit 1
else
  echo "Security scan error (exit code: $exit_code)"
  echo "$output"
  exit "$exit_code"
fi
