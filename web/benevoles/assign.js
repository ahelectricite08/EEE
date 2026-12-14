/**
 * Répartition : 1 personne = 1 poste, y compris Technicien polyvalent.
 * Priorité aux postes multi-places, puis aux vœux (1er > 2e > 3e),
 * puis aux profils les plus spécialisés, puis à la charge passée.
 * Un profil de postes vide peut tenir n'importe quel poste (pas encore renseigné).
 * Un profil rempli ne peut tenir que ses postes.
 */

function _skillCount(candidate) {
  const n = Array.isArray(candidate.postes) ? candidate.postes.length : 0;
  return n === 0 ? 99 : n;
}

function eligible(candidate, postName) {
  if (String(candidate.status || 'PRESENT').toUpperCase() === 'ABSENT') {
    return false;
  }
  const postes = Array.isArray(candidate.postes) ? candidate.postes : [];
  if (!postes.length) return true;
  const needle = String(postName || '').trim().toLowerCase();
  return postes.some(
    (name) => String(name || '').trim().toLowerCase() === needle,
  );
}

function wishRank(candidate, postName) {
  const needle = String(postName || '').trim().toLowerCase();
  const wishes = Array.isArray(candidate.wishes) ? candidate.wishes : [];
  const idx = wishes.findIndex(
    (w) => String(w || '').trim().toLowerCase() === needle,
  );
  return idx === -1 ? 99 : idx;
}

function slotKey(slot) {
  return `${slot.postName}#${slot.slotIndex}`;
}

function proposeAffectations(slots, candidates) {
  const safeSlots = Array.isArray(slots) ? slots : [];
  const safeCandidates = Array.isArray(candidates) ? candidates : [];
  const pairs = [];
  const usedUsers = new Set();
  for (const slot of safeSlots) {
    for (const candidate of safeCandidates) {
      if (!candidate || !candidate.userId) continue;
      if (!eligible(candidate, slot.postName)) continue;
      const rank = wishRank(candidate, slot.postName);
      const wish = rank === 99 ? 0 : 3 - rank;
      const specialist = 99 - Math.min(_skillCount(candidate), 99);
      const past = 99 - Math.min(Number(candidate.pastAssignments) || 0, 99);
      const priority = Number(slot.priority) === 0 ? 1000000 : 0;
      pairs.push({
        slot,
        candidate,
        score: priority + wish * 10000 + specialist * 100 + past,
      });
    }
  }
  pairs.sort((a, b) => {
    if (b.score !== a.score) return b.score - a.score;
    const byPost = String(a.slot.postName).localeCompare(String(b.slot.postName), 'fr');
    if (byPost) return byPost;
    if (a.slot.slotIndex !== b.slot.slotIndex) {
      return a.slot.slotIndex - b.slot.slotIndex;
    }
    return String(a.candidate.userId).localeCompare(String(b.candidate.userId));
  });
  const usedSlots = new Set();
  const chosen = new Map();
  for (const pair of pairs) {
    const key = slotKey(pair.slot);
    if (usedSlots.has(key) || usedUsers.has(pair.candidate.userId)) continue;
    usedSlots.add(key);
    usedUsers.add(pair.candidate.userId);
    chosen.set(key, pair.candidate);
  }

  return safeSlots.map((slot) => {
    const pick = chosen.get(slotKey(slot)) || null;
    return {
      postName: slot.postName,
      slotIndex: slot.slotIndex,
      userId: pick ? String(pick.userId) : '',
      displayName: pick ? String(pick.displayName || '') : '',
    };
  });
}

/** Visible dans l'app : publié, ouvert, coup d'envoi pas plus vieux que 36 h. */
function visibleToVolunteer(data, nowMs) {
  if (!data || data.published !== true || data.open !== true) return false;
  const kick = data.kickoffAt;
  if (kick == null || kick === '') return true;
  let ms = NaN;
  if (typeof kick.toDate === 'function') ms = kick.toDate().getTime();
  else if (kick instanceof Date) ms = kick.getTime();
  else if (typeof kick === 'number') ms = kick;
  else if (typeof kick === 'string') ms = Date.parse(kick);
  else if (kick && typeof kick.seconds === 'number') ms = kick.seconds * 1000;
  if (!Number.isFinite(ms)) return true;
  return ms >= nowMs - 36 * 60 * 60 * 1000;
}

const benevoleAssignApi = {
  proposeAffectations,
  eligible,
  wishRank,
  visibleToVolunteer,
};

if (typeof module !== 'undefined' && module.exports) {
  module.exports = benevoleAssignApi;
}
if (typeof globalThis !== 'undefined') {
  globalThis.BenevoleAssign = benevoleAssignApi;
}
