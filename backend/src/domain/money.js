/**
 * Money helpers. All amounts are stored as decimal numbers in the base
 * currency unit (e.g. EGP) and rounded to 2 dp at every arithmetic boundary
 * to avoid floating point drift. Paymob requires integer cents — see toCents.
 */
export const round2 = (n) => Math.round((n + Number.EPSILON) * 100) / 100;

export const toCents = (amount) => Math.round(round2(amount) * 100);

export const fromCents = (cents) => round2(cents / 100);

export const clampMoney = (n, min = 0) => Math.max(min, round2(n));

export default { round2, toCents, fromCents, clampMoney };
