-- Mock data for local testing (NOT a migration: never run in production).
--
-- Adds to the 'default' salon: an owner, an admin, 3 barbers, 6 customers,
-- services, working hours, time off, past + upcoming appointments (incl.
-- guest bookings), pending change requests, ratings, reviews, notifications.
--
-- Every mock account logs in with password:  Password123!
--   owner@mock.test               OWNER
--   admin@mock.test               ADMIN
--   alex.barber@mock.test         BARBER
--   mihai.barber@mock.test        BARBER
--   andrei.barber@mock.test       BARBER
--   maria@mock.test, ioana@mock.test, david@mock.test,
--   elena@mock.test, cristian@mock.test, ana@mock.test   CUSTOMER
--
-- Safe to re-run: it first removes the previous mock data (all *@mock.test
-- users and everything attached to them), then recreates it with dates
-- relative to today, so there are always upcoming appointments.
-- Your real accounts and their data are not touched (test@gmail.com only
-- gets two upcoming bookings with mock barbers, which are recreated too).

BEGIN;

DO $$
DECLARE
  v_shop UUID;
  -- bcrypt hash of 'Password123!'
  v_hash CONSTANT TEXT := '$2b$10$USZYi1/j5oaofosex95Bset1jfww5txN63tEy9hCrBWTEB5.QoXrq';
BEGIN
  SELECT id INTO v_shop FROM shops WHERE slug = 'default';
  IF v_shop IS NULL THEN
    RAISE EXCEPTION 'Shop with slug "default" not found';
  END IF;

  ---------------------------------------------------------------------------
  -- 1. Remove previous mock data
  ---------------------------------------------------------------------------
  DELETE FROM appointments a
  USING users u
  WHERE a.shop_id = v_shop AND u.shop_id = v_shop AND u.email LIKE '%@mock.test'
    AND (a.barber_id = u.id OR a.customer_id = u.id);

  -- Cascades to services, working hours, time off, ratings, notifications.
  DELETE FROM users WHERE shop_id = v_shop AND email LIKE '%@mock.test';

  DELETE FROM client_reviews
  WHERE shop_id = v_shop
    AND author_name IN ('Maria Popescu', 'David Stan', 'Elena Matei',
                        'Cristian Dobre', 'Ana Lazar', 'Radu Vasile');

  ---------------------------------------------------------------------------
  -- 2. Users
  ---------------------------------------------------------------------------
  INSERT INTO users (shop_id, full_name, email, password_hash, role, roles,
                     phone_number, barber_private_note)
  VALUES
    (v_shop, 'Olivia Owner',   'owner@mock.test',         v_hash, 'OWNER',    ARRAY['OWNER'],              '0740000001', NULL),
    (v_shop, 'Adam Admin',     'admin@mock.test',         v_hash, 'ADMIN',    ARRAY['ADMIN'],              '0740000002', NULL),
    (v_shop, 'Alex Pop',       'alex.barber@mock.test',   v_hash, 'BARBER',   ARRAY['CUSTOMER','BARBER'],  '0740000011', 'Senior barber, fades specialist'),
    (v_shop, 'Mihai Ionescu',  'mihai.barber@mock.test',  v_hash, 'BARBER',   ARRAY['CUSTOMER','BARBER'],  '0740000012', 'Great with beards'),
    (v_shop, 'Andrei Muresan', 'andrei.barber@mock.test', v_hash, 'BARBER',   ARRAY['CUSTOMER','BARBER'],  '0740000013', 'Junior barber, in training'),
    (v_shop, 'Maria Popescu',  'maria@mock.test',         v_hash, 'CUSTOMER', ARRAY['CUSTOMER'],           '0751000001', NULL),
    (v_shop, 'Ioana Radu',     'ioana@mock.test',         v_hash, 'CUSTOMER', ARRAY['CUSTOMER'],           '0751000002', NULL),
    (v_shop, 'David Stan',     'david@mock.test',         v_hash, 'CUSTOMER', ARRAY['CUSTOMER'],           '0751000003', NULL),
    (v_shop, 'Elena Matei',    'elena@mock.test',         v_hash, 'CUSTOMER', ARRAY['CUSTOMER'],           '0751000004', NULL),
    (v_shop, 'Cristian Dobre', 'cristian@mock.test',      v_hash, 'CUSTOMER', ARRAY['CUSTOMER'],           '0751000005', NULL),
    (v_shop, 'Ana Lazar',      'ana@mock.test',           v_hash, 'CUSTOMER', ARRAY['CUSTOMER'],           '0751000006', NULL);

  ---------------------------------------------------------------------------
  -- 3. Services (each barber offers the same menu at their own price)
  ---------------------------------------------------------------------------
  INSERT INTO services (shop_id, barber_id, name, duration_minutes, price)
  SELECT v_shop, u.id, s.name, s.minutes, ROUND(s.price * b.mult)
  FROM (VALUES
      ('alex.barber@mock.test',   1.0),
      ('mihai.barber@mock.test',  1.1),
      ('andrei.barber@mock.test', 0.9)
    ) AS b(email, mult)
  JOIN users u ON u.shop_id = v_shop AND u.email = b.email
  CROSS JOIN (VALUES
      ('Classic Haircut', 45, 60),
      ('Skin Fade',       45, 75),
      ('Beard Trim',      20, 35),
      ('Haircut & Beard', 60, 95),
      ('Kids Haircut',    30, 40)
    ) AS s(name, minutes, price);

  ---------------------------------------------------------------------------
  -- 4. Working hours (weekday: 0 = Sunday ... 6 = Saturday)
  ---------------------------------------------------------------------------
  INSERT INTO barber_working_hours (shop_id, barber_id, weekday, start_time, end_time, is_active)
  SELECT v_shop, u.id, w.weekday, w.start_time::time, w.end_time::time, w.active
  FROM users u
  JOIN (VALUES
      ('alex.barber@mock.test',   0, '09:00', '14:00', FALSE),
      ('alex.barber@mock.test',   1, '09:00', '17:00', TRUE),
      ('alex.barber@mock.test',   2, '09:00', '17:00', TRUE),
      ('alex.barber@mock.test',   3, '09:00', '17:00', TRUE),
      ('alex.barber@mock.test',   4, '09:00', '17:00', TRUE),
      ('alex.barber@mock.test',   5, '09:00', '17:00', TRUE),
      ('alex.barber@mock.test',   6, '09:00', '14:00', TRUE),
      ('mihai.barber@mock.test',  0, '10:00', '14:00', FALSE),
      ('mihai.barber@mock.test',  1, '09:00', '17:00', TRUE),
      ('mihai.barber@mock.test',  2, '09:00', '17:00', TRUE),
      ('mihai.barber@mock.test',  3, '09:00', '17:00', TRUE),
      ('mihai.barber@mock.test',  4, '09:00', '17:00', TRUE),
      ('mihai.barber@mock.test',  5, '09:00', '17:00', TRUE),
      ('mihai.barber@mock.test',  6, '10:00', '15:00', TRUE),
      ('andrei.barber@mock.test', 0, '09:00', '14:00', FALSE),
      ('andrei.barber@mock.test', 1, '09:00', '17:00', TRUE),
      ('andrei.barber@mock.test', 2, '09:00', '17:00', TRUE),
      ('andrei.barber@mock.test', 3, '09:00', '17:00', TRUE),
      ('andrei.barber@mock.test', 4, '09:00', '17:00', TRUE),
      ('andrei.barber@mock.test', 5, '09:00', '17:00', TRUE),
      ('andrei.barber@mock.test', 6, '09:00', '14:00', FALSE)
    ) AS w(email, weekday, start_time, end_time, active)
    ON u.shop_id = v_shop AND u.email = w.email;

  ---------------------------------------------------------------------------
  -- Business-day calendar: k = -1 is the last weekday before today,
  -- k = 1 the first weekday after today. All bookings land Mon-Fri 09-17.
  ---------------------------------------------------------------------------
  CREATE TEMP TABLE seed_days ON COMMIT DROP AS
  SELECT d::date AS day, -ROW_NUMBER() OVER (ORDER BY d DESC) AS k
  FROM generate_series(CURRENT_DATE - 60, CURRENT_DATE - 1, INTERVAL '1 day') d
  WHERE EXTRACT(ISODOW FROM d) <= 5
  UNION ALL
  SELECT d::date, ROW_NUMBER() OVER (ORDER BY d)
  FROM generate_series(CURRENT_DATE + 1, CURRENT_DATE + 60, INTERVAL '1 day') d
  WHERE EXTRACT(ISODOW FROM d) <= 5;

  ---------------------------------------------------------------------------
  -- 5. Time off
  ---------------------------------------------------------------------------
  INSERT INTO barber_blocked_periods (shop_id, barber_id, starts_at, ends_at, reason)
  SELECT v_shop, u.id,
         (ds.day + b.from_time::time) AT TIME ZONE 'Europe/Bucharest',
         (de.day + b.to_time::time)   AT TIME ZONE 'Europe/Bucharest',
         b.reason
  FROM (VALUES
      ('alex.barber@mock.test',   6, '09:00', 6, '17:00', 'Day off'),
      ('mihai.barber@mock.test',  3, '12:00', 3, '13:00', 'Dentist appointment'),
      ('andrei.barber@mock.test', 5, '09:00', 6, '17:00', 'Barber training course')
    ) AS b(email, k_from, from_time, k_to, to_time, reason)
  JOIN users u ON u.shop_id = v_shop AND u.email = b.email
  JOIN seed_days ds ON ds.k = b.k_from
  JOIN seed_days de ON de.k = b.k_to;

  ---------------------------------------------------------------------------
  -- 6. Appointments (customer = NULL means a guest booking)
  ---------------------------------------------------------------------------
  INSERT INTO appointments (shop_id, barber_id, customer_id, service_id,
                            appointment_date, appointment_time, starts_at, ends_at,
                            status, guest_name, guest_email, guest_phone)
  SELECT v_shop, b.id, c.id, s.id, d.day, a.at::time,
         (d.day + a.at::time) AT TIME ZONE 'Europe/Bucharest',
         (d.day + a.at::time + make_interval(mins => s.duration_minutes)) AT TIME ZONE 'Europe/Bucharest',
         a.status, a.guest_name, a.guest_email, a.guest_phone
  FROM (VALUES
      -- barber,                  customer,             service,           k,  time,    status,      guest name,        guest email,         guest phone
      ('alex.barber@mock.test',   'maria@mock.test',    'Classic Haircut', -15, '10:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   'david@mock.test',    'Skin Fade',       -12, '11:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   'ioana@mock.test',    'Haircut & Beard', -10, '14:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   'elena@mock.test',    'Kids Haircut',     -8, '09:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   'cristian@mock.test', 'Beard Trim',       -5, '15:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   'maria@mock.test',    'Skin Fade',        -3, '12:00', 'CANCELLED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   NULL,                 'Classic Haircut',  -2, '10:00', 'COMPLETED', 'Radu Vasile',     'radu@example.com',  '0762000001'),
      ('alex.barber@mock.test',   'maria@mock.test',    'Classic Haircut',   1, '10:00', 'CONFIRMED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   'david@mock.test',    'Beard Trim',        1, '14:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   'ana@mock.test',      'Skin Fade',         3, '11:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('alex.barber@mock.test',   NULL,                 'Haircut & Beard',   5, '15:00', 'SCHEDULED', 'Paul Georgescu',  'paul@example.com',  '0762000002'),
      ('alex.barber@mock.test',   'ioana@mock.test',    'Classic Haircut',   8, '09:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'david@mock.test',    'Haircut & Beard', -14, '09:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'ana@mock.test',      'Classic Haircut', -11, '13:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'cristian@mock.test', 'Skin Fade',        -9, '10:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'maria@mock.test',    'Beard Trim',       -6, '16:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'elena@mock.test',    'Classic Haircut',  -4, '11:00', 'CANCELLED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'ioana@mock.test',    'Skin Fade',        -1, '14:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'cristian@mock.test', 'Classic Haircut',   1, '09:00', 'CONFIRMED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'elena@mock.test',    'Haircut & Beard',   2, '15:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  'test@gmail.com',     'Beard Trim',        4, '10:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('mihai.barber@mock.test',  NULL,                 'Kids Haircut',      6, '12:00', 'SCHEDULED', 'Sorin Avram',     'sorin@example.com', '0762000003'),
      ('mihai.barber@mock.test',  'maria@mock.test',    'Skin Fade',         9, '13:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'elena@mock.test',    'Skin Fade',       -13, '15:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'ana@mock.test',      'Beard Trim',       -7, '10:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'david@mock.test',    'Classic Haircut',  -6, '12:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'cristian@mock.test', 'Haircut & Beard',  -2, '09:00', 'COMPLETED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'ioana@mock.test',    'Kids Haircut',      2, '10:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'test@gmail.com',     'Classic Haircut',   2, '13:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'ana@mock.test',      'Haircut & Beard',   4, '15:00', 'CONFIRMED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'elena@mock.test',    'Beard Trim',        7, '11:00', 'SCHEDULED', NULL,              NULL,                NULL),
      ('andrei.barber@mock.test', 'cristian@mock.test', 'Skin Fade',        10, '14:00', 'SCHEDULED', NULL,              NULL,                NULL)
    ) AS a(barber, customer, service, k, at, status, guest_name, guest_email, guest_phone)
  JOIN users b ON b.shop_id = v_shop AND b.email = a.barber
  LEFT JOIN users c ON c.shop_id = v_shop AND c.email = a.customer
  JOIN services s ON s.shop_id = v_shop AND s.barber_id = b.id AND s.name = a.service
  JOIN seed_days d ON d.k = a.k
  -- Skip bookings for a real account that does not exist in this database.
  WHERE a.customer IS NULL OR c.id IS NOT NULL;

  ---------------------------------------------------------------------------
  -- 7. Pending change requests (for barbers / owner to approve or reject)
  ---------------------------------------------------------------------------
  INSERT INTO appointment_change_requests (shop_id, appointment_id, requested_by,
                                           type, status, requested_date, requested_time, reason)
  SELECT v_shop, a.id, a.customer_id, r.type, 'PENDING', rd.day, r.new_time::time, r.reason
  FROM (VALUES
      ('maria@mock.test', 'alex.barber@mock.test',   1, 'RESCHEDULE', 3,    '15:00', 'Something came up at work'),
      ('ana@mock.test',   'andrei.barber@mock.test', 4, 'CANCEL',     NULL, NULL,    'I will be out of town')
    ) AS r(customer, barber, k, type, new_k, new_time, reason)
  JOIN users c ON c.shop_id = v_shop AND c.email = r.customer
  JOIN users b ON b.shop_id = v_shop AND b.email = r.barber
  JOIN seed_days d ON d.k = r.k
  JOIN appointments a ON a.shop_id = v_shop AND a.customer_id = c.id
                     AND a.barber_id = b.id AND a.appointment_date = d.day
  LEFT JOIN seed_days rd ON rd.k = r.new_k;

  ---------------------------------------------------------------------------
  -- 8. Barber ratings
  ---------------------------------------------------------------------------
  INSERT INTO barber_ratings (shop_id, barber_id, customer_id, rating, comment, created_at)
  SELECT v_shop, b.id, c.id, r.rating, r.comment, NOW() - make_interval(days => r.days_ago)
  FROM (VALUES
      ('alex.barber@mock.test',   'maria@mock.test',    5, 'Best fade I have ever had.',               14),
      ('alex.barber@mock.test',   'david@mock.test',    4, 'Great cut, had to wait a few minutes.',     11),
      ('alex.barber@mock.test',   'ioana@mock.test',    5, 'Very professional and friendly.',           9),
      ('mihai.barber@mock.test',  'david@mock.test',    5, 'My beard has never looked better.',         13),
      ('mihai.barber@mock.test',  'ana@mock.test',      4, 'Good haircut, nice conversation.',          10),
      ('mihai.barber@mock.test',  'cristian@mock.test', 3, 'OK, but a bit shorter than I asked for.',    8),
      ('andrei.barber@mock.test', 'elena@mock.test',    5, 'Patient and careful, highly recommend.',    12),
      ('andrei.barber@mock.test', 'ana@mock.test',      4, 'Quick and clean beard trim.',                6)
    ) AS r(barber, customer, rating, comment, days_ago)
  JOIN users b ON b.shop_id = v_shop AND b.email = r.barber
  JOIN users c ON c.shop_id = v_shop AND c.email = r.customer;

  ---------------------------------------------------------------------------
  -- 9. Salon reviews (public testimonials)
  ---------------------------------------------------------------------------
  INSERT INTO client_reviews (shop_id, author_name, author_role, rating, comment, created_at)
  SELECT v_shop, r.author, r.role, r.rating, r.comment, NOW() - make_interval(days => r.days_ago)
  FROM (VALUES
      ('Maria Popescu',  'Regular client',  5, 'Lovely atmosphere and the booking is super easy.',         20),
      ('David Stan',     'Client since 2024', 5, 'Always on time, always a great result.',                  15),
      ('Elena Matei',    'Mom of two',      4, 'My kids actually enjoy getting their hair cut here.',      12),
      ('Cristian Dobre', NULL,              4, 'Good prices for the quality you get.',                     7),
      ('Ana Lazar',      'New client',      5, 'Found them online, will definitely come back.',            4),
      ('Radu Vasile',    'Guest',           3, 'Nice cut, but parking nearby is hard to find.',            2)
    ) AS r(author, role, rating, comment, days_ago);

  ---------------------------------------------------------------------------
  -- 10. Notifications (mix of read and unread)
  ---------------------------------------------------------------------------
  INSERT INTO notifications (shop_id, recipient_id, type, title, message, link, is_read, read_at, created_at)
  SELECT v_shop, u.id, n.type, n.title, n.message, '/user-profile', n.is_read,
         CASE WHEN n.is_read THEN NOW() - make_interval(hours => n.hours_ago - 1) END,
         NOW() - make_interval(hours => n.hours_ago)
  FROM (VALUES
      ('alex.barber@mock.test',   'APPOINTMENT_BOOKED',           'New appointment booked',          'Ana Lazar booked Skin Fade.',                         FALSE, 3),
      ('alex.barber@mock.test',   'APPOINTMENT_CHANGE_REQUESTED', 'Reschedule requested',            'Maria Popescu asked to reschedule Classic Haircut.',  FALSE, 2),
      ('alex.barber@mock.test',   'BARBER_RATING_RECEIVED',       'New barber rating received',      'A client left you a 5-star rating.',                  TRUE,  48),
      ('mihai.barber@mock.test',  'APPOINTMENT_BOOKED',           'New appointment booked',          'Elena Matei booked Haircut & Beard.',                 FALSE, 5),
      ('mihai.barber@mock.test',  'BARBER_RATING_RECEIVED',       'New barber rating received',      'A client left you a 3-star rating.',                  TRUE,  30),
      ('andrei.barber@mock.test', 'APPOINTMENT_CHANGE_REQUESTED', 'Cancellation requested',          'Ana Lazar asked to cancel Haircut & Beard.',          FALSE, 1),
      ('andrei.barber@mock.test', 'APPOINTMENT_BOOKED',           'New appointment booked',          'Cristian Dobre booked Skin Fade.',                    TRUE,  20),
      ('owner@mock.test',         'REVIEW_RECEIVED',              'New review received',             'Radu Vasile left a 3-star review.',                   FALSE, 4),
      ('owner@mock.test',         'REVIEW_RECEIVED',              'New review received',             'Ana Lazar left a 5-star review.',                     TRUE,  50),
      ('maria@mock.test',         'APPOINTMENT_STATUS_CHANGED',   'Appointment confirmed',           'Your Classic Haircut with Alex Pop was confirmed.',   FALSE, 6),
      ('david@mock.test',         'RATING_REMINDER',              'How was your visit?',             'Rate your last appointment with Andrei Muresan.',     FALSE, 24),
      ('ioana@mock.test',         'APPOINTMENT_CHANGE_RESOLVED',  'Request approved',                'Your reschedule request was approved.',               TRUE,  72)
    ) AS n(email, type, title, message, is_read, hours_ago)
  JOIN users u ON u.shop_id = v_shop AND u.email = n.email;
END $$;

COMMIT;

-- Quick check of what was created:
SELECT u.role, COUNT(*) AS users FROM users u
WHERE u.email LIKE '%@mock.test' GROUP BY u.role ORDER BY u.role;
