"""Tests for the monitored image prune script. Docker and curl are fakes: nothing is pruned or sent."""
import os
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / 'docker-image-prune-monitored.sh'
SECRET = 'https://kuma.example.invalid/api/push/SECRETTOKEN123'


class Harness:
    def __init__(self, root, push_url=SECRET, docker_rc=0, curl_rc=0):
        self.root = Path(root)
        self.creds = self.root / 'creds'
        self.creds.mkdir()
        if push_url is not None:
            (self.creds / 'push-url').write_text(push_url)
        self.docker_log = self.root / 'docker.log'
        self.curl_args = self.root / 'curl.args'
        self.curl_stdin = self.root / 'curl.stdin'
        self._fake('docker', f'echo "$@" >> {self.docker_log}\nexit {docker_rc}\n')
        self._fake('curl', f'echo "$@" >> {self.curl_args}\ncat >> {self.curl_stdin}\nexit {curl_rc}\n')

    def _fake(self, name, body):
        path = self.root / name
        path.write_text('#!/bin/sh\n' + body)
        path.chmod(path.stat().st_mode | stat.S_IXUSR)

    def run(self):
        env = {
            'PATH': '/usr/bin:/bin',
            'CREDENTIALS_DIRECTORY': str(self.creds),
            'DOCKER_BIN': str(self.root / 'docker'),
            'CURL_BIN': str(self.root / 'curl'),
        }
        return subprocess.run(['/bin/bash', str(SCRIPT)], env=env, capture_output=True, text=True, timeout=30)

    def read(self, path):
        return path.read_text() if path.exists() else ''


class PruneTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.tmp = self._tmp.name

    def test_success_prunes_images_only_after_30_days_and_sends_up(self):
        h = Harness(self.tmp)
        r = h.run()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(h.read(h.docker_log).split(), ['image', 'prune', '--all', '--filter', 'until=720h', '--force'])
        self.assertIn('status=up', h.read(h.curl_stdin))

    def test_prune_failure_sends_down_and_fails(self):
        h = Harness(self.tmp, docker_rc=1)
        r = h.run()
        self.assertEqual(r.returncode, 1)
        self.assertIn('status=down', h.read(h.curl_stdin))
        self.assertNotIn('status=up', h.read(h.curl_stdin))

    def test_heartbeat_failure_fails_service(self):
        h = Harness(self.tmp, curl_rc=22)
        r = h.run()
        self.assertEqual(r.returncode, 1)

    def test_heartbeat_failure_after_prune_failure_fails(self):
        h = Harness(self.tmp, docker_rc=1, curl_rc=7)
        self.assertEqual(h.run().returncode, 1)

    def test_secret_not_in_arguments_or_output(self):
        h = Harness(self.tmp, curl_rc=22)
        r = h.run()
        self.assertNotIn('SECRETTOKEN123', h.read(h.curl_args) + h.read(h.docker_log))
        self.assertNotIn('SECRETTOKEN123', r.stdout + r.stderr)
        self.assertIn('SECRETTOKEN123', h.read(h.curl_stdin))

    def test_malicious_credentials_rejected_without_prune_or_execution(self):
        pwn = Path(self.tmp) / 'pwned'
        bad = [
            f'https://x.example.invalid/p"\noutput = "{pwn}"',
            f'https://x.example.invalid/$(touch {pwn})',
            f'https://x.example.invalid/`touch {pwn}`',
            f'https://x.example.invalid/p"; touch {pwn}; "',
            'https://x.example.invalid/p?status=up',
            'https://x.example.invalid/p#frag',
            'file:///etc/passwd',
            'invalid',
            '',
        ]
        for url in bad:
            with self.subTest(url=url):
                h = Harness(tempfile.mkdtemp(dir=self.tmp), push_url=url)
                r = h.run()
                self.assertNotEqual(r.returncode, 0)
                self.assertEqual(h.read(h.docker_log), '')
                self.assertEqual(h.read(h.curl_stdin), '')
                self.assertFalse(pwn.exists())

    def test_missing_credential_fails_without_prune(self):
        h = Harness(self.tmp, push_url=None)
        self.assertNotEqual(h.run().returncode, 0)
        self.assertEqual(h.read(h.docker_log), '')

    def test_default_binaries_are_absolute_and_unit_uses_credential(self):
        text = SCRIPT.read_text()
        self.assertIn('/usr/bin/docker', text)
        self.assertIn('/usr/bin/curl', text)
        unit = (HERE / 'docker-image-prune-monitored.service').read_text()
        self.assertIn('LoadCredential=push-url:/etc/docker-image-prune/push-url', unit)
        self.assertIn('ExecStart=/usr/local/libexec/docker-image-prune-monitored.sh', unit)


if __name__ == '__main__':
    unittest.main()
