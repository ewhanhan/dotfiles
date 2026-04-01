# Validation Examples

Worked examples contrasting surface-level validation with rigorous validation. Each targets a specific anti-pattern from the Red Flags section.

## Example 1: "No Errors" Is Not Proof

**Scenario**: A function that formats currency values drops the cents for amounts over $999.

**Surface-level validation**:

```
> format_currency(1500.75)
"$1,500"     ← no error, but cents are missing
```

"The fix runs without errors." — This declares success based on the absence of failure.

**Rigorous validation**:

```
Before fix:  format_currency(1500.75) → "$1,500"      (missing .75)
After fix:   format_currency(1500.75) → "$1,500.75"   (correct)
Also checked: format_currency(999.99) → "$999.99"     (boundary — still works)
              format_currency(0.50)   → "$0.50"        (edge case)
```

The difference: checking the actual value against the expected value, not just whether the code ran without crashing.

## Example 2: Reasoning Instead of Running

**Scenario**: A regex for parsing semantic versions fails on pre-release tags like `1.2.3-rc1`.

**Surface-level validation**:
"The fix adds `-[a-zA-Z0-9.]+` to the regex pattern, which will match pre-release suffixes. The regex is now correct."

This is proofreading, not validation. The regex might still fail on `1.0.0-beta.1` or break on plain `1.0.0`.

**Rigorous validation**:

```
Before fix:  parse_version("1.2.3-rc1") → null
After fix:   parse_version("1.2.3-rc1") → {major: 1, minor: 2, patch: 3, pre: "rc1"}
Also tested: parse_version("1.0.0")     → {major: 1, minor: 0, patch: 0, pre: null}
             parse_version("2.0.0-beta.1") → {major: 2, minor: 0, patch: 0, pre: "beta.1"}
```

The difference: executing the code and reading the output rather than reasoning about pattern syntax.

## Example 3: Skipping Collateral Damage

**Scenario**: A date formatting function is fixed to handle timezone offsets, but the fix changes the return type from a plain string to an ISO-8601 formatted string.

**Surface-level validation**:

```
Before: format_date("2024-01-15T10:00:00Z") → error
After:  format_date("2024-01-15T10:00:00Z") → "2024-01-15T10:00:00.000Z"
```

"Fix verified — the function now handles timezone offsets." Validation stops here.

**Rigorous validation**:
Same before/after check, plus running the full test suite:

```
Ran test suite for date utilities: 11 pass, 1 FAIL
FAIL: test_display_date — format_date() now returns ISO-8601 instead of "January 15, 2024"
      Template rendering code expects the human-readable format for display
```

The difference: checking what else depends on the changed function, not just the reported case. The fix resolved the crash but broke the display format for existing callers.

## Example 4: Circular Validation

**Scenario**: An API endpoint returns `null` for the `created_at` field. The fix targets the JSON serialization logic, assuming the struct tags are wrong.

**Surface-level validation**:
Tests the serialization function directly with a manually-constructed struct:

```
serialize(event) → {"id": 1, "created_at": "2024-01-15T10:00:00Z"}
```

"Serialization works correctly now. Fix validated."

But the serialization was never the problem — the struct constructor was not populating `created_at` in the first place. Testing the serializer with a hand-built struct (where `created_at` is set) validates against the wrong assumption.

**Rigorous validation**:
Tests the actual endpoint — the context the user reported:

```
Before: GET /api/events/1 → {"id": 1, "created_at": null}
After:  GET /api/events/1 → {"id": 1, "created_at": "2024-01-15T10:00:00Z"}
```

Also checks: Where does `created_at` get set? Is it populated by the constructor, the database query, or middleware? Validate the data flow, not just the serialization step.

The difference: validating against the user's reported behavior (API response), not against the assumed bug location (serializer). The user said "the API returns null" — prove the API no longer returns null.
