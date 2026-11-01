-- =====================================================================
-- FitChain queries (Section 3 questions Q1 to Q12)
-- Written in a simple style: one clear step at a time.
-- Run schema.sql and generate_data.py first.
--
-- Short names (aliases) used for the tables:
--   cs = class_session   ct = class_type      b  = booking
--   t  = trainer         br = branch          m  = member
--   ms = membership      mp = membership_plan p  = payment
--   e  = equipment       me = maintenance_event
--   wr = workout_record  wt = workout_type
--   fp = fitness_profile el = experience_level
-- =====================================================================

USE fitchain;

-- ---------------------------------------------------------------------
-- Helper view: one row per class session with its booking counts.
-- Why: joining class_session straight to booking repeats each session's
-- capacity once per booking, which makes totals too big. Counting the
-- bookings first, in a view, avoids that. Q1 and Q4 both use this view.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW session_summary AS
SELECT cs.session_id,
       cs.class_type_id,
       cs.trainer_id,
       cs.branch_id,
       cs.session_start,
       cs.capacity,
       -- places taken = every booking that is not cancelled
       COUNT(CASE WHEN b.status <> 'cancelled' THEN 1 END) AS places_booked,
       -- people who actually came
       COUNT(CASE WHEN b.status = 'attended' THEN 1 END)   AS places_attended
FROM class_session cs
LEFT JOIN booking b ON b.session_id = cs.session_id
GROUP BY cs.session_id, cs.class_type_id, cs.trainer_id,
         cs.branch_id, cs.session_start, cs.capacity;


-- Q1. Which class types fill the highest and lowest share of their capacity?
-- fill_pct = places booked / places available x 100
SELECT ct.class_name,
       COUNT(*)                AS sessions,
       SUM(ss.places_booked)   AS places_booked,
       SUM(ss.capacity)        AS places_available,
       ROUND(100 * SUM(ss.places_booked) / SUM(ss.capacity), 1) AS fill_pct
FROM session_summary ss
JOIN class_type ct ON ct.class_type_id = ss.class_type_id
GROUP BY ct.class_name
ORDER BY fill_pct DESC;


-- Q2. Which weekdays and start times attract the most attended bookings?
-- Only bookings with status 'attended' are counted. Top 10 are shown.
SELECT DAYNAME(cs.session_start) AS weekday,
       HOUR(cs.session_start)    AS start_hour,
       COUNT(*)                  AS attended_bookings
FROM class_session cs
JOIN booking b ON b.session_id = cs.session_id
WHERE b.status = 'attended'
GROUP BY DAYNAME(cs.session_start), HOUR(cs.session_start)
ORDER BY attended_bookings DESC
LIMIT 10;


-- Q3. No-show and cancellation rates by branch.
-- Future bookings (status 'booked') are left out because the class
-- has not happened yet.
SELECT br.branch_name,
       COUNT(*) AS bookings,
       ROUND(100 * COUNT(CASE WHEN b.status = 'no_show'   THEN 1 END) / COUNT(*), 1) AS no_show_pct,
       ROUND(100 * COUNT(CASE WHEN b.status = 'cancelled' THEN 1 END) / COUNT(*), 1) AS cancelled_pct
FROM branch br
JOIN class_session cs ON cs.branch_id  = br.branch_id
JOIN booking b        ON b.session_id  = cs.session_id
WHERE b.status <> 'booked'
GROUP BY br.branch_name
ORDER BY no_show_pct DESC;


-- Q4. Sessions taught, teaching cost and average attendance per trainer.
-- Past sessions only. 2026-10-26 is the day after the last date on which
-- the generated data has real attendance results.
-- teaching_cost = hourly rate x class length in hours.
SELECT t.trainer_id,
       COUNT(*) AS sessions_taught,
       ROUND(SUM(t.hourly_rate * ct.duration_minutes / 60), 2) AS teaching_cost,
       ROUND(AVG(ss.places_attended), 1)                       AS avg_attendance
FROM session_summary ss
JOIN trainer t     ON t.trainer_id     = ss.trainer_id
JOIN class_type ct ON ct.class_type_id = ss.class_type_id
WHERE ss.session_start < '2026-10-26'
GROUP BY t.trainer_id
ORDER BY sessions_taught DESC;


-- Q5. Monthly fee revenue for each branch.
-- Revenue is credited to the member's home branch.
SELECT br.branch_name,
       DATE_FORMAT(p.payment_date, '%Y-%m') AS month,
       SUM(p.amount)                        AS revenue
FROM payment p
JOIN membership ms ON ms.membership_id = p.membership_id
JOIN member m      ON m.member_id      = ms.member_id
JOIN branch br     ON br.branch_id     = m.branch_id
GROUP BY br.branch_name, DATE_FORMAT(p.payment_date, '%Y-%m')
ORDER BY month, br.branch_name;


-- Q6. Revenue from each plan and payment method.
SELECT mp.plan_name,
       p.method,
       COUNT(*)      AS payments,
       SUM(p.amount) AS revenue
FROM payment p
JOIN membership ms      ON ms.membership_id = p.membership_id
JOIN membership_plan mp ON mp.plan_id       = ms.plan_id
GROUP BY mp.plan_name, p.method
ORDER BY mp.plan_name, revenue DESC;


-- Q7. Share of memberships by status, and average length, for each plan.
-- If a membership has no end date it is still running, so today's date
-- is used to work out its length.
SELECT mp.plan_name,
       COUNT(*) AS memberships,
       ROUND(100 * COUNT(CASE WHEN ms.status = 'active'    THEN 1 END) / COUNT(*), 1) AS active_pct,
       ROUND(100 * COUNT(CASE WHEN ms.status = 'expired'   THEN 1 END) / COUNT(*), 1) AS expired_pct,
       ROUND(100 * COUNT(CASE WHEN ms.status = 'cancelled' THEN 1 END) / COUNT(*), 1) AS cancelled_pct,
       ROUND(AVG(DATEDIFF(COALESCE(ms.end_date, CURDATE()), ms.start_date))) AS avg_days
FROM membership ms
JOIN membership_plan mp ON mp.plan_id = ms.plan_id
GROUP BY mp.plan_name
ORDER BY mp.plan_name;


-- Q8. Which equipment items break down most often?
SELECT e.category,
       e.equipment_name,
       COUNT(me.maintenance_id) AS maintenance_events
FROM equipment e
JOIN maintenance_event me ON me.equipment_id = e.equipment_id
GROUP BY e.category, e.equipment_name
ORDER BY maintenance_events DESC;


-- Q9. Total maintenance cost per branch, and issues still unresolved.
SELECT br.branch_name,
       ROUND(SUM(me.cost), 2) AS total_cost,
       COUNT(CASE WHEN me.resolved = 0 THEN 1 END) AS unresolved_issues
FROM branch br
JOIN equipment e          ON e.branch_id    = br.branch_id
JOIN maintenance_event me ON me.equipment_id = e.equipment_id
GROUP BY br.branch_name
ORDER BY total_cost DESC;


-- Q10. Average calories burned and session length by workout type.
SELECT wt.type_name,
       COUNT(*)                              AS records,
       ROUND(AVG(wr.calories_burned), 1)     AS avg_calories,
       ROUND(AVG(wr.session_duration_hrs), 2) AS avg_hours
FROM workout_record wr
JOIN workout_type wt ON wt.type_id = wr.type_id
GROUP BY wt.type_name
ORDER BY avg_calories DESC;


-- Q11. Calories burned and workout frequency by experience level.
SELECT el.level_name,
       COUNT(*)                              AS members,
       ROUND(AVG(wr.calories_burned), 1)     AS avg_calories,
       ROUND(AVG(fp.workout_frequency), 2)   AS avg_days_per_week
FROM experience_level el
JOIN fitness_profile fp ON fp.level_id  = el.level_id
JOIN workout_record wr  ON wr.member_id = fp.member_id
GROUP BY el.level_id, el.level_name
ORDER BY el.level_id;


-- Q12. Members who have never booked a class.
-- LEFT JOIN keeps every member; members with no booking get NULL in the
-- booking columns, and the WHERE line keeps only those members.
SELECT m.member_id,
       m.branch_id,
       m.join_date
FROM member m
LEFT JOIN booking b ON b.member_id = m.member_id
WHERE b.booking_id IS NULL
ORDER BY m.member_id;


-- Index kept after the EXPLAIN tests (Section 5.5).
CREATE INDEX idx_booking_status ON booking (status);
