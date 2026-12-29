# A test job that ran no test fails

A test job is green when no test failed, and no test fails when none ran. That happens without anything saying so: the iPad's tests skip themselves anywhere but on an iPad, the storage tests without their servers, and xcodebuild's `-only-testing` runs nothing, and passes, for a class of tests that no longer exists. The job of the iPad's UI tests once ended without running a test ([#261](https://github.com/cartouche-app/Cartouche/pull/261)), red that time; green would have looked the same as a pass.

[`count_tests.py`](count_tests.py) counts the tests that ran, passed or failed, from what they left, and fails when none did, or when it finds no count at all. Skipped tests do not count.

- `--xcresult PATH`: the results bundle of xcodebuild's tests, as `xcresulttool` sums it up. [`harness.sh`](../../launcher/Harness/harness.sh) and [`uitests.sh`](../../launcher/Gallery/uitests.sh) run it on theirs, the harness's on the iPhone and on the iPad, the UI tests' on the iPad and on each part of the iPhone's, and fail a run that tested nothing, keeping xcodebuild's status when it failed.
- `--log PATH`: the log of `swift test` (XCTest's and Swift Testing's counts), of unittest, of `cargo test` or of `node --test`. Every step of the workflows that runs `swift test` keeps its log with `tee` and counts it: the launcher's tests ([App](../workflows/app.yml)), the storage tests ([Storage](../workflows/storage.yml)) and the Mac app's ([Builder](../workflows/builder.yml)). [`test_count_tests.py`](test_count_tests.py) fails a new one that does not.

unittest, from Python 3.12, which the workflows run, fails by itself when it ran no test.

A file of tests that no workflow runs says nothing either: `test_count_tests.py` fails for one, in Python or in JavaScript, that the steps of the workflows leave out, by its folder (`python3 -m unittest discover -s`), by its name, or by its package's `npm test`.
