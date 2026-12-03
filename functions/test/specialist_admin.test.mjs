import {test} from 'node:test';
import assert from 'node:assert/strict';
import {
  handleReviewSpecialistApplication,
  handleCreateOrInviteSpecialist,
} from '../index.js';

function makeFakeDeps({existingApps = {}, existingUsers = {}} = {}) {
  const apps = {...existingApps};
  const profiles = {};
  const invitations = {};
  const claims = {};
  const resetLinks = [];
  let inviteCounter = 0;

  const auth = {
    async setCustomUserClaims(uid, c) {
      claims[uid] = c;
    },
    async getUserByEmail(email) {
      if (existingUsers[email]) return existingUsers[email];
      const err = new Error('not found');
      err.code = 'auth/user-not-found';
      throw err;
    },
    async createUser({email, displayName}) {
      const uid = `uid_${Object.keys(existingUsers).length + 1}`;
      existingUsers[email] = {uid, email, displayName};
      return existingUsers[email];
    },
    async generatePasswordResetLink(email) {
      resetLinks.push(email);
      return `https://example.invalid/reset?email=${encodeURIComponent(email)}`;
    },
  };

  const firestore = {
    collection(name) {
      if (name === 'specialist_applications') {
        return {
          doc(id) {
            return {
              async get() {
                return {
                  exists: id in apps,
                  data: () => apps[id],
                };
              },
              async update(patch) {
                apps[id] = {...apps[id], ...patch};
              },
              async set(doc) {
                apps[id] = {...(apps[id] ?? {}), ...doc};
              },
            };
          },
        };
      }
      if (name === 'profiles') {
        return {
          doc(id) {
            return {
              async set(doc) {
                profiles[id] = {...(profiles[id] ?? {}), ...doc};
              },
            };
          },
        };
      }
      if (name === 'specialist_invitations') {
        return {
          doc() {
            const id = `inv_${++inviteCounter}`;
            return {
              id,
              async set(doc) {
                invitations[id] = doc;
              },
            };
          },
        };
      }
      throw new Error(`Unexpected collection: ${name}`);
    },
  };

  return {
    deps: {auth, firestore, serverTimestamp: () => 'SERVER_TIME'},
    apps,
    profiles,
    invitations,
    claims,
    resetLinks,
  };
}

test('rejects non-admin callers from review and invitation', async () => {
  const {deps} = makeFakeDeps({
    existingApps: {spec_1: {uid: 'spec_1', status: 'pending'}},
  });

  await assert.rejects(
    () =>
      handleReviewSpecialistApplication(
        {
          authContext: {uid: 'spec_1', token: {role: 'specialist'}},
          data: {targetUid: 'spec_1', decision: 'approve'},
        },
        deps,
      ),
    /Only administrators/,
  );

  await assert.rejects(
    () =>
      handleCreateOrInviteSpecialist(
        {
          authContext: {uid: 'user_1', token: {}},
          data: {name: 'Dr', email: 'dr@example.invalid'},
        },
        deps,
      ),
    /Only administrators/,
  );
});

test('admin approval sets specialist claim, rejection revokes it, repeated decision is idempotent', async () => {
  const {deps, apps, claims} = makeFakeDeps({
    existingApps: {spec_1: {uid: 'spec_1', status: 'pending'}},
  });

  const first = await handleReviewSpecialistApplication(
    {
      authContext: {uid: 'admin_1', token: {role: 'admin'}},
      data: {targetUid: 'spec_1', decision: 'approve'},
    },
    deps,
  );
  assert.equal(first.status, 'approved');
  assert.equal(first.idempotent, false);
  assert.deepEqual(claims.spec_1, {role: 'specialist'});
  assert.equal(apps.spec_1.reviewed_by, 'admin_1');

  const repeated = await handleReviewSpecialistApplication(
    {
      authContext: {uid: 'admin_1', token: {role: 'admin'}},
      data: {targetUid: 'spec_1', decision: 'approve'},
    },
    deps,
  );
  assert.equal(repeated.idempotent, true);

  const rejected = await handleReviewSpecialistApplication(
    {
      authContext: {uid: 'admin_1', token: {role: 'admin'}},
      data: {targetUid: 'spec_1', decision: 'reject', reason: 'الترخيص المهني غير مكتمل'},
    },
    deps,
  );
  assert.equal(rejected.status, 'rejected');
  assert.deepEqual(claims.spec_1, {role: 'child'});
  assert.equal(apps.spec_1.rejection_reason, 'الترخيص المهني غير مكتمل');
});

test('admin createOrInviteSpecialist creates approved specialist account without storing links in Firestore', async () => {
  const {deps, apps, profiles, invitations, claims, resetLinks} = makeFakeDeps();

  const res = await handleCreateOrInviteSpecialist(
    {
      authContext: {uid: 'admin_1', token: {role: 'admin'}},
      data: {
        name: 'أ. رانيا محمود',
        email: 'ranya@example.invalid',
        organization: 'مركز البيان',
        specialty: 'تخاطب',
      },
    },
    deps,
  );

  assert.equal(res.status, 'approved');
  assert.equal(res.createdNew, true);
  assert.deepEqual(claims[res.uid], {role: 'specialist'});
  assert.equal(profiles[res.uid].requestedRole, 'specialist');
  assert.equal(apps[res.uid].status, 'approved');
  assert.equal(Object.keys(invitations).length, 1);
  assert.deepEqual(resetLinks, ['ranya@example.invalid']);
});
