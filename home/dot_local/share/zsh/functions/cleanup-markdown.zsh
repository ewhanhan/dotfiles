#
# cleanup-markdown - extract and clean markdown from a web page
#
# Usage: cleanup-markdown [--raw] <url> [output-file]
#
# Converts a URL to markdown via markitdown, optionally formats with prettier
# and markdownlint, then uses Claude to clean up conversion artifacts.
# If an output file is given, the cleaned markdown is written there.
#
# Options:
#   --raw   Skip Claude cleanup, output only preprocessed markdown
#
# Examples:
#   cleanup-markdown https://example.com/article
#   cleanup-markdown https://example.com/article article.md
#   cleanup-markdown --raw https://example.com/article
#

function cleanup-markdown {
  emulate -L zsh

  local -a rawflag
  zparseopts -D -E -F -- -raw=rawflag || return 1

  if (( $# < 1 || $# > 2 )); then
    echo 'Usage: cleanup-markdown [--raw] <url> [output-file]' >&2
    return 1
  fi

  local url=${1} outfile=${2} raw lint_output=""

  if (( ! ${+commands[uvx]} )); then
    echo "cleanup-markdown: uvx not found (install uv: https://docs.astral.sh/uv/)" >&2
    return 1
  fi

  raw=$(uvx markitdown "${url}" 2>/dev/null) || { echo "markitdown failed" >&2; return 1; }

  if (( ${+commands[prettier]} )); then
    raw=$(printf '%s\n' "${raw}" | prettier --parser markdown --prose-wrap always 2>/dev/null)
  fi

  if (( ${+commands[markdownlint-cli2]} )); then
    local tmpfile
    tmpfile=$(mktemp)
    printf '%s\n' "${raw}" > "${tmpfile}"
    lint_output=$(markdownlint-cli2 --fix "${tmpfile}" 2>&1 | sed "s|${tmpfile}|input.md|g")
    raw=$(<"${tmpfile}")
    rm -f "${tmpfile}"
  fi

  if (( ${+commands[claude]} )) && [[ -z ${rawflag} ]]; then
    local preprocess=""
    if (( ${+commands[prettier]} )); then
      preprocess="prettier"
    fi
    if (( ${+commands[markdownlint-cli2]} )); then
      preprocess="${preprocess:+${preprocess} and }markdownlint --fix"
    fi

    local context="This markdown was extracted from a web page using markitdown and contains conversion artifacts."
    if [[ -n ${preprocess} ]]; then
      context="${context} It has been pre-formatted with ${preprocess}."
    fi

    local claude_input
    if [[ -n ${lint_output} ]]; then
      claude_input=$(printf '%s\n\n---\nMarkdownlint errors (unfixed):\n%s' "${raw}" "${lint_output}")
    else
      claude_input=${raw}
    fi

    raw=$(printf '%s\n' "${claude_input}" | claude -p \
      --append-system-prompt "You are a markdown cleanup specialist. Output raw markdown with no code fences or preamble. After the cleaned markdown, output the exact line <!--SUMMARY--> followed by a 2-3 sentence summary of changes. Always preserve code blocks, technical content, and informational links. When uncertain whether content is boilerplate or substantive, keep it." \
      "${context}
The cleaned output will be saved as a reference document for human reading.
Clean it up:
- Strip page chrome (skip-to-content links, nav bars, cookie banners, footer link lists, breadcrumbs), preserving all article content
- Replace broken anchor links (fragment targets like #start-of-content that don't exist in the document) with plain text
- Fix heading hierarchy to proper h1 > h2 > h3 nesting
- Fix broken tables and lists, preserving their data
- Address remaining markdownlint errors after the --- separator using the line numbers and rule names to locate specific lines
Output the cleaned markdown, then on its own line <!--SUMMARY-->, then a 2-3 sentence summary of changes." \
      --model haiku) || return 1

    local summary="${raw##*<!--SUMMARY-->}"
    raw="${raw%%<!--SUMMARY-->*}"

    if [[ -n ${summary} ]]; then
      printf '%s\n' "${summary}" >&2
    fi
  fi

  if [[ -n ${outfile} ]]; then
    mkdir -p "${outfile:h}"
    printf '%s\n' "${raw}" > "${outfile}" && echo "Written to ${outfile}"
  else
    printf '%s\n' "${raw}"
  fi
}
