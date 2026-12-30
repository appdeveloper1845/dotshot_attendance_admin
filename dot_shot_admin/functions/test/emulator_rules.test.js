/**
 * Local Firebase Emulator Security Rules Verification Suite
 * Targets ONLY `demo-dotshot-local` with staging rules:
 *   - rules_staging/firestore.rules
 *   - rules_staging/storage.rules
 *
 * Run AFTER installing Node.js 18 LTS, Firebase CLI, and `@firebase/rules-unit-testing`
 * (requires explicit user approval before installing packages):
 *   firebase emulators:exec --config firebase.emulator.json --project demo-dotshot-local --only firestore,storage "node --test functions/test/emulator_rules.test.js"
 */

const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const assert = require("node:assert/strict");
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require("@firebase/rules-unit-testing");

const PROJECT_ID = "demo-dotshot-local";
const ADMIN_ROOT = path.resolve(__dirname, "..", "..");
let testEnv;

test.before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(path.join(ADMIN_ROOT, "rules_staging", "firestore.rules"), "utf8"),
      host: "127.0.0.1",
      port: 8080,
    },
    storage: {
      rules: fs.readFileSync(path.join(ADMIN_ROOT, "rules_staging", "storage.rules"), "utf8"),
      host: "127.0.0.1",
      port: 9199,
    },
  });
});

test.after(async () => {
  if (testEnv) await testEnv.cleanup();
});

test.beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.clearStorage();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await db.doc("users/emp1").set({
      uid: "emp1",
      role: "employee",
      status: "Active",
      employeeId: "DDAB101",
      empId: "DDAB101",
      name: "Alice",
      faceEmbedding: [0.1, 0.2, 0.3],
    });
    await db.doc("users/emp2").set({
      uid: "emp2",
      role: "employee",
      status: "Active",
      employeeId: "DDCD102",
      empId: "DDCD102",
      name: "Bob",
      faceEmbedding: [0.4, 0.5, 0.6],
    });
    await db.doc("users/mgr1").set({ uid: "mgr1", role: "manager", status: "Active" });
    await db.doc("users/adm1").set({ uid: "adm1", role: "admin", status: "Active" });
    await db.doc("users/emp2/fcm_tokens/tok2").set({ token: "secret_token_emp2" });
    await db.doc("admin_tokens/adm_tok1").set({ token: "secret_admin_token" });
    await db.doc("attendance/DDAB101_2026-10-20").set({
      uid: "emp1",
      userId: "emp1",
      employeeId: "DDAB101",
      date: "2026-10-20",
      status: "Working",
      checkOutTime: null,
    });
    await db.doc("attendance/DDAB101_2026-10-19").set({
      uid: "emp1",
      userId: "emp1",
      employeeId: "DDAB101",
      date: "2026-10-19",
      status: "Forgot Checkout",
      isAutoCheckout: true,
      checkoutType: "auto_checkout",
      checkOutTime: new Date("2026-10-19T18:30:00Z"),
    });
    await db.doc("leave_requests/lr1").set({
      uid: "emp1",
      userId: "emp1",
      employeeId: "DDAB101",
      status: "Pending",
      selectedDates: ["2026-10-25"],
    });
    await db.doc("tasks/task1").set({
      userId: "emp1",
      assignedTo: "emp1",
      assignedToUid: "emp1",
      assignedBy: "Admin",
      assignedByUid: "adm1",
      status: "Pending",
      isCompleted: false,
    });
    await db.doc("payroll_records/emp1_2026_10").set({
      employeeUid: "emp1",
      payrollMonthKey: "2026_10",
      monthlySalaryPaise: 5000000,
      status: "Draft",
      createdByUid: "adm1",
      updatedByUid: "adm1",
    });
  });
});

test("Employee profile self-read/update, privileged field block & cross-user denial", async () => {
  const emp1 = testEnv.authenticatedContext("emp1").firestore();
  const adm1 = testEnv.authenticatedContext("adm1", { role: "admin" }).firestore();

  await assertSucceeds(emp1.doc("users/emp1").get());
  await assertSucceeds(emp1.doc("users/emp1").update({ name: "Alice Updated" }));
  await assertFails(emp1.doc("users/emp1").update({ role: "admin" }));
  await assertFails(emp1.doc("users/emp1").update({ employeeId: "DDZZ999" }));
  await assertFails(emp1.doc("users/emp2").get());
  await assertFails(emp1.doc("users/emp2/fcm_tokens/tok2").get());
  await assertSucceeds(adm1.doc("users/emp2").get());
  await assertSucceeds(adm1.doc("admin_tokens/adm_tok1").get());
  await assertFails(emp1.doc("admin_tokens/adm_tok1").get());
});

test("Attendance auto-checkout protection and payroll/registry admin-only enforcement", async () => {
  const emp1 = testEnv.authenticatedContext("emp1").firestore();
  const mgr1 = testEnv.authenticatedContext("mgr1", { role: "manager" }).firestore();
  const adm1 = testEnv.authenticatedContext("adm1", { role: "admin" }).firestore();

  await assertSucceeds(emp1.doc("attendance/DDAB101_2026-10-20").get());
  await assertSucceeds(emp1.doc("attendance/DDAB101_2026-10-20").update({ isOnBreak: true }));
  await assertFails(emp1.doc("attendance/DDAB101_2026-10-19").update({ status: "FULL DAY" }));
  await assertFails(emp1.doc("attendance/DDAB101_2026-10-20").update({ isAutoCheckout: true }));
  await assertFails(emp1.doc("payroll_records/emp1_2026_10").get());
  await assertFails(mgr1.doc("payroll_records/emp1_2026_10").get());
  await assertSucceeds(adm1.doc("payroll_records/emp1_2026_10").get());
  await assertFails(emp1.doc("employee_id_registry/DDAB101").get());
  await assertSucceeds(adm1.doc("employee_id_registry/DDAB101").set({ uid: "emp1" }));
});

test("Leave approval permissions and immutable review history", async () => {
  const emp1 = testEnv.authenticatedContext("emp1").firestore();
  const mgr1 = testEnv.authenticatedContext("mgr1", { role: "manager" }).firestore();

  await assertFails(emp1.doc("leave_requests/lr1").update({ status: "Approved" }));
  await assertSucceeds(emp1.doc("leave_requests/lr1").update({ reason: "Updated reason" }));
  await assertSucceeds(mgr1.doc("leave_requests/lr1").update({ status: "Approved", reviewedBy: "mgr1" }));
  await assertSucceeds(mgr1.doc("leave_requests/lr1/history/h1").set({ decision: "Approved" }));
  await assertFails(emp1.doc("leave_requests/lr1/history/h1").update({ decision: "Rejected" }));
  await assertSucceeds(emp1.doc("leave_requests/lr1/history/h1").get());
});

test("Employee self-assigned task creation and restricted task updates", async () => {
  const emp1 = testEnv.authenticatedContext("emp1").firestore();
  const adm1 = testEnv.authenticatedContext("adm1", { role: "admin" }).firestore();

  await assertSucceeds(
    emp1.doc("tasks/self1").set({
      userId: "emp1",
      assignedTo: "emp1",
      assignedToUid: "emp1",
      assignedByUid: "emp1",
      assignedBy: "Self",
      status: "Pending",
      isCompleted: false,
    })
  );
  await assertFails(
    emp1.doc("tasks/spoof1").set({
      userId: "emp1",
      assignedTo: "emp2",
      assignedToUid: "emp2",
      assignedByUid: "emp1",
      assignedBy: "Self",
    })
  );
  await assertSucceeds(emp1.doc("tasks/task1").update({ status: "Completed", isCompleted: true }));
  await assertFails(emp1.doc("tasks/task1").update({ assignedBy: "Self" }));
  await assertSucceeds(adm1.doc("tasks/adm_task").set({ userId: "emp1", assignedToUid: "emp1", assignedBy: "Admin" }));
});

test("Storage profile image formats, SVG denial, chat_attachments & exports denial", async () => {
  const emp1 = testEnv.authenticatedContext("emp1").storage();
  const adm1 = testEnv.authenticatedContext("adm1", { role: "admin" }).storage();
  const sampleBytes = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);

  await assertSucceeds(
    emp1.ref("profile_images/emp1.jpg").put(sampleBytes, { contentType: "image/jpeg" }).then()
  );
  await assertFails(
    emp1.ref("profile_images/emp2.jpg").put(sampleBytes, { contentType: "image/jpeg" }).then()
  );
  await assertFails(
    emp1.ref("profile_images/emp1_1700000000.jpg").put(sampleBytes, { contentType: "image/jpeg" }).then()
  );
  await assertSucceeds(
    adm1.ref("profile_images/emp1_1700000000.jpg").put(sampleBytes, { contentType: "image/png" }).then()
  );
  await assertFails(
    emp1.ref("profile_images/emp1.jpg").put(Buffer.from("<svg/>"), { contentType: "image/svg+xml" }).then()
  );
  await assertFails(
    adm1.ref("profile_images/emp1_1700000001.jpg").put(Buffer.from("<svg/>"), { contentType: "image/svg+xml" }).then()
  );
  await assertFails(
    emp1.ref("chat_attachments/emp1/a.png").put(sampleBytes, { contentType: "image/png" }).then()
  );
  await assertFails(
    adm1.ref("exports/payroll.csv").put(Buffer.from("a,b"), { contentType: "text/csv" }).then()
  );
});
