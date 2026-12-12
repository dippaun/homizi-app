#!/usr/bin/env python3
"""Fill the password hash into demo_data.sql.

usage: apply_demo.py OUT.sql   (password read from $DEMO_PASSWORD_FILE,
default /workspace/homizi-backups/demo-password.txt; never printed)
For the local stack:  psql ... -f OUT.sql
For hosted: run OUT.sql through the Supabase SQL editor / MCP execute_sql.
"""
import os, sys, bcrypt
HERE = os.path.dirname(os.path.abspath(__file__))
pwf = os.environ.get('DEMO_PASSWORD_FILE', '/workspace/homizi-backups/demo-password.txt')
pw = open(pwf).read().strip().encode()
h = bcrypt.hashpw(pw, bcrypt.gensalt(rounds=10, prefix=b'2a')).decode()
sql = open(os.path.join(HERE, 'demo_data.sql')).read().replace('__DEMO_PW_HASH__', h)
open(sys.argv[1], 'w').write(sql)
os.chmod(sys.argv[1], 0o600)
print('written', sys.argv[1])
