"""Runs LandSandBoat's database migrations for a player's world, without git or questions.

The launcher calls this after it has imported a new server version's tables. tools/dbtool.py does
the same job for developers, but it needs a git checkout. The connection comes from the same
XI_NETWORK_SQL_* variables that dbtool.py and the servers use.
"""

import importlib
import os
import pathlib
import sys

import mariadb

TOOLS = pathlib.Path(__file__).resolve().parent


def main() -> int:
    # Some migrations write migration_errors.log and open files relative to tools/
    os.chdir(TOOLS)
    sys.path.insert(0, str(TOOLS))
    db = mariadb.connect(
        host=os.environ["XI_NETWORK_SQL_HOST"],
        port=int(os.environ["XI_NETWORK_SQL_PORT"]),
        user=os.environ["XI_NETWORK_SQL_LOGIN"],
        password=os.environ["XI_NETWORK_SQL_PASSWORD"],
        database=os.environ["XI_NETWORK_SQL_DATABASE"],
    )
    cur = db.cursor()
    errors = TOOLS / "migration_errors.log"
    errors.unlink(missing_ok=True)

    modules = [
        importlib.import_module("migrations." + path.stem)
        for path in sorted((TOOLS / "migrations").glob("[0-9]*.py"))
    ]

    # Checked first and run afterwards, in the order dbtool.py uses
    needed = []
    for module in modules:
        module.check_preconditions(cur)
        if module.needs_to_run(cur):
            needed.append(module)

    for module in needed:
        print("Migration: " + module.migration_name(), flush=True)
        module.migrate(cur, db)
    db.commit()

    # Most migrations print their database errors and carry on, so ask again instead of trusting them
    failed = [module.migration_name() for module in needed if module.needs_to_run(cur)]
    if failed or errors.exists():
        print(
            "Not finished: " + (", ".join(failed) or "see tools/migration_errors.log")
        )
        return 1

    print(
        f"Database migrations: {len(needed)} run, {len(modules) - len(needed)} not needed."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
