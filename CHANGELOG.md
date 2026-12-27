[English](CHANGELOG.md) | [Português (Brasil)](CHANGELOG.pt-BR.md)

Unreleased
------
#### Documentation
* `@moduledoc`, `@doc`, `@typedoc`, and `@spec` in the modules, explaining the pipeline values
* README rewritten: `fallback(socket, error)`, installation from GitHub, and examples of the current API
* `ex_doc` configured, with README, CHANGELOG, and LICENSE
* Claude Skill in `skills/skeleton-phoenix-live-view-lib`, included in the package
* Documentation in English, with a Brazilian Portuguese version of the README, CHANGELOG, and skill

#### Maintenance
* `mix.lock` dependencies updated; the project compiles on Elixir 1.20 again
* Mix preferred environments in `cli/0`, keeping compatibility with Elixir earlier than 1.15
* `.tool-versions` and `Dockerfile` updated
* The return type of `is_authenticated/1` is now `as_boolean(term())` (`Boolean.t()` does not exist)

No change in behaviour or public API. Version requirements for users of the library have not changed.

1.0.1
------
#### Changes
* Live view fixes

1.0.0
------
#### Changes
* First release.
