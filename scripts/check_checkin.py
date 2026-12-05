import json,re,sqlite3
from pathlib import Path
root=Path(__file__).resolve().parents[1]
s=(root/'entry/src/main/ets/infrastructure/database/Schema.ets').read_text(encoding='utf-8')
schema=json.loads(s.split('= ',2)[2].split('];',1)[0]+']')
migration=json.loads(s.split('export const CHECKIN_MIGRATION: string[] = ',1)[1].split(';',1)[0])
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
for sql in schema[:-6]:
 db.execute(sql.replace('order_id TEXT UNIQUE REFERENCES orders(id)','order_id TEXT NOT NULL UNIQUE REFERENCES orders(id)') if sql.startswith('CREATE TABLE coupons ') else sql)
db.execute("INSERT INTO users VALUES('u','one','One',0,0)")
db.execute("INSERT INTO users VALUES('v','two','Two',0,0)")
db.execute("INSERT INTO orders VALUES('o','u','PAID',50000,'T','T','T','T','r',0,1,NULL)")
db.execute("INSERT INTO coupons VALUES('old','u','o',50,1)")
db.execute("INSERT INTO payments VALUES('o','u','old','ALIPAY',50,49950,1)")
db.commit()
with db:
 for sql in migration: db.execute(sql)
assert db.execute('PRAGMA foreign_key_check').fetchall()==[]
assert db.execute('SELECT coupon_id,paid_cents FROM payments').fetchone()==('old',49950)
service=(root/'entry/src/main/ets/features/extras/services/CheckinService.ets').read_text(encoding='utf-8')
insert,count,existing,coupon,reward=re.findall(r"(?:execute|querySql)\('([^']+)'",service)
def sign(user,day,fail=False):
 with db:
  db.execute(insert,(user,day,1))
  total,today=db.execute(count,(day,user)).fetchone()
  if total and total%30==0:
   cycle=total//30
   if not db.execute(existing,(user,cycle)).fetchone():
    cid=f'{user}-{cycle}'
    db.execute(coupon,(cid,user,50,1))
    if fail: raise RuntimeError('simulated failure')
    db.execute(reward,(user,cycle,cid))
  return total,today
for n in range(1,30): assert sign('u',f'day-{n}')[0]==n
assert db.execute('SELECT COUNT(*) FROM checkin_rewards').fetchone()==(0,)
try: sign('u','day-30',True)
except RuntimeError: pass
assert db.execute('SELECT COUNT(*) FROM checkins').fetchone()==(29,)
assert db.execute('SELECT COUNT(*) FROM coupons').fetchone()==(1,)
for _ in range(5): assert sign('u','day-30')==(30,1)
assert db.execute('SELECT COUNT(*) FROM checkin_rewards').fetchone()==(1,)
assert sign('v','day-30')==(1,1)
for n in range(31,61): sign('u',f'day-{n+100}')
assert db.execute('SELECT COUNT(*) FROM checkin_rewards WHERE user_id="u"').fetchone()==(2,)
db.execute("INSERT INTO orders VALUES('o2','u','PAID',100,'T','T','T','T','r2',0,1,NULL)")
db.execute("INSERT INTO payments VALUES('o2','u','u-1','WECHAT',50,50,1)")
assert db.execute('PRAGMA foreign_key_check').fetchall()==[]
print('PASS: migration preserves redeemed coupons/payments; day29/30/60; missed days; duplicate requests; user isolation; rollback; reward payment')
