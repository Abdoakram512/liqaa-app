import {readFileSync} from 'node:fs';
import {after, before, test} from 'node:test';
import {initializeTestEnvironment, assertFails, assertSucceeds} from '@firebase/rules-unit-testing';
import {doc, setDoc, getDoc, updateDoc, deleteDoc, collection, getDocs, serverTimestamp} from 'firebase/firestore';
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

const sampleCase = (specialistUid, caseId = 'case_1', overrides = {}) => ({
  id: caseId,
  specialist_uid: specialistUid,
  child_name: 'يوسف محمود',
  age_years: 6,
  guardian_phone: '01099887766',
  target_phonemes: ['س', 'ر'],
  clinical_notes: 'يحتاج إلى تدريب تدريجي على صوت السين.',
  status: 'active',
  created_at: serverTimestamp(),
  updated_at: serverTimestamp(),
  ...overrides,
});

test('approved specialist can create, read, list, update, and delete own cases', async () => {
  const specA = env.authenticatedContext('specA', {role: 'specialist'}).firestore();
  const caseRef = doc(specA, 'specialists/specA/cases/case_1');

  await assertSucceeds(setDoc(caseRef, sampleCase('specA', 'case_1')));
  const fetched = await assertSucceeds(getDoc(caseRef));
  assert.equal(fetched.data().child_name, 'يوسف محمود');

  const list = await assertSucceeds(getDocs(collection(specA, 'specialists/specA/cases')));
  assert.equal(list.docs.length, 1);

  await assertSucceeds(updateDoc(caseRef, {
    status: 'followUp',
    clinical_notes: 'تحسن ملحوظ في نطق السين.',
    updated_at: serverTimestamp(),
  }));
  const updated = await assertSucceeds(getDoc(caseRef));
  assert.equal(updated.data().status, 'followUp');

  await assertSucceeds(deleteDoc(caseRef));
});

test('unauthenticated access to specialist cases is denied', async () => {
  const specA = env.authenticatedContext('specA', {role: 'specialist'}).firestore();
  await assertSucceeds(setDoc(doc(specA, 'specialists/specA/cases/case_unauth'), sampleCase('specA', 'case_unauth')));

  const anon = env.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(anon, 'specialists/specA/cases/case_unauth')));
  await assertFails(getDocs(collection(anon, 'specialists/specA/cases')));
  await assertFails(setDoc(doc(anon, 'specialists/specA/cases/case_new'), sampleCase('specA', 'case_new')));
  await assertFails(updateDoc(doc(anon, 'specialists/specA/cases/case_unauth'), {status: 'completed', updated_at: serverTimestamp()}));
  await assertFails(deleteDoc(doc(anon, 'specialists/specA/cases/case_unauth')));
});

test('cross-specialist access to cases is denied', async () => {
  const specA = env.authenticatedContext('specA', {role: 'specialist'}).firestore();
  const specB = env.authenticatedContext('specB', {role: 'specialist'}).firestore();

  await assertSucceeds(setDoc(doc(specA, 'specialists/specA/cases/case_private'), sampleCase('specA', 'case_private')));

  await assertFails(getDoc(doc(specB, 'specialists/specA/cases/case_private')));
  await assertFails(getDocs(collection(specB, 'specialists/specA/cases')));
  await assertFails(setDoc(doc(specB, 'specialists/specA/cases/case_inject'), sampleCase('specA', 'case_inject')));
  await assertFails(updateDoc(doc(specB, 'specialists/specA/cases/case_private'), {child_name: 'مخترق', updated_at: serverTimestamp()}));
  await assertFails(deleteDoc(doc(specB, 'specialists/specA/cases/case_private')));
});

test('child and parent accounts cannot read or write specialist cases', async () => {
  const specA = env.authenticatedContext('specA', {role: 'specialist'}).firestore();
  await assertSucceeds(setDoc(doc(specA, 'specialists/specA/cases/case_role_check'), sampleCase('specA', 'case_role_check')));

  const child = env.authenticatedContext('child1', {role: 'child'}).firestore();
  await assertFails(getDoc(doc(child, 'specialists/specA/cases/case_role_check')));
  await assertFails(setDoc(doc(child, 'specialists/child1/cases/case_child'), sampleCase('child1', 'case_child')));

  const parent = env.authenticatedContext('parent1', {role: 'parent'}).firestore();
  await assertFails(getDoc(doc(parent, 'specialists/specA/cases/case_role_check')));
  await assertFails(setDoc(doc(parent, 'specialists/parent1/cases/case_parent'), sampleCase('parent1', 'case_parent')));
});

test('unapproved user with requestedRole specialist profile cannot access specialist cases', async () => {
  const pending = env.authenticatedContext('pendingSpec', {}).firestore();
  await assertSucceeds(setDoc(doc(pending, 'profiles/pendingSpec'), profile()));
  await assertFails(getDocs(collection(pending, 'specialists/pendingSpec/cases')));
  await assertFails(setDoc(doc(pending, 'specialists/pendingSpec/cases/case_pending'), sampleCase('pendingSpec', 'case_pending')));
});

test('invalid, unexpected, or tampered fields on specialist cases are rejected', async () => {
  const specA = env.authenticatedContext('specA', {role: 'specialist'}).firestore();

  // Unexpected field
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_bad_extra'), {
    ...sampleCase('specA', 'case_bad_extra'),
    unauthorized_admin_flag: true,
  }));

  // Empty child_name
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_bad_name'),
    sampleCase('specA', 'case_bad_name', {child_name: '   '})));

  // Out-of-range age_years (negative rejected, 0 allowed without unsupported upper/lower age lock)
  await assertSucceeds(setDoc(doc(specA, 'specialists/specA/cases/case_infant'),
    sampleCase('specA', 'case_infant', {
      age_years: 0,
      gender: 'female',
      case_type: 'withDisability',
      case_type_detail: 'تفصيل مدخل من الفاحص',
      birth_date: new Date('2026-01-15T00:00:00Z'),
    })));
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_bad_age'),
    sampleCase('specA', 'case_bad_age', {age_years: -1})));
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_bad_gender'),
    sampleCase('specA', 'case_bad_gender', {gender: 'unknown'})));
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_bad_type'),
    sampleCase('specA', 'case_bad_type', {case_type: 'other'})));

  // Invalid status
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_bad_status'),
    sampleCase('specA', 'case_bad_status', {status: 'deleted'})));

  // Mismatched specialist_uid
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_bad_owner'),
    sampleCase('specB', 'case_bad_owner')));

  // Missing required field (clinical_notes omitted)
  const missingNotes = sampleCase('specA', 'case_missing');
  delete missingNotes.clinical_notes;
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_missing'), missingNotes));

  // Mutating created_at on update is rejected
  const validRef = doc(specA, 'specialists/specA/cases/case_immutable_created');
  await assertSucceeds(setDoc(validRef, sampleCase('specA', 'case_immutable_created')));
  await assertFails(updateDoc(validRef, {
    created_at: new Date('2020-01-01T00:00:00Z'),
    updated_at: serverTimestamp(),
  }));
});

test('approved specialist subcollections follow ownership and schema validation', async () => {
  const specA = env.authenticatedContext('specA', {role: 'specialist'}).firestore();
  const specB = env.authenticatedContext('specB', {role: 'specialist'}).firestore();

  await assertSucceeds(setDoc(doc(specA, 'specialists/specA/cases/case_sub'), sampleCase('specA', 'case_sub')));
  const noteRef = doc(specA, 'specialists/specA/cases/case_sub/notes/note_1');
  await assertSucceeds(setDoc(noteRef, {
    id: 'note_1',
    case_id: 'case_sub',
    specialist_uid: 'specA',
    content: 'ملاحظة جلسة أولى',
    created_at: serverTimestamp(),
  }));

  await assertFails(getDoc(doc(specB, 'specialists/specA/cases/case_sub/notes/note_1')));
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_sub/notes/note_bad'), {
    id: 'note_bad',
    case_id: 'case_sub',
    specialist_uid: 'specA',
    content: 'ملاحظة',
    created_at: serverTimestamp(),
    extra: 'forbidden',
  }));
});

const sampleAssessment = (specialistUid, caseId, assessmentId = 'assess_1', overrides = {}) => ({
  id: assessmentId,
  case_id: caseId,
  specialist_uid: specialistUid,
  case_name: 'سارة أحمد',
  assessment_date: serverTimestamp(),
  birth_date: new Date('2020-02-29T00:00:00Z'),
  chronological_age: {years: 6, months: 9, days: 4},
  gender: 'female',
  case_type: 'normal',
  case_type_detail: null,
  respondent_name: 'أحمد علي',
  respondent_address: 'القاهرة',
  relationship_days: 15,
  relationship_months: 6,
  examiner_name: 'د. نور',
  examiner_address: 'مركز النطق',
  subscale_results: [
    {subscale_key: 'word_recognition', raw_score: null, percentile_rank: null, t_score: null, weighted_score: null},
    {subscale_key: 'syllable_awareness', raw_score: null, percentile_rank: null, t_score: null, weighted_score: null},
    {subscale_key: 'rhyme_alliteration', raw_score: null, percentile_rank: null, t_score: null, weighted_score: null},
    {subscale_key: 'phonemic_awareness', raw_score: null, percentile_rank: null, t_score: null, weighted_score: null},
  ],
  composite_result: {
    subscale_weighted_scores: {
      word_recognition: null,
      syllable_awareness: null,
      rhyme_alliteration: null,
      phonemic_awareness: null,
    },
    sum_weighted_scores: null,
    percentile_rank: null,
    composite_awareness_index: null,
    mastery_level: null,
  },
  created_at: serverTimestamp(),
  updated_at: serverTimestamp(),
  ...overrides,
});

test('assessment records preserve owner isolation, immutability, and separate history', async () => {
  const specA = env.authenticatedContext('specA', {role: 'specialist'}).firestore();
  const specB = env.authenticatedContext('specB', {role: 'specialist'}).firestore();
  const child = env.authenticatedContext('child1', {role: 'child'}).firestore();
  const pending = env.authenticatedContext('pendingSpec', {}).firestore();

  await assertSucceeds(setDoc(doc(specA, 'specialists/specA/cases/case_a1'), sampleCase('specA', 'case_a1')));

  const assess1Ref = doc(specA, 'specialists/specA/cases/case_a1/assessments/assess_1');
  const assess2Ref = doc(specA, 'specialists/specA/cases/case_a1/assessments/assess_2');
  await assertSucceeds(setDoc(assess1Ref, sampleAssessment('specA', 'case_a1', 'assess_1')));
  await assertSucceeds(setDoc(assess2Ref, sampleAssessment('specA', 'case_a1', 'assess_2', {
    respondent_name: 'والدة الحالة',
    examiner_name: 'أخصائي آخر',
  })));

  const list = await assertSucceeds(getDocs(collection(specA, 'specialists/specA/cases/case_a1/assessments')));
  assert.equal(list.docs.length, 2);

  // Update preserves created_at and leaves assess_1 intact when editing assess_2
  await assertSucceeds(updateDoc(assess2Ref, {
    examiner_address: 'عيادة محدثة',
    updated_at: serverTimestamp(),
  }));
  await assertFails(updateDoc(assess2Ref, {
    created_at: new Date('2019-01-01T00:00:00Z'),
    updated_at: serverTimestamp(),
  }));

  // Cross-account and role denials
  await assertFails(getDoc(doc(specB, 'specialists/specA/cases/case_a1/assessments/assess_1')));
  await assertFails(getDoc(doc(child, 'specialists/specA/cases/case_a1/assessments/assess_1')));
  await assertFails(setDoc(doc(pending, 'specialists/pendingSpec/cases/c1/assessments/a1'),
    sampleAssessment('pendingSpec', 'c1', 'a1')));

  // Schema tampering rejected
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_a1/assessments/assess_bad_extra'), {
    ...sampleAssessment('specA', 'case_a1', 'assess_bad_extra'),
    injected_role: 'admin',
  }));
  await assertFails(setDoc(doc(specA, 'specialists/specA/cases/case_a1/assessments/assess_bad_age'),
    sampleAssessment('specA', 'case_a1', 'assess_bad_age', {
      chronological_age: {years: -1, months: 0, days: 0},
    })));
});
