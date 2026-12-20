import importlib.util
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('job', Path(__file__).with_name('docker-image-prune-monitored.py'))
job = importlib.util.module_from_spec(spec)
spec.loader.exec_module(job)


class JobTests(unittest.TestCase):
    @patch.object(job, 'heartbeat', return_value=True)
    @patch.object(job.subprocess, 'run')
    def test_success(self, run, heartbeat):
        run.return_value.returncode = 0
        self.assertEqual(job.main(), 0)
        self.assertEqual(run.call_args.args[0], ['/usr/bin/docker', 'image', 'prune', '--all', '--filter', 'until=720h', '--force'])
        heartbeat.assert_called_once_with('up')

    @patch.object(job, 'heartbeat', return_value=True)
    @patch.object(job.subprocess, 'run', side_effect=OSError())
    def test_failed_execution_sends_down(self, run, heartbeat):
        self.assertEqual(job.main(), 1)
        heartbeat.assert_called_once_with('down')

    @patch.object(job, 'heartbeat', return_value=False)
    @patch.object(job.subprocess, 'run')
    def test_failed_delivery_fails_service(self, run, heartbeat):
        run.return_value.returncode = 0
        self.assertEqual(job.main(), 1)

    def test_invalid_credential_fails_closed(self):
        with tempfile.TemporaryDirectory() as d, patch.dict(os.environ, {'CREDENTIALS_DIRECTORY': d}):
            Path(d, 'push-url').write_text('invalid')
            self.assertFalse(job.heartbeat('up'))


if __name__ == '__main__':
    unittest.main()
