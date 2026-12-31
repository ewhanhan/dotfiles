# Shell Script Tests

Unit testing infrastructure for dotfiles using [Bats](https://bats-core.readthedocs.io/) (Bash Automated Testing System).

## Quick Start

Requirements and every runner option are in the header of `tests/run_tests.bash`.

```bash
./tests/run_tests.bash                          # Default unit-test run
./tests/run_tests.bash unit/zsh/cpwd.bats            # One file or directory, relative to tests/
./tests/run_tests.bash --filter '<regex>' unit/zsh  # Other bats flags pass through
```

## Testing a Fresh Install

Two tests install a snapshot of the working tree, uncommitted changes included, on an empty machine:

| | `unit/home/fresh-install.bats` | `run_container_test.bash` |
|---|---|---|
| Machine | Temporary `HOME` and a minimal `PATH`, as Linux and as macOS | Bare Ubuntu container |
| Kind | Permanent | Permanent, and ephemeral through `install.sh` |
| Homebrew and mise | Fake | Real |
| External repositories | Left out | Cloned |
| CI | Every push that touches `home/` or `tests/`, on Linux. Nightly on macOS | Nightly, and when something it covers changes |

Both install this repository from a local copy, not from GitHub. Neither installs casks or App Store apps, so check those on a Mac.

## Writing Tests

### Basic Test Structure

```bash
#!/usr/bin/env bats

setup() {
  bats_load_library common

  require_commands jq
  create_mock_script pbcopy 'cat >/dev/null'
}

@test "descriptive test name" {
  run my_command arg1 arg2 "${TEST_TMPDIR}/out"
  assert_success
  assert_output "expected output"
}
```

Load libraries in `setup`, not at the top of the file. When a library then fails to load, Bats names the test file and line, and the other files still run. A `setup_file` that uses a library has to load it too.

`common` sets `TEST_TMPDIR` to the test's own directory, which Bats creates and removes, so a test needs no teardown for files it writes there. Each test runs in its own process, so a changed `PATH` or variable ends with the test.

A unit test fails when a tool it needs is missing (`require_commands`); a skipped test counts as a pass, so skipping would hide that nothing ran. Integration tests skip when the thing they check is legitimately absent from this machine.

Write assertions with bats-assert, or end a bare `[[ ... ]]` with `|| fail "<what went wrong>"`. On bash older than 4.1, a failing `[[ ]]` in the middle of a test does not stop it.

### Testing Zsh Functions

Zsh functions are tested via `zsh -c` subprocess to preserve Zsh-specific behavior:

```bash
@test "zsh function works" {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    source '${ZSH_FUNCTIONS_DIR}/my-function.zsh'
    my-function arg1
  "
  assert_success
}
```

## Helper Functions

Each folder in `test_helper/` is a library that a test file loads by name. Load `common` first; the others build on it.

| Library | For |
|---|---|
| `common` | bats-assert and friends, repo paths, `TEST_TMPDIR`, `use_throwaway_home`, `require_commands`, `create_mock_script` |
| `chezmoi` | rendering a `.chezmoiscripts` template into a runnable script, snapshotting the working tree |
| `tty` | running a command on a pseudo-terminal or with default SIGINT |
| `shell-env` | reading the deployed zsh environment (integration tests) |

Every helper has a comment and a `# Usage:` line. This README doesn't copy them, so it can't fall out of date; list them with:

```bash
grep -n '# Usage' tests/test_helper/*/load.bash
```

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
assert_equal "$actual" "expected"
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
├── run_container_test.bash # Real installs in containers
├── container/       # What run_container_test.bash builds and runs
├── README.md        # This file
├── test_helper/     # Helper libraries, one folder each, loaded with bats_load_library
├── unit/            # Hermetic tests; each folder is named after the source it covers
│   ├── bin/             # home/dot_local/bin scripts
│   ├── zsh/             # zsh functions and completions
│   ├── hooks/           # Claude Code hooks
│   ├── ccstatusline/    # the status line script
│   ├── chezmoi/         # machine types: the config, ignore and externals templates
│   ├── chezmoiscripts/  # home/.chezmoiscripts
│   ├── chezmoitemplates/ # home/.chezmoitemplates
│   ├── git/             # the git config template
│   ├── home/            # a first install of all of home/
│   ├── ast-grep/        # the ast-grep rules
│   ├── run_tests.bats   # the test runner
│   └── test_helper/     # the helper libraries themselves
└── integration/     # Tests of this machine's deployed state (run with --integration)
```

Bats and its libraries (bats-support, bats-assert, bats-file) come from Homebrew, or from `/usr/lib/bats`, where Linux packages install; the runner puts both on `BATS_LIB_PATH`. The tests need bats-assert 2.2.0 or later. Ubuntu 24.04 packages an older one without `assert_stderr`, so link npm's there instead.

## Resources

- [Bats Documentation](https://bats-core.readthedocs.io/)
- [bats-assert](https://github.com/bats-core/bats-assert)
- [bats-file](https://github.com/bats-core/bats-file)
