
import { readFileSync } from "node:fs";
import { before, after, beforeEach, test } from "node:test";
import assert from "node:assert/strict";

import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from "@firebase/rules-unit-testing";

import {
  doc,
  setDoc,
  getDoc,
  deleteDoc,
  serverTimestamp,
} from "firebase/firestore";

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: "dotrack-5e911",
    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules: readFileSync("../firestore.rules", "utf8"),
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

function validTask() {
  return {
    title: "Test task",
    description: "Created by security rules test",
    completed: false,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    dueAt: null,
    reminderSent: false,
    category: "Work",
    priority: 1,
  };
}

test("Firestore security rules", async (t) => {
  const aliceDb = testEnv.authenticatedContext("alice").firestore();
  const bobDb = testEnv.authenticatedContext("bob").firestore();

  await t.test("allows a user to create and read their own task", async () => {
    const taskRef = doc(aliceDb, "users/alice/tasks/task-1");

    await assertSucceeds(setDoc(taskRef, validTask()));
    await assertSucceeds(getDoc(taskRef));
  });

  await t.test("prevents one user from reading another user's task", async () => {
    const bobTask = doc(bobDb, "users/bob/tasks/task-1");

    await assertSucceeds(setDoc(bobTask, validTask()));

    const aliceAttempt = doc(aliceDb, "users/bob/tasks/task-1");

    await assertFails(getDoc(aliceAttempt));
  });

  await t.test("prevents creating a task under another user's account", async () => {
    const taskRef = doc(aliceDb, "users/bob/tasks/unauthorized-task");

    await assertFails(setDoc(taskRef, validTask()));
  });

  await t.test("rejects an empty task title", async () => {
    const taskRef = doc(aliceDb, "users/alice/tasks/invalid-title");

    await assertFails(
      setDoc(taskRef, {
        ...validTask(),
        title: "",
      }),
    );
  });

  await t.test("rejects a priority outside the allowed range", async () => {
    const taskRef = doc(aliceDb, "users/alice/tasks/invalid-priority");

    await assertFails(
      setDoc(taskRef, {
        ...validTask(),
        priority: 9,
      }),
    );
  });

  await t.test("rejects unexpected task fields", async () => {
    const taskRef = doc(aliceDb, "users/alice/tasks/extra-field");

    await assertFails(
      setDoc(taskRef, {
        ...validTask(),
        admin: true,
      }),
    );
  });

  await t.test("allows a user to update their own task", async () => {
    const taskRef = doc(aliceDb, "users/alice/tasks/update-test");

    await assertSucceeds(setDoc(taskRef, validTask()));

    await assertSucceeds(
      setDoc(taskRef, {
        ...validTask(),
        title: "Updated task",
        completed: true,
      }),
    );

    const updated = await getDoc(taskRef);

    assert.equal(updated.data().title, "Updated task");
    assert.equal(updated.data().completed, true);
  });

  await t.test("prevents a user from updating another user's task", async () => {
    const bobTask = doc(bobDb, "users/bob/tasks/update-test");

    await assertSucceeds(setDoc(bobTask, validTask()));

    const aliceAttempt = doc(aliceDb, "users/bob/tasks/update-test");

    await assertFails(
      setDoc(aliceAttempt, {
        ...validTask(),
        title: "Unauthorized update",
      }),
    );
  });

  await t.test("allows a user to delete their own task", async () => {
    const taskRef = doc(aliceDb, "users/alice/tasks/delete-test");

    await assertSucceeds(setDoc(taskRef, validTask()));
    await assertSucceeds(deleteDoc(taskRef));
  });

  await t.test("allows a valid Firebase Installation document", async () => {
    const installationRef = doc(
      aliceDb,
      "users/alice/fcmInstallations/install-123",
    );

    await assertSucceeds(
      setDoc(installationRef, {
        installationId: "install-123",
        platform: "android",
        updatedAt: serverTimestamp(),
      }),
    );
  });

  await t.test("allows a user to update their own installation record", async () => {
    const installationRef = doc(
      aliceDb,
      "users/alice/fcmInstallations/install-update",
    );

    await assertSucceeds(
      setDoc(installationRef, {
        installationId: "install-update",
        platform: "android",
        updatedAt: serverTimestamp(),
      }),
    );

    await assertSucceeds(
      setDoc(
        installationRef,
        {
          installationId: "install-update",
          platform: "android",
          updatedAt: serverTimestamp(),
        },
        { merge: true },
      ),
    );
  });

  await t.test("rejects an installation ID that does not match its document ID", async () => {
    const installationRef = doc(
      aliceDb,
      "users/alice/fcmInstallations/install-123",
    );

    await assertFails(
      setDoc(installationRef, {
        installationId: "different-id",
        platform: "android",
        updatedAt: serverTimestamp(),
      }),
    );
  });
  await t.test("denies access to the parent user document", async () => {
    const userRef = doc(aliceDb, "users/alice");

    await assertFails(getDoc(userRef));

    await assertFails(
      setDoc(userRef, {
        displayName: "Alice",
      }),
    );
  });

  await t.test("denies access to legacy FCM token documents", async () => {
    const tokenRef = doc(
      aliceDb,
      "users/alice/fcmTokens/legacy-token",
    );

    await assertFails(getDoc(tokenRef));

    await assertFails(
      setDoc(tokenRef, {
        token: "legacy-token",
      }),
    );
  });

  await t.test("prevents unauthenticated users from reading tasks", async () => {
    const taskRef = doc(aliceDb, "users/alice/tasks/private-task");

    await assertSucceeds(setDoc(taskRef, validTask()));

    const unauthenticatedDb =
      testEnv.unauthenticatedContext().firestore();

    await assertFails(
      getDoc(doc(unauthenticatedDb, "users/alice/tasks/private-task")),
    );
  });

  await t.test("prevents unauthenticated users from creating tasks", async () => {
    const unauthenticatedDb =
      testEnv.unauthenticatedContext().firestore();

    const taskRef = doc(
      unauthenticatedDb,
      "users/alice/tasks/unauthorized-task",
    );

    await assertFails(setDoc(taskRef, validTask()));
  });
});
