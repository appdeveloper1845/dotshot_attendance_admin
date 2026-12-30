/**
 * Backward-compatible schema normalization helpers shared across
 * Employee App (`dot_shot_digital_attendance`) and Admin App (`dot_shot_admin`).
 */

const MAX_LEAVE_RANGE_DAYS = 62;
const YMD_REGEX = /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/;

/**
 * Resolves EOD worked hours from both legacy (`hoursWorked`) and
 * Employee App (`hours`) document schemas.
 */
function resolveEodHours(data) {
  if (!data || typeof data !== "object") return "";
  const candidate = data.hoursWorked ?? data.hours ?? data.totalHours ?? "";
  return String(candidate).trim();
}

function parseStrictUtcDate(ymd) {
  if (!YMD_REGEX.test(ymd)) return null;
  const [y, m, d] = ymd.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  if (
    dt.getUTCFullYear() !== y ||
    dt.getUTCMonth() + 1 !== m ||
    dt.getUTCDate() !== d
  ) {
    return null;
  }
  return dt;
}

function formatUtcDateKey(dt) {
  const y = dt.getUTCFullYear();
  const m = String(dt.getUTCMonth() + 1).padStart(2, "0");
  const d = String(dt.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

function expandInclusiveDateRange(startStr, endStr, maxDays = MAX_LEAVE_RANGE_DAYS) {
  const s = parseStrictUtcDate(startStr);
  const e = parseStrictUtcDate(endStr);
  if (!s || !e) {
    return [startStr, endStr].filter(Boolean).sort();
  }
  const from = s <= e ? s : e;
  const to = s <= e ? e : s;
  const out = [];
  const cursor = new Date(from.getTime());
  while (cursor <= to && out.length < maxDays) {
    out.push(formatUtcDateKey(cursor));
    cursor.setUTCDate(cursor.getUTCDate() + 1);
  }
  return out;
}

/**
 * Resolves leave dates from all supported schemas:
 * - Employee App multi-date: `selectedDates` or `dates` (array of YYYY-MM-DD)
 * - Legacy range: `startDate` / `endDate` (expanded inclusively, capped at 62 days)
 * - Single date: `date`
 */
function resolveLeaveDates(data) {
  if (!data || typeof data !== "object") return [];

  const rawList = Array.isArray(data.selectedDates) && data.selectedDates.length > 0
    ? data.selectedDates
    : (Array.isArray(data.dates) && data.dates.length > 0 ? data.dates : null);

  if (rawList) {
    return Array.from(
      new Set(
        rawList
          .map((d) => String(d || "").trim())
          .filter((d) => d.length > 0)
      )
    ).sort();
  }

  const start = data.startDate ? String(data.startDate).trim() : "";
  const end = data.endDate ? String(data.endDate).trim() : "";
  if (start && end && end !== start) {
    return expandInclusiveDateRange(start, end);
  }
  if (start) return [start];

  const primary = data.date ? String(data.date).trim() : "";
  return primary ? [primary] : [];
}

/**
 * Formats leave dates consistently for notification copy.
 */
function formatLeaveDateRange(data) {
  const dates = resolveLeaveDates(data);
  if (dates.length === 0) return "";
  if (dates.length === 1) return ` (${dates[0]})`;
  if (dates.length === 2) return ` (${dates[0]} – ${dates[1]})`;
  return ` (${dates[0]} – ${dates[dates.length - 1]}, ${dates.length} days)`;
}

module.exports = {
  MAX_LEAVE_RANGE_DAYS,
  resolveEodHours,
  expandInclusiveDateRange,
  resolveLeaveDates,
  formatLeaveDateRange,
};
