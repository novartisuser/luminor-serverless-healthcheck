import os
import xml.etree.ElementTree as ET
from pathlib import Path


def main():
    report = Path(os.environ["RUNNER_TEMP"]) / "staging-integration-results.xml"
    summary_path = Path(os.environ["GITHUB_STEP_SUMMARY"])

    with summary_path.open("a", encoding="utf-8") as summary:
        summary.write("\n## Staging Integration Tests\n\n")

        if not report.exists():
            summary.write("Integration test results are unavailable.\n")
            return

        root = ET.parse(report).getroot()

        suites = (
            [root]
            if root.tag == "testsuite"
            else list(root.findall("testsuite"))
        )

        totals = {
            key: sum(int(suite.get(key, 0)) for suite in suites)
            for key in ("tests", "failures", "errors", "skipped")
        }

        passed = (
            totals["tests"]
            - totals["failures"]
            - totals["errors"]
            - totals["skipped"]
        )

        summary.write("| Metric | Count |\n")
        summary.write("| --- | ---: |\n")
        summary.write(f"| Total tests | {totals['tests']} |\n")
        summary.write(f"| Passed | {passed} |\n")
        summary.write(f"| Failed | {totals['failures']} |\n")
        summary.write(f"| Errors | {totals['errors']} |\n")
        summary.write(f"| Skipped | {totals['skipped']} |\n")


if __name__ == "__main__":
    main()
