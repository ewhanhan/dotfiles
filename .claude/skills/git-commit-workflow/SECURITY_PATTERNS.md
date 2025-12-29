# Security Patterns Reference

Comprehensive regex patterns for detecting secrets and security issues in staged commits.

## Table of Contents

- [API Keys and Tokens](#api-keys-and-tokens)
- [Cloud Provider Credentials](#cloud-provider-credentials)
- [Private Keys](#private-keys)
- [Database Credentials](#database-credentials)
- [Generic Secrets](#generic-secrets)
- [Sensitive Files](#sensitive-files)
- [Debug and Development](#debug-and-development)
- [Network and Infrastructure](#network-and-infrastructure)
- [Implementation Notes](#implementation-notes)

---

## API Keys and Tokens

### Generic API Keys

```regex
# Generic API key patterns
(?i)(api[_-]?key|apikey)['\"]?\s*[:=]\s*['\"][a-zA-Z0-9_\-]{20,}['\"]

# Generic tokens
(?i)(access[_-]?token|auth[_-]?token)['\"]?\s*[:=]\s*['\"][a-zA-Z0-9_\-\.]{20,}['\"]

# Bearer tokens
(?i)bearer\s+[a-zA-Z0-9_\-\.]{20,}
```

### Service-Specific Tokens

```regex
# GitHub tokens
gh[pousr]_[A-Za-z0-9_]{36,}

# GitLab tokens
glpat-[A-Za-z0-9\-]{20,}

# Slack tokens
xox[baprs]-[0-9]{10,13}-[0-9]{10,13}[a-zA-Z0-9-]*

# Stripe keys
sk_live_[0-9a-zA-Z]{24,}
pk_live_[0-9a-zA-Z]{24,}
rk_live_[0-9a-zA-Z]{24,}

# OpenAI keys
sk-[a-zA-Z0-9]{48,}
sk-proj-[a-zA-Z0-9]{48,}

# Anthropic keys
sk-ant-[a-zA-Z0-9]{48,}

# Twilio
SK[a-fA-F0-9]{32}

# SendGrid
SG\.[a-zA-Z0-9_\-]{22,}\.[a-zA-Z0-9_\-]{43,}

# Mailgun
key-[a-zA-Z0-9]{32}

# npm tokens
npm_[a-zA-Z0-9]{36}
```

---

## Cloud Provider Credentials

### AWS

```regex
# AWS Access Key ID
(AKIA|ABIA|ACCA|ASIA)[A-Z0-9]{16}

# AWS Secret Access Key (often follows Access Key)
(?i)aws[_-]?secret[_-]?access[_-]?key['\"]?\s*[:=]\s*['\"][A-Za-z0-9/+=]{40}['\"]

# AWS Session Token
(?i)aws[_-]?session[_-]?token['\"]?\s*[:=]\s*['\"][A-Za-z0-9/+=]{100,}['\"]

# AWS Account ID (12 digits)
(?i)aws[_-]?account[_-]?id['\"]?\s*[:=]\s*['\"]?\d{12}['\"]?
```

### Google Cloud

```regex
# GCP API Key
AIza[0-9A-Za-z\-_]{35}

# GCP Service Account (JSON key file pattern)
\"type\":\s*\"service_account\"

# GCP OAuth Client ID
[0-9]+-[a-z0-9]+\.apps\.googleusercontent\.com
```

### Azure

```regex
# Azure Storage Account Key
(?i)DefaultEndpointsProtocol=https;AccountName=[^;]+;AccountKey=[A-Za-z0-9+/=]{88};

# Azure Connection String
(?i)AccountKey=[A-Za-z0-9+/=]{88}

# Azure Client Secret
(?i)(azure[_-]?client[_-]?secret|client[_-]?secret)['\"]?\s*[:=]\s*['\"][a-zA-Z0-9_\-\.~]{34,}['\"]
```

### DigitalOcean

```regex
# DigitalOcean Token
dop_v1_[a-f0-9]{64}

# DigitalOcean Spaces Key
DO[A-Z0-9]{20}
```

---

## Private Keys

### SSH and Crypto Keys

```regex
# RSA Private Key
-----BEGIN RSA PRIVATE KEY-----

# DSA Private Key
-----BEGIN DSA PRIVATE KEY-----

# EC Private Key
-----BEGIN EC PRIVATE KEY-----

# OpenSSH Private Key (newer format)
-----BEGIN OPENSSH PRIVATE KEY-----

# PGP Private Key Block
-----BEGIN PGP PRIVATE KEY BLOCK-----

# Generic Private Key
-----BEGIN PRIVATE KEY-----

# Encrypted Private Key
-----BEGIN ENCRYPTED PRIVATE KEY-----
```

### Certificates (usually less sensitive but worth flagging)

```regex
# Certificate (warning only)
-----BEGIN CERTIFICATE-----
```

---

## Database Credentials

### Connection Strings

```regex
# PostgreSQL
postgres(ql)?:\/\/[^:]+:[^@]+@[^\/]+\/\w+

# MySQL
mysql:\/\/[^:]+:[^@]+@[^\/]+\/\w+

# MongoDB
mongodb(\+srv)?:\/\/[^:]+:[^@]+@[^\/]+

# Redis
redis:\/\/[^:]+:[^@]+@[^\/]+

# Generic JDBC
jdbc:[a-z]+:\/\/[^:]+:[^@]+@[^\/]+
```

### Database Passwords

```regex
# Database password variables
(?i)(db[_-]?pass(word)?|database[_-]?pass(word)?)['\"]?\s*[:=]\s*['\"][^'\"]{8,}['\"]

# MySQL root password
(?i)mysql[_-]?root[_-]?password['\"]?\s*[:=]\s*['\"][^'\"]{1,}['\"]
```

---

## Generic Secrets

### Passwords and Secrets

```regex
# Generic password
(?i)(password|passwd|pwd)['\"]?\s*[:=]\s*['\"][^'\"]{8,}['\"]

# Generic secret
(?i)(secret|secret[_-]?key)['\"]?\s*[:=]\s*['\"][^'\"]{8,}['\"]

# Encryption keys
(?i)(encryption[_-]?key|enc[_-]?key|aes[_-]?key)['\"]?\s*[:=]\s*['\"][a-fA-F0-9]{32,}['\"]

# JWT secrets
(?i)(jwt[_-]?secret|jwt[_-]?key)['\"]?\s*[:=]\s*['\"][^'\"]{16,}['\"]

# Session secrets
(?i)(session[_-]?secret|cookie[_-]?secret)['\"]?\s*[:=]\s*['\"][^'\"]{16,}['\"]
```

### OAuth Secrets

```regex
# OAuth client secret
(?i)(client[_-]?secret|oauth[_-]?secret)['\"]?\s*[:=]\s*['\"][^'\"]{20,}['\"]

# OAuth refresh token
(?i)refresh[_-]?token['\"]?\s*[:=]\s*['\"][^'\"]{20,}['\"]
```

---

## Sensitive Files

### Files That Should Never Be Committed

```glob
# Environment files
.env
.env.*
*.env
.envrc

# Key files
*.pem
*.key
*.p12
*.pfx
id_rsa
id_dsa
id_ecdsa
id_ed25519

# Credential files
.netrc
.npmrc (if contains auth)
.pypirc
.gem/credentials
.docker/config.json

# Cloud configs with credentials
.aws/credentials
.azure/credentials
gcloud-service-key.json
*-service-account*.json

# IDE/editor configs that may contain secrets
.idea/dataSources.xml
.vscode/sftp.json

# History files (may contain secrets typed accidentally)
.*_history
.bash_history
.zsh_history

# Local config overrides
*.local
*-local.*
```

---

## Debug and Development

### Debug Statements (Warning Level)

```regex
# Console logging
console\.(log|debug|info|warn|error)\(

# Debugger statements
\bdebugger\b

# Print statements (Python)
\bprint\s*\(

# Debug flags
(?i)debug\s*[:=]\s*(true|1|"true"|'true')
```

### TODO/FIXME Comments (Info Level)

```regex
# Unresolved TODOs
\/\/\s*(TODO|FIXME|HACK|XXX|BUG):?

# Block comment TODOs
\/\*[\s\S]*?(TODO|FIXME|HACK|XXX|BUG)[\s\S]*?\*\/

# Python/Ruby TODOs
#\s*(TODO|FIXME|HACK|XXX|BUG):?
```

---

## Network and Infrastructure

### Internal IPs

```regex
# Private IPv4 ranges (RFC 1918)
\b10\.\d{1,3}\.\d{1,3}\.\d{1,3}\b
\b172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}\b
\b192\.168\.\d{1,3}\.\d{1,3}\b

# Localhost
\b127\.\d{1,3}\.\d{1,3}\.\d{1,3}\b
\blocalhost\b
```

### Internal Hostnames

```regex
# Common internal patterns
(?i)\b(internal|staging|dev|test|qa|uat)\.[a-z0-9\-]+\.(com|net|org|local)\b

# .local domains
\b[a-z0-9\-]+\.local\b

# .internal domains
\b[a-z0-9\-]+\.internal\b
```

---

## Implementation Notes

### Severity Levels

| Level   | Action         | Examples                          |
| ------- | -------------- | --------------------------------- |
| `BLOCK` | Prevent commit | API keys, private keys, passwords |
| `WARN`  | Prompt user    | Debug code, internal IPs          |
| `INFO`  | Display only   | TODOs, FIXMEs                     |

### False Positive Handling

Common false positives to consider:

- Example/placeholder values in documentation
- Test fixtures with fake credentials
- Comments explaining credential format
- Base64-encoded non-secret data

### Allowlisting

Support patterns for ignoring known-safe matches:

```json
{
  "allowPatterns": [
    "EXAMPLE_API_KEY",
    "your-api-key-here",
    "sk-test-",
    "pk_test_"
  ],
  "allowFiles": [
    "**/*.test.*",
    "**/*.spec.*",
    "**/fixtures/**",
    "**/examples/**"
  ]
}
```

### Performance Considerations

- Pre-compile regex patterns
- Check file extensions first (skip binaries)
- Use line-by-line scanning for large files
- Cache results for unchanged files

---

**Related Files:**

- [SKILL.md](SKILL.md) - Main skill documentation
- [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md) - Commit format reference
