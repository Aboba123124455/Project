import 'dart:async';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'avtoshkola.db');

    return openDatabase(
      path,
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: (db, version) async {
        await _createTables(db);
        await _seedInitialData(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('DROP TABLE IF EXISTS exam_attempts;');
          await db.execute('DROP TABLE IF EXISTS exam_options;');
          await db.execute('DROP TABLE IF EXISTS exam_questions;');
          await db.execute('DROP TABLE IF EXISTS driving_lessons;');
          await db.execute('DROP TABLE IF EXISTS instructors;');
          await db.execute('DROP TABLE IF EXISTS users;');
          await db.execute('DROP TABLE IF EXISTS study_groups;');
          await _createTables(db);
          await _seedInitialData(db);
        }
      },
    );
  }

  Future<void> _createTables(Database db) async {
    // 1. Учебные группы
    await db.execute('''
      CREATE TABLE study_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL UNIQUE,
        category_code TEXT NOT NULL DEFAULT 'B'
      );
    ''');

    // 2. Пользователи и прогресс
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        phone TEXT,
        role TEXT NOT NULL DEFAULT 'student'
          CHECK (role IN ('student', 'instructor', 'admin')),
        group_id INTEGER REFERENCES study_groups(id) ON DELETE SET NULL,
        category_code TEXT NOT NULL DEFAULT 'B',
        theory_topics_done INTEGER NOT NULL DEFAULT 0,
        theory_topics_total INTEGER NOT NULL DEFAULT 18,
        driving_hours_done REAL NOT NULL DEFAULT 0.0,
        driving_hours_target REAL NOT NULL DEFAULT 56.0,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    // 3. Инструкторы
    await db.execute('''
      CREATE TABLE instructors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
        full_name TEXT NOT NULL,
        car_model TEXT NOT NULL,
        transmission TEXT NOT NULL DEFAULT 'МКПП'
          CHECK (transmission IN ('МКПП', 'АКПП')),
        meeting_address TEXT NOT NULL,
        avatar_url TEXT
      );
    ''');

    // 4. Занятия и слоты записи
    await db.execute('''
      CREATE TABLE driving_lessons (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        instructor_id INTEGER NOT NULL REFERENCES instructors(id) ON DELETE CASCADE,
        student_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
        lesson_date TEXT NOT NULL,
        day_label TEXT NOT NULL,
        slot_time TEXT NOT NULL,
        starts_at TEXT NOT NULL,
        title TEXT NOT NULL DEFAULT 'Вождение',
        meeting_address TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'available'
          CHECK (status IN ('available', 'scheduled', 'completed', 'cancelled')),
        duration_hours REAL NOT NULL DEFAULT 2.0
      );
    ''');

    // 5. Вопросы ПДД
    await db.execute('''
      CREATE TABLE exam_questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ticket_number INTEGER NOT NULL DEFAULT 1,
        question_number INTEGER NOT NULL,
        prompt TEXT NOT NULL,
        diagram_type TEXT,
        hint TEXT NOT NULL,
        topic TEXT NOT NULL DEFAULT 'Проезд перекрёстков'
      );
    ''');

    // 6. Варианты ответа
    await db.execute('''
      CREATE TABLE exam_options (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES exam_questions(id) ON DELETE CASCADE,
        option_order INTEGER NOT NULL,
        option_text TEXT NOT NULL,
        is_correct INTEGER NOT NULL DEFAULT 0
      );
    ''');

    // 7. История ответов
    await db.execute('''
      CREATE TABLE exam_attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        question_id INTEGER NOT NULL REFERENCES exam_questions(id) ON DELETE CASCADE,
        selected_option_id INTEGER REFERENCES exam_options(id) ON DELETE SET NULL,
        is_correct INTEGER NOT NULL DEFAULT 0,
        answered_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('CREATE INDEX idx_users_group_id ON users(group_id);');
    await db.execute(
      'CREATE INDEX idx_lessons_student_status ON driving_lessons(student_id, status, starts_at);',
    );
    await db.execute(
      'CREATE INDEX idx_lessons_instructor_date ON driving_lessons(instructor_id, lesson_date, status);',
    );
    await db.execute(
      'CREATE INDEX idx_options_question ON exam_options(question_id, option_order);',
    );
    await db.execute(
      'CREATE INDEX idx_attempts_user_correct ON exam_attempts(user_id, is_correct);',
    );
  }

  Future<void> _seedInitialData(Database db) async {
    final groupId = await db.insert('study_groups', {
      'code': 'B-01',
      'category_code': 'B',
    });

    final instructorUserId = await db.insert('users', {
      'full_name': 'Алексей Смирнов',
      'email': 'instructor@avtoshkola.local',
      'password_hash': 'seed_hash',
      'role': 'instructor',
      'group_id': groupId,
      'category_code': 'B',
    });

    await db.insert('users', {
      'full_name': 'Администратор',
      'email': 'admin@avtoshkola.local',
      'password_hash': 'seed_hash',
      'role': 'admin',
      'group_id': groupId,
      'category_code': 'B',
    });

    final studentId = await db.insert('users', {
      'full_name': 'Курсант Тест',
      'email': 'student@avtoshkola.local',
      'password_hash': 'seed_hash',
      'role': 'student',
      'group_id': groupId,
      'category_code': 'B',
      'theory_topics_done': 12,
      'theory_topics_total': 18,
      'driving_hours_done': 14.0,
      'driving_hours_target': 56.0,
    });

    final instructorId = await db.insert('instructors', {
      'user_id': instructorUserId,
      'full_name': 'Алексей Смирнов',
      'car_model': 'Hyundai Solaris',
      'transmission': 'МКПП',
      'meeting_address': 'площадка у ТЦ «Сити»',
    });

    const slots = ['09:00', '11:00', '13:00', '15:00', '18:00', '20:00'];
    const days = [
      ('2026-12-21', 'Пн'),
      ('2026-12-22', 'Вт'),
      ('2026-12-23', 'Ср'),
      ('2026-12-24', 'Чт'),
      ('2026-12-25', 'Пт'),
    ];

    for (final (dateStr, dayName) in days) {
      for (final slot in slots) {
        final isSeedScheduled = dateStr == '2026-12-22' && slot == '18:00';
        await db.insert('driving_lessons', {
          'instructor_id': instructorId,
          'student_id': isSeedScheduled ? studentId : null,
          'lesson_date': dateStr,
          'day_label': dayName,
          'slot_time': slot,
          'starts_at': '${dateStr}T$slot:00',
          'title': 'Вождение',
          'meeting_address': 'площадка у ТЦ «Сити»',
          'status': isSeedScheduled ? 'scheduled' : 'available',
        });
      }
    }

    final qId = await db.insert('exam_questions', {
      'ticket_number': 1,
      'question_number': 7,
      'prompt': 'Кто должен уступить дорогу на этом перекрёстке?',
      'diagram_type': 'crossroad_blue_yellow',
      'hint': 'При проезде равнозначного перекрёстка действует правило помехи справа.',
      'topic': 'Проезд перекрёстков',
    });

    await db.insert('exam_options', {
      'question_id': qId,
      'option_order': 1,
      'option_text': 'Только водитель синего автомобиля',
      'is_correct': 0,
    });
    await db.insert('exam_options', {
      'question_id': qId,
      'option_order': 2,
      'option_text': 'Только водитель жёлтого автомобиля',
      'is_correct': 1,
    });
    await db.insert('exam_options', {
      'question_id': qId,
      'option_order': 3,
      'option_text': 'Оба водителя должны уступить',
      'is_correct': 0,
    });
  }

  // Регистрация и профиль

  Future<int> registerUser({
    required String fullName,
    required String email,
    required String passwordHash,
    String? phone,
    String role = 'student',
    int? groupId,
    String categoryCode = 'B',
  }) async {
    final db = await database;
    return db.insert(
      'users',
      {
        'full_name': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'password_hash': passwordHash,
        'phone': phone?.trim(),
        'role': role,
        'group_id': groupId,
        'category_code': categoryCode,
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<Map<String, Object?>?> getUserDashboard(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        u.id,
        u.full_name,
        u.email,
        u.phone,
        u.role,
        u.category_code,
        u.theory_topics_done,
        u.theory_topics_total,
        u.driving_hours_done,
        u.driving_hours_target,
        g.code AS group_code
      FROM users u
      LEFT JOIN study_groups g ON g.id = u.group_id
      WHERE u.id = ?
      LIMIT 1;
    ''', [userId]);
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<List<Map<String, Object?>>> getGroups() async {
    final db = await database;
    return db.query('study_groups', orderBy: 'code ASC');
  }

  Future<int> insertGroup({
    required String code,
    String categoryCode = 'B',
  }) async {
    final db = await database;
    return db.insert('study_groups', {
      'code': code.trim(),
      'category_code': categoryCode,
    });
  }

  //  Вождение и запись на слот

  Future<Map<String, Object?>?> getNextLesson({int? studentId}) async {
    final db = await database;
    final args = <Object?>[];
    if (studentId != null) args.add(studentId);

    final rows = await db.rawQuery('''
      SELECT
        l.id,
        l.title,
        l.lesson_date,
        l.slot_time,
        l.starts_at,
        l.meeting_address,
        l.status,
        i.full_name AS instructor_name,
        i.car_model,
        i.transmission
      FROM driving_lessons l
      JOIN instructors i ON i.id = l.instructor_id
      WHERE l.status = 'scheduled'
        ${studentId != null ? 'AND l.student_id = ?' : ''}
      ORDER BY l.starts_at ASC
      LIMIT 1;
    ''', args);
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<List<Map<String, Object?>>> getInstructors() async {
    final db = await database;
    return db.query('instructors', orderBy: 'id ASC');
  }

  Future<List<Map<String, Object?>>> getSlotsForDate({
    required int instructorId,
    required String lessonDate,
  }) async {
    final db = await database;
    return db.query(
      'driving_lessons',
      where: 'instructor_id = ? AND lesson_date = ?',
      whereArgs: [instructorId, lessonDate],
      orderBy: 'slot_time ASC',
    );
  }

  Future<bool> bookLessonSlot({
    required int lessonId,
    required int studentId,
  }) async {
    final db = await database;
    final updated = await db.update(
      'driving_lessons',
      {
        'student_id': studentId,
        'status': 'scheduled',
      },
      where: 'id = ? AND status = ?',
      whereArgs: [lessonId, 'available'],
    );
    return updated > 0;
  }

  // Билеты ПДД и ошибки

  Future<Map<String, Object?>?> getQuestionWithOptions(int questionId) async {
    final db = await database;
    final qRows = await db.query(
      'exam_questions',
      where: 'id = ?',
      whereArgs: [questionId],
      limit: 1,
    );
    if (qRows.isEmpty) return null;

    final options = await db.query(
      'exam_options',
      where: 'question_id = ?',
      whereArgs: [questionId],
      orderBy: 'option_order ASC',
    );

    return {
      ...qRows.first,
      'options': options,
    };
  }

  Future<void> recordExamAnswer({
    required int userId,
    required int questionId,
    required int selectedOptionId,
    required bool isCorrect,
  }) async {
    final db = await database;
    await db.insert('exam_attempts', {
      'user_id': userId,
      'question_id': questionId,
      'selected_option_id': selectedOptionId,
      'is_correct': isCorrect ? 1 : 0,
    });
  }


  Future<List<Map<String, Object?>>> getMistakeQuestions(int userId) async {
    final db = await database;
    return db.rawQuery('''
      SELECT DISTINCT q.id, q.ticket_number, q.question_number, q.prompt, q.topic
      FROM exam_attempts a
      JOIN exam_questions q ON q.id = a.question_id
      WHERE a.user_id = ? AND a.is_correct = 0
        AND NOT EXISTS (
          SELECT 1 FROM exam_attempts b
          WHERE b.user_id = a.user_id
            AND b.question_id = a.question_id
            AND b.is_correct = 1
            AND b.id > a.id
        )
      ORDER BY q.question_number ASC;
    ''', [userId]);
  }

  // --- Администрирование пользователей ---

  Future<List<Map<String, Object?>>> getUsers() async {
    final db = await database;
    return db.query('users', orderBy: 'id DESC');
  }

  Future<int> updateUserRole({
    required int userId,
    required String role,
  }) async {
    final db = await database;
    return db.update(
      'users',
      {'role': role},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> deleteUser(int userId) async {
    final db = await database;
    return db.delete('users', where: 'id = ?', whereArgs: [userId]);
  }

  Future<void> close() async {
    final db = _db;
    if (db != null) {
      await db.close();
      _db = null;
    }
  }
}