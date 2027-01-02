# Agent instructions

## Tests

Read [TESTS.md](TESTS.md) in full before you create, change, review or remove any test, and follow it. It applies to the Swift package tests, the UI tests and the script tests in `Scripts/test_*.py`.

- Before you write a test, answer its four questions under "Before writing a test". If no realistic bug would make the test fail, do not write it.
- Before you remove or merge a test, name the test that still catches the same bug, or the rule in `TESTS.md` that the test breaks. Never remove or weaken a test because it fails.
- After you write or rewrite a test, put the bug in by hand once, see the test fail, and take the bug out again.
- `TESTS.md` says what is worth testing. [CONTRIBUTING.md](CONTRIBUTING.md#deterministic-tests) says how tests are built here: fixed dates and ids, test data, doubles and the checks CI runs. Follow both.
