#!/bin/bash
set -e

cd "$(dirname "$0")"
cat | npx tsx skill-activation-prompt.ts
