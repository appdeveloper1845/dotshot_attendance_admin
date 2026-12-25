const assert = require("assert");

// Mock admin before requiring index.js
const mockFirestoreData = new Map();

const mockCollection = (collName) => ({
  doc: (docId) => ({
    get: async () => ({
      exists: mockFirestoreData.has(`${collName}/${docId}`),
      data: () => mockFirestoreData.get(`${collName}/${docId}`) || null,
      id: docId
    }),
    set: async (data, options) => {
      const existing = mockFirestoreData.get(`${collName}/${docId}`) || {};
      const merged = options && options.merge ? { ...existing, ...data } : data;
      mockFirestoreData.set(`${collName}/${docId}`, merged);
      return { id: docId };
    }
  }),
  where: () => ({
    get: async () => ({
      empty: true,
      docs: []
    })
  }),
  get: async () => ({
    empty: Array.from(mockFirestoreData.keys()).filter(k => k.startsWith(`${collName}/`)).length === 0,
    docs: Array.from(mockFirestoreData.entries())
      .filter(([k]) => k.startsWith(`${collName}/`))
      .map(([k, v]) => ({ id: k.split("/")[1], data: () => v }))
  })
});

const mockDb = {
  collection: mockCollection
};

process.env.GCLOUD_PROJECT = "dotshot-digital-attendance";
process.env.FIREBASE_CONFIG = JSON.stringify({ projectId: "dotshot-digital-attendance" });

const admin = require("../functions/node_modules/firebase-admin");

const firestoreFn = () => mockDb;
firestoreFn.FieldValue = {
  serverTimestamp: () => new Date().toISOString()
};

Object.defineProperty(admin, "firestore", {
  value: firestoreFn,
  configurable: true,
  writable: true
});

Object.defineProperty(admin, "messaging", {
  value: () => ({
    sendEachForMulticast: async () => ({ successCount: 0, failureCount: 0, responses: [] }),
    sendMulticast: async () => ({ successCount: 0, failureCount: 0, responses: [] })
  }),
  configurable: true,
  writable: true
});

// Now require functions
const functionsModule = require("../functions/index.js");

async function runTests() {
  console.log("Starting Cloud Functions Mock Trigger Tests...");

  // Setup mock user for employee lookup
  mockFirestoreData.set("users/emp_u123", {
    Username: "Aarav Sharma",
    empId: "EMP-101",
    Department: "Engineering",
    Designation: "Software Engineer",
    photoUrl: "https://example.com/aarav.png"
  });

  // TEST 1: Employee Check-In Event on attendance/{attendanceId}
  console.log("\n[Test 1] Simulating Employee Check-In event...");
  const checkInChange = {
    before: { exists: false, data: () => null },
    after: {
      exists: true,
      data: () => ({
        uid: "emp_u123",
        employeeId: "EMP-101",
        employeeName: "Aarav Sharma",
        date: "2026-10-13",
        checkInTime: "09:30 AM",
        status: "present"
      })
    }
  };
  const checkInContext = { params: { attendanceId: "EMP-101_2026-10-13" } };
  await functionsModule.onAttendanceWrite.run(checkInChange, checkInContext);

  const expectedCheckInDocId = "attendance_in_2026-10-13_emp_u123";
  const checkInNotif = mockFirestoreData.get(`admin_notifications/${expectedCheckInDocId}`);
  assert(checkInNotif, `Notification ${expectedCheckInDocId} should have been written to admin_notifications`);
  assert.strictEqual(checkInNotif.type, "attendance");
  assert.strictEqual(checkInNotif.employeeName, "Aarav Sharma");
  assert.strictEqual(checkInNotif.employeeId, "EMP-101");
  assert.strictEqual(checkInNotif.targetPage, "attendance");
  console.log("✓ Test 1 Passed: Check-In notification created deterministically:", checkInNotif.title, "-", checkInNotif.message);

  // TEST 2: Employee Check-Out Event on attendance/{attendanceId}
  console.log("\n[Test 2] Simulating Employee Check-Out event...");
  const checkOutChange = {
    before: {
      exists: true,
      data: () => ({
        uid: "emp_u123",
        employeeId: "EMP-101",
        employeeName: "Aarav Sharma",
        date: "2026-10-13",
        checkInTime: "09:30 AM",
        status: "present"
      })
    },
    after: {
      exists: true,
      data: () => ({
        uid: "emp_u123",
        employeeId: "EMP-101",
        employeeName: "Aarav Sharma",
        date: "2026-10-13",
        checkInTime: "09:30 AM",
        checkOutTime: "06:45 PM",
        status: "present",
        workingHours: "9.25"
      })
    }
  };
  const checkOutContext = { params: { attendanceId: "EMP-101_2026-10-13" } };
  await functionsModule.onAttendanceWrite.run(checkOutChange, checkOutContext);

  const expectedCheckOutDocId = "attendance_out_2026-10-13_emp_u123";
  const checkOutNotif = mockFirestoreData.get(`admin_notifications/${expectedCheckOutDocId}`);
  assert(checkOutNotif, `Notification ${expectedCheckOutDocId} should have been written to admin_notifications`);
  assert.strictEqual(checkOutNotif.type, "attendance");
  assert.strictEqual(checkOutNotif.targetPage, "attendance");
  console.log("✓ Test 2 Passed: Check-Out notification created deterministically:", checkOutNotif.title, "-", checkOutNotif.message);

  // TEST 3: Employee Break Start Event
  console.log("\n[Test 3] Simulating Employee Break Start event...");
  const breakStartChange = {
    before: {
      exists: true,
      data: () => ({
        uid: "emp_u123",
        employeeId: "EMP-101",
        date: "2026-10-13",
        checkInTime: "09:30 AM",
        isOnBreak: false,
        breaks: []
      })
    },
    after: {
      exists: true,
      data: () => ({
        uid: "emp_u123",
        employeeId: "EMP-101",
        date: "2026-10-13",
        checkInTime: "09:30 AM",
        isOnBreak: true,
        breakStartTime: "01:15 PM",
        breaks: [{ startTime: "01:15 PM", endTime: null }]
      })
    }
  };
  await functionsModule.onAttendanceWrite.run(breakStartChange, checkInContext);
  const breakStartDoc = Array.from(mockFirestoreData.entries()).find(([k]) => k.startsWith("admin_notifications/break_start_"));
  assert(breakStartDoc, "Break start notification should exist");
  assert.strictEqual(breakStartDoc[1].type, "break");
  console.log("✓ Test 3 Passed: Break Start notification created:", breakStartDoc[1].title);

  // TEST 4: Employee Break End Event
  console.log("\n[Test 4] Simulating Employee Break End event...");
  const breakEndChange = {
    before: {
      exists: true,
      data: () => ({
        uid: "emp_u123",
        employeeId: "EMP-101",
        date: "2026-10-13",
        checkInTime: "09:30 AM",
        isOnBreak: true,
        breakStartTime: "01:15 PM",
        breaks: [{ startTime: "01:15 PM", endTime: null }]
      })
    },
    after: {
      exists: true,
      data: () => ({
        uid: "emp_u123",
        employeeId: "EMP-101",
        date: "2026-10-13",
        checkInTime: "09:30 AM",
        isOnBreak: false,
        breaks: [{ startTime: "01:15 PM", endTime: "01:45 PM" }],
        breakMinutes: 30
      })
    }
  };
  await functionsModule.onAttendanceWrite.run(breakEndChange, checkInContext);
  const breakEndDoc = Array.from(mockFirestoreData.entries()).find(([k]) => k.startsWith("admin_notifications/break_end_"));
  assert(breakEndDoc, "Break end notification should exist");
  assert.strictEqual(breakEndDoc[1].type, "break");
  console.log("✓ Test 4 Passed: Break End notification created:", breakEndDoc[1].title);

  // TEST 5: Employee Login Event
  console.log("\n[Test 5] Simulating Employee Login event...");
  const loginChange = {
    before: {
      exists: true,
      data: () => ({
        Username: "Aarav Sharma",
        empId: "EMP-101",
        isLoggedIn: false,
        isOnline: false,
        lastLogin: "2026-10-12T09:00:00Z"
      })
    },
    after: {
      exists: true,
      data: () => ({
        Username: "Aarav Sharma",
        empId: "EMP-101",
        isLoggedIn: true,
        isOnline: true,
        lastLogin: "2026-10-13T09:15:00Z"
      })
    }
  };
  await functionsModule.onUserWrite.run(loginChange, { params: { userId: "emp_u123" } });
  const loginDoc = Array.from(mockFirestoreData.entries()).find(([k]) => k.startsWith("admin_notifications/login_emp_u123_"));
  assert(loginDoc, "Login notification should exist");
  assert.strictEqual(loginDoc[1].type, "login");
  console.log("✓ Test 5 Passed: Login notification created:", loginDoc[1].title);

  // TEST 6: Employee Logout Event
  console.log("\n[Test 6] Simulating Employee Logout event...");
  const logoutChange = {
    before: {
      exists: true,
      data: () => ({
        Username: "Aarav Sharma",
        empId: "EMP-101",
        isLoggedIn: true,
        isOnline: true,
        lastLogout: "2026-10-12T18:00:00Z"
      })
    },
    after: {
      exists: true,
      data: () => ({
        Username: "Aarav Sharma",
        empId: "EMP-101",
        isLoggedIn: false,
        isOnline: false,
        lastLogout: "2026-10-13T19:00:00Z"
      })
    }
  };
  await functionsModule.onUserWrite.run(logoutChange, { params: { userId: "emp_u123" } });
  const logoutDoc = Array.from(mockFirestoreData.entries()).find(([k]) => k.startsWith("admin_notifications/logout_emp_u123_"));
  assert(logoutDoc, "Logout notification should exist");
  assert.strictEqual(logoutDoc[1].type, "logout");
  console.log("✓ Test 6 Passed: Logout notification created:", logoutDoc[1].title);

  // TEST 7: Employee Profile Update Event
  console.log("\n[Test 7] Simulating Employee Profile Update event...");
  const profileChange = {
    before: {
      exists: true,
      data: () => ({
        Username: "Aarav Sharma",
        empId: "EMP-101",
        Department: "Engineering",
        Designation: "Software Engineer",
        MobileNumber: "9876543210"
      })
    },
    after: {
      exists: true,
      data: () => ({
        Username: "Aarav Sharma",
        empId: "EMP-101",
        Department: "Engineering",
        Designation: "Senior Software Engineer",
        MobileNumber: "9876543210"
      })
    }
  };
  await functionsModule.onUserWrite.run(profileChange, { params: { userId: "emp_u123" } });
  const profileDoc = Array.from(mockFirestoreData.entries()).find(([k]) => k.startsWith("admin_notifications/profile_updated_emp_u123_"));
  assert(profileDoc, "Profile update notification should exist");
  assert.strictEqual(profileDoc[1].type, "profile");
  console.log("✓ Test 7 Passed: Profile Update notification created:", profileDoc[1].title);

  // TEST 8: Employee Leave Request Create
  console.log("\n[Test 8] Simulating Leave Request Submission...");
  const leaveSnap = {
    exists: true,
    data: () => ({
      userId: "emp_u123",
      employeeId: "EMP-101",
      leaveType: "Sick Leave",
      totalDays: 2,
      reason: "Viral fever",
      date: "2026-10-15"
    })
  };
  await functionsModule.onLeaveRequestCreate.run(leaveSnap, { params: { leaveId: "leave_456" } });
  const leaveDoc = mockFirestoreData.get("admin_notifications/leave_req_leave_456");
  assert(leaveDoc, "Leave notification should exist");
  assert.strictEqual(leaveDoc.type, "leave");
  assert.strictEqual(leaveDoc.targetPage, "leave_requests");
  console.log("✓ Test 8 Passed: Leave Request notification created:", leaveDoc.title);

  // TEST 9: Employee EOD Report Create
  console.log("\n[Test 9] Simulating EOD Report Submission...");
  const eodSnap = {
    exists: true,
    data: () => ({
      userId: "emp_u123",
      employeeId: "EMP-101",
      date: "2026-10-13",
      hoursWorked: 8.5,
      tasksAccomplished: "Completed auth sync module"
    })
  };
  await functionsModule.onEodReportCreate.run(eodSnap, { params: { reportId: "emp_u123_2026-10-13" } });
  const eodDoc = mockFirestoreData.get("admin_notifications/eod_emp_u123_2026-10-13");
  assert(eodDoc, "EOD notification should exist");
  assert.strictEqual(eodDoc.type, "eod");
  assert.strictEqual(eodDoc.targetPage, "eod_reports");
  console.log("✓ Test 9 Passed: EOD Report notification created:", eodDoc.title);

  // TEST 10: Task Assignment Create
  console.log("\n[Test 10] Simulating Task Assignment...");
  const taskSnap = {
    exists: true,
    data: () => ({
      title: "Fix Push Notification Sync",
      assignedToUid: "emp_u123",
      priority: "high",
      status: "pending"
    })
  };
  await functionsModule.onTaskCreate.run(taskSnap, { params: { taskId: "task_789" } });
  const taskDoc = mockFirestoreData.get("admin_notifications/task_created_task_789");
  assert(taskDoc, "Task notification should exist");
  assert.strictEqual(taskDoc.type, "task");
  assert.strictEqual(taskDoc.targetPage, "tasks");
  console.log("✓ Test 10 Passed: Task Assignment notification created:", taskDoc.title);

  console.log("\n========================================================");
  console.log("ALL 10 CLOUD FUNCTION TRIGGER TESTS PASSED WITH 100% SUCCESS!");
  console.log("========================================================\n");
}

runTests().catch(err => {
  console.error("Test failed:", err);
  process.exit(1);
});
