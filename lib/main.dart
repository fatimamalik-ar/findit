import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const FindItApp());
}

// ---------- Colors ----------
const kBrand = Color(0xFF0F766E); // teal
const kLost = Color(0xFFE5533D); // coral
const kFound = Color(0xFF2F9E6B); // green

Color surfaceOf(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? const Color(0xFF1B2220) : Colors.white;

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: kBrand, brightness: b),
    scaffoldBackgroundColor: dark ? const Color(0xFF101514) : const Color(0xFFFAF6F0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1B2220) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    ),
  );
}

class FindItApp extends StatelessWidget {
  const FindItApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FindIt',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const AuthGate(),
    );
  }
}

// One lost or found item
class Item {
  final String title;
  final String place;
  final String when;
  final bool isLost;
  final IconData icon;
  final String id; // the document id in Firestore
  final String ownerId; // who posted it (login user id)
  final String ownerEmail; // how to contact the poster
  const Item(this.title, this.place, this.when, this.isLost, this.icon,
      {this.id = '', this.ownerId = '', this.ownerEmail = ''});
}

// Icons we can save and load. Firestore stores the icon as a number.
const iconChoices = [
  Icons.account_balance_wallet,
  Icons.vpn_key,
  Icons.smartphone,
  Icons.backpack,
  Icons.badge,
  Icons.inventory_2,
  Icons.local_drink,
  Icons.headphones,
];

IconData iconFromCode(int code) =>
    iconChoices.firstWhere((i) => i.codePoint == code, orElse: () => Icons.inventory_2);

// Turns a Firestore timestamp into text like "Today" or "2 days ago"
String timeAgo(Timestamp? ts) {
  if (ts == null) return 'Just now';
  final diff = DateTime.now().difference(ts.toDate());
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inHours < 1) return '${diff.inMinutes} min ago';
  if (diff.inDays < 1) return 'Today';
  if (diff.inDays == 1) return 'Yesterday';
  return '${diff.inDays} days ago';
}

// Small colored label used on cards and in the details sheet
class StatusPill extends StatelessWidget {
  final bool isLost;
  const StatusPill({super.key, required this.isLost});

  @override
  Widget build(BuildContext context) {
    final color = isLost ? kLost : kFound;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isLost ? 'Lost' : 'Found',
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12),
      ),
    );
  }
}

// ---------- Home screen ----------
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String filter = 'All';
  String query = '';
  List<Item> items = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;

  // Runs once when the screen opens: start listening to the database
  @override
  void initState() {
    super.initState();
    sub = FirebaseFirestore.instance
        .collection('items')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snap) {
      setState(() {
        items = snap.docs.map((d) {
          final data = d.data();
          return Item(
            data['title'] ?? '',
            data['place'] ?? '',
            timeAgo(data['createdAt'] as Timestamp?),
            data['isLost'] ?? true,
            iconFromCode(data['icon'] ?? 0),
            id: d.id,
            ownerId: data['ownerId'] ?? '',
            ownerEmail: data['ownerEmail'] ?? '',
          );
        }).toList();
      });
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  Widget pill(String label) {
    final selected = filter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => filter = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? kBrand : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: selected ? kBrand : Theme.of(context).dividerColor),
          ),
          child: Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w600, color: selected ? Colors.white : null),
          ),
        ),
      ),
    );
  }

  Widget statTile(String number, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Text(number, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }

  void openDetails(Item item) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusPill(isLost: item.isLost),
            const SizedBox(height: 12),
            Text(item.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Row(children: [Icon(Icons.place_outlined, size: 20, color: muted), const SizedBox(width: 8), Text(item.place)]),
            const SizedBox(height: 8),
            Row(children: [Icon(Icons.schedule, size: 20, color: muted), const SizedBox(width: 8), Text(item.when)]),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      showDialog(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Contact the poster'),
                          content: SelectableText(
                            item.ownerEmail.isEmpty
                                ? 'No contact info for this item.'
                                : item.ownerEmail,
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Contact'),
                    style: FilledButton.styleFrom(
                      backgroundColor: kBrand,
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    // Only the person who posted it can mark it as returned
                    onPressed: item.ownerId != FirebaseAuth.instance.currentUser?.uid
                        ? null
                        : () async {
                            Navigator.pop(sheetContext);
                            // Delete it from the database. The listener updates the screen.
                            await FirebaseFirestore.instance.collection('items').doc(item.id).delete();
                          },
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Returned'),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(16)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    // Keep only the items that match the filter and the search text
    final shown = items.where((item) {
      final matchesFilter = filter == 'All' ||
          (filter == 'Lost' && item.isLost) ||
          (filter == 'Found' && !item.isLost);
      final text = query.toLowerCase();
      final matchesSearch = item.title.toLowerCase().contains(text) ||
          item.place.toLowerCase().contains(text);
      return matchesFilter && matchesSearch;
    }).toList();

    final lostCount = items.where((i) => i.isLost).length;
    final foundCount = items.length - lostCount;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(12)),
                              child: const Icon(Icons.travel_explore, color: Colors.white),
                            ),
                            const SizedBox(width: 12),
                            const Text('FindIt', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                            const Spacer(),
                            IconButton(onPressed: () => FirebaseAuth.instance.signOut(), icon: const Icon(Icons.logout), tooltip: 'Log out'),
                          ],
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Reunite lost things\nwith their owners.',
                          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -0.5),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            statTile('$lostCount', 'lost', kLost),
                            const SizedBox(width: 12),
                            statTile('$foundCount', 'found', kFound),
                          ],
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          onChanged: (value) => setState(() => query = value),
                          decoration: InputDecoration(
                            hintText: 'Search items or places',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(children: ['All', 'Lost', 'Found'].map(pill).toList()),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
                if (shown.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 56, color: muted),
                        const SizedBox(height: 12),
                        const Text('Nothing here yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('Try another search, or post an item.', style: TextStyle(color: muted)),
                      ],
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                    sliver: SliverList.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final item = shown[i];
                        // Each card fades and slides in, one after another
                        return TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(milliseconds: 300 + i.clamp(0, 6) * 70),
                          builder: (context, v, child) => Opacity(
                            opacity: v,
                            child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
                          ),
                          child: ItemCard(item: item, onTap: () => openDetails(item)),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final newItem = await Navigator.push<Item>(
            context,
            MaterialPageRoute(builder: (_) => const PostScreen()),
          );
          if (newItem != null) {
            // Save to the database. The listener shows it on screen.
            await FirebaseFirestore.instance.collection('items').add({
              'title': newItem.title,
              'place': newItem.place,
              'isLost': newItem.isLost,
              'icon': newItem.icon.codePoint,
              'createdAt': FieldValue.serverTimestamp(),
              'ownerId': FirebaseAuth.instance.currentUser!.uid,
              'ownerEmail': FirebaseAuth.instance.currentUser!.email ?? '',
            });
          }
        },
        backgroundColor: kBrand,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Post item', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

// One card in the list
class ItemCard extends StatelessWidget {
  final Item item;
  final VoidCallback onTap;
  const ItemCard({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = item.isLost ? kLost : kFound;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: surfaceOf(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(item.icon, color: color, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 5),
                      Row(children: [
                        Icon(Icons.place_outlined, size: 15, color: muted),
                        const SizedBox(width: 4),
                        Flexible(child: Text(item.place, style: TextStyle(color: muted, fontSize: 13))),
                      ]),
                      const SizedBox(height: 3),
                      Row(children: [
                        Icon(Icons.schedule, size: 15, color: muted),
                        const SizedBox(width: 4),
                        Text(item.when, style: TextStyle(color: muted, fontSize: 13)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(isLost: item.isLost),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Post item screen ----------
class PostScreen extends StatefulWidget {
  const PostScreen({super.key});

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final formKey = GlobalKey<FormState>();
  final titleCtrl = TextEditingController();
  final placeCtrl = TextEditingController();
  bool isLost = true;
  String category = 'Other';

  static const categories = {
    'Wallet': Icons.account_balance_wallet,
    'Keys': Icons.vpn_key,
    'Phone': Icons.smartphone,
    'Bag': Icons.backpack,
    'ID card': Icons.badge,
    'Other': Icons.inventory_2,
  };

  @override
  void dispose() {
    titleCtrl.dispose();
    placeCtrl.dispose();
    super.dispose();
  }

  void submit() {
    if (!formKey.currentState!.validate()) return; // stop if a field is empty
    Navigator.pop(
      context,
      Item(titleCtrl.text.trim(), placeCtrl.text.trim(), 'Just now', isLost, categories[category]!),
    );
  }

  // The two big choice cards at the top
  Widget typeCard(bool lost, String label, IconData icon) {
    final color = lost ? kLost : kFound;
    final selected = isLost == lost;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => isLost = lost),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.14) : surfaceOf(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? color : Theme.of(context).dividerColor, width: 2),
          ),
          child: Column(
            children: [
              Icon(icon, size: 30, color: selected ? color : null),
              const SizedBox(height: 8),
              Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? color : null)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = isLost ? kLost : kFound;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Post an item', style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: Colors.transparent,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Row(
                  children: [
                    typeCard(true, 'I lost something', Icons.search),
                    const SizedBox(width: 12),
                    typeCard(false, 'I found something', Icons.front_hand_outlined),
                  ],
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'What is it?'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a name' : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: placeCtrl,
                  decoration: InputDecoration(
                    labelText: isLost ? 'Where did you lose it?' : 'Where did you find it?',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a place' : null,
                ),
                const SizedBox(height: 22),
                const Text('Type', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: categories.entries.map((e) {
                    return ChoiceChip(
                      avatar: Icon(e.value, size: 18),
                      label: Text(e.key),
                      selected: category == e.key,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => category = e.key),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 30),
                FilledButton(
                  onPressed: submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    padding: const EdgeInsets.all(18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    isLost ? 'Post lost item' : 'Post found item',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Login ----------
// Decides which screen to show: login if signed out, home if signed in
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasData) return const HomeScreen();
        return const LoginScreen();
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool isSignup = false;
  bool loading = false;
  String? error;

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (isSignup) {
        await auth.createUserWithEmailAndPassword(
            email: emailCtrl.text.trim(), password: passCtrl.text);
      } else {
        await auth.signInWithEmailAndPassword(
            email: emailCtrl.text.trim(), password: passCtrl.text);
      }
    } on FirebaseAuthException catch (e) {
      error = e.message;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.travel_explore, color: Colors.white, size: 30),
                ),
                const SizedBox(height: 20),
                Text(
                  isSignup ? 'Create your account' : 'Welcome back',
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (6+ characters)'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: const TextStyle(color: kLost)),
                ],
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: loading ? null : submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: kBrand,
                    padding: const EdgeInsets.all(18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    loading ? 'Please wait...' : (isSignup ? 'Sign up' : 'Log in'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {
                    isSignup = !isSignup;
                    error = null;
                  }),
                  child: Text(isSignup ? 'I already have an account' : 'New here? Create an account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}