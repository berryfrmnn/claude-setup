# Source and license status

This skill was **not written by the owner of this package**. It was copied from:

    https://github.com/adamlipecz/esp32-firmware-engineer-skill

That repository **carries no license file**. Under copyright law, a work with no
explicit license means the copyright is fully reserved by its creator and there is
no written permission to redistribute it. The skill is included here for
convenience, with full attribution to its original author.

If you would rather pull it straight from the source (and automatically get the
latest version), delete this folder and run:

    npx skills add https://github.com/adamlipecz/esp32-firmware-engineer-skill \
      --skill esp32-firmware-engineer -g --copy

Technical note: use `--copy`. Without that flag the CLI creates a symlink, which
breaks if the skill folder is moved or zipped.

## What you should know before using it

This skill ships six shell scripts in `scripts/` (`build.sh`, `flash.sh`,
`flash_monitor.sh`, `monitor.sh`, `menuconfig.sh`, and `common.sh`) plus one Python
script (`check_plugin_compatibility.py`). Those scripts are wrappers around ESP-IDF
commands, and they really do run when an agent uses them. They have been reviewed
and there is nothing suspicious in them: they do not download and execute code from
the internet, they do not touch credentials, they do not use sudo. Still, as with
any third-party skill, read them yourself before using them on a work machine.

**One file was deliberately left out.** The original repo has a `validate.sh` at the
skill root that points at an absolute path on its author's machine
(`/Users/adamlipecz/.codex/skills/...`). That script is a helper for validating a
skill while writing it, not something used when consuming the skill, and it is
guaranteed to fail on any machine other than its author's. So it was removed from
this package. If you pull the skill directly from the source with the command above,
that file comes along and you can safely ignore it.
