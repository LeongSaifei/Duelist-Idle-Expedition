"""Regression coverage for QA cases that previously reported a false success."""
import sys
import tempfile
from pathlib import Path
import unittest

from run_qa import CHECKS, Gate, _judge, _run_gate


class GateResultTests(unittest.TestCase):
    def setUp(self):
        self.runtime = Gate("demo", [], True, f"^RESULT: {CHECKS}$")
        self.result = "RESULT: 8 checks, 0 failures\n"

    def test_error_fails_even_with_exit_zero_and_successful_result(self):
        for error in ("ERROR: Failed loading resource", "SCRIPT ERROR: Parse Error",
                      "WARNING: ObjectDB instances were leaked at exit"):
            with self.subTest(error=error):
                self.assertTrue(_judge(self.runtime, 0, self.result + error))

    def test_failure_or_early_exit_cannot_pass(self):
        self.assertTrue(_judge(self.runtime, 0, "Godot started\n"))
        self.assertTrue(_judge(self.runtime, 0, "RESULT: 0 checks, 0 failures\n"))
        self.assertTrue(_judge(self.runtime, 0, "RESULT: 8 checks, 1 failures\n"))
        self.assertTrue(_judge(self.runtime, 1, self.result))

    def test_normal_warnings_and_ansi_pass(self):
        self.assertEqual(_judge(self.runtime, 0, "\x1b[32m" + self.result + "\x1b[0mWARNING: test\n"), [])

    def test_raw_logs_survive_failure(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)
            gate = Gate("demo", [sys.executable, "-c", "print('ERROR: asset missing')"], True)
            result = _run_gate(gate, path, None, path)
            self.assertEqual(result["status"], "fail")
            self.assertIn("asset missing", (path / result["log"]).read_text())
