S341076 - FitChain Gym Database
MSc Data Science and AI - Introduction to Programming and Data Management

REQUIREMENTS
- MySQL 8.0.16 or later (earlier versions ignore CHECK constraints)
- Python 3 with: pandas, Faker, python-dateutil, mysql-connector-python
  (pip install pandas faker python-dateutil mysql-connector-python)

FILES
- schema.sql                         Creates the fitchain database and the 15 tables
- generate_data.py                   Builds the data and loads it into MySQL
- gym_members_exercise_tracking.csv  Kaggle source data (Khorasani, 2024); keep in the same folder as generate_data.py
- queries.sql                        Helper view, queries Q1 to Q12, and the one index kept after testing
- security.sql                       Roles and example user for Section 5.6
- S341076.sql                        mysqldump of the finished database (structure and data)

OPTION A - RESTORE THE FINISHED DATABASE (quickest)
1. From a command prompt:  mysql -u root -p < S341076.sql
   (the dump creates the fitchain database itself)
2. Run queries.sql to see the results. The last line, CREATE INDEX idx_booking_status,
   will report "duplicate key name" because the dump already contains that index.
   This is expected and harmless.
3. Optional: run security.sql (set a password in it first).

OPTION B - REBUILD FROM THE SCRIPTS
1. Run schema.sql in MySQL Workbench (it drops and recreates fitchain).
2. Set the password, then run the generator from the folder that holds the CSV:
     Windows (cmd):   set MYSQL_PASSWORD=your_password
                      python generate_data.py
   It prints a row count per table; the total should be 21,421 (booking 8,651).
   A fixed seed (42) makes the data reproducible.
   (python generate_data.py --csv writes one CSV per table instead, with no MySQL needed.)
3. Run queries.sql once on this fresh build.
4. Optional: run security.sql.

NOTES
- generate_data.py connects as root on localhost and reads the password from the
  MYSQL_PASSWORD environment variable; no password is stored in the code.
- Users and roles are not part of a mysqldump, so they are created by security.sql.
- All data are illustrative and describe no real individuals.
