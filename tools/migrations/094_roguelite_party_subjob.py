import mariadb


def migration_name():
    return "Add support jobs to the party from the launcher"


def check_preconditions(cur):
    return


def needs_to_run(cur):
    cur.execute("SHOW TABLES LIKE 'roguelite_party';")
    if cur.fetchone() is None:
        return False

    cur.execute("SHOW COLUMNS FROM roguelite_party LIKE 'subjob';")
    return cur.fetchone() is None


def migrate(cur, db):
    try:
        cur.execute(
            "ALTER TABLE roguelite_party ADD COLUMN `subjob` tinyint(2) unsigned NOT NULL DEFAULT 0 "
            "COMMENT '0 is none' AFTER `job`;"
        )
        db.commit()
    except mariadb.Error as err:
        print("Something went wrong: {}".format(err))
