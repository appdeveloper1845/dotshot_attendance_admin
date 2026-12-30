/**
 * Server-authoritative attendance, geofence, and employee ID helpers.
 *
 * Shift policy (IST, UTC+05:30):
 * - Start: 10:30 AM
 * - Late cutoff: 10:45 AM (<= 10:45 eligible for FULL DAY; >= 10:46 HALF DAY)
 * - End: 07:00 PM (19:00)
 * - Standard working minutes: 480 (8 hours)
 * - Allowed break minutes: 45
 * - Geofence radius: 50.0 m
 *
 * SECURITY NOTE:
 * Client-provided `isMocked` is strictly a weak signal, NEVER proof of a
 * genuine location. Authoritative enforcement must combine server-controlled
 * office coordinates, server timestamps, and Firebase App Check / Play Integrity.
 */

const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;
const LATE_CUTOFF_MINUTES = 10 * 60 + 45; // 10:45 AM IST
const OFFICE_END_MINUTES = 19 * 60; // 07:00 PM IST
const STANDARD_WORKING_MINUTES = 480;
const MAX_GEOFENCE_METERS = 50.0;

// Default office coordinates (override via env vars OFFICE_LAT / OFFICE_LON / OFFICE_RADIUS_METERS)
const DEFAULT_OFFICE_LAT = 22.7144855;
const DEFAULT_OFFICE_LON = 75.9123616;

function parseEnvCoord(rawValue, fallback, min, max, label) {
  if (rawValue === undefined || rawValue === null) {
    return { valid: true, value: fallback };
  }
  const trimmed = String(rawValue).trim();
  if (trimmed === "") {
    return { valid: false, error: `${label} is configured as empty.` };
  }
  const parsed = Number(trimmed);
  if (!Number.isFinite(parsed) || parsed < min || parsed > max) {
    return { valid: false, error: `${label} is out of valid range or non-numeric.` };
  }
  return { valid: true, value: parsed };
}

function getOfficeConfig(env = process.env) {
  const latRes = parseEnvCoord(env.OFFICE_LAT, DEFAULT_OFFICE_LAT, -90, 90, "OFFICE_LAT");
  const lonRes = parseEnvCoord(env.OFFICE_LON, DEFAULT_OFFICE_LON, -180, 180, "OFFICE_LON");
  if (!latRes.valid || !lonRes.valid) {
    return {
      configured: false,
      error: latRes.error || lonRes.error,
      latitude: null,
      longitude: null,
      maxMeters: MAX_GEOFENCE_METERS,
    };
  }

  let maxMeters = MAX_GEOFENCE_METERS;
  if (env.OFFICE_RADIUS_METERS !== undefined && env.OFFICE_RADIUS_METERS !== null) {
    const rawRadius = String(env.OFFICE_RADIUS_METERS).trim();
    const parsedRadius = Number(rawRadius);
    if (rawRadius === "" || !Number.isFinite(parsedRadius) || parsedRadius <= 0) {
      return {
        configured: false,
        error: "OFFICE_RADIUS_METERS is invalid.",
        latitude: null,
        longitude: null,
        maxMeters: MAX_GEOFENCE_METERS,
      };
    }
    maxMeters = parsedRadius;
  }

  return {
    configured: true,
    latitude: latRes.value,
    longitude: lonRes.value,
    maxMeters,
  };
}

function toIstParts(date) {
  const ist = new Date(date.getTime() + IST_OFFSET_MS);
  return {
    year: ist.getUTCFullYear(),
    month: ist.getUTCMonth() + 1,
    day: ist.getUTCDate(),
    hour: ist.getUTCHours(),
    minute: ist.getUTCMinutes(),
    minutesOfDay: ist.getUTCHours() * 60 + ist.getUTCMinutes(),
  };
}

function getIstDateKey(date) {
  const { year, month, day } = toIstParts(date);
  return `${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

function formatDurationHoursMinutes(totalMinutes) {
  const safe = Math.max(0, Math.floor(totalMinutes || 0));
  const h = Math.floor(safe / 60);
  const m = safe % 60;
  return `${String(h).padStart(2, "0")}h ${String(m).padStart(2, "0")}m`;
}

function formatOvertime(overtimeMinutes) {
  return `+${formatDurationHoursMinutes(overtimeMinutes)}`;
}

function calculateFinalStatus(checkInDate, checkOutDate) {
  if (!checkInDate || !checkOutDate) {
    throw new Error("Both checkInDate and checkOutDate are required.");
  }
  const inParts = toIstParts(checkInDate);
  const outParts = toIstParts(checkOutDate);
  const isLate = inParts.minutesOfDay > LATE_CUTOFF_MINUTES;
  const isEarlyOut = outParts.minutesOfDay < OFFICE_END_MINUTES;
  return isLate || isEarlyOut ? "HALF DAY" : "FULL DAY";
}

function calculateOvertimeMinutes(checkOutDate) {
  if (!checkOutDate) return 0;
  const outParts = toIstParts(checkOutDate);
  const extra = outParts.minutesOfDay - OFFICE_END_MINUTES;
  return extra > 0 ? extra : 0;
}

function isProtectedAutoCheckout(record) {
  if (!record || typeof record !== "object") return false;
  return (
    record.isAutoCheckout === true ||
    record.checkoutType === "auto_checkout" ||
    record.status === "Forgot Checkout"
  );
}

function isCompanyCalendarRecord(record) {
  if (!record || typeof record !== "object") return false;
  return (
    record.isWeekOff === true ||
    record.isCompanyLeave === true ||
    ["Week Off", "Office Leave", "Public Holiday", "Emergency Leave", "Custom Leave"].includes(
      record.status
    )
  );
}

function validateCheckInState(existingRecord, requesterUid) {
  if (!existingRecord) return { allowed: true };
  const ownerUid = existingRecord.uid || existingRecord.userId || "";
  if (requesterUid && ownerUid && ownerUid !== requesterUid) {
    return { allowed: false, reason: "Unauthorized attendance record owner." };
  }
  if (isCompanyCalendarRecord(existingRecord)) {
    return { allowed: false, reason: "Cannot check in on a company holiday or week off record." };
  }
  if (existingRecord.checkInTime || existingRecord.checkIn) {
    return { allowed: false, reason: "Duplicate check-in rejected." };
  }
  if (isProtectedAutoCheckout(existingRecord)) {
    return { allowed: false, reason: "Record finalized by auto-checkout." };
  }
  return { allowed: true };
}

function validateCheckOutState(existingRecord, requesterUid) {
  if (!existingRecord || (!existingRecord.checkInTime && !existingRecord.checkIn)) {
    return { allowed: false, reason: "Check-in is required before check-out." };
  }
  const ownerUid = existingRecord.uid || existingRecord.userId || "";
  if (!requesterUid || !ownerUid || ownerUid !== requesterUid) {
    return { allowed: false, reason: "Unauthorized attendance record owner." };
  }
  if (existingRecord.checkOutTime || existingRecord.checkOut) {
    return { allowed: false, reason: "Duplicate check-out rejected." };
  }
  if (isProtectedAutoCheckout(existingRecord)) {
    return { allowed: false, reason: "Record already finalized by auto-checkout." };
  }
  return { allowed: true };
}

function haversineMeters(lat1, lon1, lat2, lon2) {
  const toRad = (deg) => (deg * Math.PI) / 180;
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function validateGeofence({
  userLat,
  userLon,
  officeLat,
  officeLon,
  isMocked = false,
  maxMeters = MAX_GEOFENCE_METERS,
}) {
  // NOTE: Client `isMocked` is only an advisory signal; true spoofing cannot
  // be ruled out by client booleans alone.
  if (isMocked === true) {
    return { valid: false, reason: "Mock GPS signal detected." };
  }
  if (
    typeof officeLat !== "number" ||
    typeof officeLon !== "number" ||
    !Number.isFinite(officeLat) ||
    !Number.isFinite(officeLon) ||
    officeLat < -90 ||
    officeLat > 90 ||
    officeLon < -180 ||
    officeLon > 180 ||
    typeof maxMeters !== "number" ||
    !Number.isFinite(maxMeters) ||
    maxMeters <= 0
  ) {
    return { valid: false, reason: "Office geofence configuration is missing or invalid." };
  }
  if (
    typeof userLat !== "number" ||
    typeof userLon !== "number" ||
    !Number.isFinite(userLat) ||
    !Number.isFinite(userLon) ||
    userLat < -90 ||
    userLat > 90 ||
    userLon < -180 ||
    userLon > 180
  ) {
    return { valid: false, reason: "Invalid coordinates." };
  }
  const distance = haversineMeters(userLat, userLon, officeLat, officeLon);
  if (distance > maxMeters) {
    return {
      valid: false,
      distanceMeters: distance,
      reason: "Outside allowed office geofence.",
    };
  }
  return { valid: true, distanceMeters: distance };
}

function closeBreaksAndComputeMinutes(rawBreaks, nowDate, makeTimestamp) {
  const safeList = Array.isArray(rawBreaks) ? rawBreaks : [];
  let totalBreakMs = 0;
  const closedBreaks = safeList.map((b) => {
    const parseDate = (val) => {
      if (!val) return null;
      if (typeof val.toDate === "function") return val.toDate();
      const dt = val instanceof Date ? val : new Date(val);
      return Number.isNaN(dt.getTime()) ? null : dt;
    };
    const startDate = parseDate(b && b.startTime) || nowDate;
    const endDate = parseDate(b && b.endTime) || nowDate;
    const diff = Math.max(0, endDate.getTime() - startDate.getTime());
    totalBreakMs += diff;
    return {
      startTime: makeTimestamp(startDate),
      endTime: makeTimestamp(endDate),
    };
  });
  return {
    closedBreaks,
    totalBreakMinutes: Math.floor(totalBreakMs / 60000),
  };
}

function buildEmployeeIdPrefix(fullName) {
  const clean = String(fullName || "").trim();
  if (!clean) return "DDXX";
  const parts = clean.split(/\s+/).filter(Boolean);
  let initials = "XX";
  if (parts.length >= 2) {
    initials = (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
  } else if (parts[0].length >= 2) {
    initials = parts[0].substring(0, 2).toUpperCase();
  } else {
    initials = `${parts[0][0].toUpperCase()}X`;
  }
  initials = initials.replace(/[^A-Z]/g, "X");
  return `DD${initials}`;
}

function isValidEmployeeId(empId) {
  if (typeof empId !== "string") return false;
  return /^(DD[A-Z]{2}\d{3,}|EMP-[A-Z0-9]{4,})$/.test(empId.trim().toUpperCase());
}

module.exports = {
  LATE_CUTOFF_MINUTES,
  OFFICE_END_MINUTES,
  STANDARD_WORKING_MINUTES,
  MAX_GEOFENCE_METERS,
  getOfficeConfig,
  getIstDateKey,
  formatDurationHoursMinutes,
  formatOvertime,
  calculateFinalStatus,
  calculateOvertimeMinutes,
  isProtectedAutoCheckout,
  isCompanyCalendarRecord,
  validateCheckInState,
  validateCheckOutState,
  haversineMeters,
  validateGeofence,
  closeBreaksAndComputeMinutes,
  buildEmployeeIdPrefix,
  isValidEmployeeId,
};
