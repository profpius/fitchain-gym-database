"""FitChain data generator (Section 5.3.2).

Member and workout data come from the Kaggle Gym Members Exercise Dataset
(Khorasani, 2024). Every other table is generated with Faker and random sampling.

Usage:
    python generate_data.py --csv     # write one CSV per table to csv_out/ (no MySQL needed)
    python generate_data.py           # insert straight into the MySQL database 'fitchain'
                                      # (set the MYSQL_PASSWORD environment variable first)
"""
import os
import random
import sys
from datetime import date, datetime, timedelta

import pandas as pd
from dateutil.relativedelta import relativedelta
from faker import Faker

# ---------- Settings: change the planned sizes here, then update Table 2 ----------
SEED = 42
TODAY = date(2026, 10, 25)
KAGGLE_CSV = "gym_members_exercise_tracking.csv"
CITIES = ["London", "Manchester", "Birmingham", "Leeds", "Bristol",
          "Glasgow", "Liverpool", "Cardiff"]
N_BRANCHES = 5            # at most 8 with the city list above
N_TRAINERS = 20
N_SESSIONS = 800
N_EQUIPMENT = 150
N_MAINTENANCE = 400
N_SWITCHERS = 127         # members with a second membership: 973 + 127 = 1,100
NON_BOOKER_SHARE = 0.12   # members who never book a class (needed for Q12)

random.seed(SEED)
Faker.seed(SEED)
fake = Faker("en_GB")


def rdate(start, end):
    """Random date between two dates, produced by Faker."""
    return fake.date_between_dates(date_start=start, date_end=end)


def pick(options, weights):
    return random.choices(options, weights)[0]


# ---------- 1. Kaggle data ----------
def load_kaggle():
    df = pd.read_csv(KAGGLE_CSV)
    df.columns = (df.columns.str.strip().str.lower()
                  .str.replace(r"\s*\(.*\)", "", regex=True)
                  .str.replace(" ", "_"))
    return df.drop(columns=["bmi"])          # BMI is derived, so it is not stored


# ---------- 2. Build every table ----------
def build_tables():
    kg = load_kaggle()
    n = len(kg)
    t = {}                                    # insertion order = foreign-key order

    levels = {1: "Beginner", 2: "Intermediate", 3: "Expert"}
    types = ["Cardio", "HIIT", "Strength", "Yoga"]
    type_id = {name: i + 1 for i, name in enumerate(types)}
    plans = [(1, "Basic", "monthly", 24.99), (2, "Standard", "monthly", 34.99),
             (3, "Premium", "monthly", 49.99), (4, "Premium Annual", "annual", 499.00)]

    t["branch"] = pd.DataFrame({
        "branch_id": range(1, N_BRANCHES + 1),
        "branch_name": [f"FitChain {c}" for c in CITIES[:N_BRANCHES]],
        "city": CITIES[:N_BRANCHES],
        "opened_date": [rdate(date(2012, 1, 1), date(2022, 12, 31)) for _ in range(N_BRANCHES)]})
    t["membership_plan"] = pd.DataFrame(plans, columns=["plan_id", "plan_name", "billing_cycle", "price"])
    t["experience_level"] = pd.DataFrame({"level_id": list(levels), "level_name": list(levels.values())})
    t["workout_type"] = pd.DataFrame({"type_id": range(1, 5), "type_name": types})

    # Members: demographics from Kaggle, home branch and join date generated.
    join = [rdate(date(2025, 7, 1), date(2026, 8, 15)) for _ in range(n)]
    t["member"] = pd.DataFrame({
        "member_id": range(1, n + 1),
        "branch_id": [random.randint(1, N_BRANCHES) for _ in range(n)],
        "gender": kg["gender"], "age": kg["age"], "join_date": join})
    t["fitness_profile"] = pd.DataFrame({
        "member_id": range(1, n + 1),
        "weight_kg": kg["weight"].round(1), "height_m": kg["height"].round(2),
        "fat_percentage": kg["fat_percentage"].round(1),
        "resting_bpm": kg["resting_bpm"], "max_bpm": kg["max_bpm"],
        "level_id": kg["experience_level"], "workout_frequency": kg["workout_frequency"],
        "water_intake_l": kg["water_intake"].round(1)})
    t["workout_record"] = pd.DataFrame({
        "record_id": range(1, n + 1), "member_id": range(1, n + 1),
        "type_id": kg["workout_type"].map(type_id), "avg_bpm": kg["avg_bpm"],
        "session_duration_hrs": kg["session_duration"].round(2),
        "calories_burned": kg["calories_burned"].round(1),
        "record_date": [rdate(j, TODAY) for j in join]})   # never before the join date

    join_of = dict(zip(range(1, n + 1), join))

    # Memberships: one per member, plus a second one for the 'switchers' (plan change).
    switchers = set(random.sample([m for m, j in join_of.items() if j <= date(2026, 3, 31)],
                                  N_SWITCHERS))
    ms = []

    def add_ms(member, plan, start, end, status):
        ms.append(dict(membership_id=len(ms) + 1, member_id=member, plan_id=plan,
                       start_date=start, end_date=end, status=status))

    for m, start in join_of.items():
        plan = pick([1, 2, 3, 4], [30, 30, 25, 15])
        if m in switchers:
            end = min(start + timedelta(days=random.randint(60, 240)), TODAY - timedelta(days=2))
            add_ms(m, plan, start, end, "expired")
            add_ms(m, random.choice([p for p in (1, 2, 3, 4) if p != plan]),
                   end + timedelta(days=1), None, "active")
        else:
            status = pick(["active", "expired", "cancelled"], [70, 15, 15])
            end = None
            if status != "active":
                end = min(start + timedelta(days=random.randint(60, 300)), TODAY - timedelta(days=1))
            add_ms(m, plan, start, end, status)
    t["membership"] = pd.DataFrame(ms)

    # Payments: one per billing period while the membership runs.
    price = {p[0]: p[3] for p in plans}
    step = {p[0]: relativedelta(months=1 if p[2] == "monthly" else 12) for p in plans}
    pay = []
    for r in ms:
        last = r["end_date"] or TODAY
        k = 0
        while r["start_date"] + step[r["plan_id"]] * k <= last:
            pay.append(dict(payment_id=len(pay) + 1, membership_id=r["membership_id"],
                            amount=price[r["plan_id"]],
                            payment_date=r["start_date"] + step[r["plan_id"]] * k,
                            method=pick(["card", "direct_debit", "cash"], [50, 40, 10])))
            k += 1
    t["payment"] = pd.DataFrame(pay)

    # Trainers and classes.
    t["trainer"] = pd.DataFrame({
        "trainer_id": range(1, N_TRAINERS + 1),
        "branch_id": [random.randint(1, N_BRANCHES) for _ in range(N_TRAINERS)],
        "specialism_type_id": [random.randint(1, 4) for _ in range(N_TRAINERS)],
        "hire_date": [rdate(date(2018, 1, 1), date(2025, 6, 30)) for _ in range(N_TRAINERS)],
        "hourly_rate": [round(random.uniform(18, 45), 2) for _ in range(N_TRAINERS)]})
    classes = [("Morning Yoga", "Yoga", 60), ("Vinyasa Flow", "Yoga", 60),
               ("Restorative Yoga", "Yoga", 45), ("HIIT Blast", "HIIT", 30),
               ("Tabata Express", "HIIT", 30), ("Circuit Training", "HIIT", 45),
               ("Spin Class", "Cardio", 45), ("Cardio Burn", "Cardio", 40),
               ("Zumba", "Cardio", 50), ("Power Lifting Basics", "Strength", 60),
               ("Kettlebell Strength", "Strength", 45), ("Core and Conditioning", "Strength", 40)]
    t["class_type"] = pd.DataFrame({
        "class_type_id": range(1, len(classes) + 1),
        "class_name": [c[0] for c in classes], "type_id": [type_id[c[1]] for c in classes],
        "duration_minutes": [c[2] for c in classes]})

    # Sessions: whole-hour starts, so one trainer never has two sessions at the same time.
    used, sessions = set(), []
    while len(sessions) < N_SESSIONS:
        day = rdate(date(2026, 7, 1), date(2026, 11, 15))
        start = datetime.combine(day, datetime.min.time()) + timedelta(
            hours=random.choice([6, 7, 9, 12, 17, 18, 19]))
        trainer = random.randint(1, N_TRAINERS)
        if (trainer, start) in used:
            continue
        used.add((trainer, start))
        sessions.append(dict(session_id=len(sessions) + 1,
                             class_type_id=random.randint(1, len(classes)), trainer_id=trainer,
                             branch_id=random.randint(1, N_BRANCHES), session_start=start,
                             capacity=random.randint(12, 30)))
    t["class_session"] = pd.DataFrame(sessions)

    # Bookings: never above capacity, never before the join date, 80% at the home branch.
    non_bookers = set(random.sample(range(1, n + 1), round(NON_BOOKER_SHARE * n)))
    branch_of = dict(zip(t["member"]["member_id"], t["member"]["branch_id"]))
    bookings = []
    for s in sessions:
        day = s["session_start"].date()
        eligible = [m for m in join_of if m not in non_bookers
                    and join_of[m] <= day - timedelta(days=16)]
        home = [m for m in eligible if branch_of[m] == s["branch_id"]]
        other = [m for m in eligible if branch_of[m] != s["branch_id"]]
        k = random.randint(4, min(s["capacity"], 19))
        k_home = min(len(home), round(0.8 * k))
        chosen = random.sample(home, k_home) + random.sample(other, min(len(other), k - k_home))
        for m in chosen:
            status = ("booked" if s["session_start"].date() > TODAY
                      else pick(["attended", "no_show", "cancelled"], [72, 12, 16]))
            bookings.append(dict(
                booking_id=len(bookings) + 1, member_id=m, session_id=s["session_id"],
                booked_at=s["session_start"] - timedelta(days=random.randint(1, 14),
                                                         hours=random.randint(0, 8)),
                status=status))
    t["booking"] = pd.DataFrame(bookings)

    # Equipment and maintenance (cardio machines are made to fail more often).
    items = [("Treadmill", "Cardio"), ("Exercise Bike", "Cardio"), ("Rowing Machine", "Cardio"),
             ("Cross Trainer", "Cardio"), ("Leg Press", "Strength"), ("Cable Machine", "Strength"),
             ("Smith Machine", "Strength"), ("Chest Press", "Strength"),
             ("Dumbbell Set", "Free weights"), ("Barbell Set", "Free weights"),
             ("Kettlebell Set", "Free weights"), ("Adjustable Bench", "Free weights")]
    eq = []
    for i in range(1, N_EQUIPMENT + 1):
        name, cat = random.choice(items)
        eq.append(dict(equipment_id=i, branch_id=random.randint(1, N_BRANCHES),
                       equipment_name=name, category=cat,
                       purchase_date=rdate(date(2018, 1, 1), date(2025, 12, 31)),
                       status=pick(["in_use", "under_repair", "retired"], [85, 5, 10])))
    t["equipment"] = pd.DataFrame(eq)
    fail_weight = {"Cardio": 3, "Strength": 2, "Free weights": 1}
    issues = ["Belt replaced", "Motor fault", "Cable frayed", "Display not working",
              "Routine service", "Bearing noise", "Seat adjustment broken", "Safety inspection"]
    mt = []
    for i in range(1, N_MAINTENANCE + 1):
        e = random.choices(eq, [fail_weight[x["category"]] for x in eq])[0]
        mt.append(dict(maintenance_id=i, equipment_id=e["equipment_id"],
                       event_date=rdate(e["purchase_date"], TODAY),
                       issue_description=random.choice(issues),
                       cost=round(random.uniform(15, 900), 2), resolved=pick([1, 0], [90, 10])))
    t["maintenance_event"] = pd.DataFrame(mt)
    return t


# ---------- 3. Output ----------
def py(v):
    """Convert pandas/numpy values to plain Python values for the MySQL driver."""
    if v is None or pd.isna(v):
        return None
    return v.item() if hasattr(v, "item") else v


def load_mysql(tables):
    import mysql.connector
    cnx = mysql.connector.connect(host="localhost", user="root", database="fitchain",
                                  password=os.environ["MYSQL_PASSWORD"])
    cur = cnx.cursor()
    for name, df in tables.items():
        cols = ", ".join(df.columns)
        marks = ", ".join(["%s"] * len(df.columns))
        rows = [tuple(py(v) for v in r) for r in df.itertuples(index=False, name=None)]
        cur.executemany(f"INSERT INTO {name} ({cols}) VALUES ({marks})", rows)
        cnx.commit()
    print("Row counts after loading:")
    for name in tables:
        cur.execute(f"SELECT COUNT(*) FROM {name}")
        print(f"  {name:20s}{cur.fetchone()[0]:>8,}")
    cnx.close()


if __name__ == "__main__":
    tables = build_tables()
    if "--csv" in sys.argv:
        os.makedirs("csv_out", exist_ok=True)
        for name, df in tables.items():
            df.to_csv(f"csv_out/{name}.csv", index=False)
            print(f"{name:20s}{len(df):>8,} rows")
    else:
        load_mysql(tables)
