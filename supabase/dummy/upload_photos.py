#!/usr/bin/env python3
"""Upload demo photos as each demo user (normal app path: publishable key +
the user's own session, so storage RLS applies).

usage: upload_photos.py CONFIG_JSON   (reads SUPABASE_URL + SUPABASE_PUBLISHABLE_KEY
or SUPABASE_ANON_KEY from that file; password from $DEMO_PASSWORD_FILE).
Idempotent: x-upsert true. Prints only counts.
"""
import json, os, sys, time, urllib.request, urllib.error
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
cfg = json.load(open(sys.argv[1]))
base = cfg['SUPABASE_URL'].rstrip('/')
key = cfg.get('SUPABASE_PUBLISHABLE_KEY') or cfg.get('SUPABASE_ANON_KEY')
pw = open(os.environ.get('DEMO_PASSWORD_FILE', '/workspace/homizi-backups/demo-password.txt')).read().strip()
man = json.load(open(os.path.join(HERE, 'photo_manifest.json')))
only = set(sys.argv[2:])
def req(method, url, data=None, headers=None):
    r = urllib.request.Request(url, data=data, method=method, headers=headers or {})
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()
tokens = {}
ok = fail = 0
errs = []
for m in man:
    if only and m['email'] not in only: continue
    if m['email'] not in tokens:
        for attempt in range(4):
            st, body = req('POST', base + '/auth/v1/token?grant_type=password', json.dumps({'email': m['email'], 'password': pw}).encode(), {'apikey': key, 'Content-Type': 'application/json'})
            if st == 200: break
            time.sleep(3 * (attempt + 1))
        if st != 200:
            errs.append('login %s %s %s' % (m['email'], st, body[:120])); tokens[m['email']] = None; continue
        tokens[m['email']] = json.loads(body)['access_token']
    tok = tokens[m['email']]
    if not tok: fail += 1; continue
    src = m['src']
    path = os.path.join(ROOT, src) if src.startswith('assets/') else os.path.join(HERE, 'photos', src)
    data = open(path, 'rb').read()
    st, body = req('POST', '%s/storage/v1/object/%s/%s' % (base, m['bucket'], m['path']), data, {'apikey': key, 'Authorization': 'Bearer ' + tok, 'Content-Type': 'image/jpeg', 'x-upsert': 'true', 'cache-control': '3600'})
    if st in (200, 201): ok += 1
    else: fail += 1; errs.append('%s %s %s' % (m['path'][:60], st, body[:150]))
print('uploaded', ok, 'failed', fail, 'logins', sum(1 for t in tokens.values() if t))
for e in errs[:10]: print(' ', e)
