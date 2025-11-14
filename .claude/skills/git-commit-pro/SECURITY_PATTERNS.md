# Security Patterns & Secret Detection

Comprehensive guide for detecting secrets, credentials, and security issues in staged changes.

## Table of Contents

1. [Detection Strategy](#detection-strategy)
2. [Secret Patterns](#secret-patterns)
3. [Context-Aware Analysis](#context-aware-analysis)
4. [False Positive Handling](#false-positive-handling)
5. [Response Actions](#response-actions)

---

## Detection Strategy

### Single-Pass Analysis

**Get complete diff:**
```bash
git diff --staged -z
```

**Analyze in order:**
1. Generic secret patterns (catch-all)
2. Service-specific patterns (AWS, GitHub, etc.)
3. Format-specific patterns (JWT, SSH keys, etc.)
4. High-entropy string detection
5. Credential pair detection
6. Connection string analysis

**Context-aware filtering:**
- Distinguish variable names from values
- Ignore comments and documentation
- Detect obfuscation attempts (base64, hex)
- Skip test fixtures (when clearly marked)

---

## Secret Patterns

### Generic Patterns (Catch-All)

**Keywords indicating secrets:**
```regex
(?i)(password|passwd|pwd|secret|api[_-]?key|apikey|access[_-]?key|
     private[_-]?key|auth[_-]?token|bearer[_-]?token|session[_-]?token|
     client[_-]?secret|encryption[_-]?key|signing[_-]?key)
```

**Value extraction:**
```regex
# Assignment patterns
(password|secret|key|token)\s*[:=]\s*["']([^"']{8,})["']

# Object property patterns
["']?(password|secret|key|token)["']?\s*:\s*["']([^"']{8,})["']

# Environment variable patterns
export\s+(API_KEY|SECRET|PASSWORD)=["']?([^"'\s]+)["']?
```

**Examples:**
```javascript
// DETECTED
const API_KEY = "sk_live_abc123def456"
password: "mySecretPass123"
export SECRET_KEY="supersecret"

// NOT DETECTED (variable names only)
const apiKey = process.env.API_KEY
const password = getUserPassword()
```

### AWS Credentials

**Access Key ID:**
```regex
\b(AKIA[0-9A-Z]{16})\b
```

**Secret Access Key:**
```regex
\b([A-Za-z0-9/+=]{40})\b
(when near "aws" or "secret_access_key")
```

**Examples:**
```bash
# DETECTED
AWS_ACCESS_KEY_ID=AKIAIOSFODNN7EXAMPLE
aws_secret_access_key = wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY

# NOT DETECTED
const accessKeyId = getAWSKey()
```

### GitHub & GitLab Tokens

**GitHub Personal Access Token:**
```regex
\bghp_[a-zA-Z0-9]{36}\b
```

**GitHub OAuth Token:**
```regex
\bgho_[a-zA-Z0-9]{36}\b
```

**GitLab Personal Access Token:**
```regex
\bglpat-[a-zA-Z0-9_\-]{20}\b
```

**Examples:**
```javascript
// DETECTED
const token = "ghp_1234567890abcdefghijklmnopqrstuv"
Authorization: token gho_abcdefghijklmnopqrstuvwxyz123456

// NOT DETECTED
const ghToken = process.env.GITHUB_TOKEN
```

### JWT Tokens

**Pattern:**
```regex
\beyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b
```

**Context check:**
```javascript
// Only flag if looks real (not example)
if (token.length > 100 && !token.includes('EXAMPLE')) {
  flag('JWT token detected');
}
```

**Examples:**
```javascript
// DETECTED (real token)
const jwt = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"

// NOT DETECTED (example)
const exampleJWT = "eyJhbGci...EXAMPLE...";
```

### SSH Keys

**Private key headers:**
```regex
-----BEGIN\s+(RSA|DSA|EC|OPENSSH)\s+PRIVATE\s+KEY-----
```

**Examples:**
```
# DETECTED
-----BEGIN RSA PRIVATE KEY-----
MIIEpAIBAAKCAQEA...
-----END RSA PRIVATE KEY-----

# DETECTED
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEA...
-----END OPENSSH PRIVATE KEY-----
```

### Database Connection Strings

**Pattern:**
```regex
(mongodb|mysql|postgresql|redis|postgres)://
[^:\s]+:[^@\s]+@[^/\s]+
```

**Examples:**
```javascript
// DETECTED
const db = "mongodb://admin:password123@localhost:27017/mydb"
DATABASE_URL=postgresql://user:pass@db.example.com/prod

// NOT DETECTED
const dbUrl = process.env.DATABASE_URL
```

### High-Entropy Strings

**Detection algorithm:**
```javascript
function calculateEntropy(str) {
  const freq = {};
  for (const char of str) {
    freq[char] = (freq[char] || 0) + 1;
  }
  
  let entropy = 0;
  const len = str.length;
  for (const char in freq) {
    const p = freq[char] / len;
    entropy -= p * Math.log2(p);
  }
  
  return entropy;
}

function isHighEntropySecret(value, line) {
  // Must be in assignment context
  if (!/[:=]/.test(line)) return false;
  
  // Must be reasonable length
  if (value.length < 16 || value.length > 128) return false;
  
  // Must have high entropy (randomness)
  const entropy = calculateEntropy(value);
  if (entropy < 4.5) return false;
  
  // Must be in quotes or similar
  if (!/["']/.test(line)) return false;
  
  return true;
}
```

**Examples:**
```javascript
// DETECTED (high entropy in assignment)
const secret = "8f3b2a7c9d1e4f6g8h5j2k3l9m0n1o2p"
apiKey: "xK9mN4pQ2rS7tU1vW3xY5zA8bC6dE0fG"

// NOT DETECTED (low entropy)
const message = "hello world this is a test"
```

### API Keys by Service

**Stripe:**
```regex
\b(sk|pk)_(test|live)_[0-9a-zA-Z]{24,}\b
```

**SendGrid:**
```regex
\bSG\.[a-zA-Z0-9_-]{22}\.[a-zA-Z0-9_-]{43}\b
```

**Twilio:**
```regex
\bSK[a-z0-9]{32}\b
```

**Slack:**
```regex
\bxox[baprs]-[0-9]{10,13}-[0-9]{10,13}-[a-zA-Z0-9]{24,}\b
```

**Google OAuth:**
```regex
\b[0-9]+-[a-z0-9_]{32}\.apps\.googleusercontent\.com\b
```

---

## Context-Aware Analysis

### Distinguish Variable Names from Values

**Safe (variable names):**
```javascript
const password = getPassword();          // ✓ Safe
const apiKey = process.env.API_KEY;      // ✓ Safe
config.secret = loadSecret();            // ✓ Safe
```

**Unsafe (hardcoded values):**
```javascript
const password = "mySecret123";          // ✗ Unsafe
const apiKey = "sk_live_abc123";         // ✗ Unsafe
config.secret = "hardcoded";             // ✗ Unsafe
```

**Detection logic:**
```javascript
function isHardcodedValue(line) {
  // Extract right side of assignment
  const match = line.match(/[:=]\s*(.+)$/);
  if (!match) return false;
  
  const rhs = match[1].trim();
  
  // Check if it's a literal string
  if (/^["'].+["']/.test(rhs)) {
    return true;
  }
  
  // Check if it's a function call or variable
  if (/\(|\)/.test(rhs) || !/["']/.test(rhs)) {
    return false;
  }
  
  return true;
}
```

### Ignore Comments and Documentation

```javascript
function isInComment(line) {
  const trimmed = line.trim();
  
  // Line comments
  if (trimmed.startsWith('//')) return true;
  if (trimmed.startsWith('#')) return true;
  
  // Block comments (simple check)
  if (trimmed.startsWith('*')) return true;
  if (trimmed.startsWith('/*')) return true;
  
  return false;
}
```

**Examples:**
```javascript
// IGNORED (in comments)
// Example: password = "secret123"
* @example apiKey = "sk_test_example"
# export SECRET="example"

// DETECTED (in code)
const password = "secret123";
```

### Detect Obfuscation Attempts

**Base64 detection:**
```javascript
function looksLikeBase64(str) {
  // Must match base64 character set
  if (!/^[A-Za-z0-9+/]+=*$/.test(str)) return false;
  
  // Must be reasonable length
  if (str.length < 16) return false;
  
  // Must have padding or length divisible by 4
  if (str.length % 4 !== 0 && !/=$/.test(str)) return false;
  
  return true;
}

// Decode and check
if (looksLikeBase64(value)) {
  const decoded = Buffer.from(value, 'base64').toString();
  if (containsSecret(decoded)) {
    flag('Base64-encoded secret detected');
  }
}
```

**Hex encoding detection:**
```javascript
function looksLikeHexEncoded(str) {
  // Must match hex character set
  if (!/^[0-9a-fA-F]+$/.test(str)) return false;
  
  // Must be even length
  if (str.length % 2 !== 0) return false;
  
  // Must be reasonable length
  if (str.length < 32) return false;
  
  return true;
}
```

### Skip Test Fixtures

**Detect test context:**
```javascript
function isTestFixture(filepath, line) {
  // File-level: test files
  if (/\.(test|spec)\.(ts|js)$/.test(filepath)) return true;
  if (/__tests__\//.test(filepath)) return true;
  
  // Line-level: marked as example
  if (/example|sample|fixture|mock|stub/i.test(line)) return true;
  
  // Common test patterns
  if (/^(const|let|var)\s+(mock|stub|fake)/i.test(line)) return true;
  
  return false;
}
```

**Examples:**
```javascript
// IGNORED (test fixtures)
const mockApiKey = "sk_test_example123";        // in *.test.ts
const EXAMPLE_TOKEN = "eyJ...EXAMPLE...";       // contains "EXAMPLE"

// DETECTED (real code)
const apiKey = "sk_live_abc123";                // in src/config.ts
```

---

## False Positive Handling

### Common False Positives

**1. Example/Placeholder Values**
```javascript
// IGNORE: clearly marked as example
const API_KEY_EXAMPLE = "your-api-key-here";
const examplePassword = "ChangeMe123!";
const PLACEHOLDER_SECRET = "replace-with-actual-secret";

// Detection:
if (/example|placeholder|your-|replace-|change-?me/i.test(line)) {
  return false; // Skip
}
```

**2. Test Constants**
```javascript
// IGNORE: test-specific
const TEST_JWT = "eyJ...";
const MOCK_PASSWORD = "test123";

// Detection:
if (filepath.includes('test') && /test|mock|stub/i.test(varName)) {
  return false;
}
```

**3. Public Keys**
```javascript
// IGNORE: public keys are safe
const PUBLIC_KEY = "-----BEGIN PUBLIC KEY-----...";

// Detection:
if (/public[_-]key/i.test(varName) || /BEGIN PUBLIC KEY/.test(value)) {
  return false;
}
```

**4. Short Strings**
```javascript
// IGNORE: too short to be real secrets
const password = "test";
const key = "abc";

// Detection:
if (value.length < 8) {
  return false;
}
```

**5. Well-Known Test Credentials**
```javascript
// IGNORE: standard test credentials
const commonTestCreds = [
  'admin:admin',
  'test:test',
  'user:password',
  'root:root'
];

if (commonTestCreds.some(cred => value.includes(cred))) {
  return false;
}
```

### Confidence Scoring

```javascript
function calculateSecretConfidence(detection) {
  let confidence = 50; // Base
  
  // Pattern strength
  if (detection.patternType === 'service-specific') confidence += 30;
  if (detection.patternType === 'high-entropy') confidence += 20;
  if (detection.patternType === 'generic') confidence += 10;
  
  // Context strength
  if (detection.isHardcoded) confidence += 20;
  if (detection.inProductionFile) confidence += 15;
  if (detection.hasSecretKeyword) confidence += 10;
  
  // False positive indicators
  if (detection.isInTest) confidence -= 40;
  if (detection.hasExampleKeyword) confidence -= 30;
  if (detection.isTooShort) confidence -= 20;
  if (detection.isInComment) confidence -= 50;
  
  return Math.max(0, Math.min(100, confidence));
}
```

**Thresholds:**
- 80-100: Block commit immediately
- 60-79: Strong warning, require confirmation
- 40-59: Warning, suggest review
- 0-39: Ignore (likely false positive)

---

## Response Actions

### Immediate Block (Confidence > 80%)

```
🚨 CRITICAL: Secrets detected in staged changes

The following appear to be real credentials:

File: src/config/database.ts
Line 15: const DB_PASSWORD = "prod_password_123"
         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
Confidence: 95%
Pattern: Generic password with high entropy

File: src/api/client.ts  
Line 8: const API_KEY = "sk_live_8x9y2z3a4b5c6d7e"
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
Confidence: 98%
Pattern: Stripe live API key

❌ COMMIT BLOCKED

Required actions:
1. Remove hardcoded secrets
2. Use environment variables:
   - const password = process.env.DB_PASSWORD
   - const apiKey = process.env.STRIPE_API_KEY
3. Add secrets to .env (and .env to .gitignore)
4. Document required env vars in .env.example
5. Rotate exposed credentials immediately

Learn more: https://github.com/OWASP/CheatSheetSeries/blob/master/cheatsheets/Secrets_Management_CheatSheet.md
```

### Strong Warning (Confidence 60-79%)

```
⚠️  WARNING: Possible secrets detected

File: src/utils/crypto.ts
Line 23: const SALT = "8a9b2c3d4e5f6g7h"
         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
Confidence: 72%
Reason: High-entropy string in assignment

This may be a hardcoded secret. Please verify:
- Is this a public constant? (OK)
- Is this a secret value? (NOT OK - use env var)

Proceed with commit? [y/N]
```

### Suggestion (Confidence 40-59%)

```
💡 Potential secret detected (low confidence):

File: config.ts
Line 10: const token = "abcd1234"

Review recommended but not blocking.
This may be a test value or public constant.

Continue? [Y/n]
```

### Cleanup Guidance

```
✅ Secrets removed - next steps:

1. Add to .gitignore:
   echo ".env" >> .gitignore
   echo ".env.local" >> .gitignore

2. Create .env.example:
   cat > .env.example << EOF
   DATABASE_URL=postgresql://user:pass@localhost/db
   API_KEY=your_api_key_here
   SECRET_KEY=your_secret_key_here
   EOF

3. Document in README:
   ## Environment Setup
   Copy .env.example to .env and fill in your credentials.

4. Rotate exposed credentials:
   - If these secrets were committed before, they're exposed
   - Generate new credentials immediately
   - Update production systems

5. Scan git history:
   git log -p | grep -i "password\|secret\|key"
   
   Consider using BFG Repo-Cleaner if secrets found:
   https://rtyley.github.io/bfg-repo-cleaner/
```

---

## Complete Detection Script

```javascript
function scanForSecrets(diff) {
  const detections = [];
  const lines = diff.split('\n');
  let currentFile = '';
  let lineNumber = 0;
  
  for (const line of lines) {
    // Track file context
    if (line.startsWith('diff --git')) {
      currentFile = line.match(/b\/(.*)/)[1];
      continue;
    }
    
    // Track line numbers
    if (line.startsWith('@@')) {
      lineNumber = parseInt(line.match(/\+(\d+)/)[1]);
      continue;
    }
    
    // Only check additions
    if (!line.startsWith('+')) continue;
    lineNumber++;
    
    // Skip if in comment
    if (isInComment(line)) continue;
    
    // Skip if in test fixture
    if (isTestFixture(currentFile, line)) continue;
    
    // Run all detection patterns
    const results = [
      ...detectGenericSecrets(line),
      ...detectServiceSpecificSecrets(line),
      ...detectHighEntropyStrings(line),
      ...detectConnectionStrings(line)
    ];
    
    // Calculate confidence and filter
    for (const result of results) {
      result.file = currentFile;
      result.line = lineNumber;
      result.confidence = calculateSecretConfidence(result);
      
      if (result.confidence >= 40) {
        detections.push(result);
      }
    }
  }
  
  return detections.sort((a, b) => b.confidence - a.confidence);
}
```

---

## Summary Checklist

Before committing:
- [ ] Run comprehensive secret scan on staged diff
- [ ] Check for generic secret keywords with values
- [ ] Check for service-specific patterns (AWS, GitHub, etc.)
- [ ] Check for high-entropy strings in assignments
- [ ] Check for connection strings with credentials
- [ ] Apply context-aware filtering (comments, tests, etc.)
- [ ] Calculate confidence scores
- [ ] Block if any detection > 80% confidence
- [ ] Warn if any detection > 60% confidence
- [ ] Provide clear guidance for remediation

**Remember:** One leaked secret can compromise entire systems. When in doubt, block the commit.
