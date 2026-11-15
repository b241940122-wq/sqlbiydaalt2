BEGIN;

CREATE TABLE school_year (
    school_year_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    year_name VARCHAR(9) NOT NULL UNIQUE,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    CHECK (end_date > start_date)
);

CREATE TABLE student (
    student_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_number SMALLINT NOT NULL UNIQUE CHECK (student_number BETWEEN 1 AND 40),
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    birth_date DATE
);

CREATE TABLE guardian (
    guardian_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    relationship VARCHAR(30) NOT NULL
);

CREATE TABLE student_guardian (
    student_id INTEGER NOT NULL REFERENCES student(student_id) ON DELETE CASCADE,
    guardian_id INTEGER NOT NULL REFERENCES guardian(guardian_id) ON DELETE CASCADE,
    PRIMARY KEY (student_id, guardian_id)
);

CREATE TABLE teacher (
    teacher_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    phone VARCHAR(20)
);

CREATE TABLE school_class (
    class_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    grade_level SMALLINT NOT NULL CHECK (grade_level BETWEEN 1 AND 12),
    section CHAR(1) NOT NULL,
    UNIQUE (grade_level, section)
);

CREATE TABLE class_enrollment (
    enrollment_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id INTEGER NOT NULL REFERENCES student(student_id),
    class_id INTEGER NOT NULL REFERENCES school_class(class_id),
    school_year_id INTEGER NOT NULL REFERENCES school_year(school_year_id),
    enrolled_at DATE NOT NULL DEFAULT CURRENT_DATE,
    UNIQUE (student_id, school_year_id)
);

CREATE TABLE homeroom_teacher (
    class_id INTEGER NOT NULL REFERENCES school_class(class_id),
    teacher_id INTEGER NOT NULL REFERENCES teacher(teacher_id),
    school_year_id INTEGER NOT NULL REFERENCES school_year(school_year_id),
    PRIMARY KEY (class_id, school_year_id)
);

CREATE TABLE subject (
    subject_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    subject_name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE class_subject (
    class_subject_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    class_id INTEGER NOT NULL REFERENCES school_class(class_id),
    subject_id INTEGER NOT NULL REFERENCES subject(subject_id),
    teacher_id INTEGER NOT NULL REFERENCES teacher(teacher_id),
    school_year_id INTEGER NOT NULL REFERENCES school_year(school_year_id),
    UNIQUE (class_id, subject_id, school_year_id)
);

CREATE TABLE assessment (
    assessment_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    class_subject_id INTEGER NOT NULL REFERENCES class_subject(class_subject_id),
    assessment_name VARCHAR(100) NOT NULL,
    assessment_type VARCHAR(30) NOT NULL,
    term SMALLINT NOT NULL CHECK (term BETWEEN 1 AND 3),
    weight NUMERIC(5,2) NOT NULL CHECK (weight > 0 AND weight <= 100),
    assessment_date DATE,
    UNIQUE (class_subject_id, assessment_name)
);

CREATE TABLE grade (
    grade_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id INTEGER NOT NULL REFERENCES student(student_id),
    assessment_id INTEGER NOT NULL REFERENCES assessment(assessment_id),
    score NUMERIC(5,2) NOT NULL CHECK (score BETWEEN 0 AND 100),
    recorded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_locked BOOLEAN NOT NULL DEFAULT FALSE,
    UNIQUE (student_id, assessment_id)
);

INSERT INTO school_year (year_name, start_date, end_date)
VALUES ('2026-2027', '2026-09-01', '2027-06-30');

INSERT INTO school_class (grade_level, section)
VALUES (10, 'А');

INSERT INTO teacher (first_name, last_name, phone)
VALUES ('Жишээ', 'Багш', '00000000');

INSERT INTO subject (subject_name)
VALUES ('Математик');

INSERT INTO student (student_number, first_name, last_name)
SELECT n, 'Сурагч', LPAD(n::TEXT, 2, '0')
FROM generate_series(1, 40) AS n;

INSERT INTO class_enrollment (student_id, class_id, school_year_id)
SELECT s.student_id, c.class_id, y.school_year_id
FROM student s
CROSS JOIN school_class c
CROSS JOIN school_year y;

INSERT INTO homeroom_teacher (class_id, teacher_id, school_year_id)
SELECT c.class_id, t.teacher_id, y.school_year_id
FROM school_class c
CROSS JOIN teacher t
CROSS JOIN school_year y;

INSERT INTO class_subject (class_id, subject_id, teacher_id, school_year_id)
SELECT c.class_id, sub.subject_id, t.teacher_id, y.school_year_id
FROM school_class c
CROSS JOIN subject sub
CROSS JOIN teacher t
CROSS JOIN school_year y;

INSERT INTO assessment
    (class_subject_id, assessment_name, assessment_type, term, weight)
SELECT
    cs.class_subject_id,
    a.assessment_name,
    a.assessment_type,
    a.term,
    100
FROM class_subject cs
CROSS JOIN (
    VALUES
        ('I улирлын түвшин тогтоох шалгалт', 'Түвшин тогтоох', 1),
        ('I улирлын явцын шалгалт', 'Явцын шалгалт', 1),
        ('I улирлын дүн', 'Улирлын дүн', 1),
        ('II улирлын түвшин тогтоох шалгалт', 'Түвшин тогтоох', 2),
        ('II улирлын явцын шалгалт', 'Явцын шалгалт', 2),
        ('II улирлын дүн', 'Улирлын дүн', 2),
        ('III улирлын түвшин тогтоох шалгалт', 'Түвшин тогтоох', 3),
        ('III улирлын явцын шалгалт', 'Явцын шалгалт', 3),
        ('III улирлын дүн', 'Улирлын дүн', 3),
        ('Анги дэвших шалгалт', 'Анги дэвших шалгалт', 3),
        ('Эцсийн дүн', 'Эцсийн дүн', 3)
) AS a(assessment_name, assessment_type, term);

WITH raw_scores (
    student_number,
    q1_level, q1_progress,
    q2_level, q2_progress,
    q3_level, q3_progress,
    promotion
) AS (
    VALUES
    (1,78,82,84,80,86,88,85),
    (2,65,70,72,68,75,73,72),
    (3,91,88,90,92,94,90,93),
    (4,55,60,62,58,65,63,61),
    (5,83,79,85,87,88,84,89),
    (6,70,74,76,72,78,80,77),
    (7,88,85,90,86,92,94,91),
    (8,60,64,66,62,68,66,65),
    (9,95,93,96,94,97,95,98),
    (10,72,68,74,76,78,74,73),
    (11,81,85,84,82,87,89,86),
    (12,67,63,69,71,73,69,70),
    (13,89,92,93,89,95,93,92),
    (14,58,55,60,64,66,62,63),
    (15,76,80,82,78,84,86,83),
    (16,93,90,92,96,98,94,95),
    (17,62,66,68,66,70,74,68),
    (18,85,81,87,85,89,85,88),
    (19,69,73,75,71,77,79,76),
    (20,97,95,98,96,99,97,96),
    (21,54,58,60,56,62,64,59),
    (22,79,75,81,83,85,81,84),
    (23,87,89,91,87,93,91,90),
    (24,64,68,70,68,72,76,71),
    (25,90,86,92,90,94,92,95),
    (26,73,77,79,75,81,83,80),
    (27,57,61,63,61,65,69,64),
    (28,82,86,88,84,90,88,87),
    (29,68,72,74,72,77,73,74),
    (30,94,91,95,93,96,98,94),
    (31,61,57,63,67,69,65,66),
    (32,84,80,86,88,91,87,90),
    (33,75,71,77,75,80,78,78),
    (34,99,96,97,99,100,98,97),
    (35,59,63,67,63,71,67,68),
    (36,77,81,83,79,85,87,84),
    (37,66,70,72,70,74,78,75),
    (38,86,84,88,92,94,90,91),
    (39,71,67,73,77,79,75,76),
    (40,92,94,96,92,98,96,99)
),
term_scores AS (
    SELECT
        student_number,
        q1_level,
        q1_progress,
        (q1_level + q1_progress) / 2.0 AS q1_term,
        q2_level,
        q2_progress,
        (q2_level + q2_progress) / 2.0 AS q2_term,
        q3_level,
        q3_progress,
        (q3_level + q3_progress) / 2.0 AS q3_term,
        promotion,
        ((q1_level + q1_progress) / 2.0
        + (q2_level + q2_progress) / 2.0
        + (q3_level + q3_progress) / 2.0
        + promotion) / 4.0 AS final_score
    FROM raw_scores
),
score_rows AS (
    SELECT
        ts.student_number,
        x.assessment_name,
        x.score
    FROM term_scores ts
    CROSS JOIN LATERAL (
        VALUES
        ('I улирлын түвшин тогтоох шалгалт', ts.q1_level::NUMERIC),
        ('I улирлын явцын шалгалт', ts.q1_progress::NUMERIC),
        ('I улирлын дүн', ts.q1_term::NUMERIC),
        ('II улирлын түвшин тогтоох шалгалт', ts.q2_level::NUMERIC),
        ('II улирлын явцын шалгалт', ts.q2_progress::NUMERIC),
        ('II улирлын дүн', ts.q2_term::NUMERIC),
        ('III улирлын түвшин тогтоох шалгалт', ts.q3_level::NUMERIC),
        ('III улирлын явцын шалгалт', ts.q3_progress::NUMERIC),
        ('III улирлын дүн', ts.q3_term::NUMERIC),
        ('Анги дэвших шалгалт', ts.promotion::NUMERIC),
        ('Эцсийн дүн', ts.final_score::NUMERIC)
    ) AS x(assessment_name, score)
)
INSERT INTO grade (student_id, assessment_id, score)
SELECT
    s.student_id,
    a.assessment_id,
    sr.score
FROM score_rows sr
JOIN student s
  ON s.student_number = sr.student_number
JOIN assessment a
  ON a.assessment_name = sr.assessment_name;

COMMIT;

SELECT
    s.student_number AS сурагчийн_дугаар,
    MAX(g.score) FILTER (WHERE a.assessment_name = 'I улирлын дүн') AS улирал_1,
    MAX(g.score) FILTER (WHERE a.assessment_name = 'II улирлын дүн') AS улирал_2,
    MAX(g.score) FILTER (WHERE a.assessment_name = 'III улирлын дүн') AS улирал_3,
    MAX(g.score) FILTER (WHERE a.assessment_name = 'Анги дэвших шалгалт') AS анги_дэвших_шалгалт,
    MAX(g.score) FILTER (WHERE a.assessment_name = 'Эцсийн дүн') AS эцсийн_дүн
FROM student s
JOIN grade g ON g.student_id = s.student_id
JOIN assessment a ON a.assessment_id = g.assessment_id
GROUP BY s.student_number
ORDER BY s.student_number;