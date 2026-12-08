// Grecia Campos
// Karan Kapadia
// William Lopez

import java.math.BigDecimal;
import java.sql.*;
import java.util.Scanner;

// Run: java -cp .:postgresql-42.x.jar UniversityDB   (Windows: use ; not :)
public class UniversityDB {
    // Change your_db_name to your database on cs1.calstatela.edu
    static final String URL = "jdbc:postgresql://PUT_YOUR_DATABASE_SERVER/PUT_YOUR_DATABASE_NAME";
    static final String STUDENTS   = "SELECT * FROM graduate_student ORDER BY ssn";
    static final String PROFESSORS = "SELECT * FROM professor ORDER BY ssn";
    static final String PROJECTS   = "SELECT * FROM project ORDER BY pno";
    static final Scanner in = new Scanner(System.in);
    static Connection conn;

    public static void main(String[] a) throws SQLException {
        conn = DriverManager.getConnection(URL, ask("Username"), ask("Password"));
        while (true) {
            System.out.println("\n1 Add project | 2 Remove project | 3 Student info | 4 Faculty's projects | 5 List everything | 6 List students | 7 List professors | 8 List projects | 0 Exit");
            try {
                switch (ask("Choice")) {
                    case "1": add(); break;
                    case "2":
                        if (ask("Delete project, sure? (y/n)").equalsIgnoreCase("y")) // cascade clears co-PI + RA rows
                            System.out.println(run("DELETE FROM project WHERE pno=?", Integer.valueOf(ask("Project number"))) + " removed");
                        break;
                    case "3":
                        show("SELECT s.ssn, s.name, s.age, s.gender, s.degree_program, a.name AS advisor, d.dname AS major_dept, d.main_office "
                           + "FROM graduate_student s JOIN department d ON d.dno=s.major_dno "
                           + "LEFT JOIN graduate_student a ON a.ssn=s.advisor_ssn WHERE s.ssn=?", ask("Student SSN"));
                        break;
                    case "4":
                        String s = ask("Professor SSN");
                        show("SELECT p.*, CASE WHEN p.pi_ssn=? THEN 'PI' ELSE 'Co-PI' END AS role, total_people(p.pno) AS people "
                           + "FROM project p WHERE p.pi_ssn=? OR p.pno IN (SELECT pno FROM co_investigator WHERE prof_ssn=?) ORDER BY p.pno", s, s, s);
                        break;
                    case "5":
                        System.out.println("=== STUDENTS ===");   show(STUDENTS);
                        System.out.println("=== PROFESSORS ==="); show(PROFESSORS);
                        System.out.println("=== PROJECTS ===");   show(PROJECTS);
                        break;
                    case "6": show(STUDENTS); break;
                    case "7": show(PROFESSORS); break;
                    case "8": show(PROJECTS); break;
                    case "0": conn.close(); return;
                    default: System.out.println("Invalid choice.");
                }
            } catch (SQLException | IllegalArgumentException e) { // bad number/date input lands here too
                System.out.println("Error: " + e.getMessage());
            }
        }
    }

    // One transaction: triggers (max 4 co-PI, max 2 projects/student) or FK errors roll everything back.
    // Empty co-PI or student list fails on the foreign key and shows a database error
    static void add() throws SQLException {
        Integer pno = Integer.valueOf(ask("Project number"));
        String sponsor = ask("Sponsor");
        Date start = Date.valueOf(ask("Start date YYYY-MM-DD")), end = Date.valueOf(ask("End date YYYY-MM-DD"));
        BigDecimal budget = new BigDecimal(ask("Budget"));
        String pi = ask("PI SSN");
        String[] co = ask("Co-PI SSNs, comma separated").split(","), ra = ask("Student SSNs, comma separated").split(",");
        conn.setAutoCommit(false);
        try {
            run("INSERT INTO project VALUES (?,?,?,?,?,?)", pno, sponsor, start, end, budget, pi);
            for (String s : co) run("INSERT INTO co_investigator VALUES (?,?)", pno, s.trim());
            for (String s : ra) run("INSERT INTO research_assistant VALUES (?,?)", pno, s.trim());
            conn.commit();
            System.out.println("Project added.");
        } catch (SQLException e) {
            conn.rollback();
            throw e;
        } finally {
            conn.setAutoCommit(true);
        }
    }

    static String ask(String p) { System.out.print(p + ": "); return in.nextLine().trim(); }

    static PreparedStatement prep(String sql, Object... args) throws SQLException {
        PreparedStatement ps = conn.prepareStatement(sql);
        for (int i = 0; i < args.length; i++) ps.setObject(i + 1, args[i]);
        return ps;
    }

    static int run(String sql, Object... args) throws SQLException {
        try (PreparedStatement ps = prep(sql, args)) { return ps.executeUpdate(); }
    }

    // Prints any query as "column: value" blocks, so no per-query formatting code
    static void show(String sql, Object... args) throws SQLException {
        try (PreparedStatement ps = prep(sql, args); ResultSet rs = ps.executeQuery()) {
            ResultSetMetaData m = rs.getMetaData();
            boolean any = false;
            while (rs.next()) {
                any = true;
                System.out.println("--");
                for (int i = 1; i <= m.getColumnCount(); i++) System.out.println(m.getColumnLabel(i) + ": " + rs.getString(i));
            }
            if (!any) System.out.println("(none)");
        }
    }
}