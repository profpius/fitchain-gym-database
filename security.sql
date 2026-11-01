-- FitChain access control (Section 5.6, Appendix D)
-- Run AFTER the database exists (schema.sql + generate_data.py, or the S341076.sql dump).
-- Users and roles are not included in a mysqldump of one database, so they are created here.
-- Requires MySQL 8.0 (roles) and an account that can create users, such as root.
-- Replace <strong-password> before running.

USE fitchain;

DROP USER IF EXISTS 'reception_demo'@'localhost';
DROP ROLE IF EXISTS 'fc_manager', 'fc_trainer', 'fc_reception';

CREATE ROLE 'fc_manager', 'fc_trainer', 'fc_reception';

-- Managers can read everything.
GRANT SELECT ON fitchain.* TO 'fc_manager';

-- Trainers see classes, bookings and fitness data, but not payments.
GRANT SELECT ON fitchain.class_session   TO 'fc_trainer';
GRANT SELECT ON fitchain.class_type      TO 'fc_trainer';
GRANT SELECT ON fitchain.booking         TO 'fc_trainer';
GRANT SELECT ON fitchain.fitness_profile TO 'fc_trainer';
GRANT SELECT ON fitchain.workout_record  TO 'fc_trainer';

-- Reception handles members, memberships, payments and bookings,
-- but not fitness data.
GRANT SELECT ON fitchain.member          TO 'fc_reception';
GRANT SELECT ON fitchain.membership      TO 'fc_reception';
GRANT SELECT ON fitchain.membership_plan TO 'fc_reception';
GRANT SELECT ON fitchain.payment         TO 'fc_reception';
GRANT SELECT ON fitchain.class_session   TO 'fc_reception';
GRANT SELECT, INSERT, UPDATE ON fitchain.booking TO 'fc_reception';

-- Example user, assigned to a role.
CREATE USER 'reception_demo'@'localhost' IDENTIFIED BY '<strong-password>';
GRANT 'fc_reception' TO 'reception_demo'@'localhost';
SET DEFAULT ROLE 'fc_reception' TO 'reception_demo'@'localhost';

-- Check (Figure 33): the grants should list no privilege on fitness_profile.
SHOW GRANTS FOR 'reception_demo'@'localhost' USING 'fc_reception';
