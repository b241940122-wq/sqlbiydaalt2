
CREATE DATABASE b241940122_db
    ENCODING 'UTF8';       


CREATE SCHEMA school;
SET search_path = school;

CREATE TABLE school_year (
    school_year_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    year_name VARCHAR(9) NOT NULL UNIQUE,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    CHECK (end_date > start_date)
);

CREATE TABLE term (
    term_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    school_year_id INTEGER NOT NULL REFERENCES school_year(school_year_id) ON DELETE CASCADE,
    term_no SMALLINT NOT NULL CHECK (term_no BETWEEN 1 AND 4),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    UNIQUE (school_year_id, term_no),
    CHECK (end_date > start_date)
);

CREATE TABLE person (
    person_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    registration_no VARCHAR(20) NOT NULL UNIQUE,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    birth_date DATE
);

CREATE TABLE student (
    student_id INTEGER PRIMARY KEY REFERENCES person(person_id) ON DELETE CASCADE
);

CREATE TABLE teacher (
    teacher_id INTEGER PRIMARY KEY REFERENCES person(person_id) ON DELETE CASCADE,
    phone VARCHAR(20),
    head_teacher_id INTEGER REFERENCES teacher(teacher_id) ON DELETE SET NULL,
    CHECK (head_teacher_id IS NULL OR head_teacher_id <> teacher_id)
);

CREATE TABLE guardian (
    guardian_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    phone VARCHAR(20) NOT NULL
);

CREATE TABLE student_guardian (
    student_id INTEGER NOT NULL REFERENCES student(student_id) ON DELETE CASCADE,
    guardian_id INTEGER NOT NULL REFERENCES guardian(guardian_id) ON DELETE CASCADE,
    relationship VARCHAR(30) NOT NULL
        CHECK (relationship IN ('father','mother','sibling','grandparent','other')),
    PRIMARY KEY (student_id, guardian_id)
);

CREATE TABLE school_class (
    class_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    grade_level SMALLINT NOT NULL CHECK (grade_level BETWEEN 1 AND 12),
    section CHAR(1) NOT NULL,
    UNIQUE (grade_level, section)
);

CREATE TABLE class_enrollment (
    enrollment_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id INTEGER NOT NULL REFERENCES student(student_id) ON DELETE RESTRICT,
    class_id INTEGER NOT NULL REFERENCES school_class(class_id) ON DELETE RESTRICT,
    school_year_id INTEGER NOT NULL REFERENCES school_year(school_year_id) ON DELETE RESTRICT,
    enrolled_at DATE NOT NULL DEFAULT CURRENT_DATE,
    UNIQUE (student_id, school_year_id)
);

CREATE TABLE homeroom_teacher (
    class_id INTEGER NOT NULL REFERENCES school_class(class_id),
    teacher_id INTEGER NOT NULL REFERENCES teacher(teacher_id),
    school_year_id INTEGER NOT NULL REFERENCES school_year(school_year_id),
    PRIMARY KEY (class_id, school_year_id),
    UNIQUE (teacher_id, school_year_id)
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
    class_subject_id INTEGER NOT NULL REFERENCES class_subject(class_subject_id) ON DELETE CASCADE,
    term_id INTEGER NOT NULL REFERENCES term(term_id),           
    assessment_name VARCHAR(100) NOT NULL,
    assessment_type VARCHAR(30) NOT NULL
        CHECK (assessment_type IN ('quiz','homework','midterm','final','project')),
    weight NUMERIC(5,2) NOT NULL CHECK (weight > 0 AND weight <= 100),
    assessment_date DATE
);

CREATE TABLE grade (
    grade_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id INTEGER NOT NULL REFERENCES student(student_id) ON DELETE RESTRICT,
    assessment_id INTEGER NOT NULL REFERENCES assessment(assessment_id) ON DELETE RESTRICT,
    score NUMERIC(5,2) NOT NULL CHECK (score BETWEEN 0 AND 100),
    recorded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_locked BOOLEAN NOT NULL DEFAULT FALSE,
    UNIQUE (student_id, assessment_id)
);

CREATE OR REPLACE FUNCTION trg_assessment_check() RETURNS trigger AS $$
DECLARE
    total_weight NUMERIC;
    cs_year INTEGER;
    term_year INTEGER;
BEGIN
    SELECT school_year_id INTO cs_year
      FROM class_subject WHERE class_subject_id = NEW.class_subject_id;
    SELECT school_year_id INTO term_year
      FROM term WHERE term_id = NEW.term_id;

    IF cs_year <> term_year THEN
        RAISE EXCEPTION 'Улирал нь тухайн хичээлийн жилд харьяалагдахгүй байна';
    END IF;

    SELECT COALESCE(SUM(weight), 0) INTO total_weight
      FROM assessment
     WHERE class_subject_id = NEW.class_subject_id
       AND term_id = NEW.term_id
       AND assessment_id IS DISTINCT FROM NEW.assessment_id;

    IF total_weight + NEW.weight > 100 THEN
        RAISE EXCEPTION 'Жингийн нийлбэр 100%% хэтэрнэ (одоо %, нэмэх %)',
                        total_weight, NEW.weight;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER assessment_check_trg
BEFORE INSERT OR UPDATE ON assessment
FOR EACH ROW EXECUTE FUNCTION trg_assessment_check();

CREATE OR REPLACE FUNCTION trg_grade_enrolled() RETURNS trigger AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
          FROM assessment a
          JOIN class_subject cs ON cs.class_subject_id = a.class_subject_id
          JOIN class_enrollment ce ON ce.class_id = cs.class_id
                                  AND ce.school_year_id = cs.school_year_id
         WHERE a.assessment_id = NEW.assessment_id
           AND ce.student_id = NEW.student_id
    ) THEN
        RAISE EXCEPTION 'Сурагч (id=%) энэ даалгаврын ангид бүртгэлгүй байна', NEW.student_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER grade_enrolled_trg
BEFORE INSERT OR UPDATE OF student_id, assessment_id ON grade
FOR EACH ROW EXECUTE FUNCTION trg_grade_enrolled();

CREATE OR REPLACE FUNCTION trg_grade_locked() RETURNS trigger AS $$
BEGIN
    IF OLD.is_locked THEN
        IF TG_OP = 'DELETE' THEN
            RAISE EXCEPTION 'Түгжигдсэн дүнг устгах боломжгүй (grade_id=%)', OLD.grade_id;
        ELSIF NEW.score IS DISTINCT FROM OLD.score THEN
            RAISE EXCEPTION 'Түгжигдсэн дүнг засах боломжгүй (grade_id=%)', OLD.grade_id;
        END IF;
    END IF;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER grade_locked_trg
BEFORE UPDATE OR DELETE ON grade
FOR EACH ROW EXECUTE FUNCTION trg_grade_locked();

CREATE VIEW v_term_grade AS
SELECT g.student_id,
       a.class_subject_id,
       a.term_id,
       ROUND(SUM(g.score * a.weight) / SUM(a.weight), 1) AS term_grade,
       SUM(a.weight) AS graded_weight,
       (SELECT SUM(a2.weight) FROM assessment a2
         WHERE a2.class_subject_id = a.class_subject_id
           AND a2.term_id = a.term_id) = 100 AS is_complete
FROM grade g
JOIN assessment a ON a.assessment_id = g.assessment_id
GROUP BY g.student_id, a.class_subject_id, a.term_id;

CREATE VIEW v_student_age AS
SELECT s.student_id, p.first_name, p.last_name,
       EXTRACT(YEAR FROM age(CURRENT_DATE, p.birth_date))::INT AS age
FROM student s JOIN person p ON p.person_id = s.student_id;