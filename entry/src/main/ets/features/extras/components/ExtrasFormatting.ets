export function formatCents(cents: number): string {
  if (!Number.isSafeInteger(cents)) { return '金额不可用'; }
  const absolute: number = Math.abs(cents);
  const yuan: number = Math.floor(absolute / 100);
  const remainder: number = absolute % 100;
  return (cents < 0 ? '-¥' : '¥') + yuan.toString() + '.' + (remainder < 10 ? '0' : '') + remainder.toString();
}

// Forms accept yuan with at most two decimal places; arithmetic is performed in cents.
export function parseYuan(text: string): number | undefined {
  if (!/^(0|[1-9][0-9]*)(\.[0-9]{1,2})?$/.test(text)) { return undefined; }
  const parts: string[] = text.split('.');
  const fraction: string = parts.length === 2 ? (parts[1] + '0').substring(0, 2) : '00';
  const cents: number = Number(parts[0] + fraction);
  return Number.isSafeInteger(cents) && cents >= 0 ? cents : undefined;
}

export function currentShanghaiMonth(): string {
  const date: Date = new Date(Date.now() + 8 * 3600000);
  return monthLabel(date.getUTCFullYear(), date.getUTCMonth() + 1);
}

function monthLabel(year: number, month: number): string {
  return year.toString().padStart(4, '0') + '-' + month.toString().padStart(2, '0');
}

export function adjacentMonth(month: string, direction: number): string {
  const year: number = Number(month.substring(0, 4));
  const index: number = Number(month.substring(5, 7)) - 1;
  const absolute: number = year * 12 + index + direction;
  if (absolute < 0 || absolute >= 10000 * 12) { return month; }
  return monthLabel(Math.floor(absolute / 12), absolute % 12 + 1);
}
