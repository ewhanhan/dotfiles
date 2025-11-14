# Git Command Reference

Optimized git commands used by the commit assistant with explanations and parsing strategies.

## Table of Contents

1. [Command Patterns](#command-patterns)
2. [Output Parsing](#output-parsing)
3. [Performance Tips](#performance-tips)
4. [Error Handling](#error-handling)
5. [Advanced Usage](#advanced-usage)

---

## Command Patterns

### Repository Status

**Full status (primary command):**
```bash
git status --porcelain=v2 --branch --untracked-files=all -z
```

**Why porcelain v2:**
- Machine-readable format (stable across versions)
- More detailed than v1 (staged vs worktree status separate)
- Handles renames and submodules properly
- Less ambiguous parsing

**Output format:**
```
# branch.oid <commit-hash>
# branch.head <branch-name>
# branch.upstream <upstream>
# branch.ab +<ahead> -<behind>
1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>
2 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <X><score> <path><sep><origPath>
u <XY> <sub> <m1> <m2> <m3> <mW> <h1> <h2> <h3> <path>
? <path>
```

**Status codes:**
- `1` = ordinary changed entry
- `2` = renamed/copied entry
- `u` = unmerged entry
- `?` = untracked entry
- `!` = ignored entry

**XY codes:**
- First char = index status
- Second char = worktree status
- `.` = unmodified
- `M` = modified
- `A` = added
- `D` = deleted
- `R` = renamed
- `C` = copied
- `U` = unmerged

**Parse strategy:**
```javascript
function parseGitStatus(output) {
  const lines = output.split('\0').filter(Boolean);
  const result = {
    branch: {},
    staged: [],
    unstaged: [],
    untracked: [],
    unmerged: []
  };
  
  for (const line of lines) {
    if (line.startsWith('# branch.')) {
      const [key, value] = line.substring(9).split(' ');
      result.branch[key] = value;
    } else if (line.startsWith('1 ')) {
      const [, xy, ...rest] = line.split(' ');
      const path = rest[rest.length - 1];
      if (xy[0] !== '.') result.staged.push(path);
      if (xy[1] !== '.') result.unstaged.push(path);
    } else if (line.startsWith('2 ')) {
      // Rename/copy - parse X<score> and paths
      const parts = line.split(' ');
      const xy = parts[1];
      const paths = parts[parts.length - 1].split('\t');
      if (xy[0] !== '.') result.staged.push(paths[1]);
    } else if (line.startsWith('u ')) {
      const parts = line.split(' ');
      result.unmerged.push(parts[parts.length - 1]);
    } else if (line.startsWith('? ')) {
      result.untracked.push(line.substring(2));
    }
  }
  
  return result;
}
```

### Change Statistics

**Numstat format (most reliable):**
```bash
git diff --staged --numstat -z
```

**Why numstat:**
- Exact line counts (additions and deletions)
- Handles binary files gracefully (`-\t-`)
- Null-delimited for safe parsing
- Consistent format

**Output format:**
```
<additions><TAB><deletions><TAB><filename><NUL>
```

**Binary files:**
```
-<TAB>-<TAB><filename><NUL>
```

**Parse strategy:**
```javascript
function parseNumstat(output) {
  return output
    .split('\0')
    .filter(Boolean)
    .map(entry => {
      const [add, del, path] = entry.split('\t');
      return {
        path,
        additions: add === '-' ? 0 : parseInt(add),
        deletions: del === '-' ? 0 : parseInt(del),
        binary: add === '-' && del === '-',
        total: add === '-' ? 0 : parseInt(add) + parseInt(del)
      };
    });
}
```

### File Listing

**Name-status format:**
```bash
git diff --staged --name-status -z
```

**Output format:**
```
<status><NUL><path><NUL>
```

**For renames:**
```
R<score><NUL><old-path><NUL><new-path><NUL>
```

**Parse strategy:**
```javascript
function parseNameStatus(output) {
  const entries = output.split('\0').filter(Boolean);
  const files = [];
  
  for (let i = 0; i < entries.length; i++) {
    const status = entries[i];
    
    if (status.startsWith('R')) {
      // Rename: next two entries are old and new paths
      const score = parseInt(status.substring(1));
      const oldPath = entries[++i];
      const newPath = entries[++i];
      files.push({ status: 'R', score, oldPath, newPath, path: newPath });
    } else if (status.startsWith('C')) {
      // Copy: next two entries are source and dest
      const score = parseInt(status.substring(1));
      const source = entries[++i];
      const dest = entries[++i];
      files.push({ status: 'C', score, source, dest, path: dest });
    } else {
      // Normal status: next entry is path
      const path = entries[++i];
      files.push({ status, path });
    }
  }
  
  return files;
}
```

### Diff Content

**Full diff with context:**
```bash
git diff --staged --unified=3 -z
```

**Why unified format:**
- Shows context around changes
- Easier to analyze change impact
- Standard format for tooling

**For line-by-line parsing:**
```bash
git diff --staged --unified=0 -z
```

**Parse strategy:**
```javascript
function parseDiff(output) {
  const files = [];
  let currentFile = null;
  
  for (const line of output.split('\n')) {
    if (line.startsWith('diff --git')) {
      if (currentFile) files.push(currentFile);
      const match = line.match(/b\/(.*)/);
      currentFile = { path: match[1], changes: [] };
    } else if (line.startsWith('@@')) {
      // Parse hunk header
      const match = line.match(/@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/);
      currentFile.changes.push({
        oldStart: parseInt(match[1]),
        oldLines: parseInt(match[2] || 1),
        newStart: parseInt(match[3]),
        newLines: parseInt(match[4] || 1)
      });
    }
  }
  
  if (currentFile) files.push(currentFile);
  return files;
}
```

### Branch Information

**Current branch:**
```bash
git rev-parse --abbrev-ref HEAD
```

**Returns:**
- Branch name (e.g., `feature/auth`)
- `HEAD` if detached

**Upstream branch:**
```bash
git rev-parse --abbrev-ref @{u} 2>/dev/null || true
```

**Returns:**
- Upstream name (e.g., `origin/main`)
- Empty if no upstream

**Ahead/behind count:**
```bash
git rev-list --left-right --count @{u}...HEAD 2>/dev/null || true
```

**Output format:**
```
<behind><TAB><ahead>
```

**Parse strategy:**
```javascript
function parseAheadBehind(output) {
  if (!output.trim()) return { ahead: 0, behind: 0 };
  
  const [behind, ahead] = output.split('\t').map(n => parseInt(n));
  return { ahead, behind };
}
```

### Commit History

**Structured format:**
```bash
git log --format='%H%x00%h%x00%s%x00%an%x00%ae%x00%at' -n 20 -z
```

**Format codes:**
- `%H` = full hash
- `%h` = short hash
- `%s` = subject
- `%an` = author name
- `%ae` = author email
- `%at` = author date (Unix timestamp)
- `%x00` = NUL separator
- `-z` = NUL record separator

**Parse strategy:**
```javascript
function parseLog(output) {
  return output
    .split('\0\0')
    .filter(Boolean)
    .map(entry => {
      const [hash, shortHash, subject, author, email, timestamp] = 
        entry.split('\0');
      return {
        hash,
        shortHash,
        subject,
        author,
        email,
        date: new Date(parseInt(timestamp) * 1000)
      };
    });
}
```

**Subject only (for pattern analysis):**
```bash
git log --format='%s' -100
```

**Parse strategy:**
```javascript
function analyzeCommitPatterns(output) {
  const subjects = output.split('\n').filter(Boolean);
  
  // Conventional commits analysis
  const conventionalPattern = /^(feat|fix|docs|style|refactor|perf|test|chore|ci|security|revert)(\(.+?\))?:/i;
  const conventional = subjects.filter(s => conventionalPattern.test(s));
  const conventionalRate = (conventional.length / subjects.length * 100).toFixed(0);
  
  // Extract scopes
  const scopes = conventional
    .map(s => {
      const match = s.match(/\((.+?)\)/);
      return match ? match[1] : null;
    })
    .filter(Boolean);
  
  const scopeFrequency = scopes.reduce((acc, scope) => {
    acc[scope] = (acc[scope] || 0) + 1;
    return acc;
  }, {});
  
  return {
    total: subjects.length,
    conventionalCommits: conventional.length,
    conventionalRate: parseInt(conventionalRate),
    commonScopes: Object.entries(scopeFrequency)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 10)
      .map(([scope, count]) => ({ scope, count }))
  };
}
```

### File Queries

**List untracked:**
```bash
git ls-files --others --exclude-standard -z
```

**List unmerged:**
```bash
git ls-files --unmerged -z
```

**Search for files:**
```bash
git ls-files 'pattern1' 'pattern2' -z
```

**Check for monorepo markers:**
```bash
git ls-files 'lerna.json' 'nx.json' 'pnpm-workspace.yaml' 'package.json'
```

### Pre-commit Hooks

**Get hooks directory:**
```bash
git rev-parse --git-path hooks
```

**Check for executable hook:**
```bash
test -x "$(git rev-parse --git-path hooks)/pre-commit" && echo "yes" || echo "no"
```

**Get commit template:**
```bash
git config commit.template 2>/dev/null || true
```

---

## Output Parsing

### Null-Delimited Format

**Why use null delimiter (`-z`):**
- Filenames can contain any character except NUL
- Spaces, newlines, tabs are valid in filenames
- Null is the only safe delimiter
- Enables reliable parsing

**Split strategy:**
```javascript
// Single-level split (files)
const files = output.split('\0').filter(Boolean);

// Two-level split (records then fields)
const records = output.split('\0\0').filter(Boolean);
const parsed = records.map(r => r.split('\0'));
```

### Tab-Delimited Format

**Used by numstat and rev-list:**
```javascript
const [field1, field2, field3] = line.split('\t');
```

**Handle missing fields:**
```javascript
const parts = line.split('\t');
const field1 = parts[0] || '';
const field2 = parts[1] || '';
```

### Porcelain v2 Format

**Field structure:**
```
<indicator> <field1> <field2> ... <path>
```

**Parse strategy:**
```javascript
function parsePorcelainLine(line) {
  const parts = line.split(' ');
  const indicator = parts[0];
  
  if (indicator === '#') {
    // Header line
    const type = parts[1];
    const key = parts[2];
    const value = parts.slice(3).join(' ');
    return { type: 'header', key, value };
  } else if (indicator === '1') {
    // Ordinary entry
    return {
      type: 'entry',
      xy: parts[1],
      path: parts[parts.length - 1]
    };
  } else if (indicator === '2') {
    // Rename/copy entry
    const paths = parts[parts.length - 1].split('\t');
    return {
      type: 'rename',
      xy: parts[1],
      score: parseInt(parts[8].substring(1)),
      oldPath: paths[0],
      newPath: paths[1]
    };
  }
}
```

---

## Performance Tips

### Minimize Command Calls

**Bad (3 calls):**
```bash
git diff --staged --name-only
git diff --staged --numstat
git diff --staged
```

**Good (1 call + parsing):**
```bash
git diff --staged --numstat -z
# Parse to get both file list and statistics
```

### Use Appropriate Depth

**Shallow log for patterns:**
```bash
git log --format='%s' -100
# Enough for pattern analysis
```

**Deep log when needed:**
```bash
git log --format='%s' -1000
# For comprehensive history analysis
```

### Cache Results

```javascript
class GitCache {
  constructor() {
    this.cache = new Map();
  }
  
  async getStatus() {
    if (!this.cache.has('status')) {
      const output = await exec('git status --porcelain=v2 -z');
      this.cache.set('status', parseStatus(output));
    }
    return this.cache.get('status');
  }
  
  invalidate(key) {
    if (key) {
      this.cache.delete(key);
    } else {
      this.cache.clear();
    }
  }
}
```

### Batch Operations

**Bad (N+1 queries):**
```bash
for file in files; do
  git log -1 --format='%s' -- "$file"
done
```

**Good (single query):**
```bash
git log --format='%H%x00%s' -100 --
# Filter in memory
```

---

## Error Handling

### Common Errors

**Not in git repository:**
```bash
git rev-parse --git-dir > /dev/null 2>&1 || {
  echo "Not a git repository"
  exit 1
}
```

**No commits yet:**
```bash
git log -1 2>/dev/null || {
  echo "Empty repository (no commits)"
}
```

**No upstream:**
```bash
git rev-parse --abbrev-ref @{u} 2>/dev/null || {
  echo "No upstream configured"
}
```

**Detached HEAD:**
```bash
branch=$(git rev-parse --abbrev-ref HEAD)
if [ "$branch" = "HEAD" ]; then
  echo "Detached HEAD state"
  commit=$(git rev-parse --short HEAD)
  echo "Currently at: $commit"
fi
```

### Defensive Patterns

**Always use `|| true` for optional commands:**
```bash
git rev-parse --abbrev-ref @{u} 2>/dev/null || true
git config commit.template 2>/dev/null || true
git log --format='%s' -100 2>/dev/null || true
```

**Check exit codes:**
```javascript
try {
  const { stdout, stderr, exitCode } = await exec(command);
  
  if (exitCode !== 0) {
    console.error(`Command failed: ${stderr}`);
    return null;
  }
  
  return stdout;
} catch (error) {
  console.error(`Command error: ${error.message}`);
  return null;
}
```

---

## Advanced Usage

### Custom Format Strings

**Create reusable formats:**
```bash
# Commit info with stats
git log --format='%H|%an|%ae|%at|%s' --numstat -10

# Parse:
# Line 1: hash|author|email|timestamp|subject
# Line 2-N: additions\tdeletions\tfilename
# (blank line between commits)
```

### Diff Filtering

**Only show certain file types:**
```bash
git diff --staged -- '*.ts' '*.tsx' '*.js'
```

**Exclude patterns:**
```bash
git diff --staged -- . ':!package-lock.json' ':!yarn.lock'
```

**Function context:**
```bash
git diff --staged --function-context
# Shows entire function containing changes
```

### Conflict Detection

**List conflicted files:**
```bash
git diff --name-only --diff-filter=U -z
```

**Check for conflict markers:**
```bash
git diff --check --staged 2>&1 | grep -i conflict
```

**Get conflict details:**
```bash
git ls-files --unmerged -z
```

**Parse unmerged:**
```javascript
function parseUnmerged(output) {
  const entries = output.split('\0').filter(Boolean);
  const files = new Map();
  
  for (let i = 0; i < entries.length; i += 4) {
    const [mode, hash, stage, path] = [
      entries[i],
      entries[i + 1],
      entries[i + 2],
      entries[i + 3]
    ];
    
    if (!files.has(path)) {
      files.set(path, { path, stages: {} });
    }
    
    files.get(path).stages[stage] = { mode, hash };
  }
  
  return Array.from(files.values());
}
```

### Submodule Handling

**Include submodule status:**
```bash
git status --porcelain=v2 --branch --untracked-files=all --ignore-submodules=none -z
```

**Detect submodule changes:**
```javascript
function hasSubmoduleChanges(status) {
  return status.split('\0').some(line => 
    line.startsWith('1 ') && line.includes(' S')
  );
}
```

### Performance Profiling

**Measure command time:**
```bash
time git status --porcelain=v2 -z
```

**Enable trace:**
```bash
GIT_TRACE=1 git status --porcelain=v2 -z
```

**Profile specific operation:**
```bash
GIT_TRACE_PERFORMANCE=1 git diff --staged --numstat -z
```

---

## Command Cheatsheet

**Repository state:**
```bash
git status --porcelain=v2 --branch --untracked-files=all -z
git rev-parse --abbrev-ref HEAD
git rev-parse --abbrev-ref @{u} 2>/dev/null || true
```

**Change analysis:**
```bash
git diff --staged --numstat -z
git diff --staged --name-status -z
git diff --numstat -z
```

**File listing:**
```bash
git ls-files --others --exclude-standard -z
git ls-files --unmerged -z
```

**History:**
```bash
git log --format='%H%x00%h%x00%s%x00%an%x00%ae%x00%at' -20 -z
git log --format='%s' -100
```

**Branch info:**
```bash
git rev-list --left-right --count @{u}...HEAD 2>/dev/null || true
```

**Configuration:**
```bash
git config commit.template 2>/dev/null || true
git rev-parse --git-path hooks
```

---

## Summary

**Key principles:**
- Use null-delimited format (`-z`) for reliable parsing
- Use porcelain v2 for stable machine-readable output
- Minimize command calls by parsing rich output
- Handle errors gracefully with `|| true` and exit codes
- Cache results when making multiple queries
- Use appropriate format strings for specific needs

**Remember:**
- Filenames can contain any character except NUL
- Always split on `\0` not `\n` when `-z` is used
- Porcelain formats are stable; plumbing is for scripts
- Test with edge cases (spaces, unicode, special chars in filenames)
