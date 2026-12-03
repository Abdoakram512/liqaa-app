import {initializeApp, cert} from 'firebase-admin/app';
import {getAuth} from 'firebase-admin/auth';
import {getFirestore, FieldValue} from 'firebase-admin/firestore';

/**
 * Operator-only CLI to grant the trusted `{ role: 'admin' }` custom claim
 * outside the Flutter client. Never bundle credentials in the app.
 *
 * Usage (requires GOOGLE_APPLICATION_CREDENTIALS pointing to a service account):
 *   node tools/firebase/bootstrap_admin.mjs <admin-email>
 */
const email = process.argv[2];
if (!email) {
  console.error('Usage: node tools/firebase/bootstrap_admin.mjs <admin-email>');
  process.exit(1);
}

initializeApp();
const auth = getAuth();
const firestore = getFirestore();

const user = await auth.getUserByEmail(email);
await auth.setCustomUserClaims(user.uid, {role: 'admin'});
await firestore.collection('profiles').doc(user.uid).set(
  {
    name: user.displayName || 'مدير المنصة',
    requestedRole: 'specialist',
    organization: 'إدارة منصة لقاء',
    createdAt: FieldValue.serverTimestamp(),
  },
  {merge: true},
);

console.log(`Granted admin custom claim to uid=${user.uid} (${email}).`);
