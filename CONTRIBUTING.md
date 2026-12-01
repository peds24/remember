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
3. Make sure it builds and the tests pass.
4. Fill out the PR template, and link the issue it closes.

## Code style

- SwiftUI, targeting macOS 15+.
- Keep models and logic out of view code. An iOS version is planned, and it should be able to reuse them.
- Don't assume progress is always pages. Comics will track issues.

## License

By contributing, you agree your work is released under the [GPL-3.0](LICENSE), the same as the rest of the project.
