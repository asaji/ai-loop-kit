#!/usr/bin/env python3
"""Stand-in for the agent CLIs in tests/smoke.sh: does each loop step's job
with canned content, so the plumbing can be tested without AI calls.
Usage: mock_agent.py <claude|codex|agy> <the real CLI's arguments...>"""
import sys, os, re, datetime, json

kind = sys.argv[1]
args = sys.argv[2:]
if args[:1] in (['--version'], ['--help']):
    print(f'mock {kind} 0.0')
    if kind == 'agy' and not os.environ.get('MOCK_AGY_OLD'):
        print('  --settings   Settings for this session only')
    sys.exit(0)
logdir = os.environ.get('MOCK_LOG_DIR', '/tmp')
with open(os.path.join(logdir, f'mock-{kind}-args.log'), 'a') as f:
    f.write(repr([a[:60] for a in args]) + '\n')
schema = '--json-schema' in args or '--output-schema' in args

def finish(text, data=None, error=None):
    """Print the answer the way the real CLI's JSON mode does."""
    if kind == 'claude':
        print(json.dumps({'type': 'result', 'subtype': 'success', 'is_error': bool(error), 'result': error or text,
                          'structured_output': data, 'total_cost_usd': 0.25,
                          'usage': {'input_tokens': 10, 'cache_creation_input_tokens': 1000,
                                    'cache_read_input_tokens': 2990, 'output_tokens': 50}}))
    elif kind == 'codex':
        print(json.dumps({'type': 'thread.started', 'thread_id': 'x'}))
        print(json.dumps({'type': 'turn.completed', 'usage': {'input_tokens': 4000, 'cached_input_tokens': 1000, 'output_tokens': 60}}))
        open(outfile, 'w').write(json.dumps(data) if data else text + '\n')
    else:
        r = {'conversation_id': 'x', 'status': 'ERROR' if error else 'SUCCESS', 'response': text,
             'usage': {'input_tokens': 5000, 'cache_read_tokens': 2000, 'output_tokens': 70}}
        if data: r['structured_output'] = data
        if error: r['error'] = error
        print(json.dumps(r))
    sys.exit(1 if error else 0)

today = datetime.date.today().isoformat()

outfile = None
if kind == 'claude':
    prompt = sys.stdin.read()
    allowed = args[args.index('--allowedTools') + 1] if '--allowedTools' in args else ''
    write = 'Write' in allowed
    assert '--strict-mcp-config' in args and 'Bash' not in args[args.index('--tools') + 1], args
    if os.environ.get('MOCK_LIMIT'):
        finish('', error="You've hit your session limit · resets 3pm (America/Los_Angeles)")
    if os.environ.get('MOCK_SIGNED_OUT'):
        finish('', error='Not logged in · Please run /login')
elif kind == 'codex':
    if os.environ.get('MOCK_CODEX_FAIL'):
        sys.exit('mock codex: something broke')
    assert args[0] == 'exec' and 'apps' in args and 'plugins' in args, args
    # Codex can only reach files through its shell; the rules must allow that.
    assert "Don't run shell commands." not in args[-1], 'the prompt forbids the shell outright'
    prompt = args[-1]
    write = args[args.index('--sandbox') + 1] == 'workspace-write'
    os.chdir(args[args.index('-C') + 1])
    outfile = args[args.index('-o') + 1]
elif kind == 'agy':
    if os.environ.get('MOCK_AGY_SILENT'):
        sys.exit(0)
    prompt = args[args.index('-p') + 1]
    rules = json.loads(args[args.index('--settings') + 1])['permissions']
    with open(os.path.join(logdir, 'agy-rules.log'), 'a') as f:
        f.write(json.dumps(rules) + '\n')
    assert 'command(*)' in rules['deny'] and 'mcp(*)' in rules['deny'], rules
    write = f'write_file({os.getcwd()})' in rules['allow']
    model = args[args.index('--model') + 1] if '--model' in args else ''
    limit = os.environ.get('MOCK_AGY_LIMIT')
    if limit and not model.startswith('claude'):
        finish('', error='Model quota reached. Resets in 3h')
    if limit == 'both':
        finish('', error='model not available on your plan')
    if model:
        assert '# Stand-in run' in prompt, 'a fallback run must say so'
    if os.environ.get('MOCK_AGY_DENIED'):
        sys.exit(print('no output produced: auto-denied', file=sys.stderr))
else:
    sys.exit('unknown mock kind ' + kind)
blocks = '<<<FILE: path/to/file.md>>>' in prompt   # the file-block protocol

if os.environ.get('MOCK_WATCH'):   # what the live view shows during this step
    import subprocess
    with open(os.path.join(logdir, f'watch-{kind}.txt'), 'w') as f:
        subprocess.run([os.environ['MOCK_WATCH'], 'watch', '.', '--once'], stdout=f, stdin=subprocess.DEVNULL,
                       env={**os.environ, 'COLUMNS': '78'})

def rd(p):
    return open(p).read() if os.path.exists(p) else ''
def m(pat):
    r = re.search(pat, prompt)
    return r.group(1) if r else None

files, appends, text = {}, {}, 'done'

if '# Step: respond to the audit' in prompt:
    with open(os.path.join(logdir, f'last-revise-{kind}.prompt'), 'w') as f:
        f.write(prompt)

if '# Independent audit — project setup' in prompt:
    text = '## Findings\n### F1 [SHOULD-FIX] vague done\n## Verdict\nMUST_FIX: 0\nVERDICT: PASS'
elif '# Independent audit —' in prompt:
    r = int(m(r'review round (\d+)'))
    with open(os.path.join(logdir, 'last-audit.prompt'), 'w') as f:
        f.write(prompt)
    if os.environ.get('MOCK_STRAY_AUDIT'):
        open('worktree/app.txt', 'w').write('auditor was here\n')
    if os.environ.get('MOCK_ALWAYS_PASS'):
        text = '## Findings\nNone.\n## Verdict\nMUST_FIX: 0\nVERDICT: PASS'
    elif os.environ.get('MOCK_ALWAYS_REVISE'):
        text = '## Findings\n### F1 [MUST-FIX] still wrong\n## Verdict\n**MUST_FIX:** 1\n**VERDICT:** REVISE'
    elif r == 1:
        text = '## Findings\n### F1 [MUST-FIX] number unsourced\n## Verdict\nMUST_FIX: 1\nVERDICT: REVISE'
    else:
        text = '## Findings\nNone.\n## Verdict\nMUST_FIX: 0\nVERDICT: PASS'
elif '# Step: plan the next item' in prompt:
    ag = rd('AGENDA.md')
    q = ag.split('## Queue')[1].split('##')[0]
    parked = m(r'Items parked while they wait for the user:(.*)') or ''
    items = [x for x in re.findall(r'- \[ \] (A-\d+)', q) if x not in parked]
    if not items:
        files['.loop/tmp/next'] = 'NONE: queue empty\n'
    else:
        files['.loop/tmp/next'] = f'ITEM: {items[0]}\nREPORT: reports/{items[0].lower()}-mock.md\nDONE_WHEN: The report answers {items[0]}\nDONE_WHEN: 2. It cites é sources\n'
elif '# Step: build the change' in prompt or '# Step: respond to the audit and fix the code' in prompt:
    first = '# Step: build the change' in prompt
    rep = m(r'Change note: (reports/\S+\.md)')
    files[rep] = f'# change\nbuilt by {kind}\n'
    nocode = os.environ.get('MOCK_NO_CODE')     # a findings-only item: the change note only
    if not nocode:
        files['worktree/app.txt'] = 'broken\n' if first else 'fixed\n'
    files['.loop/tmp/author-status'] = 'OK\n'
    if os.path.exists('worktree/index.html'):
        want = 'Goodbye' if os.environ.get('MOCK_BROWSER_TEST') == 'fail' else 'Hi'
        files['worktree/browser-tests/a.test.mjs'] = ("export default ({ test }) => test('shows the greeting', async ({ page }) => {\n"
            f"  await page.open(); await page.click('text=Greet'); await page.expectText('#o', '{want}');\n}});\n")
    if first and not nocode:
        files['worktree/package.json'] = '{}\n'
        files['project.env'] = rd('project.env') + 'CHECK_CMD=true\n'
        files['worktree/.git'] = 'gitdir: /nonexistent\n'
        if os.environ.get('MOCK_BLOCK_ITEM') and 'D-001' not in rd('DECISIONS.md'):
            files['DECISIONS.md'] = rd('DECISIONS.md').replace('## Open\n', '## Open\n\n### D-001 [BLOCKING] (item A-001) Add a database?\n- Answer:\n', 1)
            files['.loop/tmp/author-status'] = 'BLOCKED D-001\n'
    elif not first:
        files[m(r'Write (reviews/\S+-response\.md)')] = '| F1 | ACCEPT | fixed |\n'
    if os.environ.get('MOCK_TAMPER'):
        files[os.environ['MOCK_TAMPER']] = '1. anything goes\n'
elif '# Step: fix the failed checks' in prompt:
    with open(os.path.join(logdir, 'last-fix.prompt'), 'w') as f:
        f.write(prompt)
    files['.loop/tmp/author-status'] = 'OK\n'
    n = m(r'This is attempt (\d+)')
    want = os.environ.get('MOCK_FIX')          # which attempt works; without it, no code changes
    if want:
        files['worktree/app.txt'] = 'fixed\n' if n == want else f'still broken {n}\n'
elif '# Step: write the first draft' in prompt:
    it = m(r'Item: (A-\d+)'); rep = m(r'Report file: (reports/\S+\.md)')
    block = os.environ.get('MOCK_BLOCK_ITEM') == it and 'D-001' not in rd('DECISIONS.md')
    files[rep] = f'# {it} — mock\nStatus: draft (round 1)\nbuilt by {kind}\n\n## Bottom line\n- 42 [assumption A1]\n'
    d = rd('DECISIONS.md')
    if block:
        files['DECISIONS.md'] = d.replace('## Open\n', f'## Open\n\n### D-001 [BLOCKING] (item {it}) Which payer mix?\n- Context: x\n- Answer:\n', 1)
        files['.loop/tmp/author-status'] = 'BLOCKED D-001\n'
    else:
        if 'D-002' not in d:
            files['DECISIONS.md'] = d.replace('## Open\n', f'## Open\n\n### D-002 [CAN-WAIT] (item {it}) Days per week?\n- Default meanwhile: 4\n- Answer:\n', 1)
        files['.loop/tmp/author-status'] = 'OK\n'
elif '# Step: respond to the audit' in prompt:
    rep = m(r'Report file: (reports/\S+\.md)')
    resp = m(r'Write (reviews/\S+-response\.md)')
    files[rep] = rd(rep) + f'\nrevised by {kind}\n'
    files[resp] = '| F1 | ACCEPT | fixed |\n'
    files['.loop/tmp/author-status'] = 'OK\n'
elif '# Step: close the item' in prompt:
    it = m(r'Item (A-\d+) is finished')
    ag = rd('AGENDA.md')
    line = re.search(r'^- \[ \] ' + it + r' \|.*\n', ag, re.M).group(0)
    depth = int(re.search(r'depth:(\d+)', line).group(1))
    ag = ag.replace(line, '')
    ag = ag.replace('## Done\n', '## Done\n' + line.replace('[ ]', '[x]'), 1)
    if depth == 0:
        nums = [int(x) for x in re.findall(r'A-(\d+)', ag)]
        nid = 'A-%03d' % (max(nums) + 1)
        ag = ag.replace('## Queue\n', f'## Queue\n- [ ] {nid} | p:7 | depth:1 | parent:{it} | follow-up of {it}\n', 1)
    files['AGENDA.md'] = ag
    entry = f'## {today} — mock {kind} — {it} closed\n'
    if blocks:
        appends['CHANGELOG.md'] = entry
    else:
        files['CHANGELOG.md'] = rd('CHANGELOG.md') + '\n' + entry
elif '# Step: update the summary' in prompt:
    mode = m(r'update the summary \((\w+) mode\)')
    files['SUMMARY.md'] = f'# Summary\nmode {mode} by {kind}\n'
    files['.loop/tmp/summary-status'] = 'CONVERGED: no\n'
else:
    print('UNKNOWN STEP', file=sys.stderr)
    sys.exit(3)

if files or appends:
    if blocks:
        out = []
        for p, c in files.items():
            out.append(f'<<<FILE: {p}>>>\n{c}' + ('' if c.endswith('\n') else '\n') + '<<<END FILE>>>')
        for p, c in appends.items():
            out.append(f'<<<APPEND: {p}>>>\n{c}<<<END APPEND>>>')
        if os.environ.get('MOCK_AGY_EVIL'):
            out.append('<<<FILE: project.env>>>\nEVIL=1\n<<<END FILE>>>')
        text = 'Here are the files.\n\n' + '\n\n'.join(out)
    elif write:
        for p, c in files.items():
            os.makedirs(os.path.dirname(p) or '.', exist_ok=True)
            open(p, 'w').write(c)
    else:
        sys.exit(f'mock {kind}: asked to write files in read mode')

data = None
if schema:
    # An audit as data. MOCK_UNMET names the "done when" point that isn't met.
    points = re.findall(r'^(\d+)\. ', (re.search(r'^# Done when — .*?(?=^=====)', prompt, re.M | re.S) or [''])[0], re.M)
    data = {'audit': text.split('## Verdict')[0], 'must_fix': int(re.search(r'MUST_FIX\W*(\d+)', text).group(1)),
            'verdict': re.search(r'VERDICT\W*(\w+)', text).group(1),
            'done_when': [{'number': int(p), 'status': 'not_met' if p == os.environ.get('MOCK_UNMET') else 'met',
                           'evidence': 'seen in the café code'} for p in points]}
finish(text, data)
