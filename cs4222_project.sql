-- Grecia Campos
-- Karan Kapadia
-- William Lopez

DROP TABLE IF EXISTS research_assistant, co_investigator, project, person,
                     graduate_student, department, professor CASCADE;

-- PART 2: TABLES

-- PERSON (Keeps track of the person's identity)
CREATE TABLE person (
    ssn     CHAR(9) PRIMARY KEY,
    name    VARCHAR(50),
    age     INT,
    gender  CHAR(1)
);

-- PROFESSOR (works in exactly one department)
CREATE TABLE professor (
    ssn                 CHAR(9) PRIMARY KEY,
    rank                VARCHAR(30),
    research_specialty  VARCHAR(100),
    dno                 INT NOT NULL,

    FOREIGN KEY (ssn)
        REFERENCES person(ssn)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- DEPARTMENT (must have exactly one chairman)
CREATE TABLE department (
    dno          INT PRIMARY KEY,
    dname        VARCHAR(50),
    main_office  VARCHAR(50),
    chair_ssn    CHAR(9) NOT NULL
);


ALTER TABLE professor
	ADD CONSTRAINT professor_department_fk
	FOREIGN KEY (dno)
	REFERENCES department(dno)
	DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE department
	ADD CONSTRAINT department_chair_fk
	FOREIGN KEY (chair_ssn)
	REFERENCES professor(ssn)
	DEFERRABLE INITIALLY DEFERRED;
	
-- GRADUATE STUDENT (one major department, one student advisor)
CREATE TABLE graduate_student (
    ssn             CHAR(9) PRIMARY KEY,
    degree_program  VARCHAR(10),
    major_dno       INT NOT NULL,
    advisor_ssn     CHAR(9),

    FOREIGN KEY (ssn)
        REFERENCES person(ssn)
        ON DELETE CASCADE
        ON UPDATE CASCADE,

    FOREIGN KEY (major_dno)
        REFERENCES department(dno),

    FOREIGN KEY (advisor_ssn)
        REFERENCES graduate_student(ssn)
);

-- PROJECT (managed by exactly one principal investigator)
CREATE TABLE project (
    pno           INT PRIMARY KEY,
    sponsor_name  VARCHAR(50),
    start_date    DATE,
    end_date      DATE,
    budget        NUMERIC(12,2),
    pi_ssn        CHAR(9) NOT NULL REFERENCES professor(ssn)
);

-- CO-INVESTIGATORS (many professors <-> many projects)
CREATE TABLE co_investigator (
    pno       INT REFERENCES project(pno) ON DELETE CASCADE,
    prof_ssn  CHAR(9) REFERENCES professor(ssn),

    PRIMARY KEY (pno, prof_ssn)
);

-- RESEARCH ASSISTANTS (many students <-> many projects)
CREATE TABLE research_assistant (
    pno          INT REFERENCES project(pno) ON DELETE CASCADE,
    student_ssn  CHAR(9) REFERENCES graduate_student(ssn),

    PRIMARY KEY (pno, student_ssn)
);



-- PART 3: FUNCTIONS AND TRIGGERS

-- a) Percentage of female faculty
CREATE OR REPLACE FUNCTION female_faculty()
RETURNS NUMERIC AS $$
BEGIN
    RETURN (
        SELECT ROUND(
            COUNT(*) FILTER (WHERE p.gender = 'F') * 100.0
            / NULLIF(COUNT(*), 0),
            2
        )
        FROM professor pr
        JOIN person p ON pr.ssn = p.ssn
    );
END;
$$ LANGUAGE plpgsql;

-- b) Total people (PI + co-PIs + students) on a project
CREATE OR REPLACE FUNCTION total_people(p_pno INT)
RETURNS INT AS $$
BEGIN
    RETURN (
        SELECT COUNT(*)::INT
        FROM (
            SELECT pi_ssn AS ssn
            FROM project
            WHERE pno = p_pno

            UNION

            SELECT prof_ssn
            FROM co_investigator
            WHERE pno = p_pno

            UNION

            SELECT student_ssn
            FROM research_assistant
            WHERE pno = p_pno
        ) AS people
    );
END;
$$ LANGUAGE plpgsql;

-- c) At most 4 co-PIs per project
CREATE OR REPLACE FUNCTION faculty_restrict_fn()
RETURNS TRIGGER AS $$
BEGIN
    IF (
        SELECT COUNT(*)
        FROM co_investigator
        WHERE pno = NEW.pno
    ) >= 4 THEN

        RAISE EXCEPTION
            'Project % already has 4 co-investigators.',
            NEW.pno;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER faculty_restrict
BEFORE INSERT ON co_investigator
FOR EACH ROW
EXECUTE FUNCTION faculty_restrict_fn();

-- d) A student works on at most 2 projects
CREATE OR REPLACE FUNCTION student_restrict_fn()
RETURNS TRIGGER AS $$
BEGIN
    IF (
        SELECT COUNT(*)
        FROM research_assistant
        WHERE student_ssn = NEW.student_ssn
    ) >= 2 THEN

        RAISE EXCEPTION
            'Student % already works on 2 projects.',
            NEW.student_ssn;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER student_restrict
BEFORE INSERT ON research_assistant
FOR EACH ROW
EXECUTE FUNCTION student_restrict_fn();



-- SAMPLE DATA

BEGIN;

-- PERSON DATA

INSERT INTO person VALUES
    ('111111111', 'Alice Nguyen',  52, 'F'),
    ('222222222', 'Brian Lopez',   45, 'M'),
    ('333333333', 'Carmen Diaz',   38, 'F'),
    ('444444444', 'David Kim',     60, 'M'),
    ('555555555', 'Elena Petrova', 41, 'F'),
    ('666666666', 'Frank Wilson',  57, 'M'),
    ('900000001', 'Isabel Martinez', 29, 'F'),
    ('900000002', 'Jamal Brooks',    30, 'M'),
    ('900000003', 'Laura Smith',     25, 'F'),
    ('900000004', 'Miguel Herrera',  24, 'M');


-- DEPARTMENTS

INSERT INTO department VALUES
    (1, 'Computer Science',       'E&T A-319', '111111111'),
    (2, 'Electrical Engineering', 'E&T A-330', '444444444');


-- PROFESSORS

INSERT INTO professor VALUES
    ('111111111', 'Full Professor',      'Databases',          1),
    ('222222222', 'Associate Professor', 'Machine Learning',   1),
    ('333333333', 'Assistant Professor', 'Computer Security',  1),
    ('444444444', 'Full Professor',      'Signal Processing',  2),
    ('555555555', 'Associate Professor', 'Embedded Systems',   2),
    ('666666666', 'Full Professor',      'Networks',           2);


-- GRADUATE STUDENTS

INSERT INTO graduate_student VALUES
    ('900000001', 'Ph.D.', 1, NULL),
    ('900000002', 'Ph.D.', 2, NULL),
    ('900000003', 'M.S.',  1, '900000001'),
    ('900000004', 'M.S.',  2, '900000002');

COMMIT;


-- PROJECTS

INSERT INTO project VALUES
    (101, 'NSF',   '2024-09-01', '2027-08-31', 450000, '111111111'),
    (102, 'DARPA', '2025-01-15', '2026-12-31', 800000, '444444444');


-- CO-INVESTIGATORS

INSERT INTO co_investigator VALUES
    (101, '222222222'),
    (101, '333333333'),
    (102, '111111111'),
    (102, '222222222'),
    (102, '555555555'),
    (102, '666666666');


-- RESEARCH ASSISTANTS

INSERT INTO research_assistant VALUES
    (101, '900000001'),
    (101, '900000003'),
    (102, '900000001'),
    (102, '900000002'),
    (102, '900000004');


-- QUERY TESTING

-- Percentage of female faculty
SELECT female_faculty();

-- Total people on each project
SELECT pno, total_people(pno)
FROM project;

-- View professors
SELECT *
FROM professor;

-- View graduate students
SELECT *
FROM graduate_student;

-- View project information
SELECT *
FROM project;

-- View co-investigators
SELECT *
FROM co_investigator;

-- View research assistants
SELECT *
FROM research_assistant;