import * as XLSX from 'xlsx';

function normalizeHeader(value) {
  return (value ?? '')
    .toString()
    .trim()
    .toLowerCase()
    .replace(/å/g, 'a')
    .replace(/ä/g, 'a')
    .replace(/ö/g, 'o')
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
}

export function parseSpreadsheetRows(buffer, filename = 'import.xlsx') {
  const workbook = XLSX.read(buffer, { type: 'buffer' });
  const firstSheetName = workbook.SheetNames[0];
  if (!firstSheetName) {
    return [];
  }

  const sheet = workbook.Sheets[firstSheetName];
  const matrix = XLSX.utils.sheet_to_json(sheet, {
    header: 1,
    raw: false,
    defval: '',
    blankrows: false,
    dateNF: 'yyyy-mm-dd',
  });

  if (matrix.length === 0) {
    return [];
  }

  const headers = matrix[0].map(normalizeHeader);

  return matrix
    .slice(1)
    .filter((row) => row.some((cell) => ((cell ?? '').toString().trim().length > 0)))
    .map((row, index) => {
      const item = { _rowNumber: index + 2, _sourceFile: filename };
      headers.forEach((header, cellIndex) => {
        if (!header) return;
        item[header] = row[cellIndex]?.toString().trim() ?? '';
      });
      return item;
    });
}

export function firstNonEmpty(row, keys) {
  for (const key of keys) {
    const value = row[key];
    if (value !== undefined && value !== null && value.toString().trim() !== '') {
      return value.toString().trim();
    }
  }
  return '';
}

export function parseOptionalInt(value) {
  const text = (value ?? '').toString().trim();
  if (!text) return null;
  const parsed = Number(text.replace(/\s+/g, '').replace(',', '.'));
  if (!Number.isFinite(parsed)) return null;
  return Math.round(parsed);
}
