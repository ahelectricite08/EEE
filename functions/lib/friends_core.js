'use strict';

/** Aplatit `social.friends` : les uid doivent être des chaînes, jamais des tableaux. */
function flattenFriendIds(raw) {
  const out = [];
  const list = Array.isArray(raw) ? raw : [];
  for (const item of list) {
    if (typeof item === 'string') {
      const id = item.trim();
      if (id) out.push(id);
    } else if (Array.isArray(item)) {
      for (const inner of item) {
        if (typeof inner === 'string') {
          const id = inner.trim();
          if (id) out.push(id);
        }
      }
    }
  }
  return [...new Set(out)];
}

function withFriend(ids, uid) {
  const id = String(uid || '').trim();
  if (!id) return flattenFriendIds(ids);
  return [...new Set([...flattenFriendIds(ids), id])];
}

function withoutFriend(ids, uid) {
  const id = String(uid || '').trim();
  return flattenFriendIds(ids).filter((x) => x !== id);
}

module.exports = {
  flattenFriendIds,
  withFriend,
  withoutFriend,
};
