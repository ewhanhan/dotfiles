# Shell Script Tests

Unit testing infrastructure for dotfiles shell scripts using [shUnit2](https://github.com/kward/shunit2).

## Quick Start

```bash
# Install shunit2
brew install shunit2

# Run all tests
./tests/run_tests.bash

# Run specific tests
./tests/run_tests.bash "bin/*"    # Only bin/ tests
./tests/run_tests.bash "zsh/*"    # Only zsh/ tests
```

## Writing Tests

### Bash Tests

Place in `tests/bin/` with `*_test.bash` suffix:

```bash
#!/usr/bin/env bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../helpers/test_helper.bash"

setUp() { setup_test_tmpdir; save_path; }
tearDown() { restore_path; cleanup_test_tmpdir; }

testMyFunction() {
  run_cmd "${DOTFILES_DIR}/bin/.local/bin/my-script" --help
  assertEquals "0" "${CMD_EXIT_CODE}"
  assertContains "${CMD_OUTPUT}" "Usage:"
}

source "${SHUNIT2_PATH}"
```

### Zsh Tests

Place in `tests/zsh/` with `*_test.zsh` suffix:

```zsh
#!/usr/bin/env zsh
SHUNIT_PARENT="$0"                    # Required for zsh
SCRIPT_DIR="${0:A:h}"
source "${SCRIPT_DIR}/../helpers/test_helper.zsh"

setUp() { setup_test_tmpdir; save_path; }
tearDown() { restore_path; cleanup_test_tmpdir; }

testIsCallable() {
  source "${DOTFILES_DIR}/zsh/.zsh/functions/is-callable"
  is-callable ls
  assertEquals "0" "$?"
}

source "${SHUNIT2_PATH}"
```

## Helper Functions

### Test Isolation

| Function              | Description                           |
| --------------------- | ------------------------------------- |
| `setup_test_tmpdir`   | Creates `$TEST_TMPDIR` for test files |
| `cleanup_test_tmpdir` | Removes `$TEST_TMPDIR`                |
| `save_path`           | Saves current `$PATH`                 |
| `restore_path`        | Restores saved `$PATH`                |

### Command Mocking

| Function                                     | Description                     |
| -------------------------------------------- | ------------------------------- |
| `create_mock_script <name> <body>`           | Creates mock command in `$PATH` |
| `create_logging_mock <name> <exit> [output]` | Mock that logs calls            |

### Assertions

| Function                             | Description                                 |
| ------------------------------------ | ------------------------------------------- |
| `run_cmd <cmd> [args]`               | Captures `$CMD_OUTPUT` and `$CMD_EXIT_CODE` |
| `assert_exit_code <code> <cmd>`      | Asserts exit code                           |
| `assert_output_contains <str> <cmd>` | Asserts output substring                    |

### File Creation

| Function                         | Description                    |
| -------------------------------- | ------------------------------ |
| `create_file <path> <content>`   | Creates file in `$TEST_TMPDIR` |
| `touch_file <path>`              | Creates empty file             |
| `create_symlink <target> <link>` | Creates symlink                |

## shUnit2 Reference

```bash
# Assertions
assertEquals [msg] expected actual
assertContains [msg] container content
assertTrue [msg] condition
assertNull [msg] value

# Lifecycle
oneTimeSetUp()      # Before all tests
setUp()             # Before each test
tearDown()          # After each test
oneTimeTearDown()   # After all tests
```

## Documentation

- [shUnit2 GitHub](https://github.com/kward/shunit2)
- [shUnit2 API Reference](https://github.com/kward/shunit2#asserts)
