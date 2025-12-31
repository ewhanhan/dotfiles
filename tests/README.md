# Shell Script Tests

Unit testing infrastructure for dotfiles using [Bats](https://bats-core.readthedocs.io/) (Bash Automated Testing System).

## Quick Start

```bash
# Initialize submodules (first time only)
git submodule update --init --recursive

# Run all tests (recommended - sets BATS_LIB_PATH automatically)
./tests/run_tests.bash

# Run specific tests via runner
./tests/run_tests.bash zsh/
./tests/run_tests.bash zsh/cpwd.bats

# Run bats directly (requires BATS_LIB_PATH)
export BATS_LIB_PATH="$PWD/tests/test_helper"
./tests/bats/bin/bats tests/zsh/cpwd.bats
./tests/bats/bin/bats --filter "builtin" tests/zsh/
./tests/bats/bin/bats -j 4 tests/zsh/  # Parallel execution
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
  run_zsh_function "is-callable" "ls"
  assert_success
}

@test "zsh function with custom setup" {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    source '${ZSH_FUNCTIONS_DIR}/my-function'
    my-function arg1
  "
  assert_success
}
```

## Helper Functions

### Test Isolation

| Function              | Description                           |
| --------------------- | ------------------------------------- |
| `setup_test_tmpdir`   | Creates `$TEST_TMPDIR` for test files |
| `cleanup_test_tmpdir` | Removes `$TEST_TMPDIR`                |
| `save_path`           | Saves current `$PATH`                 |
| `restore_path`        | Restores saved `$PATH`                |

### Zsh Execution

| Function                         | Description                     |
| -------------------------------- | ------------------------------- |
| `run_zsh_function <name> [args]` | Run zsh function via subprocess |
| `run_zsh '<code>'`               | Run arbitrary zsh code          |

### Command Mocking

| Function                                     | Description                     |
| -------------------------------------------- | ------------------------------- |
| `create_mock_script <name> <body>`           | Creates mock command in `$PATH` |
| `create_logging_mock <name> <exit> [output]` | Mock that logs calls            |
| `get_mock_log <name>`                        | Get mock invocation log         |

### File Creation

| Function                         | Description                    |
| -------------------------------- | ------------------------------ |
| `create_file <path> <content>`   | Creates file in `$TEST_TMPDIR` |
| `touch_file <path>`              | Creates empty file             |
| `create_symlink <target> <link>` | Creates symlink                |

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
├── run_tests.bash              # Test runner
├── README.md                   # This file
├── bats/                       # Bats test framework (submodule)
├── test_helper/
│   ├── bats_helper.bash        # Custom test utilities
│   ├── bats-support/           # Bats support library (submodule)
│   ├── bats-assert/            # Bats assertions (submodule)
│   └── bats-file/              # Bats file assertions (submodule)
├── zsh/                        # Zsh function tests
│   ├── cpwd.bats
│   └── is_callable.bats
└── bin/                        # Bin script tests (future)
```

## Resources

- [Bats Documentation](https://bats-core.readthedocs.io/)
- [bats-assert](https://github.com/bats-core/bats-assert)
- [bats-file](https://github.com/bats-core/bats-file)
