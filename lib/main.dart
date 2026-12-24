void _openTableOrderScreen({
    required String zoneId,
    required int idx,
    required List menu,
    required List groups,
    required Map shopData,
  }) {
    final tableDoc = _tablesCol.doc('${zoneId}_$idx');
    final tableLabel = '${_zoneTitle(zoneId)} - ${_unitTitle(zoneId)} $idx';
    final billCode = 'BH${(_billSeq + 1).toString().padLeft(5, '0')}';

    String grp = _selectedGroup;
    String q = '';
    String policy = _policy;
    bool showSearch = false;
    TextEditingController? noteCtrl;
    String lastNote = '';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => StreamBuilder<DocumentSnapshot>(
            stream: tableDoc.snapshots(),
            builder: (ctx, snap) {
              final docData = _asMap(snap.data?.data()) ?? {};
              final items = _parseItems(docData['items']);
              final noteVal = (docData['note'] ?? '').toString();
              if (noteCtrl == null) {
                noteCtrl = TextEditingController(text: noteVal);
                lastNote = noteVal;
              } else if (noteVal != lastNote && noteCtrl!.text == lastNote) {
                noteCtrl!.text = noteVal;
                lastNote = noteVal;
              }

              int totalQty = 0;
              int subtotal = 0;
              final qtyMap = {};
              for (final raw in items) {
                final m = raw as Map;
                final k = (m['qty'] as int?) ?? 1;
                final p = (m['price'] as int?) ?? 0;
                totalQty += k;
                subtotal += p * k;
                qtyMap[m['id']] = ((qtyMap[m['id']] as int?) ?? 0) + k;
              }

              final filtered = menu.where((raw) {
                final m = raw as Map;
                final okG = grp == 'TẤT CẢ' || (m['group'] ?? '') == grp;
                final okQ = q.trim().isEmpty ||
                    (m['name'] ?? '')
                        .toString()
                        .toLowerCase()
                        .contains(q.toLowerCase());
                return okG && okQ;
              }).toList();

              return Scaffold(
                backgroundColor: Colors.white,
                appBar: AppBar(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                  title: Text('$billCode  $tableLabel',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.person_add_alt_1),
                      onPressed: () {
                        final g = ((docData['guests'] as int?) ?? 1) + 1;
                        tableDoc.set({'guests': g}, SetOptions(merge: true));
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.check_box_outlined),
                      onPressed: () {
                        tableDoc.set({
                          'note': noteCtrl?.text.trim() ?? '',
                          'updatedAt': FieldValue.serverTimestamp(),
                        }, SetOptions(merge: true));
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('Đã lưu tạm đơn.')),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => _openOrderSummaryScreen(
                        zoneId: zoneId,
                        idx: idx,
                        menu: menu,
                        groups: groups,
                        shopData: shopData,
                      ),
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3E0),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.card_giftcard,
                                  color: Color(0xFFE53935)),
                            ),
                            const SizedBox(width: 8),
                            _topToolChip(
                              icon: Icons.search,
                              label: 'Tìm kiếm',
                              onTap: () =>
                                  setLocal(() => showSearch = !showSearch),
                            ),
                            const SizedBox(width: 8),
                            _topToolChip(
                              icon: Icons.local_offer_outlined,
                              label: policy,
                              showChevron: true,
                              onTap: () => setLocal(() => policy =
                                  policy == 'Tại cửa hàng'
                                      ? 'Mang đi'
                                      : 'Tại cửa hàng'),
                            ),
                            const SizedBox(width: 8),
                            _topToolChip(
                              icon: Icons.gavel,
                              label: 'Chính sách',
                              onTap: () {
                                _policy = policy;
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text('Chính sách: $policy')),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showSearch)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                        child: TextField(
                          autofocus: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Tìm tên món...',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (v) => setLocal(() => q = v),
                        ),
                      ),
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 108,
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 6),
                              itemCount: groups.length,
                              itemBuilder: (_, i) {
                                final label = groups[i].toString();
                                final active = grp == label;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => setLocal(() {
                                      grp = label;
                                      _selectedGroup = label;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14, horizontal: 6),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? const Color(0xFFFF9800)
                                            : const Color(0xFFF6F6F8),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: active
                                              ? const Color(0xFFFF9800)
                                              : Colors.grey.shade300,
                                        ),
                                      ),
                                      child: Text(
                                        label,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: active
                                              ? Colors.white
                                              : Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          Expanded(
                            child: GridView.builder(
                              padding: const EdgeInsets.fromLTRB(4, 6, 10, 10),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.72,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final m = filtered[i] as Map;
                                final id = (m['id'] ?? '').toString();
                                final qty = (qtyMap[id] as int?) ?? 0;
                                final img = (m['imageUrl'] ?? '').toString();
                                return InkWell(
                                  onTap: () => _addItemToTable(zoneId, idx, m),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.grey.shade200),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              img.startsWith('http')
                                                  ? Image.network(img,
                                                      fit: BoxFit.cover)
                                                  : Container(
                                                      color: const Color(
                                                          0xFFFFF3E0),
                                                      child: const Icon(
                                                          Icons.local_cafe,
                                                          size: 46,
                                                          color: Color(
                                                              0xFF3E1800)),
                                                    ),
                                              if (qty > 0)
                                                Positioned(
                                                  top: 6,
                                                  left: 6,
                                                  child: CircleAvatar(
                                                    radius: 13,
                                                    backgroundColor:
                                                        const Color(0xFF008A1E),
                                                    child: Text('$qty',
                                                        style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w900)),
                                                  ),
                                                ),
                                              if (qty > 0)
                                                Positioned(
                                                  top: 6,
                                                  right: 6,
                                                  child: GestureDetector(
                                                    onTap: () =>
                                                        _removeOneFromTable(
                                                            zoneId, idx, id),
                                                    child: const CircleAvatar(
                                                      radius: 13,
                                                      backgroundColor:
                                                          Colors.red,
                                                      child: Icon(Icons.remove,
                                                          size: 16,
                                                          color: Colors.white),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              10, 10, 10, 12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text('${m['name']}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700)),
                                              const SizedBox(height: 6),
                                              Text(
                                                  _vnd((m['price'] as int?) ??
                                                      0),
                                                  style: const TextStyle(
                                                      fontSize: 16,
                                                      color: Color(0xFFFF9800),
                                                      fontWeight:
                                                          FontWeight.w800)),
                                            ],
                                          ),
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
                    ),
                    Container(
                      color: const Color(0xFFFCE4EC),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: noteCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: 'Ghi chú...',
                                prefixText: 'Ghi chú: ',
                                prefixStyle: TextStyle(
                                    color: Color(0xFF880E4F),
                                    fontWeight: FontWeight.w600),
                              ),
                              style: const TextStyle(
                                  color: Color(0xFF880E4F), fontSize: 15),
                              onSubmitted: (v) {
                                tableDoc.set({'note': v.trim()},
                                    SetOptions(merge: true));
                                lastNote = v.trim();
                              },
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              noteCtrl?.clear();
                              lastNote = '';
                              tableDoc.set(
                                  {'note': ''}, SetOptions(merge: true));
                            },
                            child: const CircleAvatar(
                              radius: 13,
                              backgroundColor: Color(0xFFE53935),
                              child: Icon(Icons.close,
                                  size: 16, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              InkWell(
                                onTap: () {
                                  _logsCol.add({
                                    'action': 'TEMP_PRINT',
                                    'actor': widget.actorName,
                                    'target': tableLabel,
                                    'detail':
                                        'In tạm tính $billCode (${_vnd(subtotal)})',
                                    'createdAt': FieldValue.serverTimestamp(),
                                  });
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('Đã ghi log in tạm tính.')),
                                  );
                                },
                                child: const Column(
                                  children: [
                                    Icon(Icons.print_outlined,
                                        color: Colors.black54, size: 26),
                                    Text('In tạm tính',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.black54)),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Tổng cộng ($totalQty)',
                                      style: const TextStyle(
                                          fontSize: 14, color: Colors.black54)),
                                  Text(_vnd(subtotal),
                                      style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF1E88E5))),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFFF9800),
                                      side: const BorderSide(
                                          color: Color(0xFFFF9800), width: 1.4),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _openOrderSummaryScreen(
                                        zoneId: zoneId,
                                        idx: idx,
                                        menu: menu,
                                        groups: groups,
                                        shopData: shopData,
                                      );
                                    },
                                    child: const Text('Xem đơn',
                                        style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF9800),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    onPressed: () {
                                      tableDoc.set({
                                        'note': noteCtrl?.text.trim() ?? '',
                                        'updatedAt':
                                            FieldValue.serverTimestamp(),
                                      }, SetOptions(merge: true));
                                      Navigator.pop(ctx);
                                    },
                                    child: const Text('Lưu',
                                        style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _topToolChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool showChevron = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF6F6F8),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: Colors.black87),
            const SizedBox(width: 6),
            Text(label,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            if (showChevron) ...[
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down,
                  size: 18, color: Colors.black54),
            ],
          ],
        ),
      ),
    );
  }