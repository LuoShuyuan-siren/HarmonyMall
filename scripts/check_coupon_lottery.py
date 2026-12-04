import json,re,sqlite3
from pathlib import Path
from collections import Counter
root=Path(__file__).resolve().parents[1]
source=(root/'entry/src/main/ets/features/extras/services/CouponLottery.ets').read_text(encoding='utf-8-sig')
amounts=json.loads(re.search(r'PRIZE_CENTS: number\[\] = (\[[^;]+)',source)[1])
weights=json.loads(re.search(r'PRIZE_WEIGHTS: number\[\] = (\[[^;]+)',source)[1])
assert sum(weights)==10000 and all(a>b for a,b in zip(weights,weights[1:]))
counts=Counter()
for ticket in range(10000):
 upper=0
 for amount,weight in zip(amounts,weights):
  upper+=weight
  if ticket<upper: counts[amount]+=1;break
assert [counts[a] for a in amounts]==weights
assert min(amounts)==50 and max(amounts)==9900
schema=(root/'entry/src/main/ets/infrastructure/database/Schema.ets').read_text(encoding='utf-8')
statements=json.loads(schema.split('= ',2)[2].split('];',1)[0]+']')
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
for sql in statements: db.execute(sql)
db.execute("INSERT INTO users VALUES('u','coupon_test','Test',0,0)")
db.execute("INSERT INTO orders VALUES('o','u','PAID',50000,'T','123','T','T','r',0,1,NULL)")
db.execute("INSERT INTO coupons VALUES('c','u','o',50,1)")
try: db.execute("INSERT INTO coupons VALUES('c2','u','o',9900,2)");raise AssertionError('Duplicate reward')
except sqlite3.IntegrityError: pass
assert db.execute('SELECT amount_cents FROM coupons WHERE order_id=?',('o',)).fetchone()==(50,)
# Existing v1 data survives the additive migration.
old=sqlite3.connect(':memory:')
for sql in statements[:-1]: old.execute(sql)
old.execute("INSERT INTO users VALUES('u','migration_test','Test',0,0)");old.commit()
with old: old.execute(statements[-1]);old.execute('PRAGMA user_version=2')
assert old.execute('SELECT COUNT(*) FROM users').fetchone()[0]==1
assert old.execute('PRAGMA user_version').fetchone()[0]==2
print('PASS: exact 10000-ticket distribution, descending probabilities, one prize per order, persistence, non-destructive v1 migration')
