"""Tests for the JavaScript inside the commands that Claude runs."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

UNDEFINED = "oxlint(no-undef): 'nowhere' is not defined."

# Writes one line of code to a file.
WRITE = "cat >{} <<'EOF'\n{}\nEOF"


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("node -e 'nowhere()'", id="-e"),
        pytest.param('node --eval "nowhere()"', id="double quotes"),
        pytest.param("node -p 'nowhere'", id="-p"),
        pytest.param("node -pe 'nowhere'", id="-pe"),
        pytest.param("node -p -e 'nowhere'", id="-p -e"),
        pytest.param("node -e '\nnowhere()'", id="later line"),
        pytest.param("node -e '\"é✓\"; nowhere()'", id="not ASCII"),
        pytest.param("node <<'EOF'\nnowhere()\nEOF", id="heredoc"),
        pytest.param("node - a <<EOF\nnowhere()\nEOF", id="dash"),
        pytest.param("node <<<'nowhere()'", id="here-string"),
        pytest.param(
            "node --input-type module -r a -e 'nowhere()'", id="options"
        ),
        pytest.param("cd a && A=1 timeout 5 node -e 'nowhere()'"),
        pytest.param("mise exec node@24 -- node -e 'nowhere()'"),
        pytest.param("pnpm exec node -e 'nowhere()'", id="pnpm"),
        pytest.param("echo \"$(node -p 'nowhere')\"", id="nested"),
        pytest.param(WRITE.format("a.js", "nowhere()"), id=".js"),
        pytest.param(WRITE.format("a.mjs", "nowhere()"), id=".mjs"),
        pytest.param(WRITE.format("a.cjs", "nowhere()"), id=".cjs"),
        pytest.param(
            WRITE.format('"$D/a.mjs"', "nowhere()"),
            id="path in variable",
        ),
        pytest.param("cat <<'EOF' >a.js\nnowhere()\nEOF", id="heredoc first"),
        pytest.param(r'node -e "f(\"é\"); nowhere()"', id="escaped quotes"),
        pytest.param('node -e "f(1); \\\n  nowhere()"', id="joined line"),
        pytest.param(
            r"node -e 'f('\''a'\''); nowhere()'", id="quotes in quotes"
        ),
        pytest.param("node <<-EOF\n\t\tf(1);\n\t\tnowhere()\n\tEOF", id="tabs"),
        pytest.param(
            "node <<EOF\nf(\\`x\\`); nowhere()\nEOF", id="open heredoc"
        ),
        pytest.param(
            "node <<EOF\nf(1, \\\n  nowhere())\nEOF", id="joined heredoc"
        ),
    ],
)
def test_finds_the_code(hook: Hook, command: str) -> None:
    before = command.partition("nowhere")[0].split("\n")
    position = f"{len(before)}:{len(before[-1]) + 1}"
    denial = hook.send_command(command).denial()
    assert f"{UNDEFINED} [line {position}]" in denial


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("ls -la", id="no JavaScript"),
        pytest.param("node app.js -e 'nowhere()'", id="file"),
        pytest.param("node --version", id="no code"),
        pytest.param("node -e ''", id="empty code"),
        pytest.param("node -e", id="missing code"),
        pytest.param("grep node -e 'nowhere()'", id="node as a word"),
        pytest.param("pnpm add node -e 'nowhere()'", id="pnpm add"),
        pytest.param('node -e "nowhere($A)"', id="variable in code"),
        pytest.param("node <<EOF\nnowhere($A)\nEOF", id="in heredoc"),
        pytest.param("node -e 'unclosed", id="shell syntax error"),
        pytest.param(WRITE.format("a.txt", "nowhere()"), id="other file"),
        pytest.param(WRITE.format("a.js.map", "{"), id="other suffix"),
        pytest.param("cat >>a.js <<'EOF'\nnowhere()\nEOF", id="part of a file"),
        pytest.param(
            "python3 - >a.js <<'EOF'\nprint('x') if x else y\nEOF",
            id="output of a program",
        ),
        pytest.param("cat a.js <<'EOF'\nnowhere()\nEOF", id="reads a file"),
    ],
)
def test_ignores(hook: Hook, command: str) -> None:
    hook.send_command(command).assert_silent()


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("node -e 'const n: number = 1; f(n);' ", id="-e"),
        pytest.param("node -p 'const n: number = 1; f(n)'", id="-p"),
        pytest.param(
            "node <<'EOF'\nconst n: number = 1; f(n);\nEOF", id="stdin"
        ),
    ],
)
def test_node_runs_typescript_that_is_not_in_a_file(
    hook: Hook, command: str
) -> None:
    code = "function f(a: number) { return a; } const n: number"
    command = command.replace("const n: number", code)
    hook.send_command(command).assert_silent()


def test_node_does_not_run_typescript_in_a_js_file(hook: Hook) -> None:
    command = WRITE.format("a.js", "const n: number = 1;")
    assert "oxlint(syntax)" in hook.send_command(command).denial()


def test_modules_are_variables_only_for_options(hook: Hook) -> None:
    """Node defines `fs` for -e and -p, but not for its standard input."""
    hook.send_command("node -e 'fs.statSync(\"a\")'").assert_silent()
    hook.send_command("node -p 'fs.statSync(\"a\")'").assert_silent()
    denial = hook.send_command("node <<'EOF'\nfs.statSync('a')\nEOF").denial()
    assert "'fs' is not defined" in denial


def test_reports_every_snippet_of_a_command(hook: Hook) -> None:
    first = WRITE.format("a.mjs", "one()")
    denial = hook.send_command(f"{first}\nnode -e 'two()'").denial()
    assert "'one' is not defined. [line 2:1]" in denial
    assert "'two' is not defined. [line 4:10]" in denial


def test_half_of_an_emoji_does_not_stop_the_check(hook: Hook) -> None:
    denial = hook.send_command("node -e 'f(\"\ud83d\"); nowhere()'").denial()
    assert f"{UNDEFINED} [line 1:18]" in denial
