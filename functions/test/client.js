/** Real client SDK sessions against the emulators: what the app itself can do. */
import { initializeApp } from 'firebase/app';
import { connectAuthEmulator, getAuth, signInWithEmailAndPassword } from 'firebase/auth';
import { connectDatabaseEmulator, getDatabase } from 'firebase/database';
import { connectFirestoreEmulator, doc, getDoc, getFirestore } from 'firebase/firestore';
import { connectFunctionsEmulator, getFunctions, httpsCallable } from 'firebase/functions';

const PASSWORD = 'Test@1234';

export async function login(email) {
  const app = initializeApp(
    {
      apiKey: 'demo',
      projectId: 'demo-talabatak',
      databaseURL: 'https://demo-talabatak-default-rtdb.firebaseio.com',
    },
    `${email}-${Math.random()}`,
  );
  const auth = getAuth(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  const db = getFirestore(app);
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
  const rtdb = getDatabase(app);
  connectDatabaseEmulator(rtdb, '127.0.0.1', 9000);
  const functions = getFunctions(app, 'europe-west1');
  connectFunctionsEmulator(functions, '127.0.0.1', 5001);
  const { user } = await signInWithEmailAndPassword(auth, email, PASSWORD);
  return {
    uid: user.uid,
    db,
    rtdb,
    call: async (name, data) => (await httpsCallable(functions, name)(data)).data,
    read: async (path) => (await getDoc(doc(db, path))).data(),
  };
}

let counter = 0;
export const newId = () => `t${Date.now()}${counter++}`;
