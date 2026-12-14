import { posix } from 'node:path';

const front = 'README.md';
const shelf = 'docs/';
const longest = 1024;
const reach = `{0,${longest + 1}}`;
const pages = /\.(?:md|mkdn?|mdwn|mdown|markdown)$/i;
const foreign = /\.(?:textile|rdoc|org|creole|mediawiki|wiki|re?st(?:\.txt)?|asciidoc|adoc|asc|pod|litcoffee|ipynb)$/i;
const scoped = file => /^README\.[^/]+$/i.test(file) || file.startsWith(shelf);
const held = /[ \t]*(?:(?:>|[-*+]|\d+[.)]|\[\^[^\]\s]+\]:)[ \t]*)*/.source;
const fence = /^ {0,3}(?:`{3,}|~{3,})/;
const opening = /^```(?<info>[\w.+-]*)[ \t]*$/;
const closing = /^```[ \t]*$/;
const drawn = /^(?:mermaid|geojson|topojson|stl|math)$/i;
const empty = /^[ \t]*$/;
const matter = /^---[ \t]*$/;
const strange = /[\u0000-\u0008\u000B-\u001F\u007F\u2028\u2029\uFEFF]/;
const plain = /^#{1,6} (?<title>[A-Za-z0-9,.'()?!\/-]+(?: [A-Za-z0-9,.'()?!\/-]+)*)[ \t]*$/;
const loose = /^ {0,3}#{1,6}[ \t]+(?<title>(?:[ \t#]*[^ \t#])*)[ \t#]*$/;
const inline = new RegExp(`\\]\\((?=[ \\t]*\\n?[ \\t]*(?:<(?<pointed>[^<>\\n]${reach})>|(?<bare>[^ \\t\\n)]${reach})))`, 'g');
const defined = new RegExp(`(?<=^|\\n)${held}\\[(?!\\^[^\\]\\s]+\\]:)(?:\\\\[^]|[^\\[\\]\\\\])+\\]:(?=[ \\t]*\\n?[ \\t]*(?:<(?<pointed>[^<>\\n]${reach})>|(?<bare>[^ \\t\\n]${reach})))`, 'g');
const attributed = new RegExp(`\\b(?:src|href|poster)(?=[ \\t\\n\\f]*=[ \\t\\n\\f]*(?:"(?<double>[^"]${reach})"|'(?<single>[^']${reach})'|(?<bare>[^ \\t\\n\\f>]${reach})))`, 'gi');
const elsewhere = /^(?:https?:\/\/|mailto:)/i;
const vouched = /^(?!.*\/\/)[\w.\/#-]*$/;
const folderly = /(?:^|\/)(?:\.\.?)?$/;

const refused = {
  strange: 'a control character, a line separator or a byte order mark',
  fence: 'a code fence this check does not read: start and end each fence at the left margin with three backticks, and leave a blank line above it',
  drawn: 'a fence that GitHub draws as a diagram or a formula',
  matter: 'front matter',
};
const barred = [
  [/<(?:[!?]|(?:pre|script|style|textarea|select|template|noscript)\b)/i, 'an HTML comment, declaration or instruction, or an element that can hide what follows it (pre, script, style, textarea, select, template, noscript)'],
  [new RegExp(`^${held}\\$\\$`), 'a line that starts with $$'],
  [/\bsrcset[ \t\n\f]*=/i, 'a srcset attribute'],
];
const dead = {
  long: `a target longer than ${longest} characters`,
  written: 'a character this check does not vouch for: it vouches for letters, digits and _ . / # -, with no two slashes together',
  file: 'no such file or folder',
  folder: 'no such folder',
  line: 'the part after # names no heading of a page; this check does not vouch for line anchors such as #L12',
  heading: 'no such heading',
  unsure: "a heading this check does not vouch for: leave a blank line above it and keep its title to letters, digits, single spaces and , . ' ( ) ? ! / -",
  unread: 'a heading on a page this check refuses',
};

const lone = (lines, index) => index === 0 || empty.test(lines[index - 1]);
const opened = (lines, open) => !opening.test(lines[open]) || !lone(lines, open) ? refused.fence : drawn.test(lines[open].match(opening).groups.info) ? refused.drawn : undefined;
const slug = title => title.toLowerCase().replace(/[^a-z0-9 -]/g, '').replace(/ /g, '-');

function tally(flags) {
  let count = 0;
  return flags.map(flag => {
    count += flag ? 1 : 0;
    return count;
  });
}

function numbered(names) {
  const seen = new Map();
  return names.map(name => {
    const earlier = seen.get(name) ?? 0;
    seen.set(name, earlier + 1);
    return earlier === 0 ? name : `${name}-${earlier}`;
  });
}

function parse(text) {
  const lines = text.replace(/\r\n?/g, '\n').split('\n');
  const marked = lines.map(line => fence.test(line));
  const fences = tally(marked);
  const prose = lines.map((line, index) => marked[index] || fences[index] % 2 === 1 ? '' : line);
  const marks = marked.flatMap((mark, index) => mark ? [index] : []);
  const opens = marks.filter((mark, position) => position % 2 === 0);
  const closes = marks.filter((mark, position) => position % 2 === 1);
  const faults = [
    ...lines.flatMap((line, index) => strange.test(line) ? [[index, refused.strange]] : []),
    ...opens.map(open => [open, opened(lines, open)]).filter(([, reason]) => reason !== undefined),
    ...closes.flatMap(close => closing.test(lines[close]) ? [] : [[close, refused.fence]]),
    ...prose.flatMap((line, index) => barred.filter(([pattern]) => pattern.test(line)).map(([, reason]) => [index, reason])),
    ...(matter.test(lines[0]) ? [[0, refused.matter]] : []),
  ];
  const titles = (pattern, placed) => prose.flatMap((line, index) => placed(index) ? [slug(line.match(pattern)?.groups.title ?? '')] : []).filter(name => name !== '');
  const anchors = new Set(faults.length > 0 ? [] : numbered(titles(plain, index => lone(lines, index))));
  const near = new Set(numbered(titles(loose, () => true)));
  return { prose, faults, anchors, near };
}

function lined(text, finds) {
  let seen = 0;
  let line = 1;
  return finds.map(([at, target]) => {
    line += text.slice(seen, at).split('\n').length - 1;
    seen = at;
    return { line, target, long: target.length > longest };
  });
}

function written(prose) {
  const text = prose.join('\n');
  const named = [...text.matchAll(inline), ...text.matchAll(defined)].map(({ index, groups }) => [index, groups.pointed ?? groups.bare]);
  const set = [...text.matchAll(attributed)].map(({ index, groups }) => [index, groups.double ?? groups.single ?? groups.bare]);
  const finds = [...named, ...set].filter(([, target]) => target !== '' && !elsewhere.test(target));
  return lined(text, finds.sort(([first], [second]) => first - second));
}

function place(document, target) {
  const cut = target.indexOf('#');
  const [path, anchor] = cut < 0 ? [target, ''] : [target.slice(0, cut), target.slice(cut + 1)];
  const from = path.startsWith('/') ? '' : posix.dirname(document);
  const reached = path === '' ? document : posix.normalize(posix.join(from, path.replace(/^\/+/, ''))).replace(/\/$/, '');
  return { file: reached === '.' ? '' : reached, folder: path !== '' && folderly.test(path), anchor };
}

export function survey(files, load) {
  const read = new Map();
  const page = path => read.get(path) ?? read.set(path, parse(load(path))).get(path);
  const folders = new Set([...files].flatMap(file => file.split('/').slice(0, -1).map((part, depth, parts) => parts.slice(0, depth + 1).join('/'))));
  const documents = [...files].filter(file => scoped(file) && pages.test(file));
  const targets = documents.flatMap(document => written(page(document).prose).map(found => ({ document, ...found, ...place(document, found.target) })));
  const reaches = ({ file, folder }) => file === '' || (!folder && files.has(file)) || folders.has(file);
  const lands = ({ file, anchor }) => {
    const home = [file, file === '' ? front : `${file}/${front}`].find(candidate => pages.test(candidate) && files.has(candidate));
    if (home === undefined) return dead.line;
    const { anchors, faults, near } = page(home);
    if (anchors.has(anchor)) return undefined;
    if (faults.length > 0) return dead.unread;
    return near.has(anchor) ? dead.unsure : dead.heading;
  };
  const missing = found => found.long ? dead.long
    : !vouched.test(found.target) ? dead.written
    : !reaches(found) ? (found.folder ? dead.folder : dead.file)
    : found.anchor === '' ? undefined : lands(found);
  const broken = [
    ...[...files].filter(file => scoped(file) && foreign.test(file)).map(file => `${file} -> a format this check does not read`),
    ...documents.flatMap(document => page(document).faults.map(([index, reason]) => `${document}:${index + 1} -> ${reason}`)),
    ...targets.map(found => [found, missing(found)]).filter(([, reason]) => reason !== undefined).map(([found, reason]) => `${found.document}:${found.line} -> ${found.target} (${reason})`),
  ];
  return { documents, targets, broken };
}
