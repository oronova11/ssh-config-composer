# ssh-config-composer

A small Bash utility that assembles an OpenSSH client configuration from ordered host fragments declared in a TOML file. The generated file is intended to be reviewed and copied into `~/.ssh/config`; the composer does not edit the live SSH configuration.

## Quick start

```sh
git clone https://github.com/oronova11/ssh-config-composer.git
cd ssh-config-composer
./bin/ssh-config-build --config ssh-config.toml --check
./bin/ssh-config-build --config ssh-config.toml
```

Expected output:

```text
ok: global -> fragments/00-global.conf
ok: work -> fragments/10-work.conf
checked 2 fragment(s)
wrote build/ssh_config
```

The default configuration writes `build/ssh_config` relative to the directory that contains `ssh-config.toml`.

## How it works

`ssh-config-build` reads `[output]` for the destination path and optional header, then walks each `[[fragment]]` entry in declaration order. Required fragments must exist; optional fragments are skipped with a diagnostic on stderr. The resulting file is a plain SSH config with a short fragment marker before each block, which makes review and diffing straightforward.

The composer does not expand environment variables, validate OpenSSH grammar, or resolve include cycles. Those responsibilities remain with `ssh_config(5)` and the operator.

## Configuration

The project configuration uses a deliberately small TOML subset: sections, string values, and booleans.

```toml
[output]
path = "build/ssh_config"
header = "# generated; edit ssh-config.toml instead"

[[fragment]]
name = "global"
path = "fragments/00-global.conf"
required = true

[[fragment]]
name = "work"
path = "fragments/10-work.conf"
required = false
```

`path` values are resolved relative to `--root`, which defaults to the directory holding the selected config file. `--output` overrides the configured destination.

## Command reference

| Flag | Meaning |
| --- | --- |
| `--config FILE` | TOML source; defaults to `ssh-config.toml` |
| `--root DIR` | Base directory for fragment paths |
| `--output FILE` | Override the configured output path |
| `--check` | Validate fragments without writing output |

Exit status is `0` on success, `2` for usage or configuration errors, and `1` when a required fragment is missing.

## Project layout

```text
bin/ssh-config-build   command line entry point
lib/composer.sh        TOML reader and ordered renderer
ssh-config.toml        example project configuration
fragments/             example host fragments
tests/run-tests.sh     end-to-end shell tests
```

## Development and tests

```sh
./tests/run-tests.sh
```

The tests create temporary fragments, check ordered composition, and confirm that a missing required fragment fails. No network access or package installation is needed.

## Limitations and license

The parser intentionally supports only the subset shown above. Quoted strings cannot contain escaped quotes, and fragment order is exactly the order in the file. Released under the MIT license; see `LICENSE`.
