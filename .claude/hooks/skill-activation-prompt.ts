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

// Priority order defines both the type and iteration order (highest → lowest)
const PRIORITY_ORDER = ['critical', 'high', 'medium', 'low'] as const;
type Priority = (typeof PRIORITY_ORDER)[number];

type SkillType = 'guardrail' | 'domain';
type Enforcement = 'block' | 'suggest' | 'warn';
type MatchType = 'keyword' | 'intent';

interface SkillRule {
  type: SkillType;
  enforcement: Enforcement;
  priority: Priority;
  promptTriggers?: PromptTriggers;
}

interface SkillRules {
  version: string;
  skills: Record<string, SkillRule>;
}

interface MatchedSkill {
  name: string;
  matchType: MatchType;
  config: SkillRule;
}

const PRIORITY_LABELS: Record<Priority, string> = {
  critical: '⚠️ CRITICAL SKILLS (REQUIRED):',
  high: '📚 RECOMMENDED SKILLS:',
  medium: '💡 SUGGESTED SKILLS:',
  low: '📌 OPTIONAL SKILLS:',
};

// ─────────────────────────────────────────────────────────────
// Utility Functions
// ─────────────────────────────────────────────────────────────

function getErrorMessage(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

// ─────────────────────────────────────────────────────────────
// Validation Functions
// ─────────────────────────────────────────────────────────────

function isValidHookInput(data: unknown): data is HookInput {
  if (typeof data !== 'object' || data === null) return false;
  const obj = data as Record<string, unknown>;
  return typeof obj.prompt === 'string';
}

function isValidSkillRules(data: unknown): data is SkillRules {
  if (typeof data !== 'object' || data === null) return false;
  const obj = data as Record<string, unknown>;
  return (
    typeof obj.version === 'string' &&
    typeof obj.skills === 'object' &&
    obj.skills !== null &&
    !Array.isArray(obj.skills)
  );
}

// ─────────────────────────────────────────────────────────────
// Matching Functions (with safe regex handling)
// ─────────────────────────────────────────────────────────────

function matchesKeywords(prompt: string, keywords: readonly string[]): boolean {
  return keywords.some(kw => prompt.includes(kw.toLowerCase()));
}

function matchesIntentPatterns(
  prompt: string,
  patterns: readonly string[],
  skillName: string,
): boolean {
  return patterns.some(pattern => {
    try {
      return new RegExp(pattern, 'i').test(prompt);
    } catch (err) {
      console.error(
        `Warning: Invalid regex in skill '${skillName}': '${pattern}' - skipping`,
      );
      return false;
    }
  });
}

function findMatchingSkills(
  prompt: string,
  skills: Readonly<Record<string, SkillRule>>,
): readonly MatchedSkill[] {
  const matched: MatchedSkill[] = [];

  for (const [skillName, config] of Object.entries(skills)) {
    const triggers = config.promptTriggers;
    if (!triggers) continue;

    // Keyword matching takes precedence over intent patterns
    if (triggers.keywords && matchesKeywords(prompt, triggers.keywords)) {
      matched.push({ name: skillName, matchType: 'keyword', config });
      continue;
    }

    if (
      triggers.intentPatterns &&
      matchesIntentPatterns(prompt, triggers.intentPatterns, skillName)
    ) {
      matched.push({ name: skillName, matchType: 'intent', config });
    }
  }

  return matched;
}

// ─────────────────────────────────────────────────────────────
// Output Formatting
// ─────────────────────────────────────────────────────────────

function formatOutput(matchedSkills: readonly MatchedSkill[]): string {
  const lines = [
    '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━',
    '🎯 SKILL ACTIVATION CHECK',
    '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━',
    '',
  ];

  for (const priority of PRIORITY_ORDER) {
    const skillsAtPriority = matchedSkills.filter(
      s => s.config.priority === priority,
    );
    if (skillsAtPriority.length > 0) {
      lines.push(PRIORITY_LABELS[priority]);
      for (const skill of skillsAtPriority) {
        lines.push(`  → ${skill.name}`);
      }
      lines.push('');
    }
  }

  lines.push('ACTION: Use Skill tool BEFORE responding');
  lines.push('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

  return lines.join('\n');
}

// ─────────────────────────────────────────────────────────────
// Rules Loading Functions
// ─────────────────────────────────────────────────────────────

type LoadResult =
  | { status: 'success'; rules: SkillRules }
  | { status: 'not_found' }
  | { status: 'error'; error: string };

interface LayeredRulesResult {
  rules: SkillRules | null;
  errors: string[];
}

async function loadSkillRulesFromFile(path: string): Promise<LoadResult> {
  const file = Bun.file(path);

  if (!(await file.exists())) {
    return { status: 'not_found' };
  }

  let data: unknown;
  try {
    data = await file.json();
  } catch (err) {
    return {
      status: 'error',
      error: `Failed to parse ${path}: ${getErrorMessage(err)}\nTip: Validate with 'jq . ${path}'`,
    };
  }

  if (!isValidSkillRules(data)) {
    return {
      status: 'error',
      error: `Invalid skill-rules.json: requires 'version' (string) and 'skills' (object).\nPath: ${path}`,
    };
  }

  return { status: 'success', rules: data };
}

function mergeSkillRules(base: SkillRules, overlay: SkillRules): SkillRules {
  return {
    version: overlay.version,
    skills: { ...base.skills, ...overlay.skills },
  };
}

async function loadLayeredRules(): Promise<LayeredRulesResult> {
  const errors: string[] = [];

  const homeDir = Bun.env.HOME;
  if (!homeDir) {
    return { rules: null, errors: [] };
  }

  // Determine paths (env vars for testing, defaults for production)
  const userPath =
    Bun.env.SKILL_RULES_USER_PATH ??
    `${homeDir}/.claude/skills/skill-rules.json`;
  const projectDir = Bun.env.CLAUDE_PROJECT_DIR;
  const projectPath =
    Bun.env.SKILL_RULES_PROJECT_PATH ??
    (projectDir ? `${projectDir}/.claude/skills/skill-rules.json` : null);

  // Load user rules (base layer)
  const userResult = await loadSkillRulesFromFile(userPath);
  if (userResult.status === 'error') {
    errors.push(userResult.error);
  }

  // Load project rules (overlay layer) if project directory is set
  let projectResult: LoadResult = { status: 'not_found' };
  if (projectPath) {
    projectResult = await loadSkillRulesFromFile(projectPath);
    if (projectResult.status === 'error') {
      errors.push(projectResult.error);
    }
  }

  // Merge rules: project overrides user
  if (userResult.status === 'success' && projectResult.status === 'success') {
    return {
      rules: mergeSkillRules(userResult.rules, projectResult.rules),
      errors,
    };
  }

  // Return whichever is available
  const rules =
    projectResult.status === 'success' ? projectResult.rules
    : userResult.status === 'success' ? userResult.rules
    : null;

  return { rules, errors };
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
    console.error(`Failed to read stdin: ${getErrorMessage(err)}`);
    process.exit(1);
  }

  if (!input) {
    console.error('Empty input received');
    process.exit(1);
  }

  let data: unknown;
  try {
    data = JSON.parse(input);
  } catch (err) {
    console.error(`Failed to parse stdin JSON: ${getErrorMessage(err)}`);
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

  // 3. Load layered rules (user + project)
  const { rules, errors } = await loadLayeredRules();

  // Report any errors to stderr
  for (const error of errors) {
    console.error(error);
  }

  // Exit with error if we had parsing errors
  if (errors.length > 0) {
    process.exit(1);
  }

  // No rules found - silent exit
  if (!rules) {
    process.exit(0);
  }

  // 4. Find matches and output
  const matchedSkills = findMatchingSkills(prompt, rules.skills);

  if (matchedSkills.length > 0) {
    console.log(formatOutput(matchedSkills));
  }

  process.exit(0);
}

main();
