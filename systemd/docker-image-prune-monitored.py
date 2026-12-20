#!/usr/bin/python3
"""Run the image-only maintenance job and report its outcome to Kuma."""
import os
import subprocess
import sys
import urllib.parse
import urllib.request


def heartbeat(status):
    try:
        with open(os.path.join(os.environ['CREDENTIALS_DIRECTORY'], 'push-url'), encoding='utf-8') as f:
            base = f.read().strip()
        parts = urllib.parse.urlsplit(base)
        if parts.scheme not in ('http', 'https') or not parts.netloc or parts.query or parts.fragment:
            raise ValueError('invalid heartbeat URL')
        url = base + '?' + urllib.parse.urlencode({'status': status, 'msg': 'image prune ' + ('completed' if status == 'up' else 'failed')})
        with urllib.request.urlopen(url, timeout=15) as response:
            if response.status != 200:
                raise RuntimeError('unexpected heartbeat response')
        return True
    except Exception:
        print('Heartbeat delivery failed', file=sys.stderr)
        return False


def main():
    try:
        result = subprocess.run(['/usr/bin/docker', 'image', 'prune', '--all', '--filter', 'until=168h', '--force'], check=False)
        ok = result.returncode == 0
    except OSError:
        print('Docker image prune could not be started', file=sys.stderr)
        ok = False
    sent = heartbeat('up' if ok else 'down')
    return 0 if ok and sent else 1


if __name__ == '__main__':
    sys.exit(main())
