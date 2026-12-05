import json
import re
import sqlite3
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCHEMA = (ROOT / 'entry/src/main/ets/infrastructure/database/Schema.ets').read_text(encoding='utf-8')
REPOSITORY = (ROOT / 'entry/src/main/ets/features/shopping/repositories/ShoppingRepository.ets').read_text(encoding='utf-8')


def schema_statements():
    return json.loads(SCHEMA.split('= ',2)[2].split('];',1)[0]+']')


def repository_sql():
    return [sql.replace("\\'", "'") for sql in re.findall(r"'((?:SELECT|INSERT|UPDATE|DELETE)(?:\\.|[^'\\])*)'", REPOSITORY)]


def require(fragment):
    if fragment not in REPOSITORY:
        raise SystemExit('Missing SQL fragment: ' + fragment)
    matches = [item for item in repository_sql() if fragment in item]
    unique = []
    for item in matches:
        if item not in unique:
            unique.append(item)
    if len(unique) != 1:
        raise SystemExit('Expected one SQL for %s, found %d' % (fragment, len(unique)))
    return unique[0]


def shanghai_month_range(month):
    year = int(month[0:4])
    index = int(month[5:7]) - 1
    start = datetime(year, index + 1, 1, tzinfo=timezone.utc)
    if index == 11:
        end = datetime(year + 1, 1, 1, tzinfo=timezone.utc)
    else:
        end = datetime(year, index + 2, 1, tzinfo=timezone.utc)
    return int(start.timestamp() * 1000) - 8 * 3600000, int(end.timestamp() * 1000) - 8 * 3600000


def changes(connection):
    return connection.execute('SELECT changes()').fetchone()[0]


def main():
    statements = schema_statements()
    if len(statements) < 10:
        raise SystemExit('Schema statements were not parsed')
    sql_text = repository_sql()
    if len(sql_text) < 12:
        raise SystemExit('Repository SQL was not parsed: %d' % len(sql_text))
    connection = sqlite3.connect(':memory:')
    connection.execute('PRAGMA foreign_keys = ON')
    for statement in statements:
        connection.execute(statement)
    for statement in sql_text:
        placeholders = statement.count('?')
        connection.execute('EXPLAIN ' + statement, ['x'] * placeholders)

    march_start, march_end = shanghai_month_range('2026-03')
    february_end = march_start - 1
    if not february_end < march_start < march_end:
        raise SystemExit('Shanghai month boundary is invalid')
    shanghai = timezone(timedelta(hours=8))
    march_instant = int(datetime(2026, 3, 1, tzinfo=shanghai).timestamp() * 1000)
    if march_instant != march_start:
        raise SystemExit('March start does not match Shanghai midnight')

    connection.execute("INSERT INTO categories VALUES ('c1', '文具', 1)")
    connection.execute("INSERT INTO products VALUES ('p1', 'c1', '笔记本', '空白', 1000, 'note', 1, 1, 1)")
    connection.execute("INSERT INTO users VALUES ('u1', 'member', '组员', 1, 1)")
    connection.execute("INSERT INTO addresses VALUES ('a1', 'u1', '李佳乐', '13800000000', '上海', '软件园', 1, 1, 1)")
    cart_insert = require('INSERT INTO cart_items')
    connection.execute(cart_insert, ['i1', 'u1', 'p1', 2, 1, 10, 10])
    try:
        connection.execute(cart_insert, ['i2', 'u1', 'p1', 1, 1, 11, 11])
        raise SystemExit('Duplicate cart row was accepted')
    except sqlite3.IntegrityError:
        pass
    quantity_update = require('UPDATE cart_items SET quantity')
    try:
        connection.execute(quantity_update, [100, 12, 'i1', 'u1'])
        raise SystemExit('Quantity 100 was accepted')
    except sqlite3.IntegrityError:
        pass
    connection.execute(quantity_update, [3, 12, 'i1', 'u1'])
    if changes(connection) != 1:
        raise SystemExit('Quantity update did not change one row')

    order_insert = require('INSERT INTO orders')
    item_insert = require('INSERT INTO order_items')
    connection.execute(order_insert, ['o1', 'u1', 'PENDING_PAYMENT', 3000, '李佳乐', '13800000000', '上海', '软件园', 'req-1', 20])
    connection.execute(item_insert, ['oi1', 'o1', 'p1', '笔记本', 'c1', '文具', 'note', 1000, 3, 3000])
    try:
        connection.execute(item_insert, ['oi2', 'o1', 'p1', '笔记本', 'c1', '文具', 'note', 1000, 1, 999])
        raise SystemExit('Mismatched line total was accepted')
    except sqlite3.IntegrityError:
        pass
    try:
        connection.execute(order_insert, ['o2', 'u1', 'PENDING_PAYMENT', 3000, '李佳乐', '13800000000', '上海', '软件园', 'req-1', 21])
        raise SystemExit('Duplicate request id was accepted')
    except sqlite3.IntegrityError:
        pass

    pay_update = require('UPDATE orders SET status = ?, paid_at')
    connection.execute(pay_update, ['PAID', march_start, 'o1', 'u1', 'PENDING_PAYMENT'])
    if changes(connection) != 1:
        raise SystemExit('First payment did not update one row')
    connection.execute(pay_update, ['PAID', march_start + 10, 'o1', 'u1', 'PENDING_PAYMENT'])
    if changes(connection) != 0:
        raise SystemExit('Repeat payment changed the order')
    cancel_update = require('UPDATE orders SET status = ?, cancelled_at')
    connection.execute(cancel_update, ['CANCELLED', march_start + 20, 'o1', 'u1', 'PENDING_PAYMENT'])
    if changes(connection) != 0:
        raise SystemExit('Cancelling a paid order succeeded')
    try:
        connection.execute('UPDATE orders SET cancelled_at = ? WHERE id = ?', [march_start + 30, 'o1'])
        raise SystemExit('Paid order accepted a cancel timestamp')
    except sqlite3.IntegrityError:
        pass

    stats = require('SELECT COUNT(*), COALESCE(SUM(')
    count, total = connection.execute(stats, ['u1', 'PAID', march_start, march_end]).fetchone()
    if count != 1 or total != 3000:
        raise SystemExit('March spend query mismatch: %s %s' % (count, total))
    outside = connection.execute(stats, ['u1', 'PAID', shanghai_month_range('2026-02')[0], march_start]).fetchone()
    if outside != (0, 0):
        raise SystemExit('February included a March payment')
    print('shopping sql checks passed (%d statements)' % len(sql_text))


if __name__ == '__main__':
    sys.exit(main())
