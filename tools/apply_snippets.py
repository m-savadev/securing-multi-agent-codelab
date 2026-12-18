"""Put the codelab's code into Google's starter app: the catch-up for step 6.

    python3 tools/apply_snippets.py lab            # fill in every Task the attendee hasn't done
    python3 tools/apply_snippets.py lab --fail-closed   # also switch to the fail-closed bonus

Each Task comment pair is replaced by the matching file in snippets/. Tasks already done are
left alone, so it is safe to run after a partial attempt.
"""

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SNIPPETS = ROOT / "snippets"

# (file in the starter, exact placeholder text, snippet file)
TASKS = [
    (
        "app/main.py",
        "# Task 2: import Model Armor and the new safety_util\n# add import statements here\n",
        "task2_imports.py",
    ),
    (
        "app/main.py",
        "# Task 3: Model Armor configuration\n# add configuration here\n",
        "task3_config.py",
    ),
    (
        "app/main.py",
        "    # Task 4: Model Armor safety check before going to agent\n    # add code here\n",
        "task4_check.py",
    ),
    (
        "app/frontend/app.js",
        "        // Task 5: display error to user\n        // add code here\n",
        "task5_error.js",
    ),
]

FAIL_OPEN = (
    "    except Exception as e:\n"
    "        # Fail open: if the guard can't be reached, log it and let the prompt through\n"
    '        logger.error(f"Model Armor check failed: {e}")\n'
    "        detected_filters = None\n"
)


def apply(lab: Path, fail_closed: bool = False) -> list[str]:
    done = []
    for rel, placeholder, snippet in TASKS:
        path = lab / rel
        text = path.read_text()
        if placeholder in text:
            path.write_text(text.replace(placeholder, (SNIPPETS / snippet).read_text()))
            done.append(f"{rel}: {snippet}")
    if fail_closed:
        path = lab / "app/main.py"
        text = path.read_text()
        if FAIL_OPEN in text:
            path.write_text(text.replace(FAIL_OPEN, (SNIPPETS / "bonus_fail_closed.py").read_text()))
            done.append("app/main.py: bonus_fail_closed.py")
    return done


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("lab", type=Path)
    parser.add_argument("--fail-closed", action="store_true")
    args = parser.parse_args()
    if not (args.lab / "app/main.py").exists():
        print(f"No app/main.py under {args.lab}. Run: make setup", file=sys.stderr)
        return 1
    done = apply(args.lab, args.fail_closed)
    for item in done:
        print(f"  filled in {item}")
    if not done:
        print("  nothing to fill in: every Task is already done")
    return 0


if __name__ == "__main__":
    sys.exit(main())
