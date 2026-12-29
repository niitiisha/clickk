"""Check staged content, including files accidentally added with git add -f."""
import re
import subprocess
import sys
from pathlib import PurePosixPath

def git(*args):
    return subprocess.check_output(['git', *args])

blocked = re.compile(r"(?i)(?:^|/)(?:\.env(?:\..*)?|key\.properties|service-account.*\.json|client_secret.*\.json|.*\.(?:p12|p8|pfx|pem|key|cer|mobileprovision|jks|keystore))$")
secret = re.compile(rb"""(?i)sb_secret_[a-z0-9_-]{10,}|GOCSPX-[\w-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|eyJ[\w-]+\.eyJ[\w-]+\.|gh[pousr]_[a-z0-9]{20,}|github_pat_[a-z0-9_]{20,}|AKIA[0-9A-Z]{16}|postgres(?:ql)?://[^\s]+:[^\s]+@|/Users/[\w.-]+/|(?:password|client_secret|service_role_key)\s*[:=]\s*['"][^'"\n]{6,}['"]""")
failed = False
for path in git('ls-files','-z').decode().split('\0'):
    if not path:
        continue
    data = git('show', ':' + path)
    if (blocked.search(path) and PurePosixPath(path).name != '.env.example') or secret.search(data):
        print('Review possible private file or secret:', path, file=sys.stderr)
        failed = True
sys.exit(int(failed))
