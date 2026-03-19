import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

// --- ЛОГІКА БАЗИ ДАНИХ ---

Future<Database> initDB() async {
  return openDatabase(
    'books.db',
    version: 1,
    onCreate: (db, version) {
      db.execute('''
        CREATE TABLE books (
          id INTEGER PRIMARY KEY AUTOINCREMENT, 
          title TEXT, 
          author TEXT, 
          year INTEGER
        )
      ''');
    },
  );
}

Future<void> addBook(Database db, String title, String author, int year) async {
  await db.insert('books', {'title': title, 'author': author, 'year': year});
}

// Функція зчитування з підтримкою пошуку
Future<List<Map<String, dynamic>>> getBooks(Database db, [String? searchQuery]) async {
  if (searchQuery != null && searchQuery.isNotEmpty) {
    // Використовуємо оператор LIKE для пошуку за частковим збігом
    return await db.query(
      'books',
      where: 'title LIKE ?',
      whereArgs: ['%$searchQuery%'],
    );
  }
  return await db.query('books');
}

Future<void> updateBook(Database db, int id, String title, String author, int year) async {
  await db.update(
    'books',
    {'title': title, 'author': author, 'year': year},
    where: 'id = ?',
    whereArgs: [id],
  );
}

Future<void> deleteBook(Database db, int id) async {
  await db.delete('books', where: 'id = ?', whereArgs: [id]);
}

// --- ІНТЕРФЕЙС ДОДАТКА ---

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'База даних книг',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      home: const BookLibraryScreen(),
    );
  }
}

class BookLibraryScreen extends StatefulWidget {
  const BookLibraryScreen({super.key});

  @override
  State<BookLibraryScreen> createState() => _BookLibraryScreenState();
}

class _BookLibraryScreenState extends State<BookLibraryScreen> {
  List<Map<String, dynamic>> _books = [];
  late Database db;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initDatabase();
  }

  Future<void> _initDatabase() async {
    db = await initDB();
    _refreshBooks();
  }

  Future<void> _refreshBooks([String? query]) async {
    final books = await getBooks(db, query);
    setState(() {
      _books = books;
    });
  }

  // Діалогове вікно для додавання або редагування книги
  void _showBookDialog({Map<String, dynamic>? existingBook}) {
    final titleController = TextEditingController(text: existingBook?['title'] ?? '');
    final authorController = TextEditingController(text: existingBook?['author'] ?? '');
    final yearController = TextEditingController(text: existingBook?['year']?.toString() ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existingBook == null ? 'Додати книгу' : 'Редагувати книгу'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Назва')),
            TextField(controller: authorController, decoration: const InputDecoration(labelText: 'Автор')),
            TextField(
              controller: yearController, 
              decoration: const InputDecoration(labelText: 'Рік видання'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Скасувати'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (existingBook == null) {
                await addBook(db, titleController.text, authorController.text, int.tryParse(yearController.text) ?? 0);
              } else {
                await updateBook(db, existingBook['id'], titleController.text, authorController.text, int.tryParse(yearController.text) ?? 0);
              }
              _refreshBooks(_searchController.text);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Зберегти'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Моя Бібліотека'),
      ),
      body: Column(
        children: [
          // Поле пошуку
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Пошук за назвою',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => _refreshBooks(value),
            ),
          ),
          // Список книг
          Expanded(
            child: _books.isEmpty 
              ? const Center(child: Text('Книг не знайдено'))
              : ListView.builder(
              itemCount: _books.length,
              itemBuilder: (context, index) {
                final book = _books[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ListTile(
                    title: Text(book['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${book['author']} (${book['year']})'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showBookDialog(existingBook: book),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            await deleteBook(db, book['id']);
                            _refreshBooks(_searchController.text);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showBookDialog(),
        tooltip: 'Додати книгу',
        child: const Icon(Icons.add),
      ),
    );
  }
}