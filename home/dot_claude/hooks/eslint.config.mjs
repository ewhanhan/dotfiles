// Build-time only, like package.json/tsconfig.json — withheld from the target
// via .chezmoiignore.tmpl. Requires typescript <6.1: typescript-eslint's parser
// hard-errors under TS 7 (the Go compiler drops the JS API it depends on).
import js from '@eslint/js';
import tseslint from 'typescript-eslint';
import unicorn from 'eslint-plugin-unicorn';
import regexp from 'eslint-plugin-regexp';
import prettier from 'eslint-config-prettier';

export default tseslint.config(
  { ignores: ['lint-shell/', 'validate-agent-prompt/'] }, // Python, with their own linters
  js.configs.recommended,
  tseslint.configs.strictTypeChecked,
  tseslint.configs.stylisticTypeChecked,
  unicorn.configs.recommended,
  regexp.configs['flat/recommended'],
  {
    languageOptions: {
      parserOptions: {
        projectService: true,
        tsconfigRootDir: import.meta.dirname,
      },
    },
    rules: {
      // CLI hook scripts: exit codes and short lexer names (src, i, prevSig)
      // are deliberate; nested-loop breaks are the natural scanner idiom.
      'unicorn/no-process-exit': 'off',
      'unicorn/name-replacements': 'off',
      'unicorn/no-break-in-nested-loop': 'off',
      'unicorn/import-style': 'off',
      'regexp/use-ignore-case': 'off',
      // Match the codebase's conventions instead of rewriting them.
      '@typescript-eslint/array-type': ['error', { default: 'generic' }],
      '@typescript-eslint/consistent-type-definitions': ['error', 'type'],
      '@typescript-eslint/restrict-template-expressions': [
        'error',
        { allowNumber: true },
      ],
      // Deployed hooks run from ~/.claude/hooks/ with no node_modules — the
      // SDK exists only at typecheck time, so imports must stay type-only.
      '@typescript-eslint/no-restricted-imports': [
        'error',
        {
          paths: [
            {
              name: '@anthropic-ai/claude-agent-sdk',
              message:
                'Runtime SDK imports break deployed hooks (no node_modules). Use import type.',
              allowTypeImports: true,
            },
          ],
          patterns: [
            {
              group: ['@anthropic-ai/claude-agent-sdk/*'],
              message:
                'Runtime SDK imports break deployed hooks (no node_modules). Use import type.',
              allowTypeImports: true,
            },
          ],
        },
      ],
    },
  },
  {
    files: ['**/*.mjs'],
    ...tseslint.configs.disableTypeChecked,
  },
  prettier,
  // eslint-config-prettier turns curly off on the assumption it uses a
  // prettier-conflicting option; 'all' is compatible, so re-enable after it.
  { rules: { curly: ['error', 'all'] } },
);
