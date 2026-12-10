"""Keep the supported Flutter floor, minimum CI lane and consumer recipe aligned.

This is a source-policy check, not SDK execution or hardware verification.
"""

from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]


class FlutterSupportPolicyTest(unittest.TestCase):
    def test_flutter_floor_matches_minimum_ci_lane_and_consumer(self):
        workflow = (ROOT / '.github/workflows/ci.yml').read_text()
        self.assertRegex(workflow, r'FLUTTER_VERSION: "\d+\.\d+\.\d+"',
                         'CI must pin a stable Flutter version')
        minimum = workflow.split('  minimum-toolchain:', 1)[1].split('  format:', 1)[0]
        match = re.search(r'flutter-version: "(\d+\.\d+\.\d+)"', minimum)
        if match is None:
            self.fail('The minimum-toolchain lane must pin a stable Flutter version')
        version = match.group(1)
        for package in ('quick_blue', 'quick_blue/example', 'quick_blue_darwin',
                        'quick_blue_windows'):
            with self.subTest(package=package):
                manifest = (ROOT / package / 'pubspec.yaml').read_text()
                self.assertIn(f'flutter: ">={version}"', manifest)
        consumer = (ROOT / 'scripts/check-linux-consumer.py').read_text()
        self.assertIn(f"flutter: '>={version}'", consumer)

    def test_standalone_packages_keep_flutter_free_environment(self):
        for package in ('quick_blue_core', 'quick_blue_platform_interface',
                        'quick_blue_linux', 'quick_blue_linux/example'):
            with self.subTest(package=package):
                manifest = (ROOT / package / 'pubspec.yaml').read_text()
                environment = manifest.split('environment:', 1)[1].split('\n\n', 1)[0]
                self.assertNotIn('flutter:', environment)
                self.assertNotIn('sdk: flutter', manifest)


if __name__ == '__main__':
    unittest.main()
