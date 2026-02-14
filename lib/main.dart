import 'package:flutter/material.dart';

import 'dart:io';
import 'dart:async';
import 'dart:convert';

class Todo
{
  String title;
  DateTime time;
  bool completed;
  DateTime? completed_time;
  Todo(this.title, this.time) : this.completed = false, this.completed_time = null;
  Map<String, dynamic> toJson() => {
    'title': this.title,
    'time': this.time.toIso8601String(),
    'completed': this.completed,
    'completed_time': this.completed_time?.toIso8601String(),
  };

  Todo.fromJson(Map<String, dynamic> json)
      : this.title = json['title'],
        this.time = DateTime.parse(json['time']),
        this.completed = json['completed'],
        this.completed_time = json['completed_time'] != null ? DateTime.parse(json['completed_time']) : null;
}

void main()
{
  runApp(const TodoApp());
}

class TodoApp extends StatelessWidget
{
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context)
  {
    return MaterialApp(
      home: const TodoHome(),
      debugShowCheckedModeBanner: false,
    );
  }
}

enum ViewMode
{
  All,
  Today,
  Upcoming,
}

class TodoHome extends StatefulWidget
{
  const TodoHome({super.key});

  @override
  State<TodoHome> createState() => TodoHomeState();
}

class TodoHomeState extends State<TodoHome>
{
  final String STORAGE_PATH = 'storage.json';
  final List<Todo> todos = [];
  ViewMode mode = ViewMode.All;
  String keyword = '';
  bool show_completed = false;

  String format_time(DateTime t)
  {
    // NOTE: to remove milliseconds
    return t.toString().split('.').first;
  }

  List<Todo> filtered_todos()
  {
    DateTime now = DateTime.now();
    final list = this.todos.where((t) {
      if (t.completed) return false;
      if (this.keyword.isNotEmpty && !t.title.toLowerCase().contains(this.keyword.toLowerCase())) {
        return false;
      }
      switch (this.mode) {
        case ViewMode.All:
          return true;
        case ViewMode.Today:
          return t.time.year == now.year && t.time.month == now.month && t.time.day == now.day;
        case ViewMode.Upcoming:
          return t.time.isAfter(now);
      }
    }).toList();

    list.sort((a, b) => a.time.compareTo(b.time));
    return list;
  }

  List<Todo> completed_todos()
  {
    if (!this.show_completed) return [];
    final list = this.todos.where((t) {
      if (!t.completed) return false;
      if (this.keyword.isNotEmpty && !t.title.toLowerCase().contains(this.keyword.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    list.sort((a, b) => a.time.compareTo(b.time));
    return list;
  }

  Future<void> save_todos() async
  {
    await File(this.STORAGE_PATH).writeAsString(jsonEncode(this.todos));
  }

  void load_todos() async
  {
    final file = File(this.STORAGE_PATH);
    if (!await file.exists()) {
      return;
    }
    final content = await file.readAsString();
    final List<dynamic> data = jsonDecode(content);

    setState(() {
      this.todos.clear();
      this.todos.addAll(
        data.map((e) => Todo.fromJson(e as Map<String, dynamic>)),
      );
    });
  }

  void add_todo() async
  {
    TextEditingController title_ctrl = TextEditingController();
    DateTime picked_time = DateTime.now();

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Add TODO'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: title_ctrl),
                  const SizedBox(height: 12),
                  Text(this.format_time(picked_time)),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () async {
                      DateTime now = DateTime.now();
                      DateTime? date = await showDatePicker(
                        context: context,
                        firstDate: now,
                        lastDate: DateTime(now.year + 5),
                        initialDate: picked_time,
                      );
                      if (date == null) return;
                      TimeOfDay? time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(picked_time),
                      );
                      if (time == null) return;
                      setStateDialog(() {
                        picked_time = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                      });
                    },
                    child: const Text('Pick Time'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    if (title_ctrl.text.isNotEmpty) {
                      setState(() {
                        this.todos.add(Todo(title_ctrl.text, picked_time));
                      });
                      await this.save_todos();
                    }
                    Navigator.pop(context);
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  void initState()
  {
    super.initState();
    this.load_todos();
  }

  @override
  Widget build(BuildContext context)
  {
    final list = this.filtered_todos();
    final done = this.completed_todos();
    return Scaffold(
      appBar: AppBar(
        title: const Text('TODO'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              onChanged: (v) {
                setState(() {
                  this.keyword = v;
                });
              },
              decoration: const InputDecoration(
                hintText: 'Search',
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton(onPressed: () { setState(() { this.mode = ViewMode.All; }); }, child: const Text('All')),
              TextButton(onPressed: () { setState(() { this.mode = ViewMode.Today; }); }, child: const Text('Today')),
              TextButton(onPressed: () { setState(() { this.mode = ViewMode.Upcoming; }); }, child: const Text('Upcoming')),
            ],
          ),
          Expanded(
            child: ListView(
              children: [
                ...list.map((t) {
                  return ListTile(
                    title: Text(t.title),
                    subtitle: Text(this.format_time(t.time)),
                    trailing: IconButton(
                      icon: const Icon(Icons.check),
                      onPressed: () async {
                        setState(() {
                          t.completed = true;
                          t.completed_time = DateTime.now();
                        });
                        await this.save_todos();
                      },
                    ),
                  );
                }),
                if (this.todos.any((t) => t.completed))
                  InkWell(
                    onTap: () {
                      setState(() {
                        this.show_completed = !this.show_completed;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      color: Colors.green.withOpacity(0.1),
                      child: Row(
                        children: [
                          Icon(this.show_completed ? Icons.expand_less : Icons.expand_more),
                          const SizedBox(width: 8),
                          const Text('Completed'),
                        ],
                      ),
                    ),
                  ),
                ...done.map((t) {
                  return Container(
                    color: Colors.green.withOpacity(0.05),
                    child: ListTile(
                      title: Text(
                        t.title,
                        style: const TextStyle(decoration: TextDecoration.lineThrough),
                      ),
                      subtitle: Text(
                        this.format_time(t.time) +
                        (t.completed_time != null ? ' | done: ${this.format_time(t.completed_time!)}' : ''),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: this.add_todo,
        child: const Icon(Icons.add),
      ),
    );
  }
}
