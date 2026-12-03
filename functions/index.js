import {initializeApp, getApps} from 'firebase-admin/app';
import {getAuth} from 'firebase-admin/auth';
import {getFirestore, FieldValue} from 'firebase-admin/firestore';
import {onCall, HttpsError} from 'firebase-functions/v2/https';

if (getApps().length === 0) {
  initializeApp();
}

function assertAdminAuth(authContext) {
  if (!authContext || !authContext.uid || authContext.token?.role !== 'admin') {
    throw new HttpsError(
      'permission-denied',
      'Only administrators may perform specialist approval or account provisioning.',
    );
  }
}

export async function handleReviewSpecialistApplication(
  {authContext, data},
  deps = {auth: getAuth(), firestore: getFirestore(), serverTimestamp: () => FieldValue.serverTimestamp()},
) {
  assertAdminAuth(authContext);

  const targetUid = typeof data?.targetUid === 'string' ? data.targetUid.trim() : '';
  const decision = data?.decision;
  const reason = typeof data?.reason === 'string' ? data.reason.trim() : null;

  if (!targetUid) {
    throw new HttpsError('invalid-argument', 'targetUid is required.');
  }
  if (decision !== 'approve' && decision !== 'reject') {
    throw new HttpsError('invalid-argument', 'decision must be "approve" or "reject".');
  }
  if (decision === 'reject' && (!reason || reason.length < 3)) {
    throw new HttpsError('invalid-argument', 'A rejection reason of at least 3 characters is required.');
  }

  const appRef = deps.firestore.collection('specialist_applications').doc(targetUid);
  const existing = await appRef.get();
  if (!existing.exists) {
    throw new HttpsError('not-found', `Specialist application "${targetUid}" does not exist.`);
  }

  const nextStatus = decision === 'approve' ? 'approved' : 'rejected';
  const currentStatus = existing.data()?.status;
  if (currentStatus === nextStatus && (decision === 'approve' || existing.data()?.rejection_reason === reason)) {
    // Idempotent repeated decision
    await deps.auth.setCustomUserClaims(
      targetUid,
      decision === 'approve' ? {role: 'specialist'} : {role: 'child'},
    );
    return {uid: targetUid, status: nextStatus, idempotent: true};
  }

  await deps.auth.setCustomUserClaims(
    targetUid,
    decision === 'approve' ? {role: 'specialist'} : {role: 'child'},
  );

  await appRef.update({
    status: nextStatus,
    rejection_reason: decision === 'reject' ? reason : null,
    reviewed_by: authContext.uid,
    reviewed_at: deps.serverTimestamp(),
    updated_at: deps.serverTimestamp(),
  });

  return {uid: targetUid, status: nextStatus, idempotent: false};
}

export async function handleCreateOrInviteSpecialist(
  {authContext, data},
  deps = {auth: getAuth(), firestore: getFirestore(), serverTimestamp: () => FieldValue.serverTimestamp()},
) {
  assertAdminAuth(authContext);

  const name = typeof data?.name === 'string' ? data.name.trim() : '';
  const email = typeof data?.email === 'string' ? data.email.trim().toLowerCase() : '';
  const organization = typeof data?.organization === 'string' ? data.organization.trim() : null;
  const specialty = typeof data?.specialty === 'string' ? data.specialty.trim() : null;

  if (!name || name.length < 2) {
    throw new HttpsError('invalid-argument', 'Specialist name is required.');
  }
  if (!email || !email.includes('@')) {
    throw new HttpsError('invalid-argument', 'Valid specialist email is required.');
  }

  let userRecord;
  let createdNew = false;
  try {
    userRecord = await deps.auth.getUserByEmail(email);
  } catch (err) {
    if (err?.code === 'auth/user-not-found') {
      userRecord = await deps.auth.createUser({
        email,
        displayName: name,
        emailVerified: false,
      });
      createdNew = true;
    } else {
      throw err;
    }
  }

  const uid = userRecord.uid;
  await deps.auth.setCustomUserClaims(uid, {role: 'specialist'});

  await deps.firestore.collection('profiles').doc(uid).set({
    name,
    requestedRole: 'specialist',
    organization: organization || null,
    createdAt: deps.serverTimestamp(),
  }, {merge: true});

  await deps.firestore.collection('specialist_applications').doc(uid).set({
    uid,
    name,
    email,
    organization: organization || null,
    specialty: specialty || null,
    phone: null,
    license_number: null,
    notes: 'تمت إضافة الحساب واعتماده من إدارة المنصة.',
    status: 'approved',
    rejection_reason: null,
    submitted_at: deps.serverTimestamp(),
    reviewed_at: deps.serverTimestamp(),
    reviewed_by: authContext.uid,
    created_at: deps.serverTimestamp(),
    updated_at: deps.serverTimestamp(),
  }, {merge: true});

  const inviteRef = deps.firestore.collection('specialist_invitations').doc();
  await inviteRef.set({
    id: inviteRef.id,
    target_uid: uid,
    email,
    name,
    organization: organization || null,
    invited_by: authContext.uid,
    created_at: deps.serverTimestamp(),
  });

  // Never log or store raw links inside Firestore; return reset signal only.
  await deps.auth.generatePasswordResetLink(email);

  return {uid, email, createdNew, status: 'approved', invitationId: inviteRef.id};
}

export const reviewSpecialistApplication = onCall(
  {region: 'us-central1'},
  (request) => handleReviewSpecialistApplication({authContext: request.auth, data: request.data}),
);

export const createOrInviteSpecialist = onCall(
  {region: 'us-central1'},
  (request) => handleCreateOrInviteSpecialist({authContext: request.auth, data: request.data}),
);
