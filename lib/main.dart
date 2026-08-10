import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LibraryApp());
}

class LibraryApp extends StatelessWidget {
  const LibraryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'إدارة المكتبة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const LibraryHomeScreen(),
    );
  }
}

class LibraryHomeScreen extends StatefulWidget {
  const LibraryHomeScreen({super.key});

  @override
  State<LibraryHomeScreen> createState() => _LibraryHomeScreenState();
}

class _LibraryHomeScreenState extends State<LibraryHomeScreen> {
  Database? _database;
  List<Map<String, dynamic>> _books = [];
  List<Map<String, dynamic>> _filteredBooks = [];
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initDatabase();
  }

  Future<void> _initDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'el_new.db');

      // نسخ قاعدة البيانات من الـ assets لو مش موجودة
      final exists = await databaseExists(path);
      if (!exists) {
        try {
          await Directory(dirname(path)).create(recursive: true);
          ByteData data = await rootBundle.load('assets/el_new.db');
          List<int> bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          await File(path).writeAsBytes(bytes, flush: true);
        } catch (_) {}
      }

      _database = await openDatabase(path);
      await _loadBooks();
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadBooks() async {
    if (_database == null) return;
    setState(() => _isLoading = true);
    try {
      final books = await _database!.query('books', orderBy: 'id DESC');
      setState(() {
        _books = books;
        _filteredBooks = books;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _filterBooks(String query) {
    if (query.isEmpty) {
      setState(() => _filteredBooks = _books);
    } else {
      setState(() {
        _filteredBooks = _books
            .where((book) => book['name'].toString().toLowerCase().contains(query.toLowerCase()))
            .toList();
      });
    }
  }

  Future<void> _addBook(String name, String date, double price) async {
    if (_database != null) {
      await _database!.insert('books', {'name': name, 'issue_date': date, 'price': price});
      _loadBooks();
    }
  }

  Future<void> _updateBook(int id, String name, String date, double price) async {
    if (_database != null) {
      await _database!.update('books', {'name': name, 'issue_date': date, 'price': price}, where: 'id = ?', whereArgs: [id]);
      _loadBooks();
    }
  }

  Future<void> _deleteBook(int id) async {
    if (_database != null) {
      await _database!.delete('books', where: 'id = ?', whereArgs: [id]);
      _loadBooks();
    }
  }

  void _showBookDialog({Map<String, dynamic>? book}) {
    final nameController = TextEditingController(text: book?['name'] ?? '');
    final dateController = TextEditingController(text: book?['issue_date'] ?? '');
    final priceController = TextEditingController(text: book?['price']?.toString() ?? '0.0');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(book == null ? 'إضافة كتاب جديد' : 'تعديل الكتاب', textDirection: TextDirection.rtl),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'اسم الكتاب')),
            TextField(controller: dateController, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'تاريخ الإصدار')),
            TextField(controller: priceController, keyboardType: TextInputType.number, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'السعر')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              final date = dateController.text.trim();
              final price = double.tryParse(priceController.text) ?? 0.0;
              if (name.isNotEmpty) {
                if (book == null) {
                  _addBook(name, date, price);
                } else {
                  _updateBook(book['id'], name, date, price);
                }
                Navigator.pop(context);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة المكتبة (موبايل)', style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: TextField(
                controller: _searchController,
                onChanged: _filterBooks,
                decoration: InputDecoration(
                  hintText: 'ابحث باسم الكتاب...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredBooks.isEmpty
                      ? const Center(child: Text('لا توجد كتب متاحة'))
                      : ListView.builder(
                          itemCount: _filteredBooks.length,
                          itemBuilder: (context, index) {
                            final book = _filteredBooks[index];
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: ListTile(
                                leading: CircleAvatar(child: Text('#${book['id']}')),
                                title: Text(book['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('التاريخ: ${book['issue_date'] ?? 'غير محدد'} | السعر: ${book['price']} ج.م'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(icon: const Icon(Icons.edit, color: Colors.orange), onPressed: () => _showBookDialog(book: book)),
                                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteBook(book['id'])),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showBookDialog(),
          icon: const Icon(Icons.add),
          label: const Text('إضافة كتاب'),
        ),
      ),
    );
  }
}
