import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const CashApp());
}

String money(double value) {
  final parts = value.toStringAsFixed(2).split('.');
  final digits = parts[0];
  final buffer = StringBuffer();

  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }

  return '${buffer.toString()},${parts[1]} ₺';
}

double parseMoney(String value) {
  String v = value.trim().replaceAll('₺', '').replaceAll(' ', '');
  if (v.contains(',')) {
    v = v.replaceAll('.', '').replaceAll(',', '.');
  }
  return double.tryParse(v) ?? 0;
}

class CreditCardData {
  String bank;
  double limit;
  double used;
  int dueDay;

  CreditCardData({
    required this.bank,
    required this.limit,
    required this.used,
    required this.dueDay,
  });

  double get remaining => limit - used;

  DateTime get nextDue {
    final now = DateTime.now();
    int month = now.month;
    int year = now.year;

    int day = dueDay.clamp(1, DateTime(year, month + 1, 0).day);
    DateTime date = DateTime(year, month, day);

    if (!date.isAfter(now)) {
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
      day = dueDay.clamp(1, DateTime(year, month + 1, 0).day);
      date = DateTime(year, month, day);
    }

    return date;
  }
}

class CashTransaction {
  String title;
  String type;
  String source;
  double amount;
  DateTime date;

  CashTransaction({
    required this.title,
    required this.type,
    required this.source,
    required this.amount,
    required this.date,
  });
}

class Subscription {
  String name;
  double amount;
  int day;

  Subscription({
    required this.name,
    required this.amount,
    required this.day,
  });
}

class CashApp extends StatelessWidget {
  const CashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CASH',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF10152F),
        primaryColor: const Color(0xFF20D99B),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF20D99B),
          secondary: Color(0xFF1685FF),
          surface: Color(0xFF202A55),
        ),
        useMaterial3: true,
      ),
      home: const CashHome(),
    );
  }
}

class CashHome extends StatefulWidget {
  const CashHome({super.key});

  @override
  State<CashHome> createState() => _CashHomeState();
}

class _CashHomeState extends State<CashHome> {
  int selectedTab = 0;

  double cashBalance = 0;
  double totalIncome = 0;
  double totalExpense = 0;

  final List<CreditCardData> cards = [];
  final List<CashTransaction> transactions = [];
  final List<Subscription> subscriptions = [];

  final List<String> banks = [
    'Ziraat Bankası',
    'İş Bankası',
    'Garanti BBVA',
    'Akbank',
    'Yapı Kredi',
    'VakıfBank',
    'Halkbank',
    'QNB',
    'DenizBank',
    'TEB',
    'ING',
    'Enpara',
    'Kuveyt Türk',
    'Türkiye Finans',
    'Albaraka Türk',
    'Diğer',
  ];

  final Color green = const Color(0xFF20D99B);
  final Color blue = const Color(0xFF1677FF);
  final Color orange = const Color(0xFFFFA21A);
  final Color panel = const Color(0xFF202A55);

  bool _dataReady = false;
  bool _saving = false;
  bool _saveAgain = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (_dataReady) _saveData();
  }

  Future<void> _loadData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('cash_app_data_v1');

      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;

        setState(() {
          cashBalance = (data['cashBalance'] as num?)?.toDouble() ?? 0;
          totalIncome = (data['totalIncome'] as num?)?.toDouble() ?? 0;
          totalExpense = (data['totalExpense'] as num?)?.toDouble() ?? 0;

          cards
            ..clear()
            ..addAll(((data['cards'] as List?) ?? []).map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return CreditCardData(
                bank: m['bank'] as String? ?? 'Diğer',
                limit: (m['limit'] as num?)?.toDouble() ?? 0,
                used: (m['used'] as num?)?.toDouble() ?? 0,
                dueDay: (m['dueDay'] as num?)?.toInt() ?? 19,
              );
            }));

          transactions
            ..clear()
            ..addAll(((data['transactions'] as List?) ?? []).map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return CashTransaction(
                title: m['title'] as String? ?? '',
                type: m['type'] as String? ?? 'Gider',
                source: m['source'] as String? ?? 'Nakit',
                amount: (m['amount'] as num?)?.toDouble() ?? 0,
                date: DateTime.tryParse(m['date'] as String? ?? '') ??
                    DateTime.now(),
              );
            }));

          subscriptions
            ..clear()
            ..addAll(((data['subscriptions'] as List?) ?? []).map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return Subscription(
                name: m['name'] as String? ?? '',
                amount: (m['amount'] as num?)?.toDouble() ?? 0,
                day: (m['day'] as num?)?.toInt() ?? 1,
              );
            }));
        });
      }
    } catch (e) {
      debugPrint('CASH kayıtları okunamadı: $e');
    } finally {
      _dataReady = true;
      if (mounted) setState(() {});
    }
  }

  Future<void> _saveData() async {
    if (!_dataReady) return;

    if (_saving) {
      _saveAgain = true;
      return;
    }

    _saving = true;

    do {
      _saveAgain = false;

      try {
        final prefs = await SharedPreferences.getInstance();

        final data = <String, dynamic>{
          'cashBalance': cashBalance,
          'totalIncome': totalIncome,
          'totalExpense': totalExpense,
          'cards': cards
              .map((c) => {
                    'bank': c.bank,
                    'limit': c.limit,
                    'used': c.used,
                    'dueDay': c.dueDay,
                  })
              .toList(),
          'transactions': transactions
              .map((t) => {
                    'title': t.title,
                    'type': t.type,
                    'source': t.source,
                    'amount': t.amount,
                    'date': t.date.toIso8601String(),
                  })
              .toList(),
          'subscriptions': subscriptions
              .map((s) => {
                    'name': s.name,
                    'amount': s.amount,
                    'day': s.day,
                  })
              .toList(),
        };

        await prefs.setString('cash_app_data_v1', jsonEncode(data));
      } catch (e) {
        debugPrint('CASH kayıtları yazılamadı: $e');
      }
    } while (_saveAgain);

    _saving = false;
  }

  Widget panelBox({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: child,
    );
  }

  Widget sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 20),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget actionButton(
    String text,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(text),
      ),
    );
  }

  void addIncome() {
    final titleController = TextEditingController();
    final amountController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Gelir Ekle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Gelir açıklaması',
              ),
            ),
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Tutar (TL)',
                hintText: 'Örn. 35.000',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              final amount = parseMoney(amountController.text);

              if (amount <= 0 || titleController.text.trim().isEmpty) {
                return;
              }

              setState(() {
                cashBalance += amount;
                totalIncome += amount;

                transactions.insert(
                  0,
                  CashTransaction(
                    title: titleController.text.trim(),
                    type: 'Gelir',
                    source: 'Nakit',
                    amount: amount,
                    date: DateTime.now(),
                  ),
                );
              });

              Navigator.pop(dialogContext);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  void addExpense() {
    final titleController = TextEditingController();
    final amountController = TextEditingController();

    String source = 'Nakit';
    int? selectedCard;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Gider Ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Harcama açıklaması',
                    hintText: 'Örn. Kahve, market, kira',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Tutar (TL)',
                    hintText: 'Örn. 100',
                  ),
                ),
                const SizedBox(height: 18),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ödeme yöntemi',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: source,
                  dropdownColor: panel,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'Nakit',
                      child: Text('Nakit'),
                    ),
                    const DropdownMenuItem(
                      value: 'Kredi Kartı',
                      child: Text('Kredi Kartı'),
                    ),
                  ],
                  onChanged: (value) {
                    update(() {
                      source = value!;
                      selectedCard = null;
                    });
                  },
                ),
                if (source == 'Kredi Kartı') ...[
                  const SizedBox(height: 14),
                  if (cards.isEmpty)
                    const Text('Önce kredi kartı eklemelisin.')
                  else
                    DropdownButtonFormField<int>(
                      value: selectedCard,
                      isExpanded: true,
                      dropdownColor: panel,
                      decoration: const InputDecoration(
                        labelText: 'Hangi kart?',
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(cards.length, (i) {
                        return DropdownMenuItem(
                          value: i,
                          child: Text(cards[i].bank),
                        );
                      }),
                      onChanged: (value) {
                        update(() => selectedCard = value);
                      },
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () {
                final amount = parseMoney(amountController.text);

                if (amount <= 0 ||
                    titleController.text.trim().isEmpty) {
                  return;
                }

                if (source == 'Kredi Kartı') {
                  if (selectedCard == null) return;

                  if (cards[selectedCard!].remaining < amount) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text('Kartın kullanılabilir limiti yetersiz.'),
                      ),
                    );
                    return;
                  }
                } else if (cashBalance < amount) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(
                      content: Text('Nakit bakiyen yetersiz.'),
                    ),
                  );
                  return;
                }

                setState(() {
                  totalExpense += amount;

                  if (source == 'Nakit') {
                    cashBalance -= amount;
                  } else {
                    cards[selectedCard!].used += amount;
                  }

                  transactions.insert(
                    0,
                    CashTransaction(
                      title: titleController.text.trim(),
                      type: 'Gider',
                      source: source == 'Nakit'
                          ? 'Nakit'
                          : cards[selectedCard!].bank,
                      amount: amount,
                      date: DateTime.now(),
                    ),
                  );
                });

                Navigator.pop(dialogContext);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  void addCard() {
    String? selectedBank;
    int dueDay = 19;

    final limitController = TextEditingController();
    final remainingController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Yeni Kredi Kartı'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedBank,
                  isExpanded: true,
                  dropdownColor: panel,
                  decoration: const InputDecoration(
                    labelText: 'Banka seç',
                    prefixIcon: Icon(Icons.account_balance),
                  ),
                  items: banks.map((bank) {
                    return DropdownMenuItem(
                      value: bank,
                      child: Text(bank),
                    );
                  }).toList(),
                  onChanged: (value) {
                    update(() => selectedBank = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: limitController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Toplam kart limiti (TL)',
                    hintText: '15.000',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: remainingController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Kalan limit (TL)',
                    hintText: '14.000',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: dueDay,
                  dropdownColor: panel,
                  decoration: const InputDecoration(
                    labelText: 'Her ay son ödeme günü',
                  ),
                  items: List.generate(31, (i) => i + 1)
                      .map(
                        (day) => DropdownMenuItem(
                          value: day,
                          child: Text('Ayın $day. günü'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) update(() => dueDay = value);
                  },
                ),
                const SizedBox(height: 8),
                const Text(
                  'Kullanılan limit otomatik hesaplanır.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () {
                final limit = parseMoney(limitController.text);
                final remaining = parseMoney(remainingController.text);

                if (selectedBank == null ||
                    limit <= 0 ||
                    remaining < 0 ||
                    remaining > limit) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(
                      content: Text('Kart bilgilerini kontrol et.'),
                    ),
                  );
                  return;
                }

                setState(() {
                  cards.add(
                    CreditCardData(
                      bank: selectedBank!,
                      limit: limit,
                      used: limit - remaining,
                      dueDay: dueDay,
                    ),
                  );
                });

                Navigator.pop(dialogContext);
              },
              child: const Text('Kartı Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  void deleteCard(int index) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Kartı sil'),
        content: const Text('Bu kredi kartını silmek istiyor musun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () {
              setState(() => cards.removeAt(index));
              Navigator.pop(dialogContext);
            },
            child: const Text('Sil', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void addSubscription() {
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    int day = 1;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Yeni Üyelik Ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Üyelik adı',
                  hintText: 'Netflix, Spotify, YouTube...',
                ),
              ),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Aylık ücret (TL)',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: day,
                dropdownColor: panel,
                decoration: const InputDecoration(
                  labelText: 'Her ay ödeme günü',
                ),
                items: List.generate(31, (i) => i + 1)
                    .map(
                      (d) => DropdownMenuItem(
                        value: d,
                        child: Text('Ayın $d. günü'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) update(() => day = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () {
                final amount = parseMoney(amountController.text);

                if (nameController.text.trim().isEmpty || amount <= 0) {
                  return;
                }

                setState(() {
                  subscriptions.add(
                    Subscription(
                      name: nameController.text.trim(),
                      amount: amount,
                      day: day,
                    ),
                  );
                });

                Navigator.pop(dialogContext);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  DateTime nextPayment(int day) {
    final now = DateTime.now();
    int month = now.month;
    int year = now.year;

    int safeDay = day.clamp(1, DateTime(year, month + 1, 0).day);
    DateTime result = DateTime(year, month, safeDay);

    if (!result.isAfter(now)) {
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
      safeDay = day.clamp(1, DateTime(year, month + 1, 0).day);
      result = DateTime(year, month, safeDay);
    }

    return result;
  }

  Widget balanceCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [green, blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'KULLANILABİLİR NAKİT BAKİYE',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            money(cashBalance),
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Toplam Gelir'),
                  Text(
                    money(totalIncome),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Toplam Gider'),
                  Text(
                    money(totalExpense),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget transactionTile(CashTransaction item) {
    final isIncome = item.type == 'Gelir';

    return panelBox(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: isIncome
                ? green.withOpacity(0.15)
                : orange.withOpacity(0.15),
            child: Icon(
              isIncome ? Icons.arrow_downward : Icons.arrow_upward,
              color: isIncome ? green : orange,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${item.source} • ${item.date.day}.${item.date.month}.${item.date.year}',
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${isIncome ? '+' : '-'}${money(item.amount)}',
            style: TextStyle(
              color: isIncome ? green : orange,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget cardTile(int index) {
    final card = cards[index];
    final percent = card.limit <= 0
        ? 0.0
        : (card.used / card.limit).clamp(0.0, 1.0);

    return panelBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.credit_card, color: green, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  card.bank,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => deleteCard(index),
                icon: Icon(Icons.delete_outline, color: orange),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _cardLine('Toplam Limit', card.limit),
          _cardLine('Kullanılan Limit', card.used),
          _cardLine('Kalan Limit', card.remaining),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 9,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation(orange),
            ),
          ),
          const SizedBox(height: 8),
          Text('Limit kullanımı: ${(percent * 100).toStringAsFixed(1)}%'),
          const Divider(height: 24, color: Colors.white24),
          Row(
            children: [
              Icon(Icons.calendar_month, color: green, size: 18),
              const SizedBox(width: 8),
              Text('Her ayın ${card.dueDay}. günü son ödeme'),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Yaklaşan tarih: ${card.nextDue.day}.${card.nextDue.month}.${card.nextDue.year}',
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _cardLine(String title, double amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title),
          Text(
            money(amount),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget dashboard() {
    final upcomingCards = cards.toList()
      ..sort((a, b) => a.nextDue.compareTo(b.nextDue));

    final upcomingSubscriptions = subscriptions.toList()
      ..sort(
        (a, b) => nextPayment(a.day).compareTo(nextPayment(b.day)),
      );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Genel Bakış',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        balanceCard(),
        const SizedBox(height: 16),
        Row(
          children: [
            actionButton('Gelir Ekle', Icons.add_circle, green, addIncome),
            const SizedBox(width: 10),
            actionButton('Gider Ekle', Icons.remove_circle, orange, addExpense),
          ],
        ),
        sectionTitle('Finansal Durum'),
        panelBox(
          child: Column(
            children: [
              _summaryRow('Kredi Kartlarım', '${cards.length} kart'),
              const Divider(color: Colors.white12),
              _summaryRow(
                'Toplam Kart Borcu',
                money(cards.fold<double>(0, (sum, c) => sum + c.used)),
              ),
              const Divider(color: Colors.white12),
              _summaryRow(
                'Toplam Kalan Kart Limiti',
                money(cards.fold<double>(0, (sum, c) => sum + c.remaining)),
              ),
              const Divider(color: Colors.white12),
              _summaryRow('Aktif Üyelikler', '${subscriptions.length} üyelik'),
            ],
          ),
        ),
        sectionTitle('Yaklaşan Ödemeler'),
        if (upcomingCards.isEmpty && upcomingSubscriptions.isEmpty)
          panelBox(
            child: const Text('Henüz yaklaşan ödeme bulunmuyor.'),
          ),
        ...upcomingCards.map(
          (card) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: panelBox(
              child: Row(
                children: [
                  Icon(Icons.credit_card, color: green),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.bank,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Son ödeme: ${card.nextDue.day}.${card.nextDue.month}.${card.nextDue.year}',
                          style: const TextStyle(color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    money(card.used),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ),
        ...upcomingSubscriptions.map(
          (sub) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: panelBox(
              child: Row(
                children: [
                  Icon(Icons.autorenew, color: orange),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sub.name),
                        Text(
                          'Ödeme: ${nextPayment(sub.day).day}.${nextPayment(sub.day).month}.${nextPayment(sub.day).year}',
                          style: const TextStyle(color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  Text(money(sub.amount)),
                ],
              ),
            ),
          ),
        ),
        sectionTitle('Son Hareketler'),
        if (transactions.isEmpty)
          panelBox(
            child: const Center(
              child: Text('Henüz işlem yok. İlk gelir veya giderini ekle.'),
            ),
          ),
        ...transactions.take(5).map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: transactionTile(item),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _summaryRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget cardsPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Kredi Kartlarım',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(15),
            ),
            onPressed: addCard,
            icon: const Icon(Icons.add),
            label: const Text('Yeni Kart Ekle'),
          ),
        ),
        const SizedBox(height: 16),
        if (cards.isEmpty)
          panelBox(
            child: const Center(
              child: Text('Henüz kredi kartı eklemedin.'),
            ),
          ),
        ...List.generate(
          cards.length,
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: cardTile(i),
          ),
        ),
      ],
    );
  }

  Widget subscriptionsPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Üyeliklerim',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(15),
            ),
            onPressed: addSubscription,
            icon: const Icon(Icons.add),
            label: const Text('Yeni Üyelik Ekle'),
          ),
        ),
        const SizedBox(height: 16),
        panelBox(
          child: _summaryRow(
            'Aylık toplam üyelik gideri',
            money(
              subscriptions.fold<double>(
                0,
                (sum, item) => sum + item.amount,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (subscriptions.isEmpty)
          panelBox(
            child: const Text('Henüz üyelik eklemedin.'),
          ),
        ...List.generate(subscriptions.length, (i) {
          final sub = subscriptions[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: panelBox(
              child: Row(
                children: [
                  Icon(Icons.subscriptions, color: green),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sub.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text('Her ayın ${sub.day}. günü'),
                      ],
                    ),
                  ),
                  Text(
                    money(sub.amount),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() => subscriptions.removeAt(i));
                    },
                    icon: Icon(Icons.delete_outline, color: orange),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget historyPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'İşlem Geçmişi',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        if (transactions.isEmpty)
          panelBox(
            child: const Text('Henüz işlem geçmişin bulunmuyor.'),
          ),
        ...transactions.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: transactionTile(item),
          ),
        ),
      ],
    );
  }

  Widget debtsPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Borçlarım ve Ödemelerim',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        panelBox(
          child: Column(
            children: [
              _summaryRow(
                'Toplam Kredi Kartı Borcu',
                money(cards.fold<double>(0, (sum, c) => sum + c.used)),
              ),
              const Divider(color: Colors.white12),
              _summaryRow(
                'Toplam Kalan Limit',
                money(cards.fold<double>(0, (sum, c) => sum + c.remaining)),
              ),
            ],
          ),
        ),
        sectionTitle('Kart Ödeme Tarihleri'),
        if (cards.isEmpty)
          panelBox(child: const Text('Henüz kart eklenmedi.')),
        ...cards.map(
          (card) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: panelBox(
              child: Row(
                children: [
                  Icon(Icons.calendar_month, color: green),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.bank,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Her ayın ${card.dueDay}. günü',
                          style: const TextStyle(color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    money(card.used),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      dashboard(),
      cardsPage(),
      debtsPage(),
      historyPage(),
      subscriptionsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF10152F),
        title: const Text(
          'CASH',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2),
        ),
        actions: [
          IconButton(
            onPressed: () {
              setState(() => selectedTab = 4);
            },
            icon: Icon(Icons.subscriptions_outlined, color: green),
            tooltip: 'Üyeliklerim',
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: selectedTab,
          children: pages,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF17234D),
        indicatorColor: green.withOpacity(0.25),
        selectedIndex: selectedTab,
        onDestinationSelected: (index) {
          setState(() => selectedTab = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.credit_card),
            label: 'Kartlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance),
            label: 'Borçlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            label: 'Geçmiş',
          ),
          NavigationDestination(
            icon: Icon(Icons.autorenew),
            label: 'Üyelikler',
          ),
        ],
      ),
    );
  }
}