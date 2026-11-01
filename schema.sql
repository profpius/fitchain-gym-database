-- FitChain schema (Section 5.2). Built from the Section 2 data dictionary.
-- Requires MySQL 8.0.16 or later, because earlier versions ignore CHECK constraints.
DROP DATABASE IF EXISTS fitchain;
CREATE DATABASE fitchain CHARACTER SET utf8mb4;
USE fitchain;

-- Lookup and parent tables first, so foreign keys have something to point at.
CREATE TABLE branch (
  branch_id    INT AUTO_INCREMENT PRIMARY KEY,
  branch_name  VARCHAR(60) NOT NULL UNIQUE,
  city         VARCHAR(40) NOT NULL,
  opened_date  DATE NOT NULL
) ENGINE=InnoDB;

CREATE TABLE membership_plan (
  plan_id        TINYINT AUTO_INCREMENT PRIMARY KEY,
  plan_name      VARCHAR(30) NOT NULL UNIQUE,
  billing_cycle  ENUM('monthly','annual') NOT NULL,
  price          DECIMAL(7,2) NOT NULL CHECK (price > 0)
) ENGINE=InnoDB;

CREATE TABLE experience_level (
  level_id    TINYINT PRIMARY KEY,
  level_name  VARCHAR(20) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE workout_type (
  type_id    TINYINT AUTO_INCREMENT PRIMARY KEY,
  type_name  VARCHAR(20) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE member (
  member_id  INT AUTO_INCREMENT PRIMARY KEY,
  branch_id  INT NOT NULL,
  gender     ENUM('Male','Female') NOT NULL,
  age        TINYINT NOT NULL CHECK (age BETWEEN 18 AND 100),
  join_date  DATE NOT NULL,
  FOREIGN KEY (branch_id) REFERENCES branch(branch_id)
) ENGINE=InnoDB;

-- One-to-one with member: member_id is both primary key and foreign key.
CREATE TABLE fitness_profile (
  member_id          INT PRIMARY KEY,
  weight_kg          DECIMAL(5,1) NOT NULL CHECK (weight_kg BETWEEN 30 AND 250),
  height_m           DECIMAL(3,2) NOT NULL CHECK (height_m BETWEEN 1.0 AND 2.5),
  fat_percentage     DECIMAL(4,1) CHECK (fat_percentage BETWEEN 3 AND 60),
  resting_bpm        TINYINT UNSIGNED NOT NULL,
  max_bpm            TINYINT UNSIGNED NOT NULL,
  level_id           TINYINT NOT NULL,
  workout_frequency  TINYINT NOT NULL CHECK (workout_frequency BETWEEN 1 AND 7),
  water_intake_l     DECIMAL(3,1) CHECK (water_intake_l >= 0),
  FOREIGN KEY (member_id) REFERENCES member(member_id),
  FOREIGN KEY (level_id)  REFERENCES experience_level(level_id)
) ENGINE=InnoDB;

CREATE TABLE workout_record (
  record_id             INT AUTO_INCREMENT PRIMARY KEY,
  member_id             INT NOT NULL,
  type_id               TINYINT NOT NULL,
  avg_bpm               TINYINT UNSIGNED NOT NULL,
  session_duration_hrs  DECIMAL(3,2) NOT NULL CHECK (session_duration_hrs > 0),
  calories_burned       DECIMAL(6,1) NOT NULL CHECK (calories_burned >= 0),
  record_date           DATE NOT NULL,
  FOREIGN KEY (member_id) REFERENCES member(member_id),
  FOREIGN KEY (type_id)   REFERENCES workout_type(type_id)
) ENGINE=InnoDB;

-- Junction table between member and membership_plan (over time).
CREATE TABLE membership (
  membership_id  INT AUTO_INCREMENT PRIMARY KEY,
  member_id      INT NOT NULL,
  plan_id        TINYINT NOT NULL,
  start_date     DATE NOT NULL,
  end_date       DATE NULL,
  status         ENUM('active','expired','cancelled') NOT NULL,
  FOREIGN KEY (member_id) REFERENCES member(member_id),
  FOREIGN KEY (plan_id)   REFERENCES membership_plan(plan_id)
) ENGINE=InnoDB;

CREATE TABLE payment (
  payment_id     INT AUTO_INCREMENT PRIMARY KEY,
  membership_id  INT NOT NULL,
  amount         DECIMAL(7,2) NOT NULL CHECK (amount > 0),
  payment_date   DATE NOT NULL,
  method         ENUM('card','direct_debit','cash') NOT NULL,
  FOREIGN KEY (membership_id) REFERENCES membership(membership_id)
) ENGINE=InnoDB;

CREATE TABLE trainer (
  trainer_id          INT AUTO_INCREMENT PRIMARY KEY,
  branch_id           INT NOT NULL,
  specialism_type_id  TINYINT NOT NULL,
  hire_date           DATE NOT NULL,
  hourly_rate         DECIMAL(6,2) NOT NULL CHECK (hourly_rate > 0),
  FOREIGN KEY (branch_id)          REFERENCES branch(branch_id),
  FOREIGN KEY (specialism_type_id) REFERENCES workout_type(type_id)
) ENGINE=InnoDB;

CREATE TABLE class_type (
  class_type_id     INT AUTO_INCREMENT PRIMARY KEY,
  class_name        VARCHAR(50) NOT NULL UNIQUE,
  type_id           TINYINT NOT NULL,
  duration_minutes  SMALLINT NOT NULL CHECK (duration_minutes > 0),
  FOREIGN KEY (type_id) REFERENCES workout_type(type_id)
) ENGINE=InnoDB;

CREATE TABLE class_session (
  session_id     INT AUTO_INCREMENT PRIMARY KEY,
  class_type_id  INT NOT NULL,
  trainer_id     INT NOT NULL,
  branch_id      INT NOT NULL,
  session_start  DATETIME NOT NULL,
  capacity       TINYINT NOT NULL CHECK (capacity > 0),
  UNIQUE (trainer_id, session_start),   -- a trainer cannot teach two sessions at once
  FOREIGN KEY (class_type_id) REFERENCES class_type(class_type_id),
  FOREIGN KEY (trainer_id)    REFERENCES trainer(trainer_id),
  FOREIGN KEY (branch_id)     REFERENCES branch(branch_id)
) ENGINE=InnoDB;

-- Junction table between member and class_session.
CREATE TABLE booking (
  booking_id  INT AUTO_INCREMENT PRIMARY KEY,
  member_id   INT NOT NULL,
  session_id  INT NOT NULL,
  booked_at   DATETIME NOT NULL,
  status      ENUM('booked','attended','no_show','cancelled') NOT NULL,
  UNIQUE (member_id, session_id),       -- a member cannot book a session twice
  FOREIGN KEY (member_id)  REFERENCES member(member_id),
  FOREIGN KEY (session_id) REFERENCES class_session(session_id)
) ENGINE=InnoDB;

CREATE TABLE equipment (
  equipment_id    INT AUTO_INCREMENT PRIMARY KEY,
  branch_id       INT NOT NULL,
  equipment_name  VARCHAR(60) NOT NULL,
  category        VARCHAR(30) NOT NULL,
  purchase_date   DATE NOT NULL,
  status          ENUM('in_use','under_repair','retired') NOT NULL,
  FOREIGN KEY (branch_id) REFERENCES branch(branch_id)
) ENGINE=InnoDB;

CREATE TABLE maintenance_event (
  maintenance_id     INT AUTO_INCREMENT PRIMARY KEY,
  equipment_id       INT NOT NULL,
  event_date         DATE NOT NULL,
  issue_description  VARCHAR(200) NOT NULL,
  cost               DECIMAL(8,2) NOT NULL CHECK (cost >= 0),
  resolved           BOOLEAN NOT NULL,
  FOREIGN KEY (equipment_id) REFERENCES equipment(equipment_id)
) ENGINE=InnoDB;
