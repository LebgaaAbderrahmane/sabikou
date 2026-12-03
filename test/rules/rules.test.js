const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  writeBatch,
  collection,
  arrayUnion,
} = require('firebase/firestore');

const GID = 'g1';
const WS = '2026-11-21';

function habit(key, name) {
  return {
    key,
    nameAr: name,
    frequency: 'daily',
    weekdays: [],
    slot: 'morning',
    activeFrom: null,
    activeTo: null,
    order: 3,
    isCustom: false,
  };
}

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'sabikou-app',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
  await env.clearFirestore();

  const alice = env.authenticatedContext('alice').firestore();
  const bob = env.authenticatedContext('bob').firestore();
  const eve = env.authenticatedContext('eve').firestore();
  const anon = env.unauthenticatedContext().firestore();

  const results = [];
  const check = async (name, promise, shouldPass) => {
    try {
      if (shouldPass) await assertSucceeds(promise);
      else await assertFails(promise);
      results.push(`PASS  ${name}`);
    } catch (error) {
      results.push(`FAIL  ${name}  -> ${error.message.split('\n')[0]}`);
    }
  };

  // 1. Alice creates a group: group doc + membership + join code in ONE batch.
  let batch = writeBatch(alice);
  batch.set(doc(alice, 'groups', GID), {
    name: 'أصحاب الخير',
    code: 'ABC234',
    weekStartDay: 6,
    rankingsVisible: true,
    memberIds: ['alice'],
    createdBy: 'alice',
    habits: { morning_adhkar: habit('morning_adhkar', 'أذكار الصباح') },
  });
  batch.set(doc(alice, 'groups', GID, 'members', 'alice'), {
    role: 'admin',
    joinedDate: '2026-11-21',
    displayName: 'Alice',
    avatar: 0,
  });
  batch.set(doc(alice, 'groupCodes', 'ABC234'), { gid: GID });
  batch.set(doc(alice, 'users', 'alice'), {
    displayName: 'Alice',
    avatar: 0,
    joinedAt: { [GID]: '2026-11-21' },
  });
  await check('creator can create group + membership + code atomically', batch.commit(), true);

  // 2. Bob joins: his membership + memberIds update in ONE batch.
  batch = writeBatch(bob);
  batch.set(doc(bob, 'groups', GID, 'members', 'bob'), {
    role: 'member',
    joinedDate: '2026-11-22',
    displayName: 'Bob',
    avatar: 1,
  });
  batch.update(doc(bob, 'groups', GID), { memberIds: arrayUnion('bob') });
  batch.set(doc(bob, 'users', 'bob'), {
    displayName: 'Bob',
    avatar: 1,
    joinedAt: { [GID]: '2026-11-22' },
  });
  await check('a new member can join in one batch', batch.commit(), true);

  // 2b. Join preflight: a non-member may read their own member row and the
  // code document, but never the group document. This is what the client does
  // now, and what broke joining when it used to read the group first.
  await check(
    'a non-member can read their own member row before joining',
    getDoc(doc(eve, 'groups', GID, 'members', 'eve')),
    true,
  );

  // 2c. The member cap is enforced on the write, because the client cannot read
  // the group to count members beforehand.
  await env.withSecurityRulesDisabled(async (context) => {
    const admin = context.firestore();
    const ids = Array.from({ length: 30 }, (_, i) => `m${i}`);
    await setDoc(doc(admin, 'groups', 'full'), {
      name: 'ممتلئة',
      code: 'FULL22',
      weekStartDay: 6,
      rankingsVisible: true,
      memberIds: ids,
      createdBy: 'm0',
      habits: { morning_adhkar: habit('morning_adhkar', 'أذكار الصباح') },
    });
    await setDoc(doc(admin, 'groupCodes', 'FULL22'), { gid: 'full' });
  });
  const late = env.authenticatedContext('late').firestore();
  const lateJoin = writeBatch(late);
  lateJoin.set(doc(late, 'groups', 'full', 'members', 'late'), {
    role: 'member',
    joinedDate: '2026-11-26',
    displayName: 'Late',
    avatar: 0,
  });
  lateJoin.update(doc(late, 'groups', 'full'), { memberIds: arrayUnion('late') });
  await check('the 31st member is rejected by the rules', lateJoin.commit(), false);

  // 3. Privacy
  await check("Eve (not a member) cannot read the group", getDoc(doc(eve, 'groups', GID)), false);
  await check("Bob cannot read Alice's private check-ins", getDoc(doc(bob, 'users', 'alice', 'days', '2026-11-22')), false);
  await check('Bob can list group members', getDocs(collection(bob, 'groups', GID, 'members')), true);
  await check('anyone can resolve a join code', getDoc(doc(eve, 'groupCodes', 'ABC234')), true);
  await check('join codes cannot be listed', getDocs(collection(eve, 'groupCodes')), false);

  // 4. Check-ins and scores
  await check('Bob writes his own check-in', setDoc(doc(bob, 'users', 'bob', 'days', '2026-11-22'), { day: 1, habits: { morning_adhkar: true }, updatedAt: 1 }), true);
  await check('Bob writes his own score', setDoc(doc(bob, 'groups', GID, 'weeks', WS, 'scores', 'bob'), { total: 1, max: 79, perHabit: { morning_adhkar: 1 }, updatedAt: 1 }), true);
  await check("Bob cannot write Alice's score", setDoc(doc(bob, 'groups', GID, 'weeks', WS, 'scores', 'alice'), { total: 99, max: 79, perHabit: {}, updatedAt: 1 }), false);
  await check('Bob can read the aggregate board (scores)', getDoc(doc(bob, 'groups', GID, 'weeks', WS, 'scores', 'bob')), true);
  await check('Bob cannot write into a group he left', setDoc(doc(eve, 'groups', GID, 'weeks', WS, 'scores', 'eve'), { total: 5, max: 79, perHabit: {}, updatedAt: 1 }), false);

  // 4b. Challenges: group configuration is admin-only, completion is personal.
  await check(
    'an admin can create a challenge',
    setDoc(doc(alice, 'groups', GID, 'challenges', 'ch1'), {
      title: 'الصلاة على النبي ٣٥٠ مرة',
      details: '',
      target: 350,
      weekdays: [5],
      startMinutes: 0,
      endMinutes: 1440,
      active: true,
    }),
    true,
  );
  await check(
    'a member cannot create a challenge',
    setDoc(doc(bob, 'groups', GID, 'challenges', 'ch2'), {
      title: 'x',
      target: 1,
      weekdays: [5],
      startMinutes: 0,
      endMinutes: 1440,
      active: true,
    }),
    false,
  );
  await check(
    'a member can read the challenges',
    getDocs(collection(bob, 'groups', GID, 'challenges')),
    true,
  );
  await check(
    'a member can record their own progress',
    setDoc(doc(bob, 'groups', GID, 'challenges', 'ch1', 'entries', 'bob_2026-11-27'), {
      uid: 'bob',
      date: '2026-11-27',
      count: 350,
    }),
    true,
  );
  await check(
    'a member cannot record progress for someone else',
    setDoc(doc(bob, 'groups', GID, 'challenges', 'ch1', 'entries', 'alice_2026-11-27'), {
      uid: 'alice',
      date: '2026-11-27',
      count: 350,
    }),
    false,
  );
  await check(
    'a non-member cannot read the challenges',
    getDocs(collection(eve, 'groups', GID, 'challenges')),
    false,
  );

  // 5. Admin vs member permissions
  await check('a member cannot hide rankings', updateDoc(doc(bob, 'groups', GID), { rankingsVisible: false }), false);
  await check('a member cannot edit habits', updateDoc(doc(bob, 'groups', GID), { 'habits.morning_adhkar.nameAr': 'x' }), false);
  await check('an admin can hide rankings', updateDoc(doc(alice, 'groups', GID), { rankingsVisible: false }), true);
  await check('an admin can edit a habit', updateDoc(doc(alice, 'groups', GID), { 'habits.morning_adhkar.nameAr': 'أذكار الصباح' }), true);
  await check('a member cannot remove another member', deleteDoc(doc(bob, 'groups', GID, 'members', 'alice')), false);
  await check('a member cannot delete the group', deleteDoc(doc(bob, 'groups', GID)), false);
  await check('the founder can promote a member', updateDoc(doc(alice, 'groups', GID, 'members', 'bob'), { role: 'admin' }), true);
  await check('a non-founder admin cannot demote the founder', updateDoc(doc(bob, 'groups', GID, 'members', 'alice'), { role: 'member' }), false);
  await check('an admin cannot remove the founder', deleteDoc(doc(bob, 'groups', GID, 'members', 'alice')), false);
  await check('an admin cannot rename another member', updateDoc(doc(bob, 'groups', GID, 'members', 'alice'), { displayName: 'X' }), false);
  await check('the founder can demote an admin', updateDoc(doc(alice, 'groups', GID, 'members', 'bob'), { role: 'member' }), true);
  await check('a member cannot promote themselves', updateDoc(doc(bob, 'groups', GID, 'members', 'bob'), { role: 'admin' }), false);
  await check('the founder can remove a member', deleteDoc(doc(alice, 'groups', GID, 'members', 'bob')), true);

  // 6. Joining abuse
  batch = writeBatch(eve);
  batch.set(doc(eve, 'groups', GID, 'members', 'eve'), {
    role: 'member',
    joinedDate: '2026-11-23',
    displayName: 'Eve',
    avatar: 2,
  });
  batch.update(doc(eve, 'groups', GID), { memberIds: arrayUnion('eve') });
  await check('Eve can add herself to the group', batch.commit(), true);
  await check('nobody can add a different uid', updateDoc(doc(eve, 'groups', GID), { memberIds: arrayUnion('mallory') }), false);
  await check('joining cannot also change the group name', updateDoc(doc(eve, 'groups', GID), { memberIds: arrayUnion('x'), name: 'hacked' }), false);
  await check('a non-member cannot pretend to join with a bad batch', updateDoc(doc(anon, 'groups', GID), { memberIds: arrayUnion('anon') }), false);

  // 6b. Materials: admins publish, members tick only themselves.
  const material = {
    title: 'حلقة تفسير',
    details: '',
    url: 'https://youtu.be/x',
    period: 'day',
    day: 20261123,
    weekStart: 20261121,
    createdBy: 'alice',
  };
  await check(
    'an admin can publish a material',
    setDoc(doc(alice, 'groups', GID, 'materials', 'm1'), material),
    true,
  );
  await check(
    'a member cannot publish a material',
    setDoc(doc(eve, 'groups', GID, 'materials', 'm2'), { ...material, createdBy: 'eve' }),
    false,
  );
  await check(
    'a member can read materials',
    getDocs(collection(eve, 'groups', GID, 'materials')),
    true,
  );
  await check(
    'an outsider cannot read materials',
    getDocs(collection(anon, 'groups', GID, 'materials')),
    false,
  );
  await check(
    'a member can tick their own material',
    setDoc(doc(eve, 'groups', GID, 'materialEntries', 'eve_m1'), {
      uid: 'eve',
      materialId: 'm1',
      weekStart: 20261121,
      day: 20261123,
    }),
    true,
  );
  await check(
    'a member cannot tick for someone else',
    setDoc(doc(eve, 'groups', GID, 'materialEntries', 'alice_m1'), {
      uid: 'alice',
      materialId: 'm1',
      weekStart: 20261121,
      day: 20261123,
    }),
    false,
  );
  batch = writeBatch(alice);
  batch.delete(doc(alice, 'groups', GID, 'materialEntries', 'eve_m1'));
  batch.delete(doc(alice, 'groups', GID, 'materials', 'm1'));
  await check(
    'an admin can delete a material and its ticks',
    batch.commit(),
    true,
  );

  // 6c. Push outbox and device tokens.
  const outbox = {
    groupId: GID,
    type: 'material',
    title: 'أصحاب الخير',
    body: 'مقرر جديد',
    targetUids: ['eve'],
    pending: true,
    createdBy: 'alice',
  };
  await check(
    'an admin can enqueue a group notification',
    setDoc(doc(alice, 'notifications', 'n1'), outbox),
    true,
  );
  await check(
    'a member cannot enqueue a group notification',
    setDoc(doc(eve, 'notifications', 'n2'), { ...outbox, createdBy: 'eve' }),
    false,
  );
  await check(
    'nobody can read the push outbox',
    getDoc(doc(alice, 'notifications', 'n1')),
    false,
  );
  const milestone = {
    groupId: GID,
    type: 'habit_milestone',
    habitKey: 'morning_adhkar',
    weekStart: 20790,
    dedupeKey: 'habit_g1_morning_adhkar_20790',
    targetUids: ['eve'],
    pending: true,
    createdBy: 'eve',
    sentCount: 0,
  };
  await check(
    'a member can enqueue a habit milestone',
    setDoc(doc(eve, 'notifications', 'n3'), milestone),
    true,
  );
  await check(
    'a member cannot enqueue an arbitrary notification',
    setDoc(doc(eve, 'notifications', 'n4'), {
      ...milestone,
      type: 'material',
      title: 'x',
      body: 'y',
    }),
    false,
  );
  await check(
    'push state is server-only',
    getDoc(doc(alice, 'push_sent', 'anything')),
    false,
  );
  await check(
    'an admin can register their own device',
    setDoc(doc(alice, 'users', 'alice', 'devices', 'tok1'), {
      token: 'tok1',
      platform: 'android',
    }),
    true,
  );
  await check(
    'a person cannot register a device on someone else',
    setDoc(doc(eve, 'users', 'alice', 'devices', 'tok2'), {
      token: 'tok2',
      platform: 'android',
    }),
    false,
  );

  // 7. Admin hand-off shape: admin promotes, then removes self, same batch.
  const handoff = writeBatch(alice);
  handoff.update(doc(alice, 'groups', GID, 'members', 'eve'), { role: 'admin' });
  handoff.delete(doc(alice, 'groups', GID, 'members', 'alice'));
  await check('admin can promote then leave in one batch', handoff.commit(), true);

  await env.cleanup();
  console.log(results.join('\n'));
  const failed = results.filter((r) => r.startsWith('FAIL')).length;
  console.log(`\n${results.length - failed}/${results.length} rule checks passed`);
  process.exit(failed ? 1 : 0);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
