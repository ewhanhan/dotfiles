import type { OxlintOverride } from "vite-plus/lint";

type Layer =
  | "actions"
  | "adapters"
  | "cli"
  | "diagnostics"
  | "domain"
  | "utils";

interface Scope {
  readonly file?: string;
  readonly layer: Layer;
}

interface Owned {
  readonly exportName?: string;
  readonly name: string;
  readonly owners: readonly Scope[];
}

interface OwnedLayer {
  readonly layer: Layer;
  readonly owners: readonly Scope[];
}

interface Pattern {
  group: string[];
  message: string;
}

const LAYERS: readonly Layer[] = [
  "actions",
  "adapters",
  "cli",
  "diagnostics",
  "domain",
  "utils",
];

const OWNED: readonly Owned[] = [
  { name: "@commander-js/extra-typings", owners: [{ layer: "cli" }] },
  { name: "commander", owners: [{ layer: "cli" }] },
  { name: "nostics", owners: [{ layer: "diagnostics" }] },
  {
    exportName: "styleText",
    name: "node:util",
    owners: [{ file: "terminal.ts", layer: "adapters" }],
  },
];

const OWNED_LAYERS: readonly OwnedLayer[] = [
  { layer: "diagnostics", owners: [{ layer: "cli" }] },
];

const NO_ACTIONS_OR_CLI: Pattern = {
  group: ["**/actions/**", "**/cli/**"],
  message: "domain and adapters import nothing from actions/ or cli/.",
};

const FORBIDDEN: Readonly<Partial<Record<Layer, Pattern[]>>> = {
  actions: [
    { group: ["**/cli/**"], message: "actions imports nothing from cli/." },
  ],
  adapters: [NO_ACTIONS_OR_CLI],
  domain: [
    {
      group: ["node:*", "**/adapters/**"],
      message: "domain has no filesystem, processes, network or environment.",
    },
    NO_ACTIONS_OR_CLI,
  ],
  utils: [
    {
      group: ["../**"],
      message: "utils knows nothing about the rest of the program.",
    },
  ],
};

const PROCESS = "Only src/main.ts touches the process.";

const CONSOLE = "Write through the Host's stdout or stderr, not console.";

const throughGlobalObject = (property: string, message: string) =>
  ["global", "globalThis"].map((object) => ({ message, object, property }));

const CONSOLE_PROPERTIES = throughGlobalObject("console", CONSOLE);

const everySourceFile = {
  files: ["**/src/**"],
  rules: {
    "no-console": "error",
    "no-restricted-properties": ["error", ...CONSOLE_PROPERTIES],
  },
} satisfies OxlintOverride;

const where = ({ file = "", layer }: Scope) => `src/${layer}/${file}`;

const owns = (owners: readonly Scope[], scope: Scope) =>
  owners.some(
    (owner) =>
      owner.layer === scope.layer &&
      (owner.file === undefined || owner.file === scope.file)
  );

const OWNER_LIST = new Intl.ListFormat("en", { type: "conjunction" });

const onlyOwners = (owners: readonly Scope[], imported: string) =>
  `Only ${OWNER_LIST.format(owners.map(where))} ${owners.length === 1 ? "imports" : "import"} ${imported}.`;

const restriction = ({ exportName, name, owners }: Owned) =>
  exportName === undefined
    ? { message: onlyOwners(owners, name), name }
    : {
        importNames: ["default", exportName],
        message: onlyOwners(owners, `${exportName} from ${name}`),
        name,
      };

const subpathRestriction = ({ name, owners }: Owned) => ({
  group: [`${name}/**`],
  message: onlyOwners(owners, name),
});

const layerRestriction = ({ layer, owners }: OwnedLayer) => ({
  group: [`**/${layer}/**`],
  message: onlyOwners(owners, `${layer}/`),
});

const overrideFor = (scope: Scope) =>
  ({
    files: [`**/src/${scope.layer}/${scope.file ?? "**"}`],
    rules: {
      "no-restricted-globals": ["error", { message: PROCESS, name: "process" }],
      "no-restricted-properties": [
        "error",
        ...throughGlobalObject("process", PROCESS),
        ...CONSOLE_PROPERTIES,
      ],
      "no-restricted-imports": [
        "error",
        {
          paths: [
            { message: PROCESS, name: "node:process" },
            ...OWNED.flatMap((owned) =>
              owns(owned.owners, scope) ? [] : [restriction(owned)]
            ),
          ],
          patterns: [
            ...(FORBIDDEN[scope.layer] ?? []),
            ...OWNED.flatMap((owned) =>
              owned.exportName !== undefined || owns(owned.owners, scope)
                ? []
                : [subpathRestriction(owned)]
            ),
            ...OWNED_LAYERS.flatMap((owned) =>
              owns(owned.owners, scope) ? [] : [layerRestriction(owned)]
            ),
          ],
        },
      ],
    },
  }) satisfies OxlintOverride;

// WARNING: keep this order. A later override replaces an earlier one's setting of the same rule.
export const layerOverrides: OxlintOverride[] = [
  everySourceFile,
  ...LAYERS.map((layer) => overrideFor({ layer })),
  ...[...OWNED, ...OWNED_LAYERS].flatMap(({ owners }) =>
    owners.filter((owner) => owner.file !== undefined).map(overrideFor)
  ),
];
