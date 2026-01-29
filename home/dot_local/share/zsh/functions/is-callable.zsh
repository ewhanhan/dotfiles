#
# is-callable - test if a name resolves to an executable entity
#
# Usage: is-callable <name>
#
# Returns 0 if <name> exists as a builtin, external command, function, or alias.
# Returns 1 otherwise.
#
# Example:
#   is-callable git && alias g=git
#

function is-callable {
  (($ + builtins[$1] || $ + commands[$1] || $ + functions[$1] || $ + aliases[$1]))
}
