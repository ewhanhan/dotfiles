# Shell Script Tests

Unit testing infrastructure for dotfiles using [Bats](https://bats-core.readthedocs.io/) (Bash Automated Testing System).

## Quick Start

Requirements and every runner option are in the header of `tests/run_tests.bash`.

```bash
./tests/run_tests.bash                          # Default unit-test run
./tests/run_tests.bash zsh/cpwd.bats            # One file or directory, relative to tests/
./tests/run_tests.bash --filter '<regex>' zsh/  # Other bats flags pass through
```

## Writing Tests

### Basic Test Structure

```bash
#!/usr/bin/env bats

load '../test_helper/bats_helper'

setup() {
  setup_test_tmpdir
  save_path
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

@test "descriptive test name" {
  run my_command arg1 arg2
  assert_success
  assert_output "expected output"
}
```

### Testing Zsh Functions

Zsh functions are tested via `zsh -c` subprocess to preserve Zsh-specific behavior:

```bash
@test "zsh function works" {
  run_zsh_function "cpwd"
  assert_success
}

@test "zsh function with custom setup" {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    source '${ZSH_FUNCTIONS_DIR}/my-function.zsh'
    my-function arg1
  "
  assert_success
}
```

## Helper Functions

`test_helper/bats_helper.bash` holds the shared helpers, grouped under `# === SECTION ===` headers, each with a comment and a `# Usage:` line. This README doesn't copy them, so it can't fall out of date; list them with:

```bash
grep -n '# Usage' tests/test_helper/bats_helper.bash
```

Hook tests run the hook under `run --separate-stderr` and check the verdict with `assert_decision`, so a hook that crashes can't pass as a decision.

## Bats Assertions (bats-assert)

```bash
# Exit status
assert_success              # Exit code 0
assert_failure              # Exit code != 0
assert_failure 2            # Exit code == 2

# Output matching
assert_output "exact"       # Exact match
assert_output --partial "x" # Contains substring
assert_output --regexp "^x" # Regex match
refute_output               # No output

# Line matching
assert_line "content"       # Any line matches
assert_line -n 0 "first"    # Specific line (0-indexed)
refute_line "content"       # No line matches

# Equality
assert_equal "expected" "$actual"
```

## Bats File Assertions (bats-file)

```bash
assert_exist "/path/to/file"
assert_file_exist "/path/to/file"
assert_dir_exist "/path/to/dir"
assert_symlink_to "/target" "/link"
```

## Directory Structure

```
tests/
├── run_tests.bash   # Test runner
├── README.md        # This file
├── test_helper/     # bats_helper.bash (shared helpers), integration_helper.bash
├── zsh/             # Zsh function tests
├── bin/             # ~/.local/bin script tests
├── hooks/           # Claude Code hook tests
├── scripts/         # chezmoi script tests
└── integration/     # System-state tests (run with --integration)
```

Bats and its libraries (bats-support, bats-assert, bats-file) come from Homebrew; the runner puts them on `BATS_LIB_PATH`.

## Resources

- [Bats Documentation](https://bats-core.readthedocs.io/)
- [bats-assert](https://github.com/bats-core/bats-assert)
- [bats-file](https://github.com/bats-core/bats-file)
