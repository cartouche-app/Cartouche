"""Research only (.github/sheet-opening-research): the gallery's scenarios of
a game's sheet, each twice, the sheet as main has it, then the one whose lower
sections come later, for their screens to be compared pixel by pixel. scenarios.py SCENARIOS writes them
over SCENARIOS, and says their names on its output, comma-separated."""
import copy
import json
import sys
from pathlib import Path

PATH = Path(sys.argv[1])
document = json.loads(PATH.read_text(encoding="utf-8"))
sheets = [s for s in document["scenarios"] if s["screen"].startswith("sheet") and "device" not in s]
by_name = {s["name"]: s for s in sheets}


def like(name, new, **changes):
    scenario = dict(copy.deepcopy(by_name[name]), name=new, **changes)
    sheets.append(scenario)


# The technical details open, down the sheet; the whole sheet of a game with
# a copy; a drive whose sign-in Google ended.
like("iphone-sheet-manage", "research-details", height=1366, research=["-ResearchDetails", "1"])
like("iphone-sheet-manage-log", "research-details-log", height=1366, research=["-ResearchDetails", "1"])
like("iphone-sheet-unknown-game-whole", "research-unknown-details", category="manage", research=["-ResearchDetails", "1"])
like("iphone-sheet-results", "research-results-details", height=1366, research=["-ResearchDetails", "1"])
like("iphone-sheet-mine", "research-mine-whole", height=1366)
like("iphone-sheet-mine-german", "research-mine-german-whole", height=1366)
like("iphone-sheet-newer-build", "research-newer-build-manage", height=1366, category="manage")
like("iphone-sheet-games-folders", "research-games-folders-whole", height=1366)
like("iphone-sheet-other", "research-drive-signed-out", height=1366, work="drive-signed-out")
like("iphone-sheet-mine", "research-mine-drive-signed-out", height=1366, work="drive-signed-out", category="manage")
like("iphone-sheet-cloud", "research-cloud-details", height=1366, category="results", research=["-ResearchDetails", "1"])

twice = []
for scenario in sheets:
    more = scenario.pop("research", [])
    twice.append(dict(scenario, name=scenario["name"] + ".asis", research=more))
    twice.append(dict(scenario, name=scenario["name"] + ".later", research=more + ["-ResearchLater", "1"]))
document["scenarios"] = twice
PATH.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(",".join(s["name"] for s in twice))
