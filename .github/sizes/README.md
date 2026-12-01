# Files that grow no longer

A file the project writes that is over 1,400 lines gets no longer ([decision 198](../../docs/decisions/198.md)). [`check_sizes.py`](check_sizes.py), in the CI's Workflow audit check, holds each one to its line of [`ceilings.json`](ceilings.json), which is its length:

- A change that would add to one first moves a part of it into files of their own, in a pull request of its own that changes nothing else, and lowers its line.
- A fix that cannot wait may add to it, raising its line in the same pull request, and the split comes right after.
- A file that got shorter lowers its line; one back under 1,400 lines, or gone, leaves the list. A new file is never over 1,400 lines.

Counted: the files git tracks of code, pages, styles, scripts, workflows and documents (`WRITTEN`), their lines as an editor numbers them. Left out: data such as the catalog's JSON, lock files, the strings' catalog, patches of other projects, and links, such as the console's files that are the launcher's.

The check fails with what to do, file by file. Its tests: `python3 -m unittest discover -s .github/sizes -v`.
