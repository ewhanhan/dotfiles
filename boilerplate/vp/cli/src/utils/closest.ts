const MAX_DISTANCE = 3;

const MIN_SIMILARITY = 0.4;

const editDistance = (from: string, to: string) => {
  const rows = Array.from({ length: from.length + 1 }, (_, row) =>
    Array.from({ length: to.length + 1 }, (__, column) => Math.max(row, column))
  );

  const at = (row: number, column: number) =>
    rows[row]?.[column] ?? Number.POSITIVE_INFINITY;

  for (let row = 1; row <= from.length; row += 1) {
    for (let column = 1; column <= to.length; column += 1) {
      const same = from[row - 1] === to[column - 1];

      const swapped =
        row > 1 &&
        column > 1 &&
        from[row - 1] === to[column - 2] &&
        from[row - 2] === to[column - 1];

      rows[row]?.splice(
        column,
        1,
        Math.min(
          at(row - 1, column) + 1,
          at(row, column - 1) + 1,
          at(row - 1, column - 1) + (same ? 0 : 1),
          swapped ? at(row - 2, column - 2) + 1 : Number.POSITIVE_INFINITY
        )
      );
    }
  }

  return at(from.length, to.length);
};

export const closest = (typed: string, candidates: readonly string[]) => {
  let best: { readonly candidate: string; readonly distance: number } | null =
    null;

  for (const candidate of candidates) {
    const distance = editDistance(typed, candidate);
    const length = Math.max(typed.length, candidate.length);

    if (
      distance <= MAX_DISTANCE &&
      (length - distance) / length > MIN_SIMILARITY &&
      (best === null || distance < best.distance)
    ) {
      best = { candidate, distance };
    }
  }

  return best?.candidate ?? null;
};
