
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

void main() => runApp(const BeautyApp());

class BeautyApp extends StatelessWidget {
  const BeautyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Meow Beauty',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF28A745)), // green confirm like sample
      ),
      home: const AttractScreen(),
    );
  }
}

// ============= Models/Loaders =============
class Item {
  final String id, name, category, imageAsset;
  final int price; int stock; final bool hit;
  final Map<String, List<String>> options;
  Item({
    required this.id, required this.name, required this.category,
    required this.price, required this.stock, required this.imageAsset,
    required this.hit, required this.options,
  });
  factory Item.fromMap(Map<String, dynamic> m) {
    final raw = m['options'] as Map<String, dynamic>?;
    final opts = <String, List<String>>{};
    if (raw != null) {
      for (final e in raw.entries) {
        final v = e.value;
        if (v is List) {
          opts[e.key] = v.map((x) => '$x').toList();
        }
      }
    }
    return Item(
      id: m['id'], name: m['name'], category: m['category'],
      price: m['price'], stock: m['stock'], imageAsset: m['imageAsset'],
      hit: m['hit'] == true, options: opts,
    );
  }
}

class Catalog {
  final List<String> cats;
  final List<Item> items;
  Catalog(this.cats, this.items);
  static Future<Catalog> load() async {
    final raw = await rootBundle.loadString('assets/products.json');
    final map = json.decode(raw) as Map<String, dynamic>;
    final cats = (map['categories'] as List).map((e) => e.toString()).toList();
    final items = (map['products'] as List).map((e) => Item.fromMap(Map<String, dynamic>.from(e))).toList();
    return Catalog(cats, items);
  }
}

// ============= (NEW) Member / Points Store =============
class MemberStore {
  MemberStore._();
  static final i = MemberStore._();

  String? currentId;                         // เบอร์โทรที่ล็อกอิน
  final Map<String, int> _points = {};       // ฐานแต้มจำลองในหน่วยความจำ

  int balanceOf(String id) => _points[id] ?? 0;
  int get currentBalance => currentId == null ? 0 : balanceOf(currentId!);

  void signIn(String id) {
    currentId = id.trim();
    _points.putIfAbsent(currentId!, () => 0);
  }

  void signOut() {
    currentId = null;
  }

  /// ใช้แต้ม (หักจากสมาชิกที่ล็อกอิน) คืนค่าจำนวนแต้มที่ใช้จริง
  int redeem(int want) {
    final id = currentId;
    if (id == null) return 0;
    final have = balanceOf(id);
    final used = want.clamp(0, have);
    _points[id] = have - used;
    return used;
  }

  /// บวกแต้มให้สมาชิกที่ล็อกอิน (เช่น แต้มที่ได้จากการซื้อ)
  void earn(int earned) {
    final id = currentId;
    if (id == null || earned <= 0) return;
    _points[id] = balanceOf(id) + earned;
  }
}

// ============= Attract =============
class AttractScreen extends StatelessWidget {
  const AttractScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KioskShell())),
      child: Scaffold(
        body: Container(
          color: const Color(0xFFFFF6FA),
          child: const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('MEOW BEAUTY', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900)),
              SizedBox(height: 8),
              Text('แตะหน้าจอเพื่อเริ่ม', style: TextStyle(color: Colors.grey)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ============= Shell (No Cart) =============
class KioskShell extends StatefulWidget { const KioskShell({super.key}); @override State<KioskShell> createState() => _KioskShellState(); }
class _KioskShellState extends State<KioskShell> {
  late Future<Catalog> future; String? cat; Timer? _idle;
  @override void initState(){ super.initState(); future = Catalog.load(); _armIdle(); }
  void _armIdle(){ _idle?.cancel(); _idle = Timer(const Duration(minutes: 2), () { if (mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_)=> const AttractScreen()), (r)=> false); }); }
  void _touch(){ _armIdle(); }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _touch,
      child: FutureBuilder<Catalog>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError || snap.data == null) {
            return Scaffold(body: Center(child: Text('โหลดข้อมูลไม่สำเร็จ: ${snap.error}')));
          }
          final cats = snap.data!.cats; cat ??= cats.first;
          final list = snap.data!.items.where((e) => e.category == cat).toList();
          final isWide = MediaQuery.of(context).size.width > 900;
          return Scaffold(
            backgroundColor: const Color(0xFFFFF6FA),
            appBar: AppBar(
              backgroundColor: Colors.white,
              titleSpacing: 0,
              title: Row(children: const [
                SizedBox(width: 8),
                Icon(Icons.favorite, color: Colors.pink, size: 28),
                SizedBox(width: 8),
                Text('Meow Beauty', style: TextStyle(fontWeight: FontWeight.w900)),
              ]),
              actions: [
                // ===== NEW: Member/Points quick chip =====
                const _MemberChip(),
                IconButton(
                  icon: const Icon(Icons.help_outline, color: Colors.grey),
                  tooltip: 'ช่วยเหลือ',
                  onPressed: () => showHelpDialog(context),
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: Row(children: [
              SizedBox(
                width: isWide ? 180 : 120,
                child: ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
                  for (final c in cats)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: ChoiceChip(
                        label: Text(c), selected: cat == c, showCheckmark: false,
                        selectedColor: Colors.pink.shade100, onSelected: (_)=> setState(()=> cat = c),
                      ),
                    )
                ]),
              ),
              Expanded(child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: isWide ? 3 : 2, crossAxisSpacing: 14, mainAxisSpacing: 14, childAspectRatio: 3/4,
                ),
                itemCount: list.length,
                itemBuilder: (_, i) => _ItemCard(item: list[i], onTap: () => _showConfirmDialog(context, list[i])),
              )),
            ]),
          );
        },
      ),
    );
  }

  Future<void> _showConfirmDialog(BuildContext context, Item item) async {
    int qty = 1;
    final selections = <String, String>{};
    item.options.forEach((k, v) { if (v.isNotEmpty) selections[k] = v.first; });
    int getTotal() => item.price * qty;

    final result = await showDialog<_ConfirmResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final out = item.stock <= 0;
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Left: image
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(item.imageAsset, width: 180, height: 180, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 16),
                  // Right: details
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(item.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
                        IconButton(onPressed: ()=> Navigator.pop(context, _ConfirmResult(cancelled: true)), icon: const Icon(Icons.close)),
                      ]),
                      const SizedBox(height: 8),
                      Text('ราคา ฿${item.price}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.pink)),
                      const SizedBox(height: 8),
                      // Options (dropdowns)
                      for (final e in item.options.entries) Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(children: [
                          SizedBox(width: 110, child: Text(e.key)),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: selections[e.key],
                            items: e.value.map((v)=> DropdownMenuItem(value: v, child: Text(v))).toList(),
                            onChanged: (v)=> setStateDialog(()=> selections[e.key] = v ?? e.value.first),
                          )
                        ]),
                      ),
                      Row(children: [
                        const Text('จำนวน'),
                        const SizedBox(width: 12),
                        IconButton(onPressed: out || qty <= 1 ? null : () => setStateDialog(() => qty--), icon: const Icon(Icons.remove_circle_outline)),
                        Text('$qty', style: const TextStyle(fontWeight: FontWeight.w900)),
                        IconButton(onPressed: out || qty >= item.stock ? null : () => setStateDialog(() => qty++), icon: const Icon(Icons.add_circle_outline)),
                      ]),
                      const SizedBox(height: 8),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        const Text('รวมทั้งสิ้น', style: TextStyle(color: Colors.grey)),
                        Text('฿${getTotal()}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                      ]),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF28A745)),
                          onPressed: out ? null : () => Navigator.pop(context, _ConfirmResult(cancelled: false, qty: qty)),
                          child: const Padding(padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12), child: Text('สั่งซื้อเลย')),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );

    if (result == null || result.cancelled) return;
    // Deduct stock and continue to payment
    item.stock -= result.qty;
    item.stock = item.stock.clamp(0, 9999);
    if (!mounted) return;
    final orderId = DateTime.now().millisecondsSinceEpoch.toString();
    final amount = item.price * result.qty;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PaymentScreen(
        orderId: orderId,
        amount: amount,
        qty: result.qty,
        itemName: item.name,
        memberId: MemberStore.i.currentId, // NEW: ส่งข้อมูลสมาชิกไปหน้าชำระเงิน
      ),
    ));
  }
}

class _ConfirmResult { final bool cancelled; final int qty; _ConfirmResult({required this.cancelled, this.qty = 1}); }

class _ItemCard extends StatelessWidget {
  final Item item; final VoidCallback onTap;
  const _ItemCard({required this.item, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final out = item.stock <= 0;
    return InkWell(
      onTap: out ? null : onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(22),
          boxShadow: [BoxShadow(color: Colors.pink.withOpacity(0.08), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: Stack(children: [
            ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: Image.asset(item.imageAsset, fit: BoxFit.cover, width: double.infinity)),
            if (item.hit) Positioned(left: 10, top: 10, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: Colors.pink, borderRadius: BorderRadius.circular(999)),
              child: const Text('ฮิต', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            )),
            if (out) Positioned.fill(child: Container(
              decoration: BoxDecoration(color: Colors.black.withOpacity(0.45), borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
              child: const Center(child: Text('หมดชั่วคราว', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
            )),
          ])),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('฿${item.price}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.pink)),
            ]),
          )
        ]),
      ),
    );
  }
}

// ============= (NEW) Member/Points Chip & Sheet =============
class _MemberChip extends StatefulWidget {
  const _MemberChip();
  @override
  State<_MemberChip> createState() => _MemberChipState();
}

class _MemberChipState extends State<_MemberChip> {
  @override
  Widget build(BuildContext context) {
    final loggedIn = MemberStore.i.currentId != null;
    final bal = MemberStore.i.currentBalance;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        onTap: () async {
          await showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (_) => const _MemberSheet(),
          );
          if (mounted) setState(() {});
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: loggedIn ? const Color(0xFFFFE3EE) : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.pink.shade100),
          ),
          child: Row(children: [
            const Icon(Icons.card_membership, color: Colors.pink),
            const SizedBox(width: 6),
            Text(loggedIn ? 'แต้ม: $bal' : 'สมาชิก', style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

class _MemberSheet extends StatefulWidget {
  const _MemberSheet();
  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  final ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (MemberStore.i.currentId != null) {
      ctrl.text = MemberStore.i.currentId!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = MemberStore.i.currentId != null;
    final balance = MemberStore.i.currentBalance;

    return Padding(
      padding: EdgeInsets.only(
        left: 16, right: 16, top: 12,
        bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(99)))),
          const SizedBox(height: 10),
          Row(children: const [
            Icon(Icons.card_membership, color: Colors.pink),
            SizedBox(width: 8),
            Text('สมาชิก Meow Beauty', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'เบอร์โทร (ใช้เป็นรหัสสมาชิก)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    if (ctrl.text.trim().isEmpty) return;
                    MemberStore.i.signIn(ctrl.text.trim());
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('เข้าสู่ระบบสมาชิก: ${MemberStore.i.currentId}')),
                    );
                  },
                  child: Text(loggedIn ? 'เปลี่ยนสมาชิก' : 'เข้าสู่ระบบ/สมัครสมาชิก'),
                ),
              ),
              const SizedBox(width: 8),
              if (loggedIn)
                OutlinedButton(
                  onPressed: () {
                    MemberStore.i.signOut();
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('ออกจากระบบสมาชิก')),
                    );
                  },
                  child: const Text('ออกจากระบบ'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF6FA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.pink.shade100),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('แต้มคงเหลือ: ${loggedIn ? balance : 0}', style: const TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              const Text('สะสม: ทุก ๆ ฿20 ได้ 1 แต้ม • ใช้แต้ม: 1 แต้ม = ฿1', style: TextStyle(color: Colors.grey)),
            ]),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ============= Payment (QR or Cash) =============
class PaymentScreen extends StatefulWidget {
  final String orderId; final int amount; final int qty; final String itemName;
  final String? memberId; // NEW
  const PaymentScreen({super.key, required this.orderId, required this.amount, required this.qty, required this.itemName, this.memberId});
  @override State<PaymentScreen> createState() => _PaymentScreenState();
}
class _PaymentScreenState extends State<PaymentScreen> {
  int method = 0; bool success = false;

  // NEW: ใช้แต้ม
  int redeem = 0;
  int get maxRedeem {
    final bal = MemberStore.i.currentId == null ? 0 : MemberStore.i.currentBalance;
    return widget.amount < 0 ? 0 : (widget.amount < bal ? widget.amount : bal);
  }
  int get netPayable => (widget.amount - redeem).clamp(0, widget.amount);

  @override
  Widget build(BuildContext context) {
    final loggedIn = MemberStore.i.currentId != null;
    final memberId = MemberStore.i.currentId;

    return Scaffold(
      appBar: AppBar(title: const Text('ชำระเงิน')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Order #${widget.orderId.substring(widget.orderId.length - 6)}', style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('${widget.itemName} x${widget.qty}', style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('ยอดสินค้า: ', style: TextStyle(color: Colors.grey)),
              Text('฿${widget.amount}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          if (loggedIn) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.pink.shade100),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.card_membership, color: Colors.pink),
                  const SizedBox(width: 6),
                  Text('สมาชิก: $memberId', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text('แต้มคงเหลือ: ${MemberStore.i.currentBalance}', style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                if (maxRedeem > 0) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('ใช้แต้มเป็นส่วนลด', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text('$redeem แต้ม (ลด ฿$redeem)'),
                    ],
                  ),
                  Slider(
                    value: redeem.toDouble(),
                    min: 0,
                    max: maxRedeem.toDouble(),
                    divisions: maxRedeem == 0 ? 1 : maxRedeem,
                    label: '$redeem',
                    onChanged: (v) => setState(() => redeem = v.round()),
                  ),
                ] else
                  const Text('แต้มไม่พอสำหรับการใช้เป็นส่วนลดในออเดอร์นี้', style: TextStyle(color: Colors.grey)),
              ]),
            ),
          ] else ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () async {
                await showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  builder: (_) => const _MemberSheet(),
                );
                setState(() {}); // รีเฟรชเพื่อให้ส่วนแต้มแสดง
              },
              icon: const Icon(Icons.card_membership),
              label: const Text('เข้าสู่ระบบสมาชิกเพื่อใช้/รับแต้ม'),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('ยอดสุทธิ', style: TextStyle(color: Colors.grey)),
              Text('฿$netPayable', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.pink)),
            ],
          ),
          const SizedBox(height: 20),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('สแกนจ่าย (QR)'), icon: Icon(Icons.qr_code)),
              ButtonSegment(value: 1, label: Text('เงินสด'), icon: Icon(Icons.attach_money)),
            ],
            selected: {method},
            onSelectionChanged: (s) => setState(() => method = s.first),
          ),
          const SizedBox(height: 12),
          Expanded(child: Center(child: method == 0 ? _QRBox(amount: netPayable, onMockPaid: () => setState(() => success = true)) : _CashBox(onPay: () => setState(() => success = true)))),
          if (success)
            FilledButton(
              onPressed: () {
                // หักแต้มที่ใช้ และบวกแต้มที่ได้ (1 แต้ม/฿20 จากยอดสุทธิ)
                int used = 0, earned = 0, balanceAfter = MemberStore.i.currentBalance;
                if (MemberStore.i.currentId != null) {
                  if (redeem > 0) {
                    used = MemberStore.i.redeem(redeem);
                  }
                  earned = (netPayable ~/ 20);
                  MemberStore.i.earn(earned);
                  balanceAfter = MemberStore.i.currentBalance;
                }
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => DispenseScreen(
                      qty: widget.qty,
                      memberId: MemberStore.i.currentId,
                      usedPoints: used,
                      earnedPoints: earned,
                      newBalance: balanceAfter,
                    ),
                  ),
                  (r) => false,
                );
              },
              child: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('ออกใบเสร็จ & จ่ายสินค้า')),
            ),
        ]),
      ),
    );
  }
}

class _QRBox extends StatefulWidget {
  final int amount; final VoidCallback onMockPaid;
  const _QRBox({required this.amount, required this.onMockPaid});
  @override State<_QRBox> createState() => _QRBoxState();
}

class _QRBoxState extends State<_QRBox> {
  int sec = 120; Timer? _t;
  @override void initState(){
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (t){
      if (sec <= 0) { t.cancel(); }
      setState(() => sec = (sec - 1).clamp(0, 9999));
    });
  }
  @override void dispose(){ _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {

        final qr = ([
          cons.maxWidth * 0.8,           
          cons.maxHeight * 0.55,         
          280.0                         
        ]..sort()).first.clamp(160.0, 280.0);

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: qr, height: qr,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(child: Icon(Icons.qr_code, size: 160)),
              ),
              const SizedBox(height: 12),
              Text('สแกนเพื่อชำระ ฿${widget.amount}'),
              Text('หมดอายุใน $sec วินาที', style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: widget.onMockPaid,
                child: const Text('ทดสอบ: ชำระสำเร็จ'),
              ),
            ],
          ),
        );
      },
    );
  }
}


class _CashBox extends StatelessWidget {
  final VoidCallback onPay; const _CashBox({required this.onPay});
  @override Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.local_atm, size: 140), const SizedBox(height: 10),
      const Text('ใส่ธนบัตร/เหรียญ ที่ช่องรับเงิน'), const SizedBox(height: 10),
      FilledButton(onPressed: onPay, child: const Text('รับเงินครบแล้ว')),
    ]);
  }
}

// ============= Dispense Animation =============
class DispenseScreen extends StatefulWidget {
  final int qty;
  // NEW: summary points
  final String? memberId; final int usedPoints; final int earnedPoints; final int? newBalance;

  const DispenseScreen({
    super.key,
    required this.qty,
    this.memberId,
    this.usedPoints = 0,
    this.earnedPoints = 0,
    this.newBalance,
  });

  @override State<DispenseScreen> createState() => _DispenseScreenState();
}
class _DispenseScreenState extends State<DispenseScreen> with SingleTickerProviderStateMixin {
  late AnimationController ctrl; late Animation<double> drop;
  @override void initState(){ super.initState(); ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400)); drop = Tween<double>(begin: -200, end: 300).animate(CurvedAnimation(parent: ctrl, curve: Curves.easeIn)); ctrl.forward(); }
  @override void dispose(){ ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6FA),
      body: SafeArea(child: Stack(children: [
        Align(alignment: Alignment.bottomCenter, child: Container(
          height: 250, decoration: const BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
          ),
          child: Column(children: [
            const SizedBox(height: 12),
            const Icon(Icons.inventory_2, color: Colors.pink),
            const SizedBox(height: 6),
            const Text('กำลังจ่ายสินค้า...', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('โปรดหยิบสินค้าที่ช่องรับสินค้า', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            if (widget.memberId != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF6FA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.pink.shade100),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.card_membership, color: Colors.pink),
                      const SizedBox(width: 6),
                      Text('สมาชิก: ${widget.memberId}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 6),
                    Wrap(spacing: 10, runSpacing: 6, children: [
                      _infoChip('ใช้แต้ม', '${widget.usedPoints}'),
                      _infoChip('ได้แต้ม', '${widget.earnedPoints}'),
                      _infoChip('แต้มคงเหลือ', '${widget.newBalance ?? MemberStore.i.currentBalance}'),
                    ]),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_)=> const AttractScreen()), (r) => false), child: const Text('กลับหน้าแรก')),
          ]),
        )),
        AnimatedBuilder(animation: ctrl, builder: (_, __) {
          return Positioned(left: MediaQuery.of(context).size.width/2 - 50, top: drop.value, child: _FallingBox(count: widget.qty));
        }),
      ])),
    );
  }
}

Widget _infoChip(String label, String value) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFFE3EE),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.pink.shade100),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Text('$label: ', style: const TextStyle(color: Colors.grey)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
    ]),
  );
}

class _FallingBox extends StatelessWidget {
  final int count; const _FallingBox({required this.count});
  @override Widget build(BuildContext context) {
    return Column(children: [
      Container(width: 100, height: 100, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12)]), child: const Center(child: Icon(Icons.shopping_bag, size: 48, color: Colors.pink))),
      const SizedBox(height: 6),
      Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Color(0xFFFFC8DD), borderRadius: BorderRadius.circular(999)), child: Text('x$count', style: const TextStyle(fontWeight: FontWeight.w700))),
    ]);
  }
}

// ======== Contact / Help Dialog (added) ========
void showHelpDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.help_outline, color: Colors.pink),
          SizedBox(width: 8),
          Text('ศูนย์ช่วยเหลือ Meow Beauty'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('พบปัญหาในการใช้งานตู้? ติดต่อเราได้ที่ช่องทางด้านล่างค่ะ'),
          const SizedBox(height: 12),
          const Row(children: [
            Icon(Icons.phone, color: Colors.pink),
            SizedBox(width: 6),
            Text('โทร. 02-345-6789', style: TextStyle(fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 6),
          const Row(children: [
            Icon(Icons.chat_bubble_outline, color: Colors.green),
            SizedBox(width: 6),
            Text('LINE Official: @meowbeauty', style: TextStyle(fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: () {
              Navigator.pop(context); // FIX: ต้องใส่ context
              _showReportDialog(context);
            },
            child: const Text('แจ้งปัญหาการใช้งาน'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('ปิด')),
      ],
    ),
  );
}

void _showReportDialog(BuildContext context) {
  final controller = TextEditingController();
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('แจ้งปัญหา'),
      content: TextField(
        controller: controller,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'พิมพ์ปัญหาที่พบ เช่น สแกนจ่ายไม่ขึ้น / หน้าจอค้าง',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('ยกเลิก')),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('ส่งรายงานเรียบร้อย ขอบคุณค่ะ 💗')),
            );
          },
          child: const Text('ส่งรายงาน'),
        ),
      ],
    ),
  );
}
