# Branches

The [Branches workflow](../workflows/branches.yml) keeps the repository's branches to the ones in use. After every merge into main, every night and from the Actions tab, it deletes:

- the head branch of a closed pull request, merged or not, that is still at the commit the pull request ended on: the pull request keeps its commits, and **Restore branch** on its page brings the branch back;
- `release/v<version>`, once main's SideStore source lists that version or a later one: its release was merged, or a later one replaced it;
- what a workflow keeps for a branch (`launcher-screens/<branch>`, `builder-screens/<branch>`, `installer-captures/<branch>`, `catalog-covers/<branch>`) once that branch is gone or goes;
- a branch a workflow wrote and no longer writes, as a decision says: `telemetry-export`, since the export is its run's artifact ([decision 197](../../docs/decisions/197.md)).

It keeps main, the branches something reads (`gh-pages` and `live-covers`, the site GitHub Pages served and the covers Cartouche read before [decision 199](../../docs/decisions/199.md), which no one may change since; and `nxnative-measurements` and `nxnative-nobc-measurements`, the weekly pages for nxnative's developers and nxnative-nobc's, whose history keeps the weeks before), the head of every open pull request, and every branch with commits that no pull request ended on: work in progress, which only its author deletes. A pull request's branch pushed to again after the merge, with new work, stays too.

[`clean_branches.py`](clean_branches.py) makes the list from the API's branches and pull requests, and writes every branch with the reason it goes or stays to the run's summary. The workflow's second job, which runs nothing from the repository, deletes each branch only if it is still at the commit listed (`git push --force-with-lease`), so that a push made in between keeps it. Run from the Actions tab with **Dry run** ticked, or from another branch than main, the workflow only lists them.

Tests, in the CI's Workflow audit: `python3 -m unittest discover -s .github/branches -v` (the workflow's own tests need PyYAML).
