import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'common.dart';

Future<void> addToCart(BuildContext context, String id) async {
  final p = catalog.productById(id);
  if (p == null) return;
  if (cart.count > 0 && cart.restaurantId != p.restaurantId) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start a new cart?'),
        content: Text('Your cart has items from ${cart.restaurantName}. You can order from one restaurant at a time. Start a new cart with ${p.shop}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, replace')),
        ],
      ),
    );
    if (ok != true) return;
    cart.clear();
  }
  cart.add(id);
}

Widget qtyControl(BuildContext context, String id) {
  final q = cart.q(id);
  if (q == 0) {
    return OutlinedButton(
      onPressed: () => addToCart(context, id),
      style: OutlinedButton.styleFrom(foregroundColor: kOrange, side: const BorderSide(color: kOrange)),
      child: const Text('ADD'),
    );
  }
  return Container(
    decoration: BoxDecoration(border: Border.all(color: kOrange), borderRadius: BorderRadius.circular(10)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove, size: 18, color: kOrange), onPressed: () => cart.dec(id)),
      Text('$q', style: bold),
      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add, size: 18, color: kOrange), onPressed: () => addToCart(context, id)),
    ]),
  );
}

Future<String> placeOrder(String addressText) async {
  final items = cart.lines
      .map((x) => {'id': x.id, 'name': x.name, 'emoji': x.emoji, 'shop': x.shop, 'qty': cart.q(x.id), 'price': x.price})
      .toList();
  final ref = await db.collection('orders').add({
    'customerUid': session.uid,
    'customerName': session.name,
    'customerMobile': session.mobile,
    'restaurantId': cart.restaurantId,
    'restaurantName': cart.restaurantName,
    'items': items,
    'subtotal': cart.subtotal,
    'discount': cart.discount,
    'delivery': cart.delivery,
    'tax': cart.tax,
    'total': cart.total,
    'coupon': cart.coupon ?? '',
    'address': addressText,
    'payment': 'Cash on Delivery',
    'status': 'placed',
    'deliveryUid': '',
    'deliveryName': '',
    'deliveryMobile': '',
    'createdAt': FieldValue.serverTimestamp(),
  });
  cart.clear();
  return ref.id;
}

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});
  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int i = 0;
  final pages = const [HomePage(), CartPage(), OrdersPage(), ProfilePage()];

  @override
  Widget build(BuildContext context) => watch(() => Scaffold(
        body: IndexedStack(index: i, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: [
            const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(
              icon: Badge(isLabelVisible: cart.count > 0, label: Text('${cart.count}'), child: const Icon(Icons.shopping_cart_outlined)),
              label: 'Cart',
            ),
            const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Orders'),
            const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      ));
}

class ProductCard extends StatelessWidget {
  final Product p;
  const ProductCard(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    final fav = session.favs.contains(p.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          pic(p.imageUrl, p.emoji, 80),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                vegMark(p.veg),
                const SizedBox(width: 6),
                Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15), overflow: TextOverflow.ellipsis)),
              ]),
              Text(p.shop, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              Row(children: [
                const Icon(Icons.star, color: Colors.amber, size: 14),
                Text(' ${p.rating.toStringAsFixed(1)}  •  ${p.cat}', style: const TextStyle(fontSize: 12)),
              ]),
              const SizedBox(height: 2),
              Text(p.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 12)),
              const SizedBox(height: 6),
              Text('₹${p.price}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ]),
          ),
          Column(children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? Colors.red : Colors.grey),
              onPressed: () {
                final s = session.favs;
                if (!s.add(p.id)) s.remove(p.id);
                session.saveFavs(s);
              },
            ),
            qtyControl(context, p.id),
          ]),
        ]),
      ),
    );
  }
}

Widget miniCard(BuildContext context, Product p) => Container(
      width: 130,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: kOrange.withOpacity(0.08), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p.emoji, style: const TextStyle(fontSize: 28)),
        const Spacer(),
        Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        Row(children: [
          Text('₹${p.price}'),
          const Spacer(),
          InkWell(
            onTap: () async {
              await addToCart(context, p.id);
            },
            child: const Icon(Icons.add_circle, color: kOrange),
          ),
        ]),
      ]),
    );

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomeState();
}

class _HomeState extends State<HomePage> {
  String q = '';
  String cat = 'All';
  String diet = 'All';
  final searchC = TextEditingController();

  List<Product> get list => catalog.visible.where((p) {
        if (cat != 'All' && p.cat != cat) return false;
        if (diet == 'Veg' && !p.veg) return false;
        if (diet == 'Non-Veg' && p.veg) return false;
        final s = q.toLowerCase().trim();
        if (s.isNotEmpty && !(p.name.toLowerCase().contains(s) || p.shop.toLowerCase().contains(s) || p.cat.toLowerCase().contains(s))) return false;
        return true;
      }).toList();

  Widget title(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 10), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)));

  @override
  Widget build(BuildContext context) => watch(() {
        final recent = catalog.recent;
        final home = q.isEmpty && cat == 'All' && diet == 'All';
        final items = list;
        final addrs = session.addresses;
        final firstAddr = addrs.isEmpty ? 'Add delivery address' : '${addrs.first['type']}: ${addrs.first['text']}';
        final coupon = catalog.coupons.entries.isEmpty ? null : catalog.coupons.entries.first;
        final shops = catalog.restaurants.where((r) => r.open).toList();
        return Scaffold(
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressPage())),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hello, ${session.name} 👋', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Row(children: [
                    const Icon(Icons.location_on, color: kOrange, size: 16),
                    const SizedBox(width: 4),
                    Flexible(child: Text(firstAddr, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54))),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: searchC,
                onChanged: (v) => setState(() => q = v),
                decoration: InputDecoration(
                  hintText: 'Search food, shops, groceries...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 14),
              if (coupon != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [kOrange, Color(0xFFFFB347)]), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('🎉 Special Offer', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                        const SizedBox(height: 4),
                        Text('Use code ${coupon.key} and get ${coupon.value}% OFF', style: const TextStyle(color: Colors.white)),
                      ]),
                    ),
                    const Text('🛵', style: TextStyle(fontSize: 44)),
                  ]),
                ),
              title('What are you craving?'),
              SizedBox(
                height: 86,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: ['All', ...kCats.keys].map((c) {
                    final sel = cat == c;
                    return GestureDetector(
                      onTap: () => setState(() => cat = c),
                      child: Container(
                        width: 74,
                        margin: const EdgeInsets.only(right: 8),
                        child: Column(children: [
                          Container(
                            width: 54,
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: sel ? kOrange : kOrange.withOpacity(0.12), shape: BoxShape.circle),
                            child: Text(c == 'All' ? '🍽️' : kCats[c]!, style: const TextStyle(fontSize: 26)),
                          ),
                          const SizedBox(height: 4),
                          Text(c, style: TextStyle(fontSize: 12, fontWeight: sel ? FontWeight.bold : FontWeight.normal), overflow: TextOverflow.ellipsis),
                        ]),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Row(
                children: ['All', 'Veg', 'Non-Veg']
                    .map((d) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(label: Text(d), selected: diet == d, selectedColor: kOrange.withOpacity(0.3), onSelected: (_) => setState(() => diet = d)),
                        ))
                    .toList(),
              ),
              if (home && shops.isNotEmpty) ...[
                title('Restaurants & shops'),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: shops
                        .map((s) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                avatar: Text(s.emoji),
                                label: Text(s.name),
                                onPressed: () => setState(() {
                                  searchC.text = s.name;
                                  q = s.name;
                                }),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ],
              if (home && catalog.trending.isNotEmpty) ...[
                title('Trending 🔥'),
                SizedBox(height: 105, child: ListView(scrollDirection: Axis.horizontal, children: catalog.trending.map((p) => miniCard(context, p)).toList())),
              ],
              if (home && recent.isNotEmpty) ...[
                title('Order again'),
                SizedBox(height: 105, child: ListView(scrollDirection: Axis.horizontal, children: recent.map((p) => miniCard(context, p)).toList())),
              ],
              title(home ? 'Featured for you' : 'Results (${items.length})'),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: Center(child: Text(catalog.products.isEmpty ? 'No items added yet.\nPlease check again soon 🙏' : 'No items found 😕', textAlign: TextAlign.center)),
                ),
              ...items.map((p) => ProductCard(p)),
            ]),
          ),
        );
      });
}

class CartPage extends StatefulWidget {
  const CartPage({super.key});
  @override
  State<CartPage> createState() => _CartState();
}

class _CartState extends State<CartPage> {
  final couponC = TextEditingController();
  int? addrIdx;
  bool busy = false;

  Widget row(String l, String v, {bool b = false, Color? c}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(l, style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal, color: c)),
          const Spacer(),
          Text(v, style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal, color: c)),
        ]),
      );

  void applyCoupon() {
    final code = couponC.text.trim().toUpperCase();
    final pct = catalog.coupons[code];
    if (pct == null) {
      snack(context, 'Invalid coupon code');
      return;
    }
    cart.setCoupon(code, pct);
    snack(context, 'Coupon applied 🎉');
  }

  Future<void> place(Json addr) async {
    setState(() => busy = true);
    try {
      final id = await placeOrder('${addr['type']}: ${addr['text']}');
      if (!mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => TrackingPage(id)));
    } catch (e) {
      if (mounted) snack(context, 'Could not place order: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => watch(() {
        final lines = cart.lines;
        if (lines.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('My Cart')),
            body: const Center(child: Text('Your cart is empty 🛒\nAdd something tasty!', textAlign: TextAlign.center, style: TextStyle(fontSize: 18))),
          );
        }
        final addrs = session.addresses;
        final Json? addr = (addrIdx != null && addrIdx! < addrs.length) ? addrs[addrIdx!] : null;
        return Scaffold(
          appBar: AppBar(title: Text('Cart • ${cart.restaurantName}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            ...lines.map((p) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Text(p.emoji, style: const TextStyle(fontSize: 32)),
                  title: Text(p.name, style: bold),
                  subtitle: Text('₹${p.price}'),
                  trailing: qtyControl(context, p.id),
                )),
            const Divider(),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: couponC,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(labelText: 'Coupon code', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: applyCoupon, child: const Text('Apply')),
            ]),
            if (cart.coupon != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Text('✅ ${cart.coupon} applied', style: const TextStyle(color: Colors.green)),
                  TextButton(onPressed: () => cart.setCoupon(null, 0), child: const Text('Remove')),
                ]),
              ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  row('Item total', '₹${cart.subtotal}'),
                  if (cart.discount > 0) row('Coupon discount', '- ₹${cart.discount}', c: Colors.green),
                  row('Delivery charge', cart.delivery == 0 ? 'FREE' : '₹${cart.delivery}'),
                  row('Taxes (5%)', '₹${cart.tax}'),
                  const Divider(),
                  row('To pay', '₹${cart.total}', b: true),
                ]),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on, color: kOrange),
              title: Text(addr == null ? 'Choose delivery address' : '${addr['type']}', style: bold),
              subtitle: addr == null ? null : Text('${addr['text']}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final r = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const AddressPage(select: true)));
                if (r != null) setState(() => addrIdx = r);
              },
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.payments_outlined, color: kOrange),
              title: Text('Cash on Delivery', style: bold),
              subtitle: Text('Pay when your order arrives'),
              trailing: Icon(Icons.check_circle, color: Colors.green),
            ),
            const SizedBox(height: 10),
            bigBtn(
              busy ? 'Placing order...' : 'Place Order • ₹${cart.total}',
              busy
                  ? null
                  : () {
                      if (addr == null) {
                        snack(context, 'Please choose a delivery address');
                        return;
                      }
                      place(addr);
                    },
            ),
          ]),
        );
      });
}

class AddressPage extends StatelessWidget {
  final bool select;
  const AddressPage({super.key, this.select = false});

  void addAddress(BuildContext context) {
    String type = 'Home';
    final t = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('New address'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(
              value: type,
              isExpanded: true,
              items: ['Home', 'Office', 'Other'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (v) => setS(() => type = v!),
            ),
            TextField(controller: t, maxLines: 3, decoration: const InputDecoration(labelText: 'Full address (house no, street, area, landmark)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (t.text.trim().isNotEmpty) {
                  final l = session.addresses;
                  l.add({'type': type, 'text': t.text.trim()});
                  session.saveAddresses(l);
                }
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => watch(() {
        final addrs = session.addresses;
        return Scaffold(
          appBar: AppBar(title: Text(select ? 'Select address' : 'Saved addresses')),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: kOrange,
            foregroundColor: Colors.white,
            onPressed: () => addAddress(context),
            icon: const Icon(Icons.add),
            label: const Text('Add address'),
          ),
          body: addrs.isEmpty
              ? const Center(child: Text('No saved addresses yet.\nTap "Add address".', textAlign: TextAlign.center))
              : ListView(
                  children: List.generate(addrs.length, (i) {
                    final a = addrs[i];
                    final icon = a['type'] == 'Home' ? Icons.home : (a['type'] == 'Office' ? Icons.work : Icons.place);
                    return ListTile(
                      leading: Icon(icon, color: kOrange),
                      title: Text('${a['type']}', style: bold),
                      subtitle: Text('${a['text']}'),
                      onTap: select ? () => Navigator.pop(context, i) : null,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          final l = session.addresses;
                          l.removeAt(i);
                          session.saveAddresses(l);
                        },
                      ),
                    );
                  }),
                ),
        );
      });
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) => watch(() {
        final os = catalog.myOrders;
        return Scaffold(
          appBar: AppBar(title: const Text('My Orders')),
          body: os.isEmpty
              ? const Center(child: Text('No orders yet 🍽️', style: TextStyle(fontSize: 18)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: os.map((o) {
                    final items = o['items'] as List;
                    return Card(
                      child: ListTile(
                        leading: Text('${(items.first as Map)['emoji']}', style: const TextStyle(fontSize: 30)),
                        title: Text('${o['restaurantName']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: bold),
                        subtitle: Text('${itemsText(o)}\n₹${o['total']} • ${fmt(tsOf(o))}\n${kLabel[o['status']] ?? o['status']}'),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TrackingPage(o['id'] as String))),
                      ),
                    );
                  }).toList(),
                ),
        );
      });
}

class TrackingPage extends StatelessWidget {
  final String id;
  const TrackingPage(this.id, {super.key});

  Widget row(String l, String v, {bool b = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Text(l, style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal)),
          const Spacer(),
          Text(v, style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal)),
        ]),
      );

  @override
  Widget build(BuildContext context) => watch(() {
        final found = catalog.myOrders.where((x) => x['id'] == id).toList();
        if (found.isEmpty) {
          return Scaffold(appBar: AppBar(title: const Text('Order')), body: const Center(child: CircularProgressIndicator(color: kOrange)));
        }
        final o = found.first;
        final status = o['status'] as String;
        final st = kFlow.indexOf(status);
        final dead = status == 'cancelled' || status == 'rejected';
        return Scaffold(
          appBar: AppBar(title: const Text('Track order')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Text('${o['restaurantName']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (dead)
              Card(
                color: Colors.red.shade50,
                child: Padding(padding: const EdgeInsets.all(16), child: Text('❌ ${kLabel[status]}', style: const TextStyle(color: Colors.red, fontSize: 16))),
              )
            else
              ...List.generate(kFlow.length, (i) {
                final done = i <= st;
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Column(children: [
                    CircleAvatar(radius: 13, backgroundColor: done ? kOrange : Colors.grey.shade300, child: Icon(done ? Icons.check : Icons.circle, size: 13, color: Colors.white)),
                    if (i < kFlow.length - 1) Container(width: 2, height: 26, color: i < st ? kOrange : Colors.grey.shade300),
                  ]),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(kLabel[kFlow[i]]!, style: TextStyle(fontSize: 15, fontWeight: i == st ? FontWeight.bold : FontWeight.normal)),
                  ),
                ]);
              }),
            if ((o['deliveryName'] ?? '') != '') ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.delivery_dining, color: kOrange),
                  title: Text('Delivery partner: ${o['deliveryName']}'),
                  subtitle: SelectableText('📱 ${o['deliveryMobile']}'),
                ),
              ),
            ],
            const Divider(height: 30),
            ...(o['items'] as List).map((i) {
              final m = i as Map;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text('${m['emoji']}', style: const TextStyle(fontSize: 24)),
                title: Text('${m['name']} x ${m['qty']}'),
                trailing: Text('₹${(m['price'] as num) * (m['qty'] as num)}'),
              );
            }),
            const Divider(),
            row('Item total', '₹${o['subtotal']}'),
            if ((o['discount'] as num) > 0) row('Discount', '- ₹${o['discount']}'),
            row('Delivery', (o['delivery'] as num) == 0 ? 'FREE' : '₹${o['delivery']}'),
            row('Taxes', '₹${o['tax']}'),
            row('Pay by cash', '₹${o['total']}', b: true),
            const Divider(height: 30),
            const Text('Delivering to', style: bold),
            Text('${o['address']}'),
            const SizedBox(height: 4),
            Text('Payment: ${o['payment']}'),
            if (status == 'placed' || status == 'accepted') ...[
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () async {
                  try {
                    await db.collection('orders').doc(id).update({'status': 'cancelled'});
                  } catch (e) {
                    if (context.mounted) snack(context, 'Could not cancel: $e');
                  }
                },
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red)),
                child: const Text('Cancel order'),
              ),
            ],
          ]),
        );
      });
}

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});
  @override
  Widget build(BuildContext context) => watch(() {
        final f = session.favs;
        final list = catalog.visible.where((p) => f.contains(p.id)).toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Favorite items')),
          body: list.isEmpty
              ? const Center(child: Text('No favorites yet ❤️\nTap the heart on any item.', textAlign: TextAlign.center))
              : ListView(padding: const EdgeInsets.all(16), children: list.map((p) => ProductCard(p)).toList()),
        );
      });
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  void editProfile(BuildContext context) {
    final n = TextEditingController(text: session.name);
    final m = TextEditingController(text: session.mobile);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: n, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: m, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              db.collection('users').doc(session.uid).update({'name': n.text.trim(), 'mobile': m.text.trim()});
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => watch(() {
        final name = session.name;
        return Scaffold(
          appBar: AppBar(title: const Text('My Profile')),
          body: ListView(children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                CircleAvatar(radius: 32, backgroundColor: kOrange, child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(fontSize: 28, color: Colors.white))),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    Text('📱 ${session.mobile}'),
                    Text('✉️ ${session.email}'),
                  ]),
                ),
              ]),
            ),
            tile(Icons.edit, 'Edit profile', () => editProfile(context)),
            tile(Icons.location_on, 'Saved addresses', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressPage()))),
            tile(Icons.favorite, 'Favorite items', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FavoritesPage()))),
            tile(Icons.receipt_long, 'Previous orders', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersPage()))),
            tile(Icons.support_agent, 'Customer support',
                () => info(context, 'Customer support', catalog.supportPhone.isEmpty ? 'Please contact the shop owner for help with your order.' : 'Call us: ${catalog.supportPhone}')),
            tile(Icons.privacy_tip, 'Privacy policy',
                () => info(context, 'Privacy policy', 'Your name, mobile number, email and addresses are used only to deliver your orders. We do not sell your data.')),
            tile(Icons.description, 'Terms & conditions',
                () => info(context, 'Terms & conditions', 'Orders can be cancelled only before they are picked up. Payment is by cash on delivery. Prices and availability may change.')),
            tile(Icons.logout, 'Logout', logout),
          ]),
        );
      });
}
