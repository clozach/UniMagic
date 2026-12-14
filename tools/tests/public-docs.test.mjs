import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { exportSource } from '../export-source.mjs';
import { survey } from './doc-links.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '../..');
const read = path => readFileSync(path, 'utf8');
const ownSettings = { GIT_CONFIG_GLOBAL: '/dev/null', GIT_CONFIG_NOSYSTEM: '1' };

function exported(t) {
  const work = mkdtempSync(join(tmpdir(), 'unimagic-links-'));
  t.after(() => rmSync(work, { recursive: true, force: true }));
  const tree = join(work, 'export');
  return { tree, files: new Set(exportSource(root, tree).manifest.map(file => file.path)) };
}

test('every relative link in the README and the docs lands on an exported file and a heading that exists', t => {
  const { tree, files } = exported(t);
  const { documents, targets, broken } = survey(files, path => read(join(tree, path)));
  assert.ok(documents.includes('README.md') && documents.some(document => document.startsWith('docs/')));
  assert.ok(targets.some(found => found.anchor !== ''));
  assert.deepEqual(broken, []);
});

test('the link check answers each recorded Markdown form as recorded and reports every form that renders a dead link', () => {
  const { tree, page, forms } = JSON.parse(read(join(here, 'doc-link-forms.json')));
  const reports = form => {
    const file = form.file ?? page;
    const pages = new Map([...Object.entries(tree), [file, form.alone ? form.text : `${tree[file] ?? ''}\n${form.text}\n`]]);
    return survey(new Set(pages.keys()), path => pages.get(path)).broken.length > 0;
  };
  assert.deepEqual(forms.filter(form => reports(form) !== form.reports).map(form => form.name), []);
  assert.deepEqual(forms.filter(form => form.rendered === 'dead' && !form.reports).map(form => form.name), []);
});

test('the ignore list the export writes keeps none of the exported files out of a commit', t => {
  const { tree, files } = exported(t);
  const git = (...words) => execFileSync('git', ['-C', tree, ...words], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], env: { ...process.env, ...ownSettings } });
  git('init', '--quiet');
  const lines = git('status', '--porcelain', '--ignored', '--untracked-files=all').split('\n');
  assert.deepEqual(lines.filter(line => line.startsWith('!! ')), []);
  assert.equal(lines.filter(line => line.startsWith('?? ')).length, files.size);
});
