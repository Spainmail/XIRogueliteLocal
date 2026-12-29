import mariadb

OLD_TABLES = [
    "companion_called",
    "companion_effects",
    "companion_equip",
    "companion_jobs",
    "companion_recasts",
    "companions",
]

JOB_COLUMNS = [
    "war",
    "mnk",
    "whm",
    "blm",
    "rdm",
    "thf",
    "pld",
    "drk",
    "bst",
    "brd",
    "rng",
    "sam",
    "nin",
    "drg",
    "smn",
    "blu",
    "cor",
    "pup",
    "dnc",
    "sch",
    "geo",
    "run",
]

SLOT_COLUMNS = [
    "main",
    "sub",
    "ranged",
    "ammo",
    "head",
    "body",
    "hands",
    "legs",
    "feet",
    "neck",
    "waist",
    "ear1",
    "ear2",
    "ring1",
    "ring2",
    "back",
]

MAX_BAG_SIZE = 80
MAX_NAME_LENGTH = 15

# The first title every character gets, as src/map/utils/companionutils.cpp saves it
NEW_ADVENTURER = 206
TITLE_BYTES = 144


def migration_name():
    return "Turn companions into characters of their own"


def check_preconditions(cur):
    return


def needs_to_run(cur):
    cur.execute("SHOW TABLES;")
    return any(row[0] in OLD_TABLES for row in cur.fetchall())


def table_exists(cur, table):
    cur.execute("SHOW TABLES LIKE ?;", (table,))
    return cur.fetchone() is not None


def free_name(cur, name):
    candidates = [name]
    for letter in "abcdefghijklmnopqrstuvwxyz":
        candidates.append(name[: MAX_NAME_LENGTH - 1] + letter)

    for candidate in candidates:
        cur.execute("SELECT 1 FROM chars WHERE charname = ?;", (candidate,))
        if cur.fetchone() is None:
            return candidate

    raise RuntimeError("no free name for companion {}".format(name))


def next_id(cur, table, column):
    cur.execute("SELECT COALESCE(MAX({}), 0) + 1 FROM {};".format(column, table))
    return cur.fetchone()[0]


def convert_jobs(cur, companion_id, char_id):
    cur.execute(
        "SELECT job, level, exp FROM companion_jobs WHERE companionid = ?;",
        (companion_id,),
    )
    levels = {}
    for job, level, exp in cur.fetchall():
        if not 1 <= job <= len(JOB_COLUMNS):
            continue

        column = JOB_COLUMNS[job - 1]
        levels[job] = level
        cur.execute(
            "UPDATE char_jobs SET `{}` = ?, unlocked = unlocked | ? WHERE charid = ?;".format(
                column
            ),
            (level, 1 << job, char_id),
        )
        cur.execute(
            "UPDATE char_exp SET `{}` = ? WHERE charid = ?;".format(column),
            (exp, char_id),
        )

    return levels


def convert_gear(cur, companion_id, char_id, name, main_job):
    cur.execute(
        "SELECT job, slot, itemid, signature, extra FROM companion_equip "
        "WHERE companionid = ? ORDER BY job != ?, job, slot;",
        (companion_id, main_job),
    )
    gear = [row for row in cur.fetchall() if row[1] < len(SLOT_COLUMNS)]
    if len(gear) > MAX_BAG_SIZE:
        raise RuntimeError("{} has more gear than a bag holds".format(name))

    cur.execute(
        "UPDATE char_storage SET inventory = GREATEST(inventory, ?) WHERE charid = ?;",
        (len(gear), char_id),
    )

    for bag_slot, (job, slot, item_id, signature, extra) in enumerate(gear, start=1):
        cur.execute(
            "INSERT INTO char_inventory (charid, location, slot, itemId, quantity, signature, extra) "
            "VALUES (?, 0, ?, ?, 1, ?, ?);",
            (char_id, bag_slot, item_id, signature, extra),
        )
        if job == main_job:
            cur.execute(
                "REPLACE INTO char_equip (charid, slotid, equipslotid, containerid) VALUES (?, ?, ?, 0);",
                (char_id, bag_slot, slot),
            )

        column = SLOT_COLUMNS[slot]
        cur.execute(
            "INSERT INTO char_equip_saved (charid, jobid, `{0}`) VALUES (?, ?, ?) "
            "ON DUPLICATE KEY UPDATE `{0}` = VALUES(`{0}`);".format(column),
            (char_id, job, item_id),
        )


def convert_companion(cur, companion):
    companion_id, owner_id, old_name, race, face, main_job, sub_job, zone = companion

    name = free_name(cur, old_name)
    if name != old_name:
        print("The name {} is taken, so it is now {}.".format(old_name, name))

    account_id = next_id(cur, "accounts", "id")
    char_id = next_id(cur, "chars", "charid")

    titles = bytearray(TITLE_BYTES)
    titles[NEW_ADVENTURER // 8] |= 1 << (NEW_ADVENTURER % 8)

    # The same rows as insertCompanion in src/map/utils/companionutils.cpp
    cur.execute(
        "INSERT INTO accounts (id, login, password) VALUES (?, ?, '!');",
        (account_id, "CMP_{}".format(account_id)),
    )
    cur.execute(
        "INSERT INTO chars (charid, accid, charname, pos_zone, playtime, titles) VALUES (?, ?, ?, ?, 60, ?);",
        (char_id, account_id, name, zone, bytes(titles)),
    )
    cur.execute(
        "INSERT INTO char_look (charid, face, race, size) VALUES (?, ?, ?, 1);",
        (char_id, face, race),
    )
    cur.execute("REPLACE INTO char_flags (charid) VALUES (?);", (char_id,))
    cur.execute(
        "INSERT INTO char_companions (charid, ownerid) VALUES (?, ?);",
        (char_id, owner_id),
    )

    levels = convert_jobs(cur, companion_id, char_id)
    main_level = levels.get(main_job, 1)
    sub_level = min(levels.get(sub_job, 0), max(main_level // 2, 1))
    cur.execute(
        "INSERT INTO char_stats (charid, mjob, sjob, mlvl, slvl, hp, mp) VALUES (?, ?, ?, ?, ?, 9999, 9999);",
        (char_id, main_job, sub_job, main_level, sub_level),
    )
    convert_gear(cur, companion_id, char_id, name, main_job)


def migrate(cur, db):
    try:
        if table_exists(cur, "companions"):
            # Those of deleted characters are left out
            cur.execute(
                "SELECT p.id, p.charid, p.name, p.race, p.face, p.mjob, p.sjob, c.pos_zone FROM companions AS p "
                "INNER JOIN chars AS c ON c.charid = p.charid ORDER BY p.id;"
            )
            for companion in cur.fetchall():
                convert_companion(cur, companion)

            db.commit()

        for table in OLD_TABLES:
            cur.execute("DROP TABLE IF EXISTS `{}`;".format(table))

        db.commit()
    except (mariadb.Error, RuntimeError) as err:
        db.rollback()
        print("Something went wrong: {}".format(err))
