# FitChain Gym Database

A relational database for a fictional gym chain, designed and implemented in MySQL with Python used to generate and load the data. Built for the MSc Data Science and AI module *Introduction to Programming and Data Management*.

The database has **15 tables** (3NF and BCNF) and **21,421 rows**, covering members, plans, payments, trainers, classes, bookings, equipment and maintenance. Member and workout data come from the Kaggle Gym Members Exercise Dataset (Khorasani, 2024); everything else is synthetic.

## Requirements

- MySQL 8.0.16 or later (earlier versions ignore CHECK constraints)
- Python 3 with pandas, Faker, python-dateutil and mysql-connector-python

```
pip install pandas faker python-dateutil mysql-connector-python
```

## Files

| File | Purpose |
|------|---------|
| `schema.sql` | Creates the `fitchain` database and the 15 tables |
| `generate_data.py` | Builds the data and loads it into MySQL |
| `gym_members_exercise_tracking.csv` | Kaggle source data; keep in the same folder as `generate_data.py` |
| `queries.sql` | Helper view, queries Q1 to Q12, and the one index kept after testing |
| `security.sql` | Roles and an example user (least-privilege access) |
| `fitchain_dump.sql` | `mysqldump` of the finished database (structure and data) |

## Option A: restore the finished database (quickest)

1. From a command prompt:
   ```
   mysql -u root -p < fitchain_dump.sql
   ```
   The dump creates the `fitchain` database itself.
2. Run `queries.sql` to see the results. Its last line, `CREATE INDEX idx_booking_status`, reports a duplicate key name because the dump already contains that index. This is expected and harmless.
3. Optional: run `security.sql` (set a password in it first).

## Option B: rebuild from the scripts

1. Run `schema.sql` in MySQL Workbench (it drops and recreates `fitchain`).
2. Set the password, then run the generator from the folder that holds the CSV (Windows Command Prompt):
   ```
   set MYSQL_PASSWORD=your_password
   python generate_data.py
   ```
   It prints a row count per table. The total should be 21,421 (booking 8,651). A fixed seed (42) makes the data reproducible.
   `python generate_data.py --csv` writes one CSV per table instead, with no MySQL needed.
3. Run `queries.sql` once on this fresh build.
4. Optional: run `security.sql`.

## Notes

- `generate_data.py` connects as root on localhost and reads the password from the `MYSQL_PASSWORD` environment variable. No password is stored in the code.
- Users and roles are not part of a `mysqldump`, so they are created by `security.sql`.
- All data are illustrative and describe no real individuals.

## Reference

Khorasani, S.V. (2024) *Gym Members Exercise Dataset* [Dataset]. Kaggle. Available at: https://www.kaggle.com/datasets/valakhorasani/gym-members-exercise-dataset
