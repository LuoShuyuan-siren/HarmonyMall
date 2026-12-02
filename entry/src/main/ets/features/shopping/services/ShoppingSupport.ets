import { ErrorCode, Failure, Success } from '../../../models/contracts/Result';

export function success<T>(value: T): Success<T> {
  const result: Success<T> = { ok: true, value: value };
  return result;
}

export function failure<T>(code: ErrorCode, message: string, retryable: boolean): Failure {
  const result: Failure = { ok: false, code: code, message: message, retryable: retryable };
  return result;
}

export function formatCents(cents: number): string {
  const negative = cents < 0;
  const absolute = negative ? -cents : cents;
  const yuan = Math.floor(absolute / 100);
  const fraction = absolute % 100;
  const fractionText = fraction < 10 ? '0' + fraction.toString() : fraction.toString();
  const body = '¥' + yuan.toString() + '.' + fractionText;
  return negative ? '-' + body : body;
}

export function currentShanghaiMonth(now: number): string {
  const shifted = new Date(now + 8 * 3600000);
  const year = shifted.getUTCFullYear().toString();
  const month = shifted.getUTCMonth() + 1;
  const monthText = month < 10 ? '0' + month.toString() : month.toString();
  return year + '-' + monthText;
}

export function formatShanghaiTime(epoch: number): string {
  const shifted = new Date(epoch + 8 * 3600000);
  return shifted.getUTCFullYear().toString() + '-' + twoDigits(shifted.getUTCMonth() + 1) + '-' +
    twoDigits(shifted.getUTCDate()) + ' ' + twoDigits(shifted.getUTCHours()) + ':' + twoDigits(shifted.getUTCMinutes());
}

function twoDigits(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

export function validQuantity(value: number): boolean {
  return Number.isInteger(value) && value >= 1 && value <= 99;
}

export function validRequestId(value: string): boolean {
  if (value.length < 1 || value.length > 64) {
    return false;
  }
  for (let index = 0; index < value.length; index++) {
    const code = value.charCodeAt(index);
    if (code <= 32 || code === 127) {
      return false;
    }
  }
  return true;
}

export function validPage(page: number, pageSize: number): boolean {
  return Number.isInteger(page) && page >= 1 && Number.isInteger(pageSize) && pageSize >= 1 && pageSize <= 50;
}

export function hasDuplicate(values: string[]): boolean {
  const seen: Set<string> = new Set<string>();
  for (let index = 0; index < values.length; index++) {
    const value = values[index];
    if (seen.has(value)) {
      return true;
    }
    seen.add(value);
  }
  return false;
}
