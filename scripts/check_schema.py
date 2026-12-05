"""Host SQLite contract checks; device RDB is verified separately."""
import json
import sqlite3
from pathlib import Path

source = (Path(__file__).resolve().parents[1] / 'entry/src/main/ets/infrastructure/database/Schema.ets').read_text(encoding='utf-8-sig')
statements = json.loads(source.split('= ', 2)[2].split('];', 1)[0] + ']' )
db = sqlite3.connect(':memory:')
db.execute('PRAGMA foreign_keys=ON')
for statement in statements:
    db.execute(statement)
assert db.execute("SELECT COUNT(*) FROM sqlite_master WHERE type='table'").fetchone()[0] == 17

def rejected(sql, args=()):
    try:
        db.execute(sql, args)
    except sqlite3.IntegrityError:
        return
    raise AssertionError('Expected constraint rejection')

db.execute("INSERT INTO users VALUES ('u','demo','Demo',0,0)")
db.execute("INSERT INTO categories VALUES ('c','Category',0)")
db.execute("INSERT INTO products VALUES ('p','c','Product','',100,'local',1,0,0)")
rejected("INSERT INTO cart_items VALUES ('bad','other','p',1,1,0,0)")
rejected("INSERT INTO cart_items VALUES ('bad','u','p',100,1,0,0)")
db.execute("INSERT INTO cart_items VALUES ('a','u','p',1,1,0,0)")
rejected("INSERT INTO cart_items VALUES ('b','u','p',1,1,0,0)")
db.execute("INSERT INTO addresses VALUES ('a','u','Name','123','Region','Street',1,0,0)")
rejected("INSERT INTO addresses VALUES ('b','u','Name','123','Region','Street',1,0,0)")
rejected("INSERT INTO budgets VALUES ('u','2026-13',0,0)")
db.execute("INSERT INTO budgets VALUES ('u','2026-12',0,0)")
order = "INSERT INTO orders VALUES (?,?,?,?,?,?,?,?,?,?,?,?)"
db.execute(order, ('o','u','PENDING_PAYMENT',100,'Name','123','Region','Street','request',0,None,None))
rejected(order, ('bad','u','PAID',100,'Name','123','Region','Street','r2',0,None,None))
rejected(order, ('again','u','PENDING_PAYMENT',100,'Name','123','Region','Street','request',0,None,None))
rejected("INSERT INTO order_items VALUES ('x','o','p','P','c','C','local',100,2,100)")
db.commit()
try:
    with db:
        db.execute("INSERT INTO favorites VALUES ('u','p',0)")
        db.execute("INSERT INTO favorites VALUES ('u','p',0)")
except sqlite3.IntegrityError:
    pass
assert db.execute('SELECT COUNT(*) FROM favorites').fetchone()[0] == 0
print('PASS: seventeen tables, foreign keys, quantity, uniqueness, default address, month, zero budget, order state, idempotency, line totals, rollback')
