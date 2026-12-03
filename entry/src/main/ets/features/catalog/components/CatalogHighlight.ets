export interface CatalogTextSpan {
  value: string;
  matched: boolean;
}

// SQLite lower() folds ASCII without changing string offsets.
function foldAscii(value: string): string {
  return value.replace(/[A-Z]/g, (letter: string): string => letter.toLowerCase());
}

export function catalogHighlight(value: string, keyword: string): CatalogTextSpan[] {
  if (!keyword) {
    return [{ value, matched: false }];
  }
  const source = foldAscii(value);
  const term = foldAscii(keyword);
  const spans: CatalogTextSpan[] = [];
  let offset = 0;
  let match = source.indexOf(term);
  while (match !== -1) {
    if (match > offset) {
      spans.push({ value: value.slice(offset, match), matched: false });
    }
    offset = match + term.length;
    spans.push({ value: value.slice(match, offset), matched: true });
    match = source.indexOf(term, offset);
  }
  if (offset < value.length) {
    spans.push({ value: value.slice(offset), matched: false });
  }
  return spans;
}

export function catalogDescriptionExcerpt(name: string, description: string, keyword: string): string {
  if (!keyword) {
    return '';
  }
  const term = foldAscii(keyword);
  const match = foldAscii(description).indexOf(term);
  if (match === -1 || foldAscii(name).includes(term)) {
    return '';
  }
  const prefix = Array.from(description.slice(0, match));
  const suffix = Array.from(description.slice(match + keyword.length));
  return (prefix.length > 7 ? '…' : '') + prefix.slice(-7).join('') +
    description.slice(match, match + keyword.length) + suffix.slice(0, 10).join('') +
    (suffix.length > 10 ? '…' : '');
}
