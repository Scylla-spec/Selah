const fs = require('fs');
const path = require('path');

const sourceDirectory = process.argv[2];
if (!sourceDirectory) {
  throw new Error(
    'Usage: node scripts/import_webp_usfm.js <extracted-usfm-directory> [output-file]',
  );
}

const outputFile =
  process.argv[3] || path.resolve(__dirname, '..', 'supabase', 'seed.sql');
const translationId = '90000000-0000-4000-8000-000000000001';
const bookCodes = [
  'GEN',
  'EXO',
  'LEV',
  'NUM',
  'DEU',
  'JOS',
  'JDG',
  'RUT',
  '1SA',
  '2SA',
  '1KI',
  '2KI',
  '1CH',
  '2CH',
  'EZR',
  'NEH',
  'EST',
  'JOB',
  'PSA',
  'PRO',
  'ECC',
  'SNG',
  'ISA',
  'JER',
  'LAM',
  'EZK',
  'DAN',
  'HOS',
  'JOL',
  'AMO',
  'OBA',
  'JON',
  'MIC',
  'NAM',
  'HAB',
  'ZEP',
  'HAG',
  'ZEC',
  'MAL',
  'MAT',
  'MRK',
  'LUK',
  'JHN',
  'ACT',
  'ROM',
  '1CO',
  '2CO',
  'GAL',
  'EPH',
  'PHP',
  'COL',
  '1TH',
  '2TH',
  '1TI',
  '2TI',
  'TIT',
  'PHM',
  'HEB',
  'JAS',
  '1PE',
  '2PE',
  '1JN',
  '2JN',
  '3JN',
  'JUD',
  'REV',
];

const nonVerseMarkers =
  /^(?:id|ide|h|toc\d*|mt\d*|mte\d*|ms\d*|mr|s\d*|sr|r|d|sp|ip|imi|im\d*|iot|io\d*|ior|iex|ili\d*|cl|cd|periph|rem|restore|sts|qa|qc|qr)$/;
const sourceFiles = fs.readdirSync(sourceDirectory);
const filesByCode = new Map();
const omittedEmptyVerseMarkers = [];

for (const filename of sourceFiles) {
  if (!filename.toLowerCase().endsWith('.usfm')) continue;
  const contents = fs.readFileSync(path.join(sourceDirectory, filename), 'utf8');
  const id = /^\\id\s+([A-Z0-9]+)/m.exec(contents)?.[1];
  if (id && bookCodes.includes(id)) {
    if (filesByCode.has(id)) throw new Error(`Duplicate USFM book: ${id}`);
    filesByCode.set(id, { filename, contents });
  }
}

const missing = bookCodes.filter((code) => !filesByCode.has(code));
if (missing.length) {
  throw new Error(`USFM archive is missing books: ${missing.join(', ')}`);
}

function stripUsfm(text) {
  return text
    .replace(/\\[fx]\b[\s\S]*?\\[fx]\*/g, ' ')
    .replace(/\\fig\b[\s\S]*?\\fig\*/g, ' ')
    .replace(/\|[^\\]*(?=\\\+?w\*)/g, ' ')
    .replace(/\\\+?wj\*/g, ' ')
    .replace(/\\\+?wj(?=\s|$)/g, ' ')
    .replace(/\\\+?w\*/g, ' ')
    .replace(/\\\+?w\s*/g, ' ')
    .replace(/\\(?:ca|cp|va|vp)\b\s+[^\\]*?\\(?:ca|cp|va|vp)\*/g, ' ')
    .replace(/\\[+a-zA-Z][\w+-]*\*/g, ' ')
    .replace(/\\[+a-zA-Z][\w+-]*(?=\s|$)/g, ' ')
    .replace(/\s+([,.;:!?])/g, '$1')
    .replace(/([“‘([{])\s+/g, '$1')
    .replace(/\s+([”’)\]}])/g, '$1')
    .replace(/\s+/g, ' ')
    .trim();
}

function parseBook(code, order) {
  const { filename, contents } = filesByCode.get(code);
  const displayName = /^\\toc2\s+(.+)$/m.exec(contents)?.[1]?.trim();
  if (!displayName) throw new Error(`${filename} is missing its \\toc2 name`);

  const chapters = new Set();
  const verses = [];
  let chapterNumber = 0;
  let currentVerse;

  for (const line of contents.replace(/^\uFEFF/, '').split(/\r?\n/)) {
    const markerMatch = /^\s*\\([A-Za-z0-9]+)\s*(.*)$/.exec(line);
    if (!markerMatch) {
      if (currentVerse) currentVerse.parts.push(line);
      continue;
    }

    const [, marker, remainder] = markerMatch;
    if (marker === 'c') {
      const chapterMatch = /^(\d+)/.exec(remainder);
      if (!chapterMatch) throw new Error(`Invalid chapter marker in ${filename}`);
      chapterNumber = Number(chapterMatch[1]);
      if (!Number.isInteger(chapterNumber) || chapterNumber < 1) {
        throw new Error(`Invalid chapter number in ${filename}`);
      }
      chapters.add(chapterNumber);
      currentVerse = undefined;
      continue;
    }

    if (marker === 'v') {
      const verseMatch = /^(\d+)(?:\s+|$)(.*)$/.exec(remainder);
      if (!verseMatch || chapterNumber < 1) {
        throw new Error(`Invalid verse marker in ${filename}`);
      }
      currentVerse = {
        chapterNumber,
        verseNumber: Number(verseMatch[1]),
        parts: [verseMatch[2]],
      };
      verses.push(currentVerse);
      continue;
    }

    if (nonVerseMarkers.test(marker)) {
      currentVerse = undefined;
      continue;
    }

    if (currentVerse) currentVerse.parts.push(remainder);
  }

  const chapterSequence = Array.from(chapters);
  if (
    !chapterSequence.length ||
    chapterSequence.some((chapter, index) => chapter !== index + 1)
  ) {
    throw new Error(`${filename} has missing or unordered chapters`);
  }

  const seenVerses = new Set();
  const retainedVerses = [];
  for (const verse of verses) {
    if (
      !Number.isInteger(verse.verseNumber) ||
      verse.verseNumber < 1 ||
      verse.chapterNumber > chapters.size
    ) {
      throw new Error(`Invalid verse number in ${filename}`);
    }
    const key = `${verse.chapterNumber}:${verse.verseNumber}`;
    if (seenVerses.has(key)) throw new Error(`Duplicate ${code} ${key}`);
    seenVerses.add(key);
    verse.text = stripUsfm(verse.parts.join(' '));
    if (!verse.text) {
      omittedEmptyVerseMarkers.push(`${code} ${key}`);
      continue;
    }
    const wordAttribute = /(?:strong|lemma)="[^"]*"/i.exec(verse.text);
    if (wordAttribute) {
      throw new Error(
        `Unstripped word attributes in ${code} ${key}: ${verse.text.slice(Math.max(0, wordAttribute.index - 50), wordAttribute.index + 100)}`,
      );
    }
    if (/\\[+a-z]/i.test(verse.text)) {
      throw new Error(`Unstripped USFM markup in ${code} ${key}`);
    }
    delete verse.parts;
    retainedVerses.push(verse);
  }

  return {
    id: `90000000-0000-4000-8001-${String(order).padStart(12, '0')}`,
    name: displayName,
    order,
    testament: order <= 39 ? 'Old Testament' : 'New Testament',
    chapterCount: chapters.size,
    verses: retainedVerses,
  };
}

const books = bookCodes.map((code, index) => parseBook(code, index + 1));
const verseCount = books.reduce((total, book) => total + book.verses.length, 0);

function sqlString(value) {
  return `'${value.replace(/'/g, "''")}'`;
}

function valuesSql(rows) {
  return rows.map((row) => `(${row.join(', ')})`).join(',\n');
}

const sql = [
  '-- World English Bible Protestant Edition (WEBP), public domain.',
  '-- Official source and terms: https://ebible.org/engwebp/copyright.htm',
  '-- Source format: https://ebible.org/Scriptures/engwebp_usfm.zip',
  '-- This local seed stores verse text only; USFM notes and layout markup are omitted.',
  'BEGIN;',
  '',
  'DO $$',
  'BEGIN',
  '  IF EXISTS (',
  '    SELECT 1 FROM public.bible_translations',
  `    WHERE abbreviation = 'WEBP' AND id <> '${translationId}'::uuid`,
  '  ) THEN',
  "    RAISE EXCEPTION 'A different translation already uses abbreviation WEBP';",
  '  END IF;',
  'END',
  '$$;',
  '',
  'INSERT INTO public.bible_translations',
  '  (id, name, abbreviation, language_code, licence_name, licence_url, attribution_text, is_active)',
  'VALUES',
  `  ('${translationId}', 'World English Bible Protestant Edition', 'WEBP', 'en', 'Public domain',`,
  `   'https://ebible.org/engwebp/copyright.htm', 'World English Bible Protestant Edition (WEBP), public domain. Source: eBible.org.', true)`,
  'ON CONFLICT (id) DO UPDATE SET',
  '  name = EXCLUDED.name,',
  '  abbreviation = EXCLUDED.abbreviation,',
  '  language_code = EXCLUDED.language_code,',
  '  licence_name = EXCLUDED.licence_name,',
  '  licence_url = EXCLUDED.licence_url,',
  '  attribution_text = EXCLUDED.attribution_text,',
  '  is_active = EXCLUDED.is_active;',
  '',
];

const bookRows = books.map((book) => [
  `'${book.id}'`,
  `'${translationId}'`,
  sqlString(book.name),
  String(book.order),
  sqlString(book.testament),
  String(book.chapterCount),
]);

sql.push(
  'INSERT INTO public.bible_books (id, translation_id, name, book_order, testament, chapter_count)',
  'VALUES',
  valuesSql(bookRows),
  'ON CONFLICT (id) DO UPDATE SET',
  '  translation_id = EXCLUDED.translation_id,',
  '  name = EXCLUDED.name,',
  '  book_order = EXCLUDED.book_order,',
  '  testament = EXCLUDED.testament,',
  '  chapter_count = EXCLUDED.chapter_count;',
  '',
);

const verseRows = [];
for (const book of books) {
  for (const verse of book.verses) {
    verseRows.push([
      `'${translationId}'`,
      `'${book.id}'`,
      String(verse.chapterNumber),
      String(verse.verseNumber),
      sqlString(verse.text),
    ]);
  }
}

for (let offset = 0; offset < verseRows.length; offset += 400) {
  sql.push(
    'INSERT INTO public.scripture_passages',
    '  (translation_id, book_id, chapter_number, verse_number, verse_text)',
    'VALUES',
    valuesSql(verseRows.slice(offset, offset + 400)),
    'ON CONFLICT (translation_id, book_id, chapter_number, verse_number)',
    'DO UPDATE SET verse_text = EXCLUDED.verse_text;',
    '',
  );
}

sql.push('COMMIT;', '');
fs.writeFileSync(outputFile, sql.join('\n'), 'utf8');
console.log(
  `Generated ${outputFile}: ${books.length} books, ${books.reduce((total, book) => total + book.chapterCount, 0)} chapters, ${verseCount} verses (${omittedEmptyVerseMarkers.length} empty source markers omitted${omittedEmptyVerseMarkers.length ? `: ${omittedEmptyVerseMarkers.join(', ')}` : ''}).`,
);
