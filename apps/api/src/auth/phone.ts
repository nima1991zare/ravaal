import { BadRequestException } from '@nestjs/common';

const PERSIAN = '۰۱۲۳۴۵۶۷۸۹';
const ARABIC = '٠١٢٣٤٥٦٧٨٩';

export function normalizeIranianPhone(input: string): string {
  const digits = input
    .trim()
    .replace(/[۰-۹]/g, (digit) => String(PERSIAN.indexOf(digit)))
    .replace(/[٠-٩]/g, (digit) => String(ARABIC.indexOf(digit)))
    .replace(/[\s()-]/g, '');
  let normalized = digits;
  if (normalized.startsWith('0098')) normalized = `+98${normalized.slice(4)}`;
  else if (normalized.startsWith('98')) normalized = `+${normalized}`;
  else if (normalized.startsWith('09'))
    normalized = `+98${normalized.slice(1)}`;
  if (!/^\+989\d{9}$/.test(normalized))
    throw new BadRequestException('PHONE_INVALID');
  return normalized;
}

export function maskPhone(phone: string): string {
  return `${phone.slice(0, 5)}***${phone.slice(-3)}`;
}
