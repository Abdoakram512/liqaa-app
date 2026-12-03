import {readFileSync} from 'node:fs';
import {after, before, test} from 'node:test';
import {initializeTestEnvironment, assertFails, assertSucceeds} from '@firebase/rules-unit-testing';
import {doc, setDoc, getDoc, updateDoc, collection, getDocs, serverTimestamp} from 'firebase/firestore';
import assert from 'node:assert/strict';
import {initializeApp, deleteApp} from 'firebase/app';
import {getAuth, connectAuthEmulator, createUserWithEmailAndPassword,
  signInWithEmailAndPassword, signOut, sendPasswordResetEmail, confirmPasswordReset} from 'firebase/auth';

let env;
before(async () => {
  env = await initializeTestEnvironment({projectId: 'demo-liqaa-foundation',
    firestore: {rules: readFileSync('../../firestore.rules', 'utf8')}});
});
after(async () => env?.cleanup());
const profile = () => ({name: 'Synthetic account', requestedRole: 'specialist',
  organization: null, createdAt: serverTimestamp()});

test('unauthenticated profile access is denied', async () => {
  const db = env.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(db, 'profiles/alice')));
  await assertFails(setDoc(doc(db, 'profiles/anonymous'), profile()));
});
test('owner creates and reads profile; another account cannot read or write it', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const bob = env.authenticatedContext('bob').firestore();
  await assertSucceeds(setDoc(doc(alice, 'profiles/alice'), profile()));
  await assertSucceeds(getDoc(doc(alice, 'profiles/alice')));
  await assertFails(getDoc(doc(bob, 'profiles/alice')));
  await assertFails(updateDoc(doc(bob, 'profiles/alice'), {name: 'Hijacked'}));
  await assertFails(getDocs(collection(alice, 'profiles')));
});
test('requestedRole cannot become an authorization field', async () => {
  const db = env.authenticatedContext('escalation').firestore();
  await assertFails(setDoc(doc(db, 'profiles/escalation'), {...profile(), role: 'specialist'}));
  await assertFails(setDoc(doc(db, 'profiles/escalation'), {...profile(), claims: {role: 'specialist'}}));
  await assertSucceeds(setDoc(doc(db, 'profiles/escalation'), profile()));
  await assertFails(updateDoc(doc(db, 'profiles/escalation'), {authorizedRole: 'specialist'}));
});
test('all clinical paths and unknown collections deny access including specialist claims', async () => {
  for (const claims of [{}, {role: 'specialist'}]) {
    const db = env.authenticatedContext('alice', claims).firestore();
    for (const path of ['cases/private', 'accounts/bob/cases/private',
      'accounts/alice/cases/private', 'recordings/private', 'unknown/private']) {
      await assertFails(getDoc(doc(db, path)));
      await assertFails(setDoc(doc(db, path), {ownerId: 'alice'}));
    }
  }
});

test('real Auth emulator: registration, wrong password, logout and email link reset', async () => {
  const app = initializeApp({apiKey:'demo-key',projectId:'demo-liqaa-foundation'}, 'auth-tests');
  try {
    const auth = getAuth(app);
    const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
    assert.ok(host, 'Must run against Auth emulator, never production');
    connectAuthEmulator(auth, `http://${host}`, {disableWarnings:true});
    const email = `synthetic-${Date.now()}@example.invalid`;
    const created = await createUserWithEmailAndPassword(auth,email,'Initial-Test-123!');
    const uid = created.user.uid;
    await signOut(auth);
    assert.equal(auth.currentUser,null);
    await assert.rejects(signInWithEmailAndPassword(auth,email,'wrong-password'));
    assert.equal((await signInWithEmailAndPassword(auth,email,'Initial-Test-123!')).user.uid,uid);
    await sendPasswordResetEmail(auth,email);
    const response = await fetch(`http://${host}/emulator/v1/projects/demo-liqaa-foundation/oobCodes`);
    const {oobCodes} = await response.json();
    const reset = oobCodes.find(code=>code.email===email && code.requestType==='PASSWORD_RESET');
    assert.ok(reset);
    await confirmPasswordReset(auth,reset.oobCode,'Changed-Test-456!');
    await signOut(auth);
    await assert.rejects(signInWithEmailAndPassword(auth,email,'Initial-Test-123!'));
    assert.equal((await signInWithEmailAndPassword(auth,email,'Changed-Test-456!')).user.uid,uid);
    await signOut(auth);
    assert.equal(auth.currentUser,null);
  } finally { await deleteApp(app); }
});
