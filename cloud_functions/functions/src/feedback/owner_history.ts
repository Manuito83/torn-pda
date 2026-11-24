export interface OwnerSet {
  ids: Set<number>;
  names: Set<string>;
}

export const ownerSetOf = (mods: { id: string; name?: unknown; owner?: unknown }[]): OwnerSet => {
  const owners = mods.filter((mod) => mod.owner === true);
  return {
    ids: new Set(owners.map((mod) => Number(mod.id)).filter(Number.isSafeInteger)),
    names: new Set(owners.map((mod) => mod.name).filter((name): name is string => typeof name === "string" && name !== "")),
  };
};

// Matched by author id
export const commentNeedsOwner = (comment: { isModerator?: unknown; isOwner?: unknown; authorPlayerId?: unknown }, owners: OwnerSet) =>
  comment.isModerator === true && comment.isOwner !== true && owners.ids.has(comment.authorPlayerId as number);

// Matched by name, no id saved
export const responseNeedsOwner = (response: { authorName?: unknown; isOwner?: unknown } | undefined, owners: OwnerSet) =>
  response !== undefined && response.isOwner !== true && typeof response.authorName === "string" && owners.names.has(response.authorName);
