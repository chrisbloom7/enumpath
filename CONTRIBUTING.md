# Contributing

Thanks for being interested in improving Enumpath! We welcome [all kinds of contributions][how-to-contribute]. There are a couple of things you should know before contributing to this repository:

1. Unless your changes are related to an existing issue, please first open a new issue to discuss the changes you wish to make.
2. Please note we have a [code of conduct](#code-of-conduct), please follow it in all your interactions with the project.
3. Code quality is important to us! Please be prepared to to address all code quality comments, whether from a CI tool like Hound or directly from our maintainers, before we can accept your changes.

## Pull Request Process

1. Fork the repo.
2. Make sure the tests pass before you begin working.
3. Make your changes, with new passing tests. Follow the [Ruby Style Guide][ruby-style-guide].
4. Push to your fork using a [good commit message][a-note-about-git-commit-messages].
5. Submit a [good pull request][how-to-write-the-perfect-pull-request] from your fork to our project.
6. Others will give constructive feedback. This is a time for discussion and improvements, and making the necessary changes will be required before we can merge the contribution.

## Measuring performance

`benchmarks/baseline.rb` times a fixed set of paths and compares them with an earlier run. Record a baseline on your
machine before a change that could affect speed, then compare after it (idle machine, same Ruby both times):

```bash
git switch main && bundle exec ruby benchmarks/baseline.rb --json benchmarks/baseline.json
git switch my-branch && bundle exec ruby benchmarks/baseline.rb --compare benchmarks/baseline.json
```

`benchmarks/*.json` is ignored by git: absolute times only compare cleanly on the same machine and Ruby. Run-to-run
noise is about 1 to 4 percent, so repeat a run before trusting a smaller difference. The "x dig" column (each scenario
as a multiple of a native `Hash#dig`) is the number to compare across machines.

Changes to `.claude/` (Claude Code hooks and permissions) and `CLAUDE.md` get extra scrutiny: they run or steer Claude Code on a maintainer's machine, so `.github/CODEOWNERS` routes them to the maintainer for review.

## Code of Conduct

This project follows the [Code of Conduct](CODE_OF_CONDUCT.md) (Contributor Covenant 2.1). By participating you agree to abide by it. See that file for how to report a concern privately.

[a-note-about-git-commit-messages]: https://tbaggery.com/2008/04/19/a-note-about-git-commit-messages.html
[enumpath-gh]: https://github.com/chrisbloom7/enumpath
[how-to-contribute]: https://opensource.guide/how-to-contribute/
[how-to-write-the-perfect-pull-request]: https://blog.github.com/2015-01-21-how-to-write-the-perfect-pull-request/
[ruby-style-guide]: https://github.com/rubocop-hq/ruby-style-guide
