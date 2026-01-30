import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const BudgetApp());
}

/* ---------------- DATA MODEL ---------------- */
class AccountItem {
  final String id; // simple unique id
  final String name; // e.g. "Cash", "ING", "Visa"
  final String type; // cash|bank|credit|savings

  AccountItem({
    required this.id,
    required this.name,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
      };

  factory AccountItem.fromJson(Map<String, dynamic> json) {
    return AccountItem(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
    );
  }
}

class TransactionItem {
  final int amountCents;
  final String type;
  final String category;
  final DateTime date;
  final String accountId;
  final String? merchant;
  final String? note;

  TransactionItem({
    required this.amountCents,
    required this.type,
    required this.category,
    required this.date,
    required this.accountId,
    this.merchant,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'amountCents': amountCents,
        'type': type,
        'category': category,
        'date': date.toIso8601String(),
        'merchant': merchant,
        'note': note,
        'accountId': accountId,
      };

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      amountCents: json['amountCents'] as int,
      type: json['type'] as String,
      category: json['category'] as String,
      date: DateTime.parse(json['date'] as String),
      merchant: json['merchant'] as String?,
      note: json['note'] as String?,
      accountId: json['accountId'] as String,
    );
  }
}


/* ---------------- APP ---------------- */

class BudgetApp extends StatelessWidget {
  const BudgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Budget App',
      theme: ThemeData(useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

/* ---------------- HOME SCREEN ---------------- */

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<TransactionItem> transactions = [];
  final List<AccountItem> accounts = [];
static const _accountsKey = 'accounts_v1';
static const _storageKey = 'transactions_v1';
Future<void> _loadAccounts() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getStringList(_accountsKey) ?? [];

  // If no accounts yet, create defaults
  if (raw.isEmpty) {
    accounts
      ..clear()
      ..addAll([
        AccountItem(id: 'cash', name: 'Cash', type: 'cash'),
        AccountItem(id: 'bank', name: 'Bank', type: 'bank'),
        AccountItem(id: 'credit', name: 'Credit Card', type: 'credit'),
      ]);
    await _saveAccounts();
    return;
  }

  setState(() {
    accounts
      ..clear()
      ..addAll(raw.map((s) => AccountItem.fromJson(jsonDecode(s))));
  });
}

Future<void> _saveAccounts() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = accounts.map((a) => jsonEncode(a.toJson())).toList();
  await prefs.setStringList(_accountsKey, raw);
}

AccountItem _accountById(String id) {
  return accounts.firstWhere(
    (a) => a.id == id,
    orElse: () => accounts.first,
  );
}

@override
void initState() {
  super.initState();
  _loadAccounts();
  _loadTransactions();
}

Future<void> _loadTransactions() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getStringList(_storageKey) ?? [];
  setState(() {
    transactions
      ..clear()
      ..addAll(raw.map((s) => TransactionItem.fromJson(jsonDecode(s))));
  });
}

Future<void> _saveTransactions() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = transactions.map((t) => jsonEncode(t.toJson())).toList();
  await prefs.setStringList(_storageKey, raw);
}

  String money(int cents) => '\$${(cents / 100).toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final incomeCents = transactions
        .where((t) => t.type == 'income')
        .fold(0, (sum, t) => sum + t.amountCents);

    final expenseCents = transactions
        .where((t) => t.type == 'expense')
        .fold(0, (sum, t) => sum + t.amountCents);

    final remainingCents = incomeCents - expenseCents;

    return Scaffold(
      appBar: AppBar(title: const Text('Budget App')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'This Month',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _statCard('Income', money(incomeCents)),
            _statCard('Expenses', money(expenseCents)),
            _statCard('Remaining', money(remainingCents)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
  final created = await Navigator.push<TransactionItem>(
    context,
    MaterialPageRoute(builder: (_) => AddTransactionScreen(accounts: accounts)),
  );

  if (created != null) {
    setState(() => transactions.insert(0, created));
    await _saveTransactions();
  }
},

              child: const Text('Add Transaction'),
            ),
            const SizedBox(height: 16),
            const Text(
              'Recent',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: transactions.isEmpty
                  ? const Center(child: Text('No transactions yet'))
                  : ListView.separated(
                      itemCount: transactions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final t = transactions[i];
                        final acc = _accountById(t.accountId);
                        final sign = t.type == 'expense' ? '-' : '+';
                        final date =
                            '${t.date.year}-${t.date.month.toString().padLeft(2, '0')}-${t.date.day.toString().padLeft(2, '0')}';
                        final merchant = (t.merchant?.trim().isNotEmpty == true)
                            ? ' • ${t.merchant!.trim()}'
                            : '';
                        return ListTile(
                          title: Text(t.category),
                          subtitle: Text('$date • ${acc.name}$merchant'),
                          trailing: Text('$sign${money(t.amountCents)}'),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String title, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title),
            Text(value,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

/* ---------------- ADD TRANSACTION SCREEN ---------------- */

class AddTransactionScreen extends StatefulWidget {
  final List<AccountItem> accounts;

  const AddTransactionScreen({
    super.key,
    required this.accounts,
  });

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  late String selectedAccountId;

  String type = 'expense';
  String amountText = '';
  DateTime selectedDate = DateTime.now();

  String category = 'Groceries';
  final quickCategories = const [
    'Groceries',
    'Rent',
    'Fuel',
    'Eating Out',
    'Bills',
    'Fun',
  ];

  final merchantController = TextEditingController();
  final noteController = TextEditingController();

  bool get canSave => _amountAsCents() > 0;

  @override
  void initState() {
    super.initState();
    selectedAccountId =
        widget.accounts.isNotEmpty ? widget.accounts.first.id : 'cash';
  }

  @override
  void dispose() {
    merchantController.dispose();
    noteController.dispose();
    super.dispose();
  }

  int _amountAsCents() {
    if (amountText.isEmpty) return 0;
    final parts = amountText.split('.');
    final dollars = int.tryParse(parts[0].isEmpty ? '0' : parts[0]) ?? 0;

    int cents = 0;
    if (parts.length > 1) {
      final c = parts[1];
      if (c.isEmpty) cents = 0;
      else if (c.length == 1) cents = int.tryParse('${c}0') ?? 0;
      else cents = int.tryParse(c.substring(0, 2)) ?? 0;
    }
    return dollars * 100 + cents;
  }

  String _prettyAmount() {
    final cents = _amountAsCents();
    return '\$${(cents / 100).toStringAsFixed(2)}';
  }

  void _keyTap(String key) {
    setState(() {
      if (key == 'DEL') {
        if (amountText.isNotEmpty) {
          amountText = amountText.substring(0, amountText.length - 1);
        }
        return;
      }
      if (key == 'CLR') {
        amountText = '';
        return;
      }
      if (key == '.') {
        if (amountText.isEmpty) {
          amountText = '0.';
          return;
        }
        if (!amountText.contains('.')) amountText += '.';
        return;
      }
      if ('0123456789'.contains(key)) {
        if (amountText.contains('.')) {
          final parts = amountText.split('.');
          if (parts.length > 1 && parts[1].length >= 2) return;
        }
        if (amountText == '0' && key != '0' && !amountText.contains('.')) {
          amountText = key;
        } else {
          amountText += key;
        }
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) setState(() => selectedDate = picked);
  }

  String _dateLabel() {
    final d = selectedDate;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Transaction')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.black12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Amount', style: TextStyle(fontSize: 16)),
                          Text(
                            _prettyAmount(),
                            style: const TextStyle(
                                fontSize: 28, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Type + Date
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: type,
                            items: const [
                              DropdownMenuItem(
                                  value: 'expense', child: Text('Expense')),
                              DropdownMenuItem(
                                  value: 'income', child: Text('Income')),
                            ],
                            onChanged: (v) => setState(() => type = v!),
                            decoration: const InputDecoration(
                              labelText: 'Type',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Date',
                                border: OutlineInputBorder(),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(_dateLabel()),
                                  const Icon(Icons.calendar_today, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Account (own row)
                    if (widget.accounts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                            'No accounts found. Go back and create accounts.'),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DropdownButtonFormField<String>(
                          value: selectedAccountId,
                          items: widget.accounts
                              .map((a) => DropdownMenuItem(
                                    value: a.id,
                                    child: Text('${a.name} (${a.type})'),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => selectedAccountId = v!),
                          decoration: const InputDecoration(
                            labelText: 'Account',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),

                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Category: $category',
                          style: const TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: quickCategories.map((c) {
                          final selected = c == category;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(c),
                              selected: selected,
                              onSelected: (_) => setState(() => category = c),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: merchantController,
                      decoration: const InputDecoration(
                        labelText: 'Merchant (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteController,
                      decoration: const InputDecoration(
                        labelText: 'Note (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            _Keypad(onKeyTap: _keyTap),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: canSave
                      ? () {
                          final item = TransactionItem(
                            amountCents: _amountAsCents(),
                            type: type,
                            category: category,
                            date: selectedDate,
                            accountId: selectedAccountId,
                            merchant: merchantController.text.trim().isEmpty
                                ? null
                                : merchantController.text.trim(),
                            note: noteController.text.trim().isEmpty
                                ? null
                                : noteController.text.trim(),
                          );
                          Navigator.pop(context, item);
                        }
                      : null,
                  child: Text(canSave ? 'Save' : 'Enter an amount'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/* ---------------- KEYPAD ---------------- */

class _Keypad extends StatelessWidget {
  final void Function(String key) onKeyTap;
  const _Keypad({required this.onKeyTap});

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['1', '2', '3', 'DEL'],
      ['4', '5', '6', 'CLR'],
      ['7', '8', '9', ''],
      ['.', '0', '', ''],
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: keys.map((row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: row.map((k) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: k.isEmpty
                        ? const SizedBox(height: 52)
                        : SizedBox(
                            height: 52,
                            child: OutlinedButton(
                              onPressed: () => onKeyTap(k),
                              child: Text(
                                k,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}
