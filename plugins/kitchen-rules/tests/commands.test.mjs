// Runs the shell commands in SKILL.md as they are written, on made-up files: they are what Claude copies.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { appendFileSync, chmodSync, mkdirSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { test } from 'node:test'
import { fileURLToPath } from 'node:url'

const skillDir = join(dirname(fileURLToPath(import.meta.url)), '../skills/review-memory')
const skill = readFileSync(join(skillDir, 'SKILL.md'), 'utf8')
const blocks = [...skill.matchAll(/```bash\n([\s\S]*?)```/g)].map(m => m[1])

/** The one command in SKILL.md that contains `marker`, with its placeholders filled in. */
function command(marker, values = {}) {
  const found = blocks.filter(b => b.includes(marker))
  assert.equal(found.length, 1, `one command with ${marker}`)
  let text = found[0]
  for (const [name, value] of Object.entries(values)) {
    assert.ok(text.includes(name), `the command has ${name}`)
    text = text.replaceAll(name, value)
  }
  return text
}
const temp = () => mkdtempSync(join(tmpdir(), 'kitchen-rules-'))
const sh = (text, home = temp()) => execFileSync('bash', ['-c', text], { encoding: 'utf8', env: { PATH: process.env.PATH, HOME: home } })

const human = { kind: 'human' }
const said = (content, more = {}) => ({ type: 'user', message: { role: 'user', content }, origin: human, ...more })
const queued = (prompt, more = {}) => ({ attachment: { type: 'queued_command', prompt, commandMode: 'prompt', origin: human, ...more }, type: 'attachment' })
const replied = text => ({ type: 'assistant', message: { role: 'assistant', content: [{ type: 'text', text }] } })
const answered = answers => ({
  type: 'user',
  message: { role: 'user', content: [{ type: 'tool_result', content: `Your questions have been answered: ${JSON.stringify(answers)}` }] },
  toolUseResult: { questions: [], answers },
})

function trace(lines, word) {
  const file = join(temp(), 'session.jsonl')
  writeFileSync(file, lines.map(l => JSON.stringify(l)).join('\n') + '\n')
  return sh(`${command('queued_command', { '<the path it printed>': file, '<word>': word }).trim()} || true`)
}

test('finds an ordinary message, a message typed while Claude worked, and a dialog answer', () => {
  assert.match(trace([said('never touch the walrus file')], 'walrus'), /never touch the walrus/)
  assert.match(trace([queued('stop, not the walrus file')], 'walrus'), /stop, not the walrus/)
  assert.match(trace([answered({ 'Which file?': 'not the walrus one' })], 'walrus'), /not the walrus one/)
})

test('shows what came just before the message', () => {
  const out = trace([replied('I will rename the helpers.'), said('no, not that, walrus')], 'walrus')
  assert.match(out, /I will rename the helpers/)
})

test('leaves out lines that are not the user talking', () => {
  const out = trace([
    said('summary walrus', { isCompactSummary: true, origin: undefined }),
    said('reminder walrus', { isMeta: true, origin: undefined }),
    said('peer walrus', { origin: { kind: 'peer' } }),
    queued('task walrus', { commandMode: 'task-notification', origin: { kind: 'task-notification' } }),
    { type: 'user', message: { role: 'user', content: [{ type: 'tool_result', content: 'file walrus' }] }, toolUseResult: { stdout: 'walrus' } },
  ], 'walrus')
  assert.equal(out, '')
})

// Built from pieces, so that secret scanners don't report this file.
const secrets = {
  'an AWS key id': 'AKIA' + 'IOSFODNN7EXAMPLE',
  'an AWS secret with slashes': 'wJalrXUtnFEMI' + '/K7MDENG/bPxRfiCYEXAMPLEKEY',
  'a GitHub token': 'ghp_' + 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8',
  'a short API key': 'sk-' + 'test-4f9a8b7c6d',
  'a Slack token': 'xoxb-' + '1234567890-abcdefghij',
  'a 32-character hex key': '9e107d9d372bb682' + '6bd81d3542a419d6',
  'a JWT': 'eyJhbGciOiJIUzI1NiJ9.' + 'eyJzdWIiOiIxMjM0In0.' + 'dozjgNryP4J3jVmNHl0w5N',
}
const labelled = {
  'password: X': 'hunter2-staging', 'my password is X': 'hunter2-staging', 'DB_PASSWORD=X': 'pa55', 'passwd = "X"': 'pa55!word',
  'api key: X': 'abc123', 'client_secret: X': 'q8Zp', 'token=X': 'tk99', 'Authorization: Bearer X': 'abcdef123456',
  'postgres://admin:X@db.example.com/shop': 's3cr3t',
}

test('hides secrets, in the message and in the lines before it', () => {
  const cases = [...Object.entries(secrets).map(([name, s]) => [name, s, s]), ...Object.entries(labelled).map(([t, s]) => [t, t.replace('X', s), s])]
  for (const [name, text, secret] of cases) {
    for (const shape of [text, `here\n${text}\nthanks`]) {
      const out = trace([said(shape), said(`walrus ${shape}`)], 'walrus')
      assert.match(out, /walrus/, `${name}: the message is still found`)
      assert.ok(!out.includes(secret), `${name} was printed: ${out}`)
    }
  }
})

test('keeps ordinary words readable', () => {
  const text = 'walrus: never touch risk-assessment or task-management in src/checkout/invoice-total.ts, tokens are cheap'
  assert.ok(trace([said(text)], 'walrus').includes(text))
})

test('keeps ordinary words that start like a key', () => {
  const text = 'walrus: pass skipLibCheck and skip-validation, run npm-check-updates, pkg-config and ghostscript'
  assert.ok(trace([said(text)], 'walrus').includes(text))
})

test('finds a message by a word that gets hidden', () => {
  assert.match(trace([said('leave src/checkout/payments/providers/stripe-webhook.ts alone')], 'stripe-webhook'), /leave \[hidden\] alone/)
  assert.match(trace([said('never rename checkoutPaymentProviderRegistry')], 'checkoutPaymentProviderRegistry'), /never rename \[hidden\]/)
})

test('does not match on the folder or branch a session ran in', () => {
  const where = { cwd: '/Users/me/code/walrus-shop/.claude/worktrees/keen-otter-1a2b3c', gitBranch: 'fix/walrus-totals' }
  assert.equal(trace([said('fix the rounding bug', where)], 'walrus'), '')
})

test('backups are private, even when the folder already existed', () => {
  const home = temp()
  mkdirSync(join(home, '.claude/kitchen-rules'), { recursive: true })
  chmodSync(join(home, '.claude/kitchen-rules'), 0o755)
  sh(command('chmod 700', { '<YYYY-MM-DD-HHMMSS>': '2026-07-01-090000' }), home)
  for (const dir of ['', '/2026-07-01-090000', '/2026-07-01-090000/after'])
    assert.equal(statSync(join(home, '.claude/kitchen-rules') + dir).mode & 0o777, 0o700, dir)
})

test('a note\'s checksum ignores its frontmatter and changes with its text', () => {
  const dir = temp()
  const file = join(dir, 'a note.md')
  const sum = () => sh(command('cksum', { '<memory folder>': dir })).match(/^\d+/)[0]
  writeFileSync(file, '---\nname: a\n---\n\nKeep it short.\n\n---\n\nMore.\n')
  const before = sum()
  writeFileSync(file, '---\nname: a\nmetadata:\n  reviewed: 2026-07-01, checksum 1\n---\n\nKeep it short.\n\n---\n\nMore.\n')
  assert.equal(sum(), before)
  appendFileSync(file, 'NEVER write more.\n')
  assert.notEqual(sum(), before)
})
