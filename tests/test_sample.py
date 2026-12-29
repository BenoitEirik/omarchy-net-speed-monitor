"""Tests for bin/net-speed-sample against a fake ip command and fake sysfs.

Run from the repository root: python3 -m unittest discover -s tests
"""
import os
import shutil
import stat
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "bin", "net-speed-sample")


class SampleTest(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="net-speed-monitor-")
        self.addCleanup(shutil.rmtree, self.root)
        self.bin = os.path.join(self.root, "bin")
        os.makedirs(self.bin)
        self.sysfs = os.path.join(self.root, "net")
        self.uptime = os.path.join(self.root, "uptime")
        self.set_uptime("1234.56 900.00\n")

    def set_uptime(self, text):
        with open(self.uptime, "w") as handle:
            handle.write(text)

    def fake_ip(self, stdout, status=0):
        path = os.path.join(self.bin, "ip")
        body = "#!/bin/sh\nprintf '%s\\n' " + repr(stdout) + "\nexit " + str(status) + "\n"
        with open(path, "w") as handle:
            handle.write(body)
        os.chmod(path, stat.S_IRWXU)

    def add_interface(self, name, rx, tx, rx_content=None, tx_content=None):
        stats = os.path.join(self.sysfs, name, "statistics")
        os.makedirs(stats, exist_ok=True)
        for filename, content in (("rx_bytes", rx_content if rx_content is not None else str(rx)),
                                  ("tx_bytes", tx_content if tx_content is not None else str(tx))):
            if content is not None:
                with open(os.path.join(stats, filename), "w") as handle:
                    handle.write(content + "\n")

    def run_script(self):
        env = {
            "PATH": self.bin + ":/usr/bin:/bin",
            "NET_SPEED_SYSFS": self.sysfs,
            "NET_SPEED_UPTIME_FILE": self.uptime,
            "LC_ALL": "C",
        }
        return subprocess.run(["sh", SCRIPT], env=env, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)

    def test_default_route_interface_and_counters(self):
        self.fake_ip("1.1.1.1 dev wlan0 src 192.168.1.4 uid 1000\n    cache")
        self.add_interface("wlan0", 123456, 7890)
        self.add_interface("tun0", 999, 999)
        result = self.run_script()
        self.assertEqual(result.stdout, "wlan0 123456 7890 1234.56\n")
        self.assertEqual(result.stderr, "")

    def test_vpn_or_other_interface_from_route_lookup(self):
        self.fake_ip("1.1.1.1 dev wg0 src 10.2.0.2 uid 1000")
        self.add_interface("wg0", 10, 20)
        self.assertEqual(self.run_script().stdout, "wg0 10 20 1234.56\n")

    def test_no_route_is_unavailable(self):
        self.fake_ip("RTNETLINK answers: Network is unreachable", status=2)
        self.assertEqual(self.run_script().stdout, "- 0 0 1234.56\n")

    def test_missing_ip_is_unavailable(self):
        self.assertEqual(self.run_script().stdout, "- 0 0 1234.56\n")

    def test_missing_counters_are_unavailable(self):
        self.fake_ip("1.1.1.1 dev wlan0 src 192.168.1.4 uid 1000")
        self.add_interface("wlan0", 0, 0, tx_content=None)
        os.remove(os.path.join(self.sysfs, "wlan0", "statistics", "tx_bytes"))
        self.assertEqual(self.run_script().stdout, "- 0 0 1234.56\n")

    def test_non_numeric_or_hostile_interface_is_refused(self):
        self.fake_ip("1.1.1.1 dev ../../etc src 192.168.1.4 uid 1000")
        self.add_interface("wlan0", 1, 2)
        self.assertEqual(self.run_script().stdout, "- 0 0 1234.56\n")

    def test_non_numeric_counters_are_refused(self):
        self.fake_ip("1.1.1.1 dev wlan0 src 192.168.1.4 uid 1000")
        self.add_interface("wlan0", 0, 0, rx_content="12 34")
        self.assertEqual(self.run_script().stdout, "- 0 0 1234.56\n")

    def test_bad_uptime_falls_back_to_zero(self):
        self.set_uptime("garbage\n")
        self.fake_ip("1.1.1.1 dev wlan0 src 192.168.1.4 uid 1000")
        self.add_interface("wlan0", 1, 2)
        self.assertEqual(self.run_script().stdout, "wlan0 1 2 0\n")


if __name__ == "__main__":
    unittest.main()
