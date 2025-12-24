/**
 * Claude Code UserPromptSubmit Hook: Skill Activation
 *
 * Matches user prompts against skill rules and outputs activation suggestions.
 * Exit codes: 0 = success (with or without output), 1 = error
 */

interface HookInput {
  session_id: string;
  transcript_path: string;
  cwd: string;
  permission_mode: string;
  prompt: string;
}

interface PromptTriggers {
  keywords?: string[];
  intentPatterns?: string[];
}

type Priority = "critical" | "high" | "medium" | "low";

interface SkillRule {
  type: "guardrail" | "domain";
  enforcement: "block" | "suggest" | "warn";
  priority: Priority;
  promptTriggers?: PromptTriggers;
}

interface SkillRules {
  version: string;
  skills: Record<string, SkillRule>;
}

interface MatchedSkill {
  name: string;
  matchType: "keyword" | "intent";
  config: SkillRule;
}

const PRIORITY_LABELS: Record<Priority, string> = {
  critical: "⚠️ CRITICAL SKILLS (REQUIRED):",
  high: "📚 RECOMMENDED SKILLS:",
  medium: "💡 SUGGESTED SKILLS:",
  low: "📌 OPTIONAL SKILLS:",
};

const PRIORITY_ORDER: Priority[] = ["critical", "high", "medium", "low"];

// ─────────────────────────────────────────────────────────────
// Validation Functions
// ─────────────────────────────────────────────────────────────

function isValidHookInput(data: unknown): data is HookInput {
  if (typeof data !== "object" || data === null) return false;
  const obj = data as Record<string, unknown>;
  return typeof obj.prompt === "string";
}

function isValidSkillRules(data: unknown): data is SkillRules {
  if (typeof data !== "object" || data === null) return false;
  const obj = data as Record<string, unknown>;
  return (
    typeof obj.version === "string" &&
    typeof obj.skills === "object" &&
    obj.skills !== null &&
    !Array.isArray(obj.skills)
  );
}

// ─────────────────────────────────────────────────────────────
// Matching Functions (with safe regex handling)
// ─────────────────────────────────────────────────────────────

function matchesKeywords(prompt: string, keywords: string[]): boolean {
  return keywords.some((kw) => prompt.includes(kw.toLowerCase()));
}

function matchesIntentPatterns(
  prompt: string,
  patterns: string[],
  skillName: string,
): boolean {
  return patterns.some((pattern) => {
    try {
      return new RegExp(pattern, "i").test(prompt);
    } catch (err) {
      console.error(
        `Warning: Invalid regex in skill '${skillName}': "${pattern}" - skipping`,
      );
      return false;
    }
  });
}

function findMatchingSkills(
  prompt: string,
  skills: Record<string, SkillRule>,
): MatchedSkill[] {
  const matched: MatchedSkill[] = [];

  for (const [skillName, config] of Object.entries(skills)) {
    const triggers = config.promptTriggers;
    if (!triggers) continue;

    // Keyword matching takes precedence over intent patterns
    if (triggers.keywords && matchesKeywords(prompt, triggers.keywords)) {
      matched.push({ name: skillName, matchType: "keyword", config });
      continue;
    }

    if (
      triggers.intentPatterns &&
      matchesIntentPatterns(prompt, triggers.intentPatterns, skillName)
    ) {
      matched.push({ name: skillName, matchType: "intent", config });
    }
  }

  return matched;
}

// ─────────────────────────────────────────────────────────────
// Output Formatting
// ─────────────────────────────────────────────────────────────

function formatOutput(matchedSkills: MatchedSkill[]): string {
  const lines = [
    "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━",
    "🎯 SKILL ACTIVATION CHECK",
    "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━",
    "",
  ];

  for (const priority of PRIORITY_ORDER) {
    const skillsAtPriority = matchedSkills.filter(
      (s) => s.config.priority === priority,
    );
    if (skillsAtPriority.length > 0) {
      lines.push(PRIORITY_LABELS[priority]);
      for (const skill of skillsAtPriority) {
        lines.push(`  → ${skill.name}`);
      }
      lines.push("");
    }
  }

  lines.push("ACTION: Use Skill tool BEFORE responding");
  lines.push("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");

  return lines.join("\n");
}

// ─────────────────────────────────────────────────────────────
// Main Entry Point
// ─────────────────────────────────────────────────────────────

async function main(): Promise<void> {
  // 1. Read and parse stdin
  let input: string;
  try {
    input = (await Bun.stdin.text()).trim();
  } catch (err) {
    console.error(
      `Failed to read stdin: ${err instanceof Error ? err.message : String(err)}`,
    );
    process.exit(1);
  }

  if (!input) {
    console.error("Empty input received");
    process.exit(1);
  }

  let data: unknown;
  try {
    data = JSON.parse(input);
  } catch (err) {
    console.error(
      `Failed to parse stdin JSON: ${err instanceof Error ? err.message : String(err)}`,
    );
    process.exit(1);
  }

  // 2. Validate input structure
  if (!isValidHookInput(data)) {
    console.error(
      `Invalid input: 'prompt' field required as string.\nReceived: ${JSON.stringify(data).slice(0, 200)}`,
    );
    process.exit(1);
  }

  const prompt = data.prompt.toLowerCase();

  // 3. Determine rules file path
  const homeDir = Bun.env.HOME;
  if (!homeDir) {
    // Cannot locate config without HOME - silent exit (not an error)
    process.exit(0);
  }

  const rulesPath = `${homeDir}/.claude/skills/skill-rules.json`;

  // 4. Check if rules file exists
  const rulesFile = Bun.file(rulesPath);
  if (!(await rulesFile.exists())) {
    // No rules configured - silent exit
    process.exit(0);
  }

  // 5. Load and validate rules
  let rulesData: unknown;
  try {
    rulesData = await rulesFile.json();
  } catch (err) {
    console.error(
      `Failed to parse ${rulesPath}: ${err instanceof Error ? err.message : String(err)}\nTip: Validate with 'jq . ${rulesPath}'`,
    );
    process.exit(1);
  }

  if (!isValidSkillRules(rulesData)) {
    console.error(
      `Invalid skill-rules.json: requires 'version' (string) and 'skills' (object).\nPath: ${rulesPath}`,
    );
    process.exit(1);
  }

  // 6. Find matches and output
  const matchedSkills = findMatchingSkills(prompt, rulesData.skills);

  if (matchedSkills.length > 0) {
    console.log(formatOutput(matchedSkills));
  }

  process.exit(0);
}

main();
