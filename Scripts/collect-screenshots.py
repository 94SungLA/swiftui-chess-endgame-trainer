"""Copy selected named simulator XCTest attachments to the deliverable."""
import json
import shutil
import sys
from pathlib import Path

destination = Path("Screenshots")
destination.mkdir(exist_ok=True)
for argument in sys.argv[1:]:
    source = Path(argument)
    manifest = json.loads((source / "manifest.json").read_text())
    for test in manifest:
        for item in test["attachments"]:
            name = item["suggestedHumanReadableName"].split("_", 1)[0]
            if not item["isAssociatedWithFailure"] and name[:2].isdigit():
                shutil.copyfile(source / item["exportedFileName"], destination / (name + ".png"))
