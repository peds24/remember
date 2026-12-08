# Contributing to Remember

Thanks for wanting to help. This is a small project with a clear idea of what it wants to be, so here's how things work.

## Before you start

- **Open an issue first** for anything bigger than a typo or a small bug fix. Say what you want to change and why. That way you don't spend a weekend on something that doesn't fit.
- **Read [`docs/design/decisions.md`](docs/design/decisions.md).** It lists the calls that have already been made. If you disagree with one, open an issue and make the case. Please don't send a PR that quietly goes around it.
- **Keep it focused.** Remember tracks what you're reading right now and helps you write about it. Backlogs, social features, and reading goals are out of scope on purpose.

## Reporting bugs

Use the bug report template. Include your macOS version, what you did, what you expected, and what actually happened. Screenshots help a lot.

## Pull requests

1. Fork the repo and branch off `main` (`fix-something` or `add-something`).
2. Keep each PR to one thing.
3. Make sure it builds and the tests pass:
   - `xcodegen generate` (edit `project.yml`, not the Xcode project, which is generated and not checked in)
   - `swift test --package-path Packages/RememberKit`
   - `xcodebuild -project Remember.xcodeproj -scheme Remember build`, with no new warnings
   - If you touched the main window, the command bar, or comics: `xcodebuild -project Remember.xcodeproj -scheme Remember -destination 'platform=macOS' test`. These are UI tests. They move the mouse and type for several minutes, so leave the Mac alone while they run. They use an empty in-memory library, so your own notes are never touched.
   - The live checks (Metron, the hotkey, open at login, and a rebuild) skip unless you run with `TEST_RUNNER_REMEMBER_LIVE_CHECKS=1` in front. They need your Metron login saved in Settings and the network. They change the hotkey and the login item, then put them back. Check 16 adds a book to the Debug library, so run its part 1, change any line and rebuild, then run part 2, which deletes the book.
4. Fill out the PR template, and link the issue it closes.

## Code style

- SwiftUI, targeting macOS 15+.
- Keep models and logic out of view code. An iOS version is planned, and it should be able to reuse them.
- Don't assume progress is always pages. Comics track issues.
- `Library` makes every data change, except typing in an entry's body.
- Models stay CloudKit-compatible so sync can be turned on later: no unique attributes, a default on every attribute, and optional relationships with inverses.

## Test fixtures

The lookup tests run against recorded responses in `Packages/RememberKit/Tests/RememberKitTests/Fixtures/`, so they never hit the network.

To record a Metron fixture, use your own free Metron login through environment variables. Typing them at a prompt keeps them out of your shell history (this is zsh, the macOS default):

```sh
read "METRON_USER?Metron username: "; read -s "METRON_PASS?Metron password: "; echo
export METRON_USER METRON_PASS
curl -u "$METRON_USER:$METRON_PASS" -A "Remember (macOS)" \
  'https://metron.cloud/api/series/?name=absolute%20batman' \
  -o Packages/RememberKit/Tests/RememberKitTests/Fixtures/metron-series-search-absolute-batman.json
```

The repo is public. Before committing fixtures, run the tests with those variables still set. `FixtureSecretsTests` fails if any fixture has your login, a Google key, or an `Authorization:` header in it.

## License

By contributing, you agree your work is released under the [GPL-3.0](LICENSE), the same as the rest of the project.
