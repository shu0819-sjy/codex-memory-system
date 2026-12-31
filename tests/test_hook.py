# -*- coding: utf-8 -*-
"""PreToolUse 安全钩子的零依赖行为测试。

运行：python tests/test_hook.py
"""
import json
import os
import subprocess
import sys
import unittest

HOOK = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "hooks", "pre_tool_guard.py")


def run_hook(payload_text):
    """以子进程方式运行钩子，返回解析后的 JSON 输出。"""
    proc = subprocess.run(
        [sys.executable, HOOK],
        input=payload_text.encode("utf-8"),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        timeout=30,
    )
    if proc.returncode != 0:
        raise AssertionError("hook exited with {}: {}".format(proc.returncode, proc.stderr.decode("utf-8", "replace")))
    return json.loads(proc.stdout.decode("utf-8"))


class PreToolGuardTest(unittest.TestCase):
    def test_plain_command_is_allowed(self):
        result = run_hook(json.dumps({"tool_name": "Bash", "tool_input": {"command": "ls -la"}}))
        self.assertEqual(result, {"continue": True})

    def test_env_read_is_blocked(self):
        result = run_hook(json.dumps({"tool_name": "Bash", "tool_input": {"command": "cat .env"}}))
        self.assertFalse(result["continue"])
        self.assertIn("stopReason", result)

    def test_private_key_copy_is_blocked(self):
        result = run_hook(json.dumps({
            "tool_name": "shell",
            "tool_input": {"command": "cp id_rsa /tmp/backup"},
        }))
        self.assertFalse(result["continue"])

    def test_destructive_command_is_blocked(self):
        result = run_hook(json.dumps({
            "tool_name": "Bash",
            "tool_input": {"command": "git reset --hard HEAD~1"},
        }))
        self.assertFalse(result["continue"])

    def test_write_content_is_not_treated_as_read(self):
        result = run_hook(json.dumps({
            "tool_name": "Write",
            "tool_input": {"file_path": "notes.md", "content": "文档里提到 .env 只是示例"},
        }))
        self.assertEqual(result, {"continue": True})

    def test_invalid_json_is_allowed(self):
        self.assertEqual(run_hook("not json at all"), {"continue": True})

    def test_empty_input_is_allowed(self):
        self.assertEqual(run_hook(""), {"continue": True})

    def test_non_dict_input_is_allowed(self):
        self.assertEqual(run_hook(json.dumps({"tool_name": "Bash", "tool_input": "cat .env"})), {"continue": True})


if __name__ == "__main__":
    unittest.main(verbosity=2)
