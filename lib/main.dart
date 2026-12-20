// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:avtoshkola/db/app_database.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Мой проект',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _nextLessonKey = GlobalKey<NextLessonCardState>();

  // В seed-данных: 1 — инструктор, 2 — админ, 3 — курсант
  static const int _studentId = 3;

  void _showLessonDetails(Map<String, Object?> lesson) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text((lesson['title'] as String?) ?? 'Вождение'),
        content: Text(
          'Дата: ${lesson['lesson_date']}\n'
              'Время: ${lesson['slot_time']}\n'
              'Инструктор: ${lesson['instructor_name']}\n'
              'Авто: ${lesson['car_model']} (${lesson['transmission']})\n'
              'Место встречи: ${lesson['meeting_address']}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Главная',
          style: TextStyle(fontFamily: 'Arial'),
        ),
        centerTitle: true,
      ),
      body: Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            NextLessonCard(
              key: _nextLessonKey,
              studentId: _studentId,
              onDetailsTap: _showLessonDetails,
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildButton('Билеты ПДД', 'Тренировки по темам'),
                const SizedBox(width: 4),
                _buildButton('Экзамен', '20 вопросов, 20 минут'),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildButton('Ошибки', 'Сложные вопросы'),
                const SizedBox(width: 4),
                _buildButton('Записаться', 'Выбрать время'),
              ],
            ),
            const SizedBox(height: 40),
            Row(
              children: [
                Expanded(child: _buildButtonT('Главная')),
                Expanded(child: _buildButtonT('Теория')),
                Expanded(child: _buildButtonT('Вождение')),
                Expanded(child: _buildButtonT('Профиль')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildButton(String title, String subtitle) {
    return Expanded(
      child: OutlinedButton(
        onPressed: () {},
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                fontFamily: 'Arial',
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildButtonT(String title) {
    return TextButton(
      onPressed: () {},
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontFamily: 'Arial',
          color: Colors.black87,
        ),
      ),
    );
  }
}

class NextLessonCard extends StatefulWidget {
  const NextLessonCard({
    super.key,
    this.studentId,
    this.onDetailsTap,
    this.margin = EdgeInsets.zero,
  });

  final int? studentId;
  final void Function(Map<String, Object?> lesson)? onDetailsTap;
  final EdgeInsetsGeometry margin;

  @override
  State<NextLessonCard> createState() => NextLessonCardState();
}

class NextLessonCardState extends State<NextLessonCard> {
  late Future<Map<String, Object?>?> _lessonFuture;

  @override
  void initState() {
    super.initState();
    _lessonFuture = _fetchLesson();
  }

  @override
  void didUpdateWidget(covariant NextLessonCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId) {
      reload();
    }
  }

  Future<Map<String, Object?>?> _fetchLesson() {
    return AppDatabase.instance.getNextLesson(studentId: widget.studentId);
  }

  /// Можно вызвать снаружи: _nextLessonKey.currentState?.reload();
  void reload() {
    setState(() {
      _lessonFuture = _fetchLesson();
    });
  }

  String _formatDateLabel(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '';
    final parts = isoDate.split('-');
    if (parts.length == 3) return '${parts[2]}.${parts[1]}';
    return isoDate;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, Object?>?>(
      future: _lessonFuture,
      builder: (context, snapshot) {
        final lesson = snapshot.data;
        final isLoading = snapshot.connectionState == ConnectionState.waiting;

        final String title;
        if (isLoading) {
          title = 'Загрузка...';
        } else if (lesson == null) {
          title = 'Занятий пока нет';
        } else {
          final lessonTitle = (lesson['title'] as String?) ?? 'Вождение';
          final dateLabel = _formatDateLabel(lesson['lesson_date'] as String?);
          final slotTime = (lesson['slot_time'] as String?) ?? '';
          title = '$lessonTitle · $dateLabel $slotTime'.trim();
        }

        final String subtitle;
        if (isLoading) {
          subtitle = 'Получаем данные';
        } else if (lesson == null) {
          subtitle = 'Выберите время';
        } else {
          final instructor = (lesson['instructor_name'] as String?) ?? '—';
          final address = (lesson['meeting_address'] as String?) ?? '—';
          subtitle = 'Инструктор $instructor · Старт: $address';
        }

        return Container(
          margin: widget.margin,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white38, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Ближайшее занятие',
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'Arial',
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontFamily: 'Arial',
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'Arial',
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: lesson == null
                    ? null
                    : () => widget.onDetailsTap?.call(lesson),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                child: const Text('Детали'),
              ),
            ],
          ),
        );
      },
    );
  }
}