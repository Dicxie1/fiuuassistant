const { randomBytes } = require('node:crypto');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { HttpsError, onCall } = require('firebase-functions/v2/https');
const { onUserCreated } = require('firebase-functions/v2/identity');

const db = getFirestore();
const auth = getAuth();
const REGION = 'us-central1';
const ASSIGNABLE_ROLES = new Set(['editor', 'user']);
const USER_STATUSES = new Set(['active', 'disabled']);

function requireSignedIn(request) {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Debes iniciar sesión.');
  }
  return request.auth.uid;
}

async function requireAdmin(request) {
  const uid = requireSignedIn(request);
  const profile = await db.collection('users').doc(uid).get();

  if (
    !profile.exists ||
    profile.get('role') !== 'admin' ||
    profile.get('status') !== 'active'
  ) {
    throw new HttpsError(
      'permission-denied',
      'Solo un administrador activo puede realizar esta operación.'
    );
  }

  return uid;
}

function validateUid(value) {
  if (typeof value !== 'string' || value.trim().length === 0 || value.length > 128) {
    throw new HttpsError('invalid-argument', 'El UID no es válido.');
  }
  return value.trim();
}

function mapAuthError(error) {
  if (error instanceof HttpsError) return error;
  if (error.code === 'auth/email-already-exists') {
    return new HttpsError('already-exists', 'Ese correo ya tiene una cuenta.');
  }
  if (error.code === 'auth/user-not-found') {
    return new HttpsError('not-found', 'No se encontró la cuenta solicitada.');
  }
  if (error.code === 'auth/invalid-email') {
    return new HttpsError('invalid-argument', 'El correo no es válido.');
  }
  console.error('Admin user operation failed:', error);
  return new HttpsError('internal', 'No se pudo completar la operación.');
}

async function createDefaultProfileIfMissing(userRecord) {
  const profileRef = db.collection('users').doc(userRecord.uid);
  try {
    await profileRef.create({
      displayName: userRecord.displayName || '',
      email: userRecord.email || '',
      photoUrl: userRecord.photoURL || null,
      role: 'user',
      status: 'active',
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  } catch (error) {
    // The Auth trigger and ensureUserProfile can race; an existing profile wins.
    if (error.code !== 6 && error.code !== 'already-exists') throw error;
  }
}

async function deleteMatchingDocuments(collectionName, field, value) {
  const snapshot = await db.collection(collectionName).where(field, '==', value).get();
  if (snapshot.empty) return;

  const writer = db.bulkWriter();
  for (const document of snapshot.docs) {
    writer.delete(document.ref);
  }
  await writer.close();
}

async function deleteAuthUserIfPresent(uid) {
  try {
    await auth.deleteUser(uid);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
  }
}

async function disableAuthUserIfPresent(uid) {
  try {
    await auth.updateUser(uid, { disabled: true });
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
  }
}

exports.createUserProfileOnAuthCreate = onUserCreated(
  { region: REGION },
  async (event) => {
    await createDefaultProfileIfMissing(event.data);
  }
);

exports.ensureUserProfile = onCall({ region: REGION }, async (request) => {
  const uid = requireSignedIn(request);
  try {
    const userRecord = await auth.getUser(uid);
    await createDefaultProfileIfMissing(userRecord);
    const profile = await db.collection('users').doc(uid).get();
    return { uid, role: profile.get('role'), status: profile.get('status') };
  } catch (error) {
    throw mapAuthError(error);
  }
});

exports.adminCreateUser = onCall({ region: REGION }, async (request) => {
  await requireAdmin(request);

  const email = typeof request.data?.email === 'string'
    ? request.data.email.trim().toLowerCase()
    : '';
  const displayName = typeof request.data?.displayName === 'string'
    ? request.data.displayName.trim()
    : '';
  const role = request.data?.role ?? 'user';

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
    throw new HttpsError('invalid-argument', 'El correo no es válido.');
  }
  if (displayName.length === 0 || displayName.length > 100) {
    throw new HttpsError('invalid-argument', 'El nombre debe tener entre 1 y 100 caracteres.');
  }
  if (!ASSIGNABLE_ROLES.has(role)) {
    throw new HttpsError(
      'invalid-argument',
      'El rol inicial debe ser editor o user. El rol admin se asigna mediante bootstrap confiable.'
    );
  }

  let createdUser;
  try {
    createdUser = await auth.createUser({
      email,
      displayName,
      password: randomBytes(32).toString('base64url'),
      emailVerified: false,
    });

    const passwordResetLink = await auth.generatePasswordResetLink(email);
    await db.collection('users').doc(createdUser.uid).set({
      displayName,
      email,
      photoUrl: null,
      role,
      status: 'active',
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });

    return { uid: createdUser.uid, passwordResetLink };
  } catch (error) {
    if (createdUser) {
      await Promise.allSettled([
        db.collection('users').doc(createdUser.uid).delete(),
        auth.deleteUser(createdUser.uid),
      ]);
    }
    throw mapAuthError(error);
  }
});

exports.adminSetUserRole = onCall({ region: REGION }, async (request) => {
  const adminUid = await requireAdmin(request);
  const uid = validateUid(request.data?.uid);
  const role = request.data?.role;

  if (uid === adminUid) {
    throw new HttpsError('failed-precondition', 'No puedes cambiar tu propio rol.');
  }
  if (!ASSIGNABLE_ROLES.has(role)) {
    throw new HttpsError(
      'invalid-argument',
      'Solo se pueden asignar los roles editor o user desde esta operación.'
    );
  }

  const profileRef = db.collection('users').doc(uid);
  const profile = await profileRef.get();
  if (!profile.exists) {
    throw new HttpsError('not-found', 'No existe el perfil de ese usuario.');
  }
  if (profile.get('role') === 'admin') {
    throw new HttpsError(
      'failed-precondition',
      'Las cuentas admin solo se modifican mediante bootstrap confiable.'
    );
  }

  await profileRef.update({
    role,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { uid, role };
});

exports.adminSetUserStatus = onCall({ region: REGION }, async (request) => {
  const adminUid = await requireAdmin(request);
  const uid = validateUid(request.data?.uid);
  const status = request.data?.status;

  if (uid === adminUid) {
    throw new HttpsError('failed-precondition', 'No puedes desactivar tu propia cuenta.');
  }
  if (!USER_STATUSES.has(status)) {
    throw new HttpsError('invalid-argument', 'El estado debe ser active o disabled.');
  }

  const profileRef = db.collection('users').doc(uid);
  const profile = await profileRef.get();
  if (!profile.exists) {
    throw new HttpsError('not-found', 'No existe el perfil de ese usuario.');
  }
  if (profile.get('role') === 'admin') {
    throw new HttpsError(
      'failed-precondition',
      'Las cuentas admin solo se modifican mediante bootstrap confiable.'
    );
  }

  const authUser = await auth.getUser(uid);
  const disabled = status === 'disabled';
  try {
    await auth.updateUser(uid, { disabled });
    await profileRef.update({
      status,
      updatedAt: FieldValue.serverTimestamp(),
    });
  } catch (error) {
    await auth.updateUser(uid, { disabled: authUser.disabled }).catch(() => {});
    throw mapAuthError(error);
  }

  return { uid, status };
});

exports.adminDeleteUser = onCall({ region: REGION }, async (request) => {
  const adminUid = await requireAdmin(request);
  const uid = validateUid(request.data?.uid);

  if (uid === adminUid) {
    throw new HttpsError('failed-precondition', 'No puedes eliminar tu propia cuenta.');
  }

  const profileRef = db.collection('users').doc(uid);
  const profile = await profileRef.get();
  if (!profile.exists) {
    throw new HttpsError('not-found', 'No existe el perfil de ese usuario.');
  }
  if (profile.get('role') === 'admin') {
    throw new HttpsError(
      'failed-precondition',
      'Las cuentas admin solo se eliminan mediante bootstrap confiable.'
    );
  }

  try {
    // Disable first so a partial cleanup cannot leave the account usable.
    await disableAuthUserIfPresent(uid);
    await profileRef.update({
      status: 'disabled',
      updatedAt: FieldValue.serverTimestamp(),
    });

    await Promise.all([
      db.collection('emergency_contacts').doc(uid).delete().catch(() => {}),
      db.collection('user_enrollments').doc(uid).delete().catch(() => {}),
      db.collection('user_progress').doc(uid).delete().catch(() => {}),
      db.collection('emergency_sms_rate_limits').doc(uid).delete().catch(() => {}),
      db.recursiveDelete(db.collection('moods').doc(uid)),
      db.recursiveDelete(db.collection('user_regulation_missions').doc(uid)),
    ]);

    await deleteAuthUserIfPresent(uid);
    await db.recursiveDelete(profileRef);
    return { uid, deleted: true };
  } catch (error) {
    // On failure, keep the account disabled for a safe retry by an administrator.
    throw mapAuthError(error);
  }
});
