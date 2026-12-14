'use strict';

const assert = require('assert');
const {
  flattenFriendIds,
  withFriend,
  withoutFriend,
} = require('./lib/friends_core');

assert.deepStrictEqual(flattenFriendIds(null), []);
assert.deepStrictEqual(flattenFriendIds(['a', 'b', 'a']), ['a', 'b']);
// Ancien bug : arrayUnion([uid]) stockait un tableau dans le tableau.
assert.deepStrictEqual(flattenFriendIds([['uid-ami'], 'deja']), ['uid-ami', 'deja']);
assert.deepStrictEqual(withFriend([['uid-ami']], 'nouveau'), ['uid-ami', 'nouveau']);
assert.deepStrictEqual(withoutFriend([['uid-ami'], 'autre'], 'uid-ami'), ['autre']);

console.log('friends_core ok');
