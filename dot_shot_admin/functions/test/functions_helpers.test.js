const test = require("node:test");
const assert = require("node:assert/strict");

const {
  isValidNotificationType,
  isValidFcmToken,
  isStaleTokenError,
  collectUniqueValidTokens,
  shouldDispatchNotification,
  canClaimDispatch,
  isAuthorizedLeaveReviewer,
  canReviewLeave,
} = require("../lib/fcm_dispatch_helpers");

const {
  MAX_LEAVE_RANGE_DAYS,
  resolveEodHours,
  expandInclusiveDateRange,
  resolveLeaveDates,
  formatLeaveDateRange,
} = require("../lib/schema_compat");

const {
  getOfficeConfig,
  getIstDateKey,
  calculateFinalStatus,
  calculateOvertimeMinutes,
  isProtectedAutoCheckout,
  isCompanyCalendarRecord,
  validateCheckInState,
  validateCheckOutState,
  validateGeofence,
  closeBreaksAndComputeMinutes,
  buildEmployeeIdPrefix,
  isValidEmployeeId,
} = require("../lib/attendance_authority_helpers");

test("EOD schema compatibility handles legacy hoursWorked and employee hours", () => {
  assert.equal(resolveEodHours({ hoursWorked: "8.0 hrs" }), "8.0 hrs");
  assert.equal(resolveEodHours({ hours: "8.5 hrs" }), "8.5 hrs");
  assert.equal(resolveEodHours({ totalHours: "07h 45m" }), "07h 45m");
  assert.equal(resolveEodHours({}), "");
});

test("Leave schema compatibility expands inclusive startDate/endDate ranges and respects cap", () => {
  assert.deepEqual(
    resolveLeaveDates({ selectedDates: ["2026-10-22", "2026-10-20", "2026-10-20"] }),
    ["2026-10-20", "2026-10-22"]
  );
  assert.deepEqual(resolveLeaveDates({ dates: ["2026-11-01"] }), ["2026-11-01"]);
  assert.deepEqual(
    resolveLeaveDates({ startDate: "2026-12-01", endDate: "2026-12-03" }),
    ["2026-12-01", "2026-12-02", "2026-12-03"]
  );
  assert.deepEqual(resolveLeaveDates({ date: "2026-12-05" }), ["2026-12-05"]);
  assert.equal(
    formatLeaveDateRange({ startDate: "2026-10-20", endDate: "2026-10-22" }),
    " (2026-10-20 – 2026-10-22, 3 days)"
  );
  assert.equal(
    expandInclusiveDateRange("2026-01-01", "2026-06-01").length,
    MAX_LEAVE_RANGE_DAYS
  );
});

test("FCM helpers validate types, deduplicate tokens, handle empty lists, and block concurrent duplicates", () => {
  assert.equal(isValidNotificationType("check_in"), true);
  assert.equal(isValidNotificationType("attendance"), true);
  assert.equal(isValidNotificationType("unknown_event"), false);
  assert.equal(isValidNotificationType(null), false);

  assert.equal(isValidFcmToken("valid_fcm_token_abcdef"), true);
  assert.equal(isValidFcmToken("short"), false);
  assert.equal(isStaleTokenError("messaging/invalid-registration-token"), true);
  assert.equal(isStaleTokenError("messaging/registration-token-not-registered"), true);
  assert.equal(isStaleTokenError("messaging/internal-error"), false);

  assert.deepEqual(
    collectUniqueValidTokens([" token_1234567890 ", "token_1234567890", null, "x"]),
    ["token_1234567890"]
  );
  assert.deepEqual(collectUniqueValidTokens([]), []);
  assert.deepEqual(collectUniqueValidTokens(null), []);

  assert.equal(shouldDispatchNotification("n1", { fcmDispatchedAt: {} }), false);
  assert.equal(canClaimDispatch("n1", { fcmDispatchStatus: "sending" }), false);
  assert.equal(canClaimDispatch("n1", { fcmDispatchStatus: "sent" }), false);
  assert.equal(canClaimDispatch("n1", { fcmDispatchStatus: "failed" }), true);
  assert.equal(shouldDispatchNotification("n1", {}), true);
});

test("Leave reviewer authorization prevents employee self-approval and manager self-approval", () => {
  assert.equal(isAuthorizedLeaveReviewer("admin"), true);
  assert.equal(isAuthorizedLeaveReviewer("manager"), true);
  assert.equal(isAuthorizedLeaveReviewer("employee"), false);

  assert.equal(canReviewLeave({ callerUid: "emp1", callerRole: "employee", targetUid: "emp1" }).allowed, false);
  assert.equal(canReviewLeave({ callerUid: "mgr1", callerRole: "manager", targetUid: "mgr1" }).allowed, false);
  assert.equal(canReviewLeave({ callerUid: "mgr1", callerRole: "manager", targetUid: "emp1" }).allowed, true);
  assert.equal(canReviewLeave({ callerUid: "adm1", callerRole: "admin", targetUid: "adm1" }).allowed, true);
});

test("Attendance status, overtime, break closure, duplicate, owner & auto-checkout guards", () => {
  const onTimeIn = new Date("2026-10-20T05:15:00Z"); // 10:45 IST
  const lateIn = new Date("2026-10-20T05:16:00Z"); // 10:46 IST
  const onTimeOut = new Date("2026-10-20T13:30:00Z"); // 19:00 IST
  const earlyOut = new Date("2026-10-20T13:29:00Z"); // 18:59 IST
  const overtimeOut = new Date("2026-10-20T14:30:00Z"); // 20:00 IST

  assert.equal(getIstDateKey(onTimeIn), "2026-10-20");
  assert.equal(calculateFinalStatus(onTimeIn, onTimeOut), "FULL DAY");
  assert.equal(calculateFinalStatus(onTimeIn, earlyOut), "HALF DAY");
  assert.equal(calculateFinalStatus(lateIn, overtimeOut), "HALF DAY");
  assert.equal(calculateOvertimeMinutes(onTimeOut), 0);
  assert.equal(calculateOvertimeMinutes(overtimeOut), 60);

  assert.equal(validateCheckInState(null, "u1").allowed, true);
  assert.equal(validateCheckInState({ checkInTime: "x", uid: "u1" }, "u1").allowed, false);
  assert.equal(validateCheckInState({ uid: "u2" }, "u1").allowed, false);
  assert.equal(validateCheckInState({ isWeekOff: true }, "u1").allowed, false);
  assert.equal(validateCheckInState({ checkoutType: "auto_checkout" }, "u1").allowed, false);

  assert.equal(validateCheckOutState(null, "u1").allowed, false);
  assert.equal(validateCheckOutState({ checkInTime: "x" }, "u1").allowed, false); // missing owner fails closed
  assert.equal(validateCheckOutState({ uid: "u2", checkInTime: "x" }, "u1").allowed, false);
  assert.equal(validateCheckOutState({ uid: "u1", checkInTime: "x", checkOut: "y" }, "u1").allowed, false);
  assert.equal(validateCheckOutState({ uid: "u1", checkInTime: "x", status: "Forgot Checkout" }, "u1").allowed, false);
  assert.equal(validateCheckOutState({ uid: "u1", checkInTime: "x", isAutoCheckout: true }, "u1").allowed, false);
  assert.equal(validateCheckOutState({ uid: "u1", checkIn: "x" }, "u1").allowed, true);

  assert.equal(isProtectedAutoCheckout({ checkoutType: "auto_checkout" }), true);
  assert.equal(isCompanyCalendarRecord({ isCompanyLeave: true }), true);

  const now = new Date("2026-10-20T13:30:00Z");
  const { closedBreaks, totalBreakMinutes } = closeBreaksAndComputeMinutes(
    [{ startTime: new Date("2026-10-20T13:00:00Z"), endTime: null }],
    now,
    (dt) => dt.toISOString()
  );
  assert.equal(totalBreakMinutes, 30);
  assert.equal(closedBreaks[0].endTime, now.toISOString());
});

test("Geofence validates coordinates, distance, mock signal, and missing office config", () => {
  assert.equal(getOfficeConfig({ OFFICE_LAT: "", OFFICE_LON: "75.9" }).configured, false);
  assert.equal(getOfficeConfig({ OFFICE_LAT: "999", OFFICE_LON: "75.9" }).configured, false);
  assert.equal(getOfficeConfig({ OFFICE_RADIUS_METERS: "0" }).configured, false);
  assert.equal(getOfficeConfig({}).configured, true);

  assert.equal(
    validateGeofence({
      userLat: 22.7144855,
      userLon: 75.9123616,
      officeLat: null,
      officeLon: 75.9123616,
    }).valid,
    false
  );
  assert.equal(
    validateGeofence({
      userLat: NaN,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
    }).valid,
    false
  );
  assert.equal(
    validateGeofence({
      userLat: 22.7244855,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
    }).valid,
    false
  );
  assert.equal(
    validateGeofence({
      userLat: 22.7144855,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
      isMocked: true,
    }).valid,
    false
  );
  assert.equal(
    validateGeofence({
      userLat: 22.7144855,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
      isMocked: false,
    }).valid,
    true
  );
});

test("Employee ID prefix and format validation", () => {
  assert.equal(buildEmployeeIdPrefix("Vikas Patel"), "DDVP");
  assert.equal(buildEmployeeIdPrefix("Anil"), "DDAN");
  assert.equal(buildEmployeeIdPrefix(""), "DDXX");
  assert.equal(isValidEmployeeId("DDVP2045"), true);
  assert.equal(isValidEmployeeId("EMP-ABCD"), true);
  assert.equal(isValidEmployeeId("BAD"), false);
});
