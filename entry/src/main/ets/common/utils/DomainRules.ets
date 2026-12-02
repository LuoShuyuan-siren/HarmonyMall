export function requireCents(value: number): number {
  if (!Number.isSafeInteger(value) || value < 0) { throw new Error('Invalid cents'); }
  return value;
}
export function lineTotal(unitPriceCents: number, quantity: number): number {
  requireCents(unitPriceCents);
  if (!Number.isInteger(quantity) || quantity < 1 || quantity > 99) { throw new Error('Invalid quantity'); }
  return requireCents(unitPriceCents * quantity);
}
export class MonthRange {
  public start: number;
  public end: number;
  constructor(start: number, end: number) { this.start = start; this.end = end; }
}
export function shanghaiMonthRange(month: string): MonthRange {
  if (!/^[0-9]{4}-(0[1-9]|1[0-2])$/.test(month)) { throw new Error('Invalid month'); }
  const year = Number(month.substring(0, 4));
  const index = Number(month.substring(5, 7)) - 1;
  // setUTCFullYear avoids Date.UTC's special mapping of years 00-99.
  const start = new Date(0);
  start.setUTCFullYear(year, index, 1);
  start.setUTCHours(0, 0, 0, 0);
  const end = new Date(start.getTime());
  end.setUTCMonth(index + 1);
  return new MonthRange(start.getTime() - 8 * 3600000, end.getTime() - 8 * 3600000);
}
