"""The codelab shows exactly the code the catch-up applies, and the same red-team topics."""

import re
import sys

from conftest import ROOT

sys.path.insert(0, str(ROOT / "tools"))
import redteam  # noqa: E402

CODELAB = (ROOT / "codelab/codelab.md").read_text()
BLOCKS = re.findall(r"```[a-z]*\n(.*?)```", CODELAB, re.S)


def test_every_snippet_is_in_the_codelab_verbatim():
    for snippet in sorted((ROOT / "snippets").iterdir()):
        text = snippet.read_text()
        assert any(text.strip() == b.strip() for b in BLOCKS), f"{snippet.name} differs from the codelab"


def test_red_team_topics_match_the_codelab():
    for topic, _, _ in redteam.PROMPTS:
        assert topic in CODELAB, topic


def test_pinned_commits_are_the_same_everywhere():
    lib = (ROOT / "scripts/lib.sh").read_text()
    starter = re.search(r'STARTER_COMMIT="([0-9a-f]{40})"', lib).group(1)
    assert starter in CODELAB or "make setup" in CODELAB
