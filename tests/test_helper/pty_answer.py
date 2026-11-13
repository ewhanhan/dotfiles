"""Run a command on a pseudo-terminal and answer its prompts in order.

Usage: pty_answer.py [--answer TEXT]... [--prompt REGEX] [--timeout SECONDS] -- CMD [ARG...]

A prompt is output matching REGEX at its end (default: text ending in "] ",
as in "[y/N/a] "). Each prompt takes the next --answer plus a newline.

Output is the command's stdout and stderr merged, carriage returns removed.
The exit status is the command's, with a signal death reported as 128 + the
signal number, as a shell does. The helper's own failures use distinct codes:

    2   bad arguments (usage message on stderr)
    98  the command went quiet for longer than --timeout
    99  the command prompted with no answer left

Both of the last two kill the command and append a marker line that includes
the tail of its output, so a test cannot pass by asking more than it expects.
"""

import argparse
import errno
import os
import pty
import re
import select
import sys

DEFAULT_PROMPT = r"\] $"
DEFAULT_TIMEOUT_SECONDS = 30.0
TAIL_BYTES = 200
EXIT_USAGE = 2
EXIT_TIMEOUT = 98
EXIT_UNEXPECTED_PROMPT = 99
EXIT_NOT_EXECUTABLE = 126
EXIT_NOT_FOUND = 127


def split_command(argv):
    """Split argv at the first "--" into helper options and the command."""
    if "--" not in argv:
        raise ValueError('missing "--" before the command')
    index = argv.index("--")
    command = argv[index + 1 :]
    if not command:
        raise ValueError('missing command after "--"')
    return argv[:index], command


def parse_options(option_args):
    parser = argparse.ArgumentParser(
        prog="pty_answer.py",
        usage="%(prog)s [--answer TEXT]... [--prompt REGEX] "
        "[--timeout SECONDS] -- CMD [ARG...]",
        add_help=False,
    )
    parser.add_argument("--answer", action="append", default=[])
    parser.add_argument("--prompt", default=DEFAULT_PROMPT)
    parser.add_argument("--timeout", type=float, default=DEFAULT_TIMEOUT_SECONDS)
    options = parser.parse_args(option_args)
    options.prompt = re.compile(options.prompt.encode())
    return options


def prompt_pending(pending, prompt):
    return prompt.search(pending) is not None


def exit_code_from_status(status):
    code = os.waitstatus_to_exitcode(status)
    return code if code >= 0 else 128 - code


def clean(output):
    return output.replace(b"\r", b"")


def tail(output):
    return clean(output)[-TAIL_BYTES:].decode(errors="replace")


def run_child(command):
    try:
        os.execvp(command[0], command)
    except OSError as error:
        sys.stderr.write(f"{command[0]}: {error.strerror}\n")
        sys.stderr.flush()
        os._exit(EXIT_NOT_FOUND if error.errno == errno.ENOENT else EXIT_NOT_EXECUTABLE)


def fail_and_kill(pid, out, marker, code):
    os.kill(pid, 9)
    os.waitpid(pid, 0)
    sys.stdout.buffer.write(clean(out))
    sys.stdout.write(f"\n<<{marker}; last output: {tail(out)!r}>>\n")
    return code


def converse(pid, fd, options):
    answers = list(options.answer)
    out = b""
    pending = b""
    while True:
        ready, _, _ = select.select([fd], [], [], options.timeout)
        if not ready:
            return fail_and_kill(
                pid, out, f"TIMEOUT after {options.timeout:g}s", EXIT_TIMEOUT
            )
        try:
            data = os.read(fd, 4096)
        except OSError as error:
            # Linux reports the end of a pty as EIO; anything else is a real fault
            if error.errno != errno.EIO:
                raise
            break
        if not data:
            break
        out += data
        pending += data
        if prompt_pending(pending, options.prompt):
            if not answers:
                return fail_and_kill(
                    pid, out, "UNEXPECTED PROMPT", EXIT_UNEXPECTED_PROMPT
                )
            try:
                os.write(fd, answers.pop(0).encode() + b"\n")
            except OSError as error:
                # The command already exited; its status is read below
                if error.errno != errno.EIO:
                    raise
            pending = b""

    _, status = os.waitpid(pid, 0)
    sys.stdout.buffer.write(clean(out))
    return exit_code_from_status(status)


def main(argv):
    try:
        option_args, command = split_command(argv)
        options = parse_options(option_args)
    except ValueError as error:
        sys.stderr.write(f"pty_answer.py: {error}\n")
        return EXIT_USAGE
    except SystemExit:
        return EXIT_USAGE

    pid, fd = pty.fork()
    if pid == 0:
        run_child(command)
    code = converse(pid, fd, options)
    sys.stdout.flush()
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
